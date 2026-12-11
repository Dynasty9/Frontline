// Frontline's matchmaker: a small JSON-over-HTTP service that keeps the list
// of games players are hosting and finds a game for anyone pressing "Find
// Match". It never carries game traffic: players still connect to the host
// directly over ENet (UDP), exactly as with "Join Game".
//
// No dependencies beyond Node itself (20 or newer).

import { readFileSync } from 'node:fs';
import http from 'node:http';
import { pathToFileURL } from 'node:url';
import { AdminError, createAdmin } from './admin.js';
import { AuthError, createAuth } from './auth.js';
import { ErrorLog, MAX_BODY as MAX_ERRORS, ReportError } from './errors.js';
import { bearer, clientIp, HttpError, MAX_BODY, RateLimit, readJson, send, suspendedMessage } from './http.js';
import { Lobbies } from './lobbies.js';
import { MCP_BODY } from './mcp.js';
import { createOrders, ORDERS_BODY, OrdersError } from './orders.js';
import { PlayerError } from './players.js';
import { MAX_BODY as MAX_RECORD, RecordError } from './records.js';
import { Replays, ReplayError, REPLAY_BODY } from './replays.js';
import { accountRoutes } from './routes/accounts.js';
import { adminRoutes, createStaff } from './routes/admin.js';
import { lobbyRoutes } from './routes/lobbies.js';
import { playerRoutes } from './routes/players.js';
import { reportRoutes } from './routes/reports.js';
import { createTelemetry, PERF_BODY, TelemetryError } from './telemetry.js';

// routes that take more than that: a battle's after-action report, a batch of error reports
const BODY_LIMITS = {
	'POST /mcp': MCP_BODY,
	'POST /me/battles': MAX_RECORD,
	'POST /errors': MAX_ERRORS,
	'POST /perf': PERF_BODY,
	'POST /replays/:id/chunks': REPLAY_BODY,
	'POST /me/orders': ORDERS_BODY,
};

// What anyone may see (players.js): the website's leaderboards and player
// pages. The same for everyone who asks, so an answer is kept for half a
// minute, here and in the browser: a board a crowd is looking at is worked out
// once. A player's own changes show on their own pages straight away (those
// read /me); everyone else sees them within the half minute.
const PUBLIC_S = 30;
const PUBLIC_ROUTES = new Set([
	'GET /leaderboards/:board',
	'GET /players',
	'GET /players/:callsign',
	'GET /players/:callsign/career',
	'GET /players/:callsign/battles',
	'GET /players/:callsign/battles/:id',
	'GET /orders',
	'GET /orders/:key',
]);

class Memo {
	constructor(ttlMs = PUBLIC_S * 1000, max = 2000, now = Date.now) {
		this.ttlMs = ttlMs;
		this.max = max;
		this.now = now;
		this.map = new Map();
	}
	async get(key, fn) {
		const e = this.map.get(key);
		if (e && e.until > this.now()) return e.value;
		const value = await fn();
		if (this.map.size >= this.max) this.map.clear();
		this.map.set(key, { value, until: this.now() + this.ttlMs });
		return value;
	}
}

// The latest release of the game, baked in by the release workflow
// (.github/workflows/release.yml writes it in the release's pull request, and
// merging that redeploys us): the game's updater asks here which version is
// current and where to get it.
export function loadRelease(file = new URL('../release.json', import.meta.url)) {
	try {
		return JSON.parse(readFileSync(file, 'utf8'));
	} catch {
		return null;
	}
}

export function createServer({
	env = process.env,
	auth = createAuth(env),
	lobbies = new Lobbies(),
	release = loadRelease(),
	log = console.log,
	errors = new ErrorLog({ log }),
	telemetry = createTelemetry(env),
	replays = new Replays({ dir: env.REPLAY_DIR }),
	orders = createOrders(env),
	admin = createAdmin(env, auth),
	started = Date.now(),
} = {}) {
	const trustProxy = env.TRUST_PROXY ? env.TRUST_PROXY === '1' : !!(env.RAILWAY_ENVIRONMENT_NAME || env.RAILWAY_ENVIRONMENT);
	const limits = new RateLimit();
	const memo = new Memo();

	const ctx = { env, auth, lobbies, release, log, errors, telemetry, replays, orders, admin, started, limits };
	Object.assign(ctx, createStaff(ctx));

	// An address that may not host, join, match or sign up.
	const notBanned = async (ip) => {
		const b = await admin.ipBanned(ip).catch(() => null);
		if (b) throw new HttpError(403, `This address is banned${b.reason ? `: ${b.reason}` : '.'}`);
	};

	const needAuth = () => {
		if (!auth) throw new HttpError(503, 'Accounts are not enabled on this server.');
	};
	// The signed-in player, if any. A bad or expired token on a route where the
	// account is optional is an error, not a silent fall back to anonymous: the
	// game refreshes its token and tries again.
	// `act`: about to do something (host, fight, rename) that a suspended
	// account may not.
	const account = async (req, required, act = false) => {
		const token = bearer(req);
		if (!token) {
			if (required) throw new HttpError(401, 'Sign in first.');
			return null;
		}
		needAuth();
		const user = await auth.user(token);
		if (!user) throw new HttpError(401, 'Your sign-in has expired.');
		if (act && user.suspended) throw new HttpError(403, suspendedMessage(user.suspended));
		return { ...user, token };
	};

	Object.assign(ctx, { notBanned, needAuth, account });

	const routes = { ...lobbyRoutes(ctx), ...accountRoutes(ctx), ...playerRoutes(ctx), ...reportRoutes(ctx), ...adminRoutes(ctx) };

	// "METHOD /path/:param" -> matcher
	const table = Object.entries(routes).map(([key, fn]) => {
		const [method, path] = key.split(' ');
		const parts = path.split('/');
		return { method, parts, fn, max: BODY_LIMITS[key] || MAX_BODY, public: PUBLIC_ROUTES.has(key), any: key === 'POST /mcp' };
	});
	const route = (method, pathname) => {
		const segs = pathname.replace(/\/+$/, '').split('/');
		if (segs.length === 1) segs.push('');
		let pathFound = false;
		for (const r of table) {
			if (r.parts.length !== segs.length) continue;
			const params = {};
			if (!r.parts.every((p, i) => (p.startsWith(':') ? ((params[p.slice(1)] = decodeURIComponent(segs[i])), true) : p === segs[i]))) continue;
			pathFound = true;
			if (r.method === method) return { fn: r.fn, params, max: r.max, public: r.public, any: r.any };
		}
		return pathFound ? 'method' : null;
	};

	return http.createServer(async (req, res) => {
		const ip = clientIp(req, trustProxy);
		try {
			if (req.method === 'OPTIONS') {
				res.writeHead(204, {
					'Access-Control-Allow-Origin': '*',
					'Access-Control-Allow-Methods': 'GET, POST, PATCH, DELETE',
					'Access-Control-Allow-Headers': 'Content-Type, Authorization, X-Lobby-Token, Mcp-Session-Id, Mcp-Protocol-Version',
				});
				return res.end();
			}
			const url = new URL(req.url, 'http://x');
			const r = route(req.method, url.pathname);
			if (r === null) throw new HttpError(404, 'Not found.');
			if (r === 'method') throw new HttpError(405, 'Method not allowed.');
			limits.hit('all', ip, 240);
			const body = await readJson(req, r.max, r.any);
			const run = () => r.fn({ req, res, ip, url, body, params: r.params });
			if (!r.public) {
				const out = await run();
				// (a route that answered itself, such as a notification to /mcp)
				if (out === undefined && res.headersSent) return;
				return send(res, 200, out);
			}
			limits.hit('public', ip, 120);
			// a callsign is a callsign whatever its case
			const key = `${req.method} ${url.pathname}?${[...url.searchParams].toSorted().join('&')}`.toLowerCase();
			send(res, 200, await memo.get(key, run), `public, max-age=${PUBLIC_S}`);
		} catch (e) {
			if (
				e instanceof ReplayError ||
				e instanceof HttpError ||
				e instanceof AuthError ||
				e instanceof RecordError ||
				e instanceof ReportError ||
				e instanceof TelemetryError ||
				e instanceof PlayerError ||
				e instanceof AdminError ||
				e instanceof OrdersError
			)
				return send(res, e.status, { error: e.message });
			log(`error on ${req.method} ${req.url}: ${e && e.stack ? e.stack : e}`);
			send(res, 500, { error: 'Server error.' });
		}
	});
}

if (import.meta.url === pathToFileURL(process.argv[1] || '').href) {
	const port = Number(process.env.PORT) || 8080;
	const auth = createAuth();
	const server = createServer({ auth });
	server.listen(port, () => {
		console.log(`Frontline matchmaker on port ${port}; accounts: ${auth ? auth.name : 'off (set SUPABASE_URL and SUPABASE_KEY)'}`);
	});
	const stop = () => server.close(() => process.exit(0));
	process.on('SIGTERM', stop);
	process.on('SIGINT', stop);
}
