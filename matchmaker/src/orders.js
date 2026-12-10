// Battles' orders (.flr files, the game's BattleOrders): a battle kept as its
// set-up and what the players did, a few tens of kilobytes that the game plays
// again to watch the whole battle. A signed-in player's game uploads every
// battle it kept, in its own time; anyone's game can then list and fetch them.
//
// Every player of a battle has the same file (the host sends it round at the
// end), so a battle is kept once, under its key: the first 32 hex digits of
// the SHA-256 of the file's first line (its header: version, date and the
// battle's settings), which the game works out the same way and puts on the
// player's service record. A longer copy of a battle (one that saw it end)
// replaces a shorter one (a game closed part way).
//
// With the service key they go to the database: the file, gzipped, in the
// storage bucket battle-orders, and what it says about its battle in the
// battle_orders table (supabase/migrations/). Without it, the latest few
// hundred are kept in memory, until the next deploy.

import { createHash } from 'node:crypto';
import { gunzipSync } from 'node:zlib';
import { cleanText } from './lobbies.js';

// gzipped and in base64; a 15-minute battle's orders are ~35 KB before gzip
export const ORDERS_BODY = 3 * 1024 * 1024;
const MAX_RAW = 16 * 1024 * 1024;
const MEMORY_KEEP = 300;
export const BUCKET = 'battle-orders';
const KEY = /^[a-f0-9]{32}$/;

export class OrdersError extends Error {
	constructor(status, message) {
		super(message);
		this.status = status;
	}
}

export const isOrdersKey = (k) => typeof k === 'string' && KEY.test(k);
export const ordersKey = (headLine) => createHash('sha256').update(headLine, 'utf8').digest('hex').slice(0, 32);

const num = (v, lo, hi) => {
	const n = Number(v);
	return Number.isFinite(n) ? Math.min(hi, Math.max(lo, n)) : lo;
};

// {data: base64 of the gzipped file, meta: {what, who, length, winner}} ->
// the row to keep and the gzipped bytes. The header is read from the file
// itself; meta is what the game read off the battle's settings (which only it
// can decode) and is only shown, never trusted for anything.
export function cleanOrders(body) {
	const data = body?.data;
	if (typeof data !== 'string' || !data || data.length % 4 || !/^[A-Za-z0-9+/]+={0,2}$/.test(data)) throw new OrdersError(400, 'No battle orders sent.');
	const gz = Buffer.from(data, 'base64');
	let raw;
	try {
		raw = gunzipSync(gz, { maxOutputLength: MAX_RAW });
	} catch {
		throw new OrdersError(400, 'Those orders could not be unpacked.');
	}
	const text = raw.toString('utf8');
	const nl = text.indexOf('\n');
	const headLine = nl < 0 ? text : text.slice(0, nl);
	let head;
	try {
		head = JSON.parse(headLine);
	} catch {
		head = null;
	}
	if (!head || typeof head !== 'object' || !Number.isInteger(head.frontline_orders)) throw new OrdersError(400, "That isn't a battle's orders.");
	const lines = text.trimEnd().split('\n');
	let ended = null;
	try {
		const last = JSON.parse(lines.at(-1));
		if (Array.isArray(last) && last[2] === '@end' && last[3] && typeof last[3] === 'object') ended = last[3];
	} catch {
		/* a battle closed outright ends on whatever it last wrote */
	}
	const meta = body.meta && typeof body.meta === 'object' && !Array.isArray(body.meta) ? body.meta : {};
	const who = Array.isArray(meta.who)
		? meta.who
				.slice(0, 16)
				.map((w) => cleanText(w, 20))
				.filter(Boolean)
		: [];
	const played = Date.parse(String(head.date || '') + (/Z$|[+-]\d\d:?\d\d$/.test(String(head.date || '')) ? '' : 'Z'));
	return {
		row: {
			key: ordersKey(headLine),
			format: head.frontline_orders,
			version: cleanText(head.version, 20),
			commit: cleanText(head.commit, 48),
			platform: cleanText(head.platform, 20),
			protocol: Number.isInteger(head.protocol) ? head.protocol : 0,
			native: head.native !== false,
			what: cleanText(meta.what, 60),
			who: who.join(', ').slice(0, 200),
			played_at: Number.isFinite(played) ? new Date(played).toISOString() : new Date().toISOString(),
			length_s: Math.round(num(ended ? ended.time : meta.length, 0, 7 * 86400) * 10) / 10,
			winner: Math.trunc(num(ended ? ended.winner : meta.winner, -1, 1)),
			finished: !!ended,
			bytes: raw.length,
		},
		gz,
	};
}

// What anyone may see of a kept battle (no uploader)
const view = (r) => ({
	key: r.key,
	version: r.version,
	commit: r.commit,
	platform: r.platform,
	protocol: r.protocol,
	native: r.native,
	what: r.what,
	who: r.who,
	played_at: r.played_at,
	length_s: r.length_s,
	winner: r.winner,
	finished: r.finished,
	bytes: r.bytes,
});
const COLUMNS = 'key,version,commit,platform,protocol,native,what,who,played_at,length_s,winner,finished,bytes';

// A copy worth keeping over the one we have: it saw the battle end, or got further.
const better = (fresh, old) => !old || (fresh.finished && !old.finished) || (fresh.finished === old.finished && fresh.bytes > old.bytes);

export class MemoryOrders {
	constructor({ now = Date.now } = {}) {
		this.name = 'memory';
		this.now = now;
		this.rows = new Map(); // key -> row (oldest first)
		this.files = new Map();
	}
	async put(row, gz, uploader) {
		const old = this.rows.get(row.key);
		if (!better(row, old)) return { key: row.key, kept: false };
		this.rows.delete(row.key);
		this.rows.set(row.key, { ...row, uploader, uploaded_at: new Date(this.now()).toISOString() });
		this.files.set(row.key, gz);
		while (this.rows.size > MEMORY_KEEP) {
			const first = this.rows.keys().next().value;
			this.rows.delete(first);
			this.files.delete(first);
		}
		return { key: row.key, kept: true };
	}
	async list({ version = '', before = '', limit = 50 } = {}) {
		return [...this.rows.values()]
			.filter((r) => (!version || r.version === version) && (!before || r.played_at < before))
			.toSorted((a, b) => (a.played_at < b.played_at ? 1 : -1))
			.slice(0, limit)
			.map(view);
	}
	async get(key) {
		const r = this.rows.get(key);
		return r ? view(r) : null;
	}
	async file(key) {
		return this.files.get(key) || null;
	}
}

export class SupabaseOrders {
	constructor(url, secretKey) {
		this.name = 'supabase';
		this.url = url.replace(/\/+$/, '');
		this.key = secretKey;
	}
	async call(path, { method = 'GET', body, headers = {}, raw = false } = {}) {
		let res;
		try {
			res = await fetch(this.url + path, {
				method,
				headers: {
					apikey: this.key,
					Authorization: `Bearer ${this.key}`,
					...(Buffer.isBuffer(body) ? {} : { 'Content-Type': 'application/json' }),
					...headers,
				},
				body: body === undefined ? undefined : Buffer.isBuffer(body) ? body : JSON.stringify(body),
			});
		} catch {
			throw new OrdersError(503, 'The replay store is unreachable.');
		}
		if (raw && res.ok) return Buffer.from(await res.arrayBuffer());
		const text = await res.text();
		let data = null;
		try {
			data = text ? JSON.parse(text) : null;
		} catch {
			data = null;
		}
		if (!res.ok) {
			if (raw && (res.status === 404 || res.status === 400)) return null; // (storage says 400 for a missing object)
			throw new OrdersError(res.status >= 500 ? 503 : 400, (data && (data.message || data.error)) || 'The replay store turned that down.');
		}
		return data;
	}
	async put(row, gz, uploader) {
		const rows = await this.call(`/rest/v1/battle_orders?select=finished,bytes&key=eq.${row.key}`);
		if (!better(row, rows?.[0])) return { key: row.key, kept: false };
		// the file first: a row is only ever there with its file
		await this.call(`/storage/v1/object/${BUCKET}/${row.key}.flr.gz`, {
			method: 'POST',
			body: gz,
			headers: { 'Content-Type': 'application/gzip', 'x-upsert': 'true' },
		});
		await this.call('/rest/v1/battle_orders?on_conflict=key', {
			method: 'POST',
			body: { ...row, uploader, uploaded_at: new Date().toISOString() },
			headers: { Prefer: 'resolution=merge-duplicates,return=minimal' },
		});
		return { key: row.key, kept: true };
	}
	async list({ version = '', before = '', limit = 50 } = {}) {
		let q = `/rest/v1/battle_orders?select=${COLUMNS}&order=played_at.desc&limit=${limit}`;
		if (version) q += `&version=eq.${encodeURIComponent(version)}`;
		if (before) q += `&played_at=lt.${encodeURIComponent(before)}`;
		return (await this.call(q)) || [];
	}
	async get(key) {
		const rows = await this.call(`/rest/v1/battle_orders?select=${COLUMNS}&key=eq.${key}`);
		return rows?.[0] || null;
	}
	async file(key) {
		return this.call(`/storage/v1/object/${BUCKET}/${key}.flr.gz`, { raw: true });
	}
}

export function createOrders(env = process.env) {
	const url = env.SUPABASE_URL;
	const secret = env.SUPABASE_SECRET_KEY || env.SUPABASE_SERVICE_ROLE_KEY;
	if (url && secret) return new SupabaseOrders(url, secret);
	return new MemoryOrders();
}
