// The game's routes for hosting and finding a battle: the lobby list, quick
// match, the release the updater asks for, and battle broadcasts (replays.js).

import { bearer, HttpError, lobbyToken } from '../http.js';
import { HEARTBEAT_S, POLL_S } from '../lobbies.js';

export function lobbyRoutes(ctx) {
	const { auth, lobbies, release, log, replays, limits, notBanned, account } = ctx;
	return {
		'GET /health': async () => ({ ok: true, accounts: auth ? auth.name : 'off', release: release?.version ?? null, ...lobbies.stats() }),

		'GET /replays': async () => ({ enabled: !!replays.dir, replays: replays.list() }),
		'POST /replays': async ({ req, ip, body }) => {
			limits.hit('replay-create', ip, 6);
			return replays.create(lobbies.owned(String(body.lobby || ''), lobbyToken(req)), body);
		},
		'GET /replays/:id': async ({ params }) => replays.view(replays.get(params.id)),
		'GET /replays/:id/chunks/:sequence': async ({ params }) => replays.chunk(params.id, params.sequence),
		'POST /replays/:id/chunks': async ({ req, params, body }) => replays.append(params.id, bearer(req), body),

		'GET /release': async () => {
			if (!release) throw new HttpError(404, 'No release has been published yet.');
			return release;
		},

		'GET /lobbies': async ({ url }) => ({ lobbies: lobbies.list(url.searchParams.get('version') || '') }),

		'POST /lobbies': async ({ req, ip, body }) => {
			limits.hit('host', ip, 12);
			await notBanned(ip);
			const r = lobbies.create(ip, body, await account(req, false, true));
			if (r.error) throw new HttpError(400, r.error);
			const l = r.lobby;
			log(
				`lobby ${l.id} up: ${l.host} at ${ip}:${l.port}, stun ${l.punch ? `${l.punch.ip}:${l.punch.port}` : 'none'}, nat ${l.nat}, ${l.version || 'no version'}`,
			);
			return { id: l.id, token: l.token, address: ip, heartbeat: HEARTBEAT_S, poll: POLL_S, lobby: lobbies.view(l) };
		},

		// unknown lobby on any of the host's calls: it expired, or the matchmaker
		// restarted. The host just lists it again.
		'POST /lobbies/:id/heartbeat': async ({ req, params, body }) => {
			if (!lobbies.heartbeat(params.id, lobbyToken(req), body)) throw new HttpError(404, 'No such lobby.');
			return { ok: true };
		},

		'POST /lobbies/:id/poll': async ({ req, res, params, url }) => {
			const wait = Math.min(POLL_S, Math.max(0, Number(url.searchParams.get('wait') ?? POLL_S) || 0));
			const token = lobbyToken(req);
			const pending = lobbies.poll(params.id, token, wait * 1000);
			// A host always has a poll open, so that connection dropping before
			// we answer means the game quit, crashed or lost its network: take
			// the listing down now instead of letting players try it until it
			// times out. (If it was only a blip, the host's next poll gets a 404
			// and lists the battle again.)
			res.on('close', () => {
				if (!res.writableFinished && lobbies.remove(params.id, token)) log(`lobby ${params.id} gone: its host hung up`);
			});
			const joins = await pending;
			if (!joins) throw new HttpError(404, 'No such lobby.');
			return { joins };
		},

		'DELETE /lobbies/:id': async ({ req, params }) => {
			const ok = lobbies.remove(params.id, lobbyToken(req));
			if (ok) log(`lobby ${params.id} closed`);
			return { ok };
		},

		// body: the joiner's STUN endpoint {ip, port}, if it has one
		'POST /lobbies/:id/join': async ({ ip, params, body }) => {
			limits.hit('join', ip, 30);
			await notBanned(ip);
			const r = lobbies.join(params.id, ip, body);
			if (!r) throw new HttpError(404, 'That battle is no longer listed.');
			return r;
		},

		'POST /match': async ({ ip, body }) => {
			limits.hit('match', ip, 30);
			await notBanned(ip);
			const exclude = Array.isArray(body.exclude) ? body.exclude.slice(0, 32) : [];
			return { lobby: lobbies.match(String(body.version || ''), exclude) };
		},
	};
}
