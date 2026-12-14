// Players' records: the public leaderboards and player pages (PUBLIC_ROUTES in
// server.js), a signed-in player's own battles, and battles' orders (orders.js).

import { CALLSIGN_RE } from '../auth.js';
import { HttpError } from '../http.js';
import { cleanOrders, isOrdersKey } from '../orders.js';
import { callsignParam, MAX_PAGE, PER_PAGE, PERIODS, toBoard, toPlayer } from '../players.js';
import { rankOf } from '../ranks.js';
import { careerOf, cleanRecord, isUuid } from '../records.js';
import { gunzipSync } from 'node:zlib';

export function playerRoutes(ctx) {
	const { auth, orders, limits, needAuth, account } = ctx;
	return {
		// --- what anyone may see (PUBLIC_ROUTES)

		// ?period=all|month|week&page=N, and &me=<callsign> for that player's
		// own row wherever they are on the board
		'GET /leaderboards/:board': async ({ url, params }) => {
			needAuth();
			if (params.board !== 'xp') throw new HttpError(404, 'No such leaderboard.');
			const period = url.searchParams.get('period') || 'all';
			if (!PERIODS.includes(period)) throw new HttpError(400, 'A leaderboard is for all time, this month or this week.');
			const page = Math.min(MAX_PAGE, Math.max(1, Math.floor(Number(url.searchParams.get('page')) || 1)));
			const me = String(url.searchParams.get('me') || '').trim();
			const b = await auth.leaderboard(period, { limit: PER_PAGE, offset: (page - 1) * PER_PAGE, me: CALLSIGN_RE.test(me) ? me : null });
			return toBoard(period, page, b);
		},

		// ?q=<the start of a callsign>
		'GET /players': async ({ url }) => {
			needAuth();
			const q = String(url.searchParams.get('q') || '').trim();
			if (q.length < 2 || q.length > 20) return { players: [] };
			const found = await auth.findPlayers(q);
			return { players: found.map((p) => ({ callsign: p.callsign, icon: p.icon, avatar: p.avatar ?? null, rank: rankOf(Number(p.xp) || 0) })) };
		},

		'GET /players/:callsign': async ({ params }) => {
			needAuth();
			const c = await auth.player(callsignParam(params.callsign));
			if (!c) throw new HttpError(404, 'No such player.');
			return { player: toPlayer(c) };
		},

		// null for a player who keeps their battles to themselves
		'GET /players/:callsign/career': async ({ params }) => {
			needAuth();
			const name = callsignParam(params.callsign);
			const career = await auth.playerCareer(name);
			if (career === null && !(await auth.player(name))) throw new HttpError(404, 'No such player.');
			return { career };
		},

		// newest first; ?before=<played_at of the last one you have> for more.
		// {hidden: true} and none for a player who keeps them to themselves.
		'GET /players/:callsign/battles': async ({ url, params }) => {
			needAuth();
			const name = callsignParam(params.callsign);
			const limit = Math.min(50, Math.max(1, Number(url.searchParams.get('limit')) || 20));
			const before = String(url.searchParams.get('before') || '');
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'before: a time, please.');
			const rows = await auth.playerBattles(name, { limit: limit + 1, before });
			if (rows === null) {
				if (!(await auth.player(name))) throw new HttpError(404, 'No such player.');
				return { battles: [], more: false, hidden: true };
			}
			return { battles: rows.slice(0, limit), more: rows.length > limit };
		},

		'GET /players/:callsign/battles/:id': async ({ params }) => {
			needAuth();
			const name = callsignParam(params.callsign);
			if (!isUuid(params.id)) throw new HttpError(404, 'No such battle.');
			const b = await auth.playerBattle(name, params.id);
			if (!b) throw new HttpError(404, 'No such battle.');
			return { battle: b };
		},

		// The battle clock, started when a signed-in player's battle begins.
		// There's no game server to referee a battle (players host them), so
		// the game reports its own result. The time it's worth is measured here,
		// on our clock, from this call to the end: a modified game can't claim
		// hours of play in seconds, so XP is bounded by real time played.
		// Calling it again starts over, forfeiting a battle left open.
		'POST /me/battle': async ({ req, ip }) => {
			limits.hit('battle', ip, 20);
			const a = await account(req, true, true);
			await auth.beginBattle(a.token, a);
			return { ok: true };
		},

		// {result: "win" | "loss" | "left", seconds}: {gained, rank_before, user}
		'POST /me/battle/end': async ({ req, ip, body }) => {
			limits.hit('battle', ip, 20);
			const a = await account(req, true, true);
			return auth.endBattle(a.token, a, body.result, body.seconds);
		},

		// the player's service record: every battle they fought signed in
		'POST /me/battles': async ({ req, ip, body }) => {
			limits.hit('record', ip, 20);
			const a = await account(req, true, true);
			return auth.saveBattle(a.token, a, cleanRecord(body));
		},

		// newest first; ?before=<played_at of the last one you have> for more
		'GET /me/battles': async ({ req, ip, url }) => {
			limits.hit('records', ip, 60);
			const a = await account(req, true);
			const limit = Math.min(50, Math.max(1, Number(url.searchParams.get('limit')) || 20));
			const before = String(url.searchParams.get('before') || '');
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'before: a time, please.');
			const rows = await auth.listBattles(a.token, a, { limit: limit + 1, before });
			return { battles: rows.slice(0, limit), more: rows.length > limit };
		},

		'GET /me/battles/:id': async ({ req, ip, params }) => {
			limits.hit('records', ip, 60);
			const a = await account(req, true);
			if (!isUuid(params.id)) throw new HttpError(404, 'No such battle.');
			const b = await auth.getBattle(a.token, a, params.id);
			if (!b) throw new HttpError(404, 'No such battle.');
			return { battle: b };
		},

		// Battles' orders (orders.js): every battle a signed-in player's game
		// kept, uploaded in its own time, for anyone's game to fetch and play
		// again. {data: base64 of the gzipped .flr, meta: {what, who, length,
		// winner}}: {key, kept}
		'POST /me/orders': async ({ req, ip, body }) => {
			limits.hit('orders', ip, 30);
			const a = await account(req, true, true);
			const { row, gz } = cleanOrders(body);
			return orders.put(row, gz, a.id);
		},

		// newest first; ?version= only those a version plays; ?before=<played_at of the last one you have>
		'GET /orders': async ({ url }) => {
			const limit = Math.min(100, Math.max(1, Number(url.searchParams.get('limit')) || 50));
			const before = String(url.searchParams.get('before') || '');
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'before: a time, please.');
			const version = String(url.searchParams.get('version') || '').slice(0, 20);
			return { store: orders.name, battles: await orders.list({ version, before, limit }) };
		},

		'GET /orders/:key': async ({ params }) => {
			const b = isOrdersKey(params.key) && (await orders.get(params.key));
			if (!b) throw new HttpError(404, 'No such battle kept.');
			return { battle: b };
		},

		// the file for the game: {key, data: base64 of it gzipped}
		'GET /orders/:key/data': async ({ ip, params }) => {
			limits.hit('orders-file', ip, 60);
			const gz = isOrdersKey(params.key) && (await orders.file(params.key));
			if (!gz) throw new HttpError(404, 'No such battle kept.');
			return { key: params.key, data: gz.toString('base64') };
		},

		// the file as a download (the website's battle pages): a .flr the game opens
		'GET /orders/:key/file': async ({ ip, res, params }) => {
			limits.hit('orders-file', ip, 60);
			const gz = isOrdersKey(params.key) && (await orders.file(params.key));
			if (!gz) throw new HttpError(404, 'No such battle kept.');
			const raw = gunzipSync(gz);
			res.writeHead(200, {
				'Content-Type': 'application/octet-stream',
				'Content-Length': raw.length,
				'Content-Disposition': `attachment; filename="frontline-${params.key.slice(0, 12)}.flr"`,
				'Cache-Control': 'public, max-age=86400',
				'Access-Control-Allow-Origin': '*',
			});
			res.end(raw);
		},

		// the totals of every battle on the record
		'GET /me/career': async ({ req, ip }) => {
			limits.hit('records', ip, 60);
			const a = await account(req, true);
			const rows = [];
			let before = '';
			for (let page = 0; page < 10; page++) {
				const got = await auth.listBattles(a.token, a, { limit: 500, before });
				rows.push(...got);
				if (got.length < 500) break;
				before = got[got.length - 1].played_at;
			}
			return { career: careerOf(rows) };
		},
	};
}
