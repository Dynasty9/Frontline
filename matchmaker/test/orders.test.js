// Battles' orders (orders.js): uploaded by signed-in players' games, kept once
// per battle, fetched by anyone's.

import assert from 'node:assert/strict';
import { test } from 'node:test';
import { gunzipSync, gzipSync } from 'node:zlib';
import { createAuth } from '../src/auth.js';
import { cleanOrders, MemoryOrders, ordersKey } from '../src/orders.js';
import { createServer } from '../src/server.js';

const head = JSON.stringify({
	frontline_orders: 2,
	version: '2.6.0',
	protocol: 19,
	commit: 'abc',
	native: true,
	platform: 'Windows',
	name: '',
	date: '2026-12-10T01:02:03',
	settings: 'AAAA',
});
const flr = (lines) => [head, ...lines].join('\n') + '\n';
const pack = (text) => gzipSync(Buffer.from(text)).toString('base64');
const meta = { what: 'Battle · 2048 m', who: ['Raven', 'Kestrel'], length: 30, winner: 0 };
const ended = flr(['[30,1,"go","AAAA"]', '[900,0,"@end",{"time":30.0,"winner":1}]']);
const partway = flr(['[30,1,"go","AAAA"]', '[150,0,"@at",{}]']);

test('an upload is read from the file itself: its key, version, platform and end', () => {
	const { row } = cleanOrders({ data: pack(ended), meta });
	assert.equal(row.key, ordersKey(head));
	assert.match(row.key, /^[a-f0-9]{32}$/);
	assert.equal(row.version, '2.6.0');
	assert.equal(row.platform, 'Windows');
	assert.equal(row.finished, true);
	assert.equal(row.winner, 1); // the file's end wins over what the game said
	assert.equal(row.who, 'Raven, Kestrel');
	assert.equal(row.played_at, '2026-12-10T01:02:03.000Z');
	for (const bad of [{}, { data: 'not base64!' }, { data: pack('hello\n') }, { data: Buffer.from('raw').toString('base64') }])
		assert.throws(() => cleanOrders(bad), { status: 400 });
});

test('a battle is kept once, and a copy that saw it end replaces one that did not', async () => {
	const store = new MemoryOrders();
	const a = cleanOrders({ data: pack(partway), meta });
	assert.deepEqual(await store.put(a.row, a.gz, 'u1'), { key: a.row.key, kept: true });
	const b = cleanOrders({ data: pack(ended), meta });
	assert.equal((await store.put(b.row, b.gz, 'u2')).kept, true);
	assert.equal((await store.put(a.row, a.gz, 'u3')).kept, false);
	assert.equal((await store.list()).length, 1);
	assert.equal(gunzipSync(await store.file(a.row.key)).toString(), ended);
	assert.equal('uploader' in (await store.get(a.row.key)), false);
});

test('signed-in players upload, anyone lists and downloads', async () => {
	const env = { AUTH_BACKEND: 'memory' };
	const server = createServer({ env, auth: createAuth(env), log: () => {} });
	await new Promise((r) => server.listen(0, '127.0.0.1', r));
	server.unref();
	const base = `http://127.0.0.1:${server.address().port}`;
	const call = async (method, path, body, headers = {}) => {
		const res = await fetch(base + path, { method, headers: { 'Content-Type': 'application/json', ...headers }, body: body && JSON.stringify(body) });
		return { status: res.status, data: await res.json() };
	};
	assert.equal((await call('POST', '/me/orders', { data: pack(ended), meta })).status, 401);
	const up = await call('POST', '/auth/signup', { email: 'flr@orders.io', password: 'longenough', callsign: 'Orders One' });
	const auth = { Authorization: `Bearer ${up.data.session.access_token}` };
	const sent = await call('POST', '/me/orders', { data: pack(ended), meta }, auth);
	assert.equal(sent.status, 200);
	assert.equal(sent.data.key, ordersKey(head));
	assert.equal((await call('POST', '/me/orders', { data: 'AAAA' }, auth)).status, 400);
	const list = await call('GET', '/orders?version=2.6.0');
	assert.equal(list.data.battles.length, 1);
	assert.equal(list.data.battles[0].what, 'Battle · 2048 m');
	assert.equal((await call('GET', '/orders?version=1.0.0')).data.battles.length, 0);
	assert.equal((await call('GET', `/orders/${sent.data.key}`)).data.battle.finished, true);
	const data = await call('GET', `/orders/${sent.data.key}/data`);
	assert.equal(gunzipSync(Buffer.from(data.data.data, 'base64')).toString(), ended);
	const file = await fetch(`${base}/orders/${sent.data.key}/file`);
	assert.equal(file.status, 200);
	assert.match(file.headers.get('content-disposition'), /\.flr"$/);
	assert.equal(await file.text(), ended);
	assert.equal((await call('GET', '/orders/0123456789abcdef0123456789abcdef/data')).status, 404);
	assert.equal((await call('GET', '/orders/nope')).status, 404);
});

test('a key is worked out as the game works it out (tests/unit/battle_orders_online.gd)', () => {
	assert.equal(ordersKey('{"frontline_orders":2,"name":"Ostrevo · Bend"}'), 'b3cbd391823b630004de9d493074ccb3');
});
