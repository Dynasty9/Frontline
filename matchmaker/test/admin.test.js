// The admin area: who may read it (a developer's account, an API key, the
// reports token), what each may change, and that every change is logged.
// Memory backends, a real server on a random port. Run: npm test

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { keyHash, suspension, untilOf } from '../src/admin.js';
import { createAuth } from '../src/auth.js';
import { createServer } from '../src/server.js';

async function start(env = {}) {
	const auth = createAuth({ AUTH_BACKEND: 'memory', TRUST_PROXY: '1', ...env });
	const server = createServer({ env: { AUTH_BACKEND: 'memory', TRUST_PROXY: '1', ...env }, auth, log: () => {} });
	await new Promise((r) => server.listen(0, '127.0.0.1', r));
	server.unref();
	const base = `http://127.0.0.1:${server.address().port}`;
	let n = 0;
	// each call from an address of its own unless told, so rate limits and bans don't mix
	const call = async (method, path, body, headers = {}) => {
		const res = await fetch(base + path, {
			method,
			headers: { 'Content-Type': 'application/json', 'X-Forwarded-For': `10.9.${(n >> 8) & 255}.${n++ & 255}`, ...headers },
			body: body === undefined ? undefined : JSON.stringify(body),
		});
		const text = await res.text();
		return { status: res.status, data: text ? JSON.parse(text) : null };
	};
	const signUp = async (callsign) => {
		const email = `${callsign.toLowerCase()}@example.test`;
		const r = await call('POST', '/auth/signup', { email, password: 'longenough', callsign });
		return { id: r.data.session.user.id, h: { Authorization: `Bearer ${r.data.session.access_token}` } };
	};
	return { call, auth, signUp };
}

const s = await start({ ERRORS_TOKEN: 'reports-token' });
const dev = await s.signUp('Devo');
const grunt = await s.signUp('Grunt');
s.auth.admins = new Set([dev.id]);
const bearer = (t) => ({ Authorization: `Bearer ${t}` });

test('only a developer, a key or the reports token gets in', async () => {
	assert.equal((await s.call('GET', '/admin/overview')).status, 401);
	assert.equal((await s.call('GET', '/admin/overview', undefined, grunt.h)).status, 403);
	assert.equal((await s.call('GET', '/admin/overview', undefined, bearer('fla_madeup'))).status, 401);
	const o = await s.call('GET', '/admin/overview', undefined, dev.h);
	assert.equal(o.status, 200);
	assert.equal(o.data.db.players >= 2, true);
	assert.equal(typeof o.data.lobbies.lobbies, 'number');
	assert.equal((await s.call('GET', '/admin/me', undefined, bearer('reports-token'))).data.via, 'token');
	// the website learns who's a developer from /me
	assert.equal((await s.call('GET', '/me', undefined, dev.h)).data.admin, true);
	assert.equal((await s.call('GET', '/me', undefined, grunt.h)).data.admin, false);
});

test('players: found by callsign or email, with what a player page never shows', async () => {
	const r = await s.call('GET', '/admin/players?q=grunt', undefined, dev.h);
	assert.equal(r.status, 200);
	assert.equal(r.data.total, 1);
	const [p] = r.data.players;
	assert.equal(p.email, 'grunt@example.test');
	assert.equal(p.suspended, null);
	assert.equal(p.admin, false);
	const one = await s.call('GET', `/admin/players/${grunt.id}`, undefined, dev.h);
	assert.equal(one.data.player.callsign, 'Grunt');
	assert.deepEqual(one.data.battles, []);
	assert.equal((await s.call('GET', '/admin/players/not-an-id', undefined, dev.h)).status, 404);
});

test('a suspended account may sign in and read, and do nothing else, until it is lifted', async () => {
	const p = await s.signUp('Rogue');
	const r = await s.call('PATCH', `/admin/players/${p.id}`, { suspend: { days: 7, reason: 'Team killing' } }, dev.h);
	assert.equal(r.status, 200);
	assert.equal(r.data.player.suspended.reason, 'Team killing');
	const me = await s.call('GET', '/me', undefined, p.h);
	assert.equal(me.status, 200);
	assert.equal(me.data.user.suspended.reason, 'Team killing');
	for (const [method, path, body] of [
		['POST', '/me/battle'],
		['PATCH', '/me', { callsign: 'Rogue Two' }],
		['POST', '/lobbies', { port: 7777 }],
		['POST', '/auth/game'],
	]) {
		const refused = await s.call(method, path, body, p.h);
		assert.equal(refused.status, 403, `${method} ${path}`);
		assert.match(refused.data.error, /suspended until .*: Team killing/);
	}
	assert.equal((await s.call('PATCH', `/admin/players/${p.id}`, { suspend: null }, dev.h)).data.player.suspended, null);
	assert.equal((await s.call('POST', '/me/battle', undefined, p.h)).status, 200);
});

test('rename and hide: a taken callsign is refused, a hidden player leaves the public pages', async () => {
	const p = await s.signUp('Badname');
	assert.equal((await s.call('PATCH', `/admin/players/${p.id}`, { callsign: 'Grunt' }, dev.h)).status, 409);
	assert.equal((await s.call('PATCH', `/admin/players/${p.id}`, { callsign: 'Player 7' }, dev.h)).data.player.callsign, 'Player 7');
	assert.equal((await s.call('PATCH', `/admin/players/${p.id}`, { hidden: true }, dev.h)).data.player.hidden, true);
	assert.equal((await s.call('GET', '/players/Player%207')).status, 404);
	assert.equal((await s.call('PATCH', `/admin/players/${p.id}`, {}, dev.h)).status, 400);
});

test('API keys: shown once, read-only unless made to write, and dead once revoked', async () => {
	// only a signed-in developer makes them
	assert.equal((await s.call('POST', '/admin/keys', { name: 'agent' }, bearer('reports-token'))).status, 403);
	assert.equal((await s.call('POST', '/admin/keys', { name: '' }, dev.h)).status, 400);
	const made = await s.call('POST', '/admin/keys', { name: 'Reports agent' }, dev.h);
	assert.equal(made.status, 200);
	const { key, row } = made.data;
	assert.match(key, /^fla_[A-Za-z0-9_-]{43}$/);
	assert.equal(row.scope, 'read');
	assert.ok(key.startsWith(row.prefix));
	const listed = (await s.call('GET', '/admin/keys', undefined, dev.h)).data.keys;
	assert.equal(JSON.stringify(listed).includes(key), false, 'the key is never listed');
	assert.equal(JSON.stringify(listed).includes(keyHash(key)), false, 'nor its hash');

	const k = bearer(key);
	assert.equal((await s.call('GET', '/admin/players', undefined, k)).status, 200);
	assert.equal((await s.call('GET', '/reports', undefined, k)).status, 200);
	assert.equal((await s.call('GET', '/admin/keys', undefined, k)).status, 403);
	assert.equal((await s.call('PATCH', `/admin/players/${grunt.id}`, { hidden: true }, k)).status, 403);

	const writer = (await s.call('POST', '/admin/keys', { name: 'Moderator bot', scope: 'write' }, dev.h)).data.key;
	assert.equal((await s.call('PATCH', `/admin/players/${grunt.id}`, { hidden: false }, bearer(writer))).status, 200);
	assert.equal((await s.call('POST', '/admin/keys', { name: 'more', scope: 'write' }, bearer(writer))).status, 403);

	assert.equal((await s.call('DELETE', `/admin/keys/${row.id}`, undefined, dev.h)).status, 200);
	assert.equal((await s.call('GET', '/admin/players', undefined, k)).status, 401);
	assert.equal((await s.call('DELETE', `/admin/keys/${row.id}`, undefined, dev.h)).status, 404);
});

test('the reports token reads and never writes', async () => {
	const t = bearer('reports-token');
	assert.equal((await s.call('GET', '/admin/players', undefined, t)).status, 200);
	assert.equal((await s.call('PATCH', `/admin/players/${grunt.id}`, { hidden: true }, t)).status, 403);
	assert.equal((await s.call('POST', '/admin/ip-bans', { ip: '10.0.0.1', days: 1 }, t)).status, 403);
});

test('a banned address may not host, join or match, until it is unbanned', async () => {
	const from = { 'X-Forwarded-For': '203.0.113.9' };
	assert.equal((await s.call('POST', '/admin/ip-bans', { ip: 'nonsense', days: 1 }, dev.h)).status, 400);
	assert.equal((await s.call('POST', '/admin/ip-bans', { ip: '203.0.113.9' }, dev.h)).status, 400);
	const b = await s.call('POST', '/admin/ip-bans', { ip: '203.0.113.9', reason: 'Spam lobbies', forever: true }, dev.h);
	assert.equal(b.status, 200);
	assert.equal(b.data.ban.until, 'infinity');
	const host = await s.call('POST', '/lobbies', { port: 7777 }, from);
	assert.equal(host.status, 403);
	assert.match(host.data.error, /Spam lobbies/);
	assert.equal((await s.call('POST', '/match', { version: 'v1' }, from)).status, 403);
	assert.equal((await s.call('POST', '/lobbies', { port: 7777 })).status, 200, 'anyone else still hosts');
	assert.equal((await s.call('GET', '/admin/ip-bans', undefined, dev.h)).data.bans[0].ip, '203.0.113.9');
	assert.equal((await s.call('DELETE', '/admin/ip-bans/203.0.113.9', undefined, dev.h)).status, 200);
	assert.equal((await s.call('POST', '/lobbies', { port: 7777 }, from)).status, 200);
});

test('a lobby taken down stays down for a while; its host is told why', async () => {
	const from = { 'X-Forwarded-For': '198.51.100.4' };
	const host = await s.call('POST', '/lobbies', { port: 7777, host: 'Spammer', name: 'FREE GOLD' }, from);
	const list = (await s.call('GET', '/admin/lobbies', undefined, dev.h)).data.lobbies;
	const l = list.find((x) => x.id === host.data.id);
	assert.equal(l.address, '198.51.100.4');
	assert.equal(l.name, 'FREE GOLD');
	assert.equal((await s.call('DELETE', `/admin/lobbies/${l.id}`, undefined, dev.h)).status, 200);
	assert.equal(
		(await s.call('GET', '/lobbies')).data.lobbies.some((x) => x.id === l.id),
		false,
	);
	const again = await s.call('POST', '/lobbies', { port: 7777 }, from);
	assert.equal(again.status, 400);
	assert.match(again.data.error, /taken down/);
	// hold=0: down, and free to list again
	const other = await s.call('POST', '/lobbies', { port: 7777 }, { 'X-Forwarded-For': '198.51.100.5' });
	assert.equal((await s.call('DELETE', `/admin/lobbies/${other.data.id}?hold=0`, undefined, dev.h)).status, 200);
	assert.equal((await s.call('POST', '/lobbies', { port: 7777 }, { 'X-Forwarded-For': '198.51.100.5' })).status, 200);
	assert.equal((await s.call('DELETE', '/admin/lobbies/gone', undefined, dev.h)).status, 404);
});

test("every battle on the record, whoever's it is", async () => {
	const p = await s.signUp('Hawk');
	const rec = {
		game_version: '0.4.0',
		mode: 'skirmish',
		title: 'Skirmish vs AI',
		side: 0,
		result: 'victory',
		duration: 412.6,
		me: { kills: 12, lost: 3, rating: 71, score: 640 },
		report: { t: 412.6 },
	};
	const saved = await s.call('POST', '/me/battles', rec, p.h);
	assert.equal(saved.status, 200);
	const all = await s.call('GET', '/admin/battles', undefined, dev.h);
	const b = all.data.battles.find((x) => x.id === saved.data.id);
	assert.equal(b.callsign, 'Hawk');
	assert.equal(b.report, undefined, 'a list leaves the report out');
	const one = await s.call('GET', `/admin/battles/${saved.data.id}`, undefined, dev.h);
	assert.equal(one.data.battle.report.t, 412.6);
	assert.equal((await s.call('GET', `/admin/battles?player=${p.id}`, undefined, dev.h)).data.battles.length, 1);
});

test('every change is in the audit log, newest first, with who made it and how', async () => {
	const { entries } = (await s.call('GET', '/admin/audit?limit=200', undefined, dev.h)).data;
	const actions = entries.map((e) => e.action);
	for (const a of ['player.suspend', 'player.unsuspend', 'player.rename', 'player.hide', 'key.create', 'key.revoke', 'ip.ban', 'ip.unban', 'lobby.takedown'])
		assert.ok(actions.includes(a), a);
	for (let i = 1; i < entries.length; i++) assert.ok(entries[i - 1].at > entries[i].at);
	const byKey = entries.find((e) => e.via === 'key');
	assert.equal(byKey.actor, 'key: Moderator bot');
	assert.equal(entries.find((e) => e.action === 'player.rename').detail.to, 'Player 7');
});

test('the MCP server: an agent connects with a key and reads reports and battles', async () => {
	const key = (await s.call('POST', '/admin/keys', { name: 'MCP' }, dev.h)).data.key;
	const k = bearer(key);
	const rpc = (method, params, id = 1) => s.call('POST', '/mcp', { jsonrpc: '2.0', id, method, params }, k);

	assert.equal((await s.call('POST', '/mcp', { jsonrpc: '2.0', id: 1, method: 'tools/list' })).status, 401);
	assert.equal((await s.call('GET', '/mcp', undefined, k)).status, 405);

	const init = await rpc('initialize', { protocolVersion: '2025-06-18', capabilities: {}, clientInfo: { name: 't', version: '1' } });
	assert.equal(init.data.result.protocolVersion, '2025-06-18');
	assert.equal(init.data.result.serverInfo.name, 'frontline-admin');
	assert.ok(init.data.result.capabilities.tools);
	const note = await s.call('POST', '/mcp', { jsonrpc: '2.0', method: 'notifications/initialized' }, k);
	assert.equal(note.status, 202);

	const names = (await rpc('tools/list')).data.result.tools.map((t) => t.name);
	for (const n of ['overview', 'list_reports', 'get_report', 'error_tally', 'list_battles', 'get_battle', 'list_players', 'get_player', 'list_lobbies'])
		assert.ok(names.includes(n), n);

	// a crash comes in from a game, and the agent finds it
	await s.call('POST', '/errors', {
		game_version: '0.4.0',
		os: 'Windows 11',
		gpu: 'RTX',
		session: 'abc',
		reports: [{ kind: 'crash', message: 'Program crashed with signal 11', where: 'hud.gd:88' }],
	});
	const list = (await rpc('tools/call', { name: 'list_reports', arguments: { kind: 'crash' } })).data.result;
	assert.equal(list.isError, undefined);
	const [crash] = list.structuredContent.reports;
	assert.equal(crash.title, 'Program crashed with signal 11');
	assert.deepEqual(JSON.parse(list.content[0].text), list.structuredContent);
	const got = (await rpc('tools/call', { name: 'get_report', arguments: { id: crash.id } })).data.result;
	assert.equal(got.structuredContent.report.body.where, 'hud.gd:88');

	const battles = (await rpc('tools/call', { name: 'list_battles', arguments: { limit: 5 } })).data.result.structuredContent.battles;
	assert.ok(battles.some((b) => b.callsign === 'Hawk'));

	// a mistake is the tool's answer, for the agent to read
	const bad = (await rpc('tools/call', { name: 'get_battle', arguments: { id: 'nope' } })).data.result;
	assert.equal(bad.isError, true);
	assert.equal((await rpc('tools/call', { name: 'drop_tables' })).data.error.code, -32602);
	assert.equal((await rpc('resources/list')).data.error.code, -32601);

	// a batch
	const batch = await s.call(
		'POST',
		'/mcp',
		[
			{ jsonrpc: '2.0', id: 'a', method: 'ping' },
			{ jsonrpc: '2.0', id: 'b', method: 'tools/call', params: { name: 'overview' } },
		],
		k,
	);
	assert.deepEqual(
		batch.data.map((r) => r.id),
		['a', 'b'],
	);
	assert.equal(typeof batch.data[1].result.structuredContent.uptime_s, 'number');
});

test('a suspension: until a time, for good, or not at all', () => {
	const now = Date.parse('2026-12-09T12:00:00Z');
	assert.equal(suspension({ banned_until: null }, now), null);
	assert.equal(suspension({ banned_until: '2026-12-01T00:00:00Z' }, now), null, 'run out');
	assert.deepEqual(suspension({ banned_until: 'infinity', ban_reason: 'x' }, now), { until: null, forever: true, reason: 'x' });
	assert.equal(suspension({ banned_until: '2026-12-10T00:00:00Z' }, now).until, '2026-12-10T00:00:00.000Z');
	assert.equal(untilOf({ days: 1 }, now), '2026-12-10T12:00:00.000Z');
	assert.equal(untilOf({ forever: true }, now), 'infinity');
	assert.throws(() => untilOf({ days: 0 }, now));
});
