// The admin area (admin.js): who counts as staff, the audit log, the /admin
// routes for the website's admin pages, and the same reading for agents as an
// MCP server (mcp.js).

import { isApiKey, untilOf } from '../admin.js';
import { bearer, HttpError, sameSecret } from '../http.js';
import { createMcp, ToolError } from '../mcp.js';
import { isUuid } from '../records.js';
import { KINDS as REPORT_KINDS } from '../telemetry.js';

const idArg = (v, what) => {
	if (!isUuid(String(v ?? ''))) throw new ToolError(`${what}: an id from a list (a UUID).`);
	return String(v);
};
const whenArg = (v) => {
	if (v && Number.isNaN(Date.parse(String(v)))) throw new ToolError('before: an ISO time, such as the last row you have.');
	return v ? String(v) : '';
};
const countArg = (v, dflt, max) => Math.min(max, Math.max(1, Math.floor(Number(v)) || dflt));
// a report without its second-by-second trail unless asked: a few hundred rows an agent rarely needs
const lean = (r, trail) => {
	if (trail || !r?.body) return r;
	const b = { ...r.body };
	if (Array.isArray(b.rows)) b.rows = `(${b.rows.length} rows left out: ask with trail=true)`;
	if (b.perf?.rows) b.perf = { ...b.perf, rows: `(${b.perf.rows.length} rows left out: ask with trail=true)` };
	return { ...r, body: b };
};

export function createStaff(ctx) {
	const { env, auth, log, admin } = ctx;
	// The admin area (the error tally, the reports, players, lobbies, keys...)
	// is for the developers: a signed-in account in the database's admins
	// table, an admin API key (admin.js: "read" keys only read, "write" keys
	// may act too), or whoever holds ERRORS_TOKEN (which only reads). Only a
	// signed-in developer may make or revoke keys, so a key that leaks can't
	// make itself more. `who` says which, for the audit log.
	const adminOf = new Map(); // account id -> {yes, until}: whether it's a developer, for a minute
	const isDeveloper = async (user) => {
		const hit = adminOf.get(user.id);
		if (hit && hit.until > Date.now()) return hit.yes;
		const yes = !!auth && (await auth.isAdmin(user).catch(() => false));
		if (adminOf.size > 1000) adminOf.clear();
		adminOf.set(user.id, { yes, until: Date.now() + 60_000 });
		return yes;
	};
	const staff = async (req, { write = false, keys = false } = {}) => {
		const token = bearer(req);
		if (!env.ERRORS_TOKEN && !auth) throw new HttpError(404, 'Not found.');
		if (!token) throw new HttpError(401, 'Sign in with a developer account, or give an admin API key.');
		if (isApiKey(token)) {
			const k = await admin.keyFor(token).catch(() => null);
			if (!k) throw new HttpError(401, 'That API key is not valid, or it was revoked.');
			if (keys) throw new HttpError(403, 'Keys are made and revoked by a developer signed in on the website, not with a key.');
			if (write && k.scope !== 'write') throw new HttpError(403, 'That API key may only read.');
			return { via: 'key', name: `key: ${k.name}`, actor_id: k.id, scope: k.scope };
		}
		if (env.ERRORS_TOKEN && sameSecret(token, env.ERRORS_TOKEN)) {
			if (write || keys) throw new HttpError(403, 'The reports token only reads.');
			return { via: 'token', name: 'reports token', actor_id: null, scope: 'read' };
		}
		const user = auth ? await auth.user(token).catch(() => null) : null;
		if (!user) throw new HttpError(401, 'Sign in with a developer account, or give an admin API key.');
		if (!(await isDeveloper(user))) throw new HttpError(403, 'That account is not a developer.');
		return { via: 'account', name: user.callsign, actor_id: user.id, scope: 'write', user };
	};
	// Every change made through the admin routes, kept: a store that's down
	// says so in the log rather than failing the change.
	const audit = async (who, action, target, detail = {}) => {
		try {
			await admin.record({ actor: String(who.name).slice(0, 60), via: who.via, actor_id: who.actor_id, action, target: String(target).slice(0, 120), detail });
		} catch (e) {
			log(`audit not kept (${action} ${target} by ${who.name}): ${e.message}`);
		}
		log(`admin: ${who.name} ${action} ${target}`);
	};
	return { isDeveloper, staff, audit };
}

export function adminRoutes(ctx) {
	const { auth, lobbies, release, errors, telemetry, replays, admin, started, limits, staff, audit } = ctx;
	// what the admin area's front page (and the agents' overview) shows
	const overview = async () => {
		const db = await admin.overview().catch((e) => ({ error: e.message }));
		const tally = errors.summary();
		return {
			accounts: auth ? auth.name : 'off',
			store: admin.name,
			reports_store: telemetry.name,
			release: release ? { version: release.version, published: release.published ?? null, url: release.url ?? null } : null,
			uptime_s: Math.round((Date.now() - started) / 1000),
			memory_mb: Math.round(process.memoryUsage().rss / 1048576),
			lobbies: lobbies.stats(),
			replays: { enabled: !!replays.dir, count: replays.dir ? replays.list().length : 0 },
			errors: { received: tally.received, distinct: tally.errors.length },
			db,
		};
	};

	// The agents' tools (POST /mcp): the admin routes' reading, as an MCP server.
	const BEFORE = { type: 'string', description: 'Only rows older than this ISO time (the last one you have), to page back.' };
	const mcp = createMcp({
		name: 'frontline-admin',
		version: release?.version ?? 'dev',
		instructions:
			"Frontline's admin data: crash and performance reports from players' games, the error tally, battles players fought signed in, players, live lobbies and battle broadcasts. Everything is read-only. Lists are newest first; page back with `before`.",
		tools: [
			{
				name: 'overview',
				title: 'Overview',
				description: 'Totals: players, battles and crashes lately, live lobbies and players, the error tally, the release deployed, uptime.',
				run: overview,
			},
			{
				name: 'list_reports',
				title: 'List crash and performance reports',
				description:
					"Crash reports and battle performance reports from players' games, newest first: when, kind, game version, OS, GPU, driver, title, bad (a slow or stuttering run), the perf summary and the crash site.",
				input: {
					properties: {
						kind: { type: 'string', enum: ['crash', 'perf'], description: 'Only crashes, or only performance reports.' },
						bad_only: { type: 'boolean', description: 'Only crashes and slow or stuttering runs.' },
						before: BEFORE,
						limit: { type: 'integer', minimum: 1, maximum: 100, description: 'How many (default 50).' },
					},
				},
				run: async (a) => {
					const kind = a.kind ? String(a.kind) : '';
					if (kind && !REPORT_KINDS.includes(kind)) throw new ToolError('kind: crash or perf.');
					const reports = await telemetry.list({ kind, before: whenArg(a.before), limit: countArg(a.limit, 50, 100) });
					return { reports: a.bad_only ? reports.filter((r) => r.bad) : reports };
				},
			},
			{
				name: 'get_report',
				title: 'Read a report',
				description:
					"One report in full: a crash's message, call stack and last log lines; a battle's summary, settings, stutters with their likely causes and engine errors. trail=true adds the second-by-second frame times.",
				input: {
					properties: { id: { type: 'string', description: 'The report id, from list_reports.' }, trail: { type: 'boolean' } },
					required: ['id'],
				},
				run: async (a) => {
					const r = await telemetry.get(idArg(a.id, 'id'));
					if (!r) throw new ToolError('No such report.');
					return { report: lean(r, a.trail === true) };
				},
			},
			{
				name: 'error_tally',
				title: 'Error tally',
				description: "Every distinct error players' games reported since the matchmaker last started, most frequent first, with counts, versions and sessions.",
				run: () => errors.summary(),
			},
			{
				name: 'list_battles',
				title: 'List battles',
				description:
					'Battles signed-in players fought, newest first: who, when, mode, mission, result, length, score, kills and losses. Optionally one player.',
				input: {
					properties: {
						player: { type: 'string', description: "A player's account id (from list_players)." },
						before: BEFORE,
						limit: { type: 'integer', minimum: 1, maximum: 200, description: 'How many (default 50).' },
					},
				},
				run: async (a) => {
					const player = a.player ? idArg(a.player, 'player') : '';
					return { battles: await admin.battles({ player, before: whenArg(a.before), limit: countArg(a.limit, 50, 200) }) };
				},
			},
			{
				name: 'get_battle',
				title: 'Read a battle',
				description: "One battle in full, with the after-action report the player's game sent.",
				input: { properties: { id: { type: 'string', description: 'The battle id, from list_battles.' } }, required: ['id'] },
				run: async (a) => {
					const b = await admin.battle(idArg(a.id, 'id'));
					if (!b) throw new ToolError('No such battle.');
					return { battle: b };
				},
			},
			{
				name: 'list_players',
				title: 'Find players',
				description: 'Players, newest first, or those whose callsign or email contains q: XP, battles, wins, sign-ins, whether hidden or suspended.',
				input: {
					properties: {
						q: { type: 'string', description: 'Part of a callsign or email, or an account id.' },
						page: { type: 'integer', minimum: 1, description: '50 a page.' },
					},
				},
				run: (a) => admin.players({ q: String(a.q ?? ''), limit: 50, offset: (countArg(a.page, 1, 10_000) - 1) * 50 }),
			},
			{
				name: 'get_player',
				title: 'Read a player',
				description: 'One player and their last 20 battles.',
				input: { properties: { id: { type: 'string', description: 'The account id, from list_players.' } }, required: ['id'] },
				run: async (a) => {
					const id = idArg(a.id, 'id');
					const player = await admin.player(id);
					if (!player) throw new ToolError('No such player.');
					return { player, battles: await admin.battles({ player: id, limit: 20 }) };
				},
			},
			{
				name: 'list_lobbies',
				title: 'Live lobbies',
				description: 'Every battle listed right now: name, host, mode, players and sides, version, NAT, in game or not, when listed and last heard from.',
				run: () => ({ lobbies: lobbies.adminList() }),
			},
			{
				name: 'list_replays',
				title: 'Battle broadcasts',
				description: 'Recorded battle broadcasts kept on the matchmaker (a week): name, host, version, length, live or complete.',
				run: () => ({ enabled: !!replays.dir, replays: replays.dir ? replays.list().map(({ chunks: _c, ...r }) => r) : [] }),
			},
			{
				name: 'audit_log',
				title: 'Audit log',
				description: 'Every change made through the admin area, newest first: who, how, what and to whom.',
				input: { properties: { before: BEFORE, limit: { type: 'integer', minimum: 1, maximum: 200 } } },
				run: async (a) => ({ entries: await admin.audit({ before: whenArg(a.before), limit: countArg(a.limit, 50, 200) }) }),
			},
		],
	});

	return {
		// --- the admin area (staff): the website's /admin pages, scripts and
		// agents with an API key. Every change goes in the audit log.

		'GET /admin/me': async ({ req }) => {
			const who = await staff(req);
			return { via: who.via, name: who.name, scope: who.scope };
		},

		'GET /admin/overview': async ({ req }) => {
			await staff(req);
			return overview();
		},

		// ?q=<callsign, email or id>&page=N
		'GET /admin/players': async ({ req, url }) => {
			await staff(req);
			const page = Math.max(1, Math.floor(Number(url.searchParams.get('page')) || 1));
			const r = await admin.players({ q: url.searchParams.get('q') || '', limit: 50, offset: (page - 1) * 50 });
			return { ...r, page, per_page: 50 };
		},

		'GET /admin/players/:id': async ({ req, params }) => {
			await staff(req);
			if (!isUuid(params.id)) throw new HttpError(404, 'No such player.');
			const player = await admin.player(params.id);
			if (!player) throw new HttpError(404, 'No such player.');
			return { player, battles: await admin.battles({ player: params.id, limit: 20 }) };
		},

		// {callsign} renames them, {hidden} takes them off every public page (or
		// back on), {suspend: {days | forever, reason}} suspends the account and
		// {suspend: null} lifts it
		'PATCH /admin/players/:id': async ({ req, ip, params, body }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { write: true });
			if (!isUuid(params.id)) throw new HttpError(404, 'No such player.');
			const before = await admin.player(params.id);
			if (!before) throw new HttpError(404, 'No such player.');
			const player = await admin.updatePlayer(params.id, body);
			const target = `${before.callsign} (${params.id})`;
			if (body.callsign !== undefined) await audit(who, 'player.rename', target, { from: before.callsign, to: player.callsign });
			if (body.hidden !== undefined) await audit(who, body.hidden ? 'player.hide' : 'player.unhide', target);
			if (body.suspend !== undefined)
				await audit(who, body.suspend ? 'player.suspend' : 'player.unsuspend', target, body.suspend ? { ...player.suspended } : {});
			return { player };
		},

		// every battle on the record, newest first: ?before=<played_at>&player=<id>&limit=N
		'GET /admin/battles': async ({ req, url }) => {
			await staff(req);
			const before = url.searchParams.get('before') || '';
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'before: a time, please.');
			const player = url.searchParams.get('player') || '';
			if (player && !isUuid(player)) throw new HttpError(400, 'player: an account id.');
			const limit = Math.min(200, Math.max(1, Number(url.searchParams.get('limit')) || 50));
			const rows = await admin.battles({ before, player, limit: limit + 1 });
			return { battles: rows.slice(0, limit), more: rows.length > limit };
		},

		'GET /admin/battles/:id': async ({ req, params }) => {
			await staff(req);
			if (!isUuid(params.id)) throw new HttpError(404, 'No such battle.');
			const battle = await admin.battle(params.id);
			if (!battle) throw new HttpError(404, 'No such battle.');
			return { battle };
		},

		// every listing, with the host's address and account
		'GET /admin/lobbies': async ({ req }) => {
			await staff(req);
			return { lobbies: lobbies.adminList() };
		},

		// ?hold=<minutes the host may not list again> (default 15; 0 for none)
		'DELETE /admin/lobbies/:id': async ({ req, ip, url, params }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { write: true });
			const hold = Math.min(7 * 24 * 60, Math.max(0, Number(url.searchParams.get('hold') ?? 15) || 0));
			const l = lobbies.takeDown(params.id, hold * 60_000);
			if (!l) throw new HttpError(404, 'That battle is no longer listed.');
			await audit(who, 'lobby.takedown', `${l.name} (${l.id})`, { host: l.host, address: l.address, user_id: l.user_id, hold_minutes: hold });
			return { ok: true, lobby: l };
		},

		'GET /admin/ip-bans': async ({ req }) => {
			await staff(req);
			return { bans: await admin.ipBans() };
		},

		// {ip, reason, days | forever}
		'POST /admin/ip-bans': async ({ req, ip, body }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { write: true });
			const ban = await admin.banIp({ ip: body.ip, reason: body.reason, until: untilOf(body), by: who.name });
			await audit(who, 'ip.ban', ban.ip, { reason: ban.reason, until: ban.until });
			return { ban };
		},

		'DELETE /admin/ip-bans/:ip': async ({ req, ip, params }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { write: true });
			if (!(await admin.unbanIp(params.ip))) throw new HttpError(404, 'That address is not banned.');
			await audit(who, 'ip.unban', params.ip);
			return { ok: true };
		},

		'GET /admin/replays': async ({ req }) => {
			await staff(req);
			return { enabled: !!replays.dir, replays: replays.dir ? replays.list() : [] };
		},

		'DELETE /admin/replays/:id': async ({ req, ip, params }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { write: true });
			const r = replays.dir ? replays.list().find((x) => x.id === params.id) : null;
			if (!r || !replays.remove(params.id)) throw new HttpError(404, 'No such recording.');
			await audit(who, 'replay.delete', `${r.name} (${r.id})`, { host: r.host });
			return { ok: true };
		},

		'GET /admin/errors': async ({ req }) => {
			await staff(req);
			return errors.summary();
		},

		'GET /admin/audit': async ({ req, url }) => {
			await staff(req);
			const before = url.searchParams.get('before') || '';
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'before: a time, please.');
			const limit = Math.min(200, Math.max(1, Number(url.searchParams.get('limit')) || 50));
			return { entries: await admin.audit({ before, limit }) };
		},

		// API keys: a signed-in developer's business only
		'GET /admin/keys': async ({ req }) => {
			await staff(req, { keys: true });
			return { keys: await admin.keys() };
		},

		// {name, scope: "read" | "write"}: the key, shown this once
		'POST /admin/keys': async ({ req, ip, body }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { keys: true });
			const { key, row } = await admin.createKey({ name: body.name, scope: body.scope, by: who.actor_id });
			await audit(who, 'key.create', `${row.name} (${row.prefix}…)`, { scope: row.scope });
			return { key, row };
		},

		'DELETE /admin/keys/:id': async ({ req, ip, params }) => {
			limits.hit('admin-write', ip, 60);
			const who = await staff(req, { keys: true });
			if (!isUuid(params.id)) throw new HttpError(404, 'No such key.');
			const row = (await admin.keys()).find((k) => k.id === params.id);
			if (!row || !(await admin.revokeKey(params.id))) throw new HttpError(404, 'No such key, or it was already revoked.');
			await audit(who, 'key.revoke', `${row.name} (${row.prefix}…)`);
			return { ok: true };
		},

		// The same, for agents: an MCP server (mcp.js) whose tools read what the
		// routes above do. Connect with an admin API key as the bearer token.
		'POST /mcp': async ({ req, ip, body, res }) => {
			limits.hit('mcp', ip, 120);
			const who = await staff(req);
			const out = await mcp(body, who);
			if (out === null) {
				res.writeHead(202, { 'Access-Control-Allow-Origin': '*' });
				res.end();
				return undefined;
			}
			return out;
		},
	};
}
