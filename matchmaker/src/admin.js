// The admin area's data: what a developer needs to look after the players and
// the service (the website's /admin pages, and scripts and agents through the
// /admin routes with an API key). See server.js for who may call what.
//
//   players     everyone's account with its email and sign-ins; renaming a
//               callsign, hiding a player from every public page, suspending
//               an account (until a time, or for good) with a reason they see
//   battles     every signed-in battle on the record, whoever fought it
//   ip bans     addresses that may not host, join, match or sign up (an
//               anonymous host has no account to suspend)
//   API keys    made and revoked by a developer signed in on the website; only
//               a hash of each is kept, and the key is shown once
//   audit       every change made here, by whom
//
// Two backends with the same interface, as with accounts (auth.js): Supabase,
// through its secret key and the admin_* functions (supabase/migrations/), and
// memory, for tests and local runs (players and battles come from the memory
// accounts).

import { createHash, randomBytes, randomUUID } from 'node:crypto';
import { isIP } from 'node:net';
import { checkCallsign, suspension } from './auth.js';
import { cleanText } from './lobbies.js';

export class AdminError extends Error {
	constructor(status, message) {
		super(message);
		this.status = status;
	}
}

// An API key: "fla_" and 32 random bytes. The prefix tells it from a sign-in token.
export const KEY_PREFIX = 'fla_';
export const isApiKey = (token) => String(token ?? '').startsWith(KEY_PREFIX);
export const newKey = () => KEY_PREFIX + randomBytes(32).toString('base64url');
export const keyHash = (key) => createHash('sha256').update(String(key)).digest('hex');
// what a list shows of a key: enough to tell which one it is
const keyPrefix = (key) => key.slice(0, KEY_PREFIX.length + 6);
export const SCOPES = ['read', 'write'];

const FOREVER = 'infinity';

// How long a suspension or ban lasts, from what the page sends: {days} (a
// number, up to ten years), or {forever: true}. null: lift it.
export function untilOf(body, now = Date.now()) {
	if (body?.forever === true) return FOREVER;
	const days = Number(body?.days);
	if (!Number.isFinite(days) || days <= 0 || days > 3650) throw new AdminError(400, 'Say how many days (up to 3650), or forever.');
	return new Date(now + days * 86400_000).toISOString();
}

const reasonOf = (v) => cleanText(v, 200);

export function checkIp(ip) {
	const s = String(ip ?? '').trim();
	if (!isIP(s)) throw new AdminError(400, 'That is not an IP address.');
	return s.startsWith('::ffff:') ? s.slice(7) : s;
}

export function checkKeyName(name) {
	const s = cleanText(name, 60);
	if (!s) throw new AdminError(400, 'Give the key a name, so you know what uses it.');
	return s;
}

export function checkScope(scope) {
	const s = scope ?? 'read';
	if (!SCOPES.includes(s)) throw new AdminError(400, 'A key reads ("read"), or reads and acts ("write").');
	return s;
}

const isLive = (until, now) => !until || until === FOREVER || Date.parse(until) > now;

// A player as the admin pages show one (from admin_players(), or the memory accounts).
const toPlayer = (p, now = Date.now()) => ({
	id: p.id,
	callsign: p.callsign ?? '',
	email: p.email ?? '',
	joined: p.created_at ?? null,
	last_sign_in: p.last_sign_in_at ?? null,
	icon: p.icon ?? null,
	avatar: p.avatar === 'github' ? p.github_avatar : null,
	xp: Number(p.xp) || 0,
	battles: Number(p.battles) || 0,
	wins: Number(p.wins) || 0,
	hidden: p.hidden === true,
	hide_history: p.hide_history === true,
	suspended: suspension(p, now),
	admin: p.is_admin === true,
	records: Number(p.records) || 0,
	last_battle: p.last_battle_at ?? null,
});

// Kept a short while: every request from a key (and every hosting or joining
// address) is checked, and these change rarely.
class Recent {
	constructor(ttlMs, now = Date.now) {
		this.ttlMs = ttlMs;
		this.now = now;
		this.map = new Map();
	}
	get(k) {
		const e = this.map.get(k);
		if (!e || e.until < this.now()) return undefined;
		return e.value;
	}
	set(k, value) {
		if (this.map.size > 5000) this.map.clear();
		this.map.set(k, { value, until: this.now() + this.ttlMs });
		return value;
	}
	clear() {
		this.map.clear();
	}
}

export { suspension };

export function createAdmin(env = process.env, auth = null, { now = Date.now } = {}) {
	const url = env.SUPABASE_URL;
	const secret = env.SUPABASE_SECRET_KEY || env.SUPABASE_SERVICE_ROLE_KEY;
	if (url && secret && auth?.name === 'supabase') return new SupabaseAdmin(url, secret, auth, { now });
	return new MemoryAdmin(auth?.name === 'memory' ? auth : null, { now });
}

class Base {
	constructor({ now }) {
		this.now = now;
		this.keyCache = new Recent(60_000, now);
		this.ipCache = new Recent(30_000, now);
	}

	// The key's row if it is one we made and haven't revoked, else null.
	async keyFor(secret) {
		const h = keyHash(secret);
		const hit = this.keyCache.get(h);
		if (hit !== undefined) return hit;
		const row = await this.findKey(h);
		// last used, to the minute at most (the cache sees to that)
		if (row) await this.touchKey(row.id).catch(() => {});
		return this.keyCache.set(h, row);
	}

	async createKey({ name, scope, by }) {
		const key = newKey();
		const row = await this.insertKey({
			name: checkKeyName(name),
			scope: checkScope(scope),
			prefix: keyPrefix(key),
			hash: keyHash(key),
			created_by: by ?? null,
		});
		return { key, row };
	}

	async revokeKey(id) {
		const ok = await this.markRevoked(id);
		this.keyCache.clear();
		return ok;
	}

	// An address's ban, if it has a live one.
	async ipBanned(ip) {
		let list = this.ipCache.get('all');
		if (list === undefined) list = this.ipCache.set('all', await this.ipBans().catch(() => []));
		const t = this.now();
		return list.find((b) => b.ip === ip && isLive(b.until, t)) ?? null;
	}

	async banIp({ ip, reason, until, by }) {
		const row = { ip: checkIp(ip), reason: reasonOf(reason), until: until ?? null, added_by: cleanText(by, 60) };
		await this.upsertIpBan(row);
		this.ipCache.clear();
		return row;
	}

	async unbanIp(ip) {
		const ok = await this.deleteIpBan(checkIp(ip));
		this.ipCache.clear();
		return ok;
	}

	// {callsign, hidden, suspend: {days|forever, reason} | null}: what an admin may change about a player.
	static change(body, now) {
		const change = {};
		if (body.callsign !== undefined) change.callsign = checkCallsign(body.callsign);
		if (body.hidden !== undefined) {
			if (typeof body.hidden !== 'boolean') throw new AdminError(400, 'hidden: true or false.');
			change.hidden = body.hidden;
		}
		if (body.suspend !== undefined) {
			if (body.suspend === null) {
				change.banned_until = null;
				change.ban_reason = '';
			} else {
				change.banned_until = untilOf(body.suspend, now);
				change.ban_reason = reasonOf(body.suspend.reason);
			}
		}
		if (!Object.keys(change).length) throw new AdminError(400, 'Nothing to change.');
		return change;
	}
}

// --- Supabase: the secret key, which passes row-level security, and the
// admin_* functions only it may call

class SupabaseAdmin extends Base {
	constructor(url, secret, auth, opts) {
		super(opts);
		this.name = 'supabase';
		this.url = url.replace(/\/+$/, '');
		this.secret = secret;
		this.auth = auth;
	}

	async call(path, { method = 'GET', body, headers = {} } = {}) {
		let res;
		try {
			res = await fetch(this.url + path, {
				method,
				headers: { apikey: this.secret, Authorization: `Bearer ${this.secret}`, 'Content-Type': 'application/json', ...headers },
				body: body === undefined ? undefined : JSON.stringify(body),
			});
		} catch {
			throw new AdminError(503, 'The database is unreachable.');
		}
		const text = await res.text();
		let data = null;
		try {
			data = text ? JSON.parse(text) : null;
		} catch {
			data = null;
		}
		if (!res.ok) {
			if (data?.code === '23505') throw new AdminError(409, 'That is taken.');
			// a function or table this matchmaker expects isn't in the database yet
			if (res.status === 404 || data?.code === 'PGRST202' || data?.code === 'PGRST205' || data?.code === '42P01')
				throw new AdminError(503, 'The admin tables are not in the database yet: the migration has not run.');
			throw new AdminError(res.status >= 500 ? 503 : 400, (data && (data.message || data.error)) || 'The database turned that down.');
		}
		return data;
	}

	rpc(fn, body = {}) {
		return this.call(`/rest/v1/rpc/${fn}`, { method: 'POST', body });
	}

	async overview() {
		return (await this.rpc('admin_overview')) ?? {};
	}

	async players({ q = '', limit = 50, offset = 0 } = {}) {
		const rows = (await this.rpc('admin_players', { q: cleanText(q, 80), lim: limit, off: offset })) ?? [];
		const t = this.now();
		return { players: rows.map((r) => toPlayer(r, t)), total: Number(rows[0]?.total) || 0 };
	}

	async player(id) {
		const { players } = await this.players({ q: id, limit: 1 });
		return players.find((p) => p.id === id) ?? null;
	}

	async updatePlayer(id, body) {
		const change = Base.change(body, this.now());
		const rows = await this.call(`/rest/v1/profiles?id=eq.${encodeURIComponent(id)}&select=id`, {
			method: 'PATCH',
			body: change,
			headers: { Prefer: 'return=representation' },
		});
		if (!rows?.length) return null;
		// their sign-ins see the change now, not when the cache runs out
		this.auth?.forget?.(id);
		return this.player(id);
	}

	battles({ limit = 50, before = '', player = '' } = {}) {
		return this.rpc('admin_battles', { lim: limit, before: before || null, player: player || null });
	}

	async battle(id) {
		const rows = await this.call(`/rest/v1/battle_records?select=*&id=eq.${encodeURIComponent(id)}`);
		const b = rows?.[0];
		if (!b) return null;
		const p = await this.call(`/rest/v1/profiles?select=callsign&id=eq.${encodeURIComponent(b.user_id)}`);
		return { ...b, callsign: p?.[0]?.callsign ?? '' };
	}

	keys() {
		return this.call('/rest/v1/admin_keys?select=id,name,prefix,scope,created_by,created_at,last_used_at,revoked_at&order=created_at.desc');
	}

	async findKey(hash) {
		const rows = await this.call(`/rest/v1/admin_keys?select=id,name,prefix,scope&hash=eq.${hash}&revoked_at=is.null`);
		return rows?.[0] ?? null;
	}

	touchKey(id) {
		return this.call(`/rest/v1/admin_keys?id=eq.${encodeURIComponent(id)}`, {
			method: 'PATCH',
			body: { last_used_at: new Date(this.now()).toISOString() },
			headers: { Prefer: 'return=minimal' },
		});
	}

	async insertKey(row) {
		const rows = await this.call('/rest/v1/admin_keys?select=id,name,prefix,scope,created_by,created_at,last_used_at,revoked_at', {
			method: 'POST',
			body: row,
			headers: { Prefer: 'return=representation' },
		});
		return rows[0];
	}

	async markRevoked(id) {
		const rows = await this.call(`/rest/v1/admin_keys?id=eq.${encodeURIComponent(id)}&revoked_at=is.null&select=id`, {
			method: 'PATCH',
			body: { revoked_at: new Date(this.now()).toISOString() },
			headers: { Prefer: 'return=representation' },
		});
		return !!rows?.length;
	}

	ipBans() {
		return this.call('/rest/v1/ip_bans?select=*&order=added_at.desc');
	}

	upsertIpBan(row) {
		return this.call('/rest/v1/ip_bans', { method: 'POST', body: row, headers: { Prefer: 'resolution=merge-duplicates,return=minimal' } });
	}

	async deleteIpBan(ip) {
		const rows = await this.call(`/rest/v1/ip_bans?ip=eq.${encodeURIComponent(ip)}&select=ip`, {
			method: 'DELETE',
			headers: { Prefer: 'return=representation' },
		});
		return !!rows?.length;
	}

	audit({ limit = 50, before = '' } = {}) {
		let q = `/rest/v1/admin_audit?select=*&order=at.desc&limit=${limit}`;
		if (before) q += `&at=lt.${encodeURIComponent(before)}`;
		return this.call(q);
	}

	record(entry) {
		return this.call('/rest/v1/admin_audit', { method: 'POST', body: entry, headers: { Prefer: 'return=minimal' } });
	}
}

// --- memory: for tests and local runs. Players and battles are the memory
// accounts' (none without them); keys, bans and the audit last until a restart.

class MemoryAdmin extends Base {
	constructor(auth, opts) {
		super(opts);
		this.name = 'memory';
		this.auth = auth;
		this.keyRows = [];
		this.bans = new Map();
		this.log = [];
	}

	accounts() {
		if (!this.auth) throw new AdminError(503, 'Accounts are not enabled on this server.');
		return [...this.auth.users.values()];
	}

	row(u) {
		const recs = this.auth.records?.get(u.id) ?? [];
		return toPlayer(
			{
				...u,
				is_admin: this.auth.admins?.has(u.id) ?? false,
				records: recs.length,
				last_battle_at: recs.at(-1)?.played_at ?? null,
			},
			this.now(),
		);
	}

	async overview() {
		const t = this.now();
		const users = this.auth ? this.accounts() : [];
		const recs = this.auth?.records ? [...this.auth.records.values()].flat() : [];
		const within = (iso, ms) => t - Date.parse(iso) < ms;
		return {
			players: users.length,
			new_players_7d: users.filter((u) => within(u.created_at, 7 * 86400_000)).length,
			active_players_7d: new Set(recs.filter((r) => within(r.played_at, 7 * 86400_000)).map((r) => r.user_id)).size,
			battles_24h: recs.filter((r) => within(r.played_at, 86400_000)).length,
			battles_7d: recs.filter((r) => within(r.played_at, 7 * 86400_000)).length,
			suspended: users.filter((u) => suspension(u, t)).length,
			hidden: users.filter((u) => u.hidden).length,
		};
	}

	async players({ q = '', limit = 50, offset = 0 } = {}) {
		const s = cleanText(q, 80).toLowerCase();
		const all = this.accounts()
			.filter((u) => !s || u.callsign.toLowerCase().includes(s) || u.email.toLowerCase().includes(s) || u.id === s)
			.toSorted((a, b) => (a.created_at < b.created_at ? 1 : -1));
		return { players: all.slice(offset, offset + limit).map((u) => this.row(u)), total: all.length };
	}

	async player(id) {
		const u = this.accounts().find((x) => x.id === id);
		return u ? this.row(u) : null;
	}

	async updatePlayer(id, body) {
		const u = this.accounts().find((x) => x.id === id);
		if (!u) return null;
		const change = Base.change(body, this.now());
		if (change.callsign !== undefined && this.auth.taken(change.callsign, u.id)) throw new AdminError(409, 'That is taken.');
		Object.assign(u, change);
		return this.row(u);
	}

	async battles({ limit = 50, before = '', player = '' } = {}) {
		if (!this.auth) throw new AdminError(503, 'Accounts are not enabled on this server.');
		const names = new Map(this.accounts().map((u) => [u.id, u.callsign]));
		const rows = this.auth.records ? [...this.auth.records.values()].flat() : [];
		return rows
			.filter((r) => (!before || r.played_at < before) && (!player || r.user_id === player))
			.toSorted((a, b) => (a.played_at < b.played_at ? 1 : -1))
			.slice(0, limit)
			.map(({ report: _r, me: _m, ...head }) => ({ ...head, callsign: names.get(head.user_id) ?? '' }));
	}

	async battle(id) {
		if (!this.auth?.records) return null;
		for (const rows of this.auth.records.values()) {
			const r = rows.find((x) => x.id === id);
			if (r) return { ...r, callsign: this.accounts().find((u) => u.id === r.user_id)?.callsign ?? '' };
		}
		return null;
	}

	async keys() {
		return this.keyRows.map(({ hash: _h, ...k }) => k).toReversed();
	}

	async findKey(hash) {
		const k = this.keyRows.find((r) => r.hash === hash && !r.revoked_at);
		return k ? { id: k.id, name: k.name, prefix: k.prefix, scope: k.scope } : null;
	}

	async touchKey(id) {
		const k = this.keyRows.find((r) => r.id === id);
		if (k) k.last_used_at = new Date(this.now()).toISOString();
	}

	async insertKey(row) {
		const k = { id: randomUUID(), ...row, created_at: new Date(this.now()).toISOString(), last_used_at: null, revoked_at: null };
		this.keyRows.push(k);
		const { hash: _h, ...shown } = k;
		return shown;
	}

	async markRevoked(id) {
		const k = this.keyRows.find((r) => r.id === id && !r.revoked_at);
		if (k) k.revoked_at = new Date(this.now()).toISOString();
		return !!k;
	}

	async ipBans() {
		return [...this.bans.values()].toReversed();
	}

	async upsertIpBan(row) {
		this.bans.delete(row.ip);
		this.bans.set(row.ip, { ...row, added_at: new Date(this.now()).toISOString() });
	}

	async deleteIpBan(ip) {
		return this.bans.delete(ip);
	}

	async audit({ limit = 50, before = '' } = {}) {
		return this.log
			.filter((e) => !before || e.at < before)
			.toReversed()
			.slice(0, limit);
	}

	async record(entry) {
		// (one a millisecond at most, so "before" pages them apart)
		const last = this.log.length ? Date.parse(this.log.at(-1).at) : 0;
		this.log.push({ id: this.log.length + 1, at: new Date(Math.max(this.now(), last + 1)).toISOString(), detail: {}, ...entry });
	}
}
