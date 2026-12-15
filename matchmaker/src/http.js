// What every route shares: errors that answer with a status, rate limits, the
// caller's address, reading and sending JSON, and the request's tokens.

import { timingSafeEqual } from 'node:crypto';

export const MAX_BODY = 8 * 1024;

export class HttpError extends Error {
	constructor(status, message) {
		super(message);
		this.status = status;
	}
}

// Fixed-window request counts per address and bucket: enough to stop someone
// hammering the sign-in or flooding the list, not a defence against a botnet.
export class RateLimit {
	constructor(now = Date.now) {
		this.now = now;
		this.map = new Map();
	}
	hit(bucket, ip, limit, windowMs = 60_000) {
		const k = `${bucket}|${ip}`;
		const t = this.now();
		let e = this.map.get(k);
		if (!e || e.reset < t) {
			if (this.map.size > 50_000) this.map.clear();
			e = { n: 0, reset: t + windowMs };
			this.map.set(k, e);
		}
		e.n++;
		if (e.n > limit) throw new HttpError(429, 'Too many requests: wait a minute and try again.');
	}
}

// The player's public address. Behind Railway's proxy (or any proxy we've been
// told to trust) that's the first X-Forwarded-For hop; IPv4 arriving on an
// IPv6 socket is unwrapped so it matches what ENet expects.
export function clientIp(req, trustProxy) {
	let ip = req.socket.remoteAddress || '';
	if (trustProxy) {
		const fwd = req.headers['x-forwarded-for'];
		if (fwd) ip = String(fwd).split(',')[0].trim();
		else if (req.headers['x-real-ip']) ip = String(req.headers['x-real-ip']).trim();
	}
	return ip.startsWith('::ffff:') ? ip.slice(7) : ip;
}

// an object, unless `any` (a JSON-RPC batch is an array)
export async function readJson(req, max = MAX_BODY, any = false) {
	if (req.method === 'GET' || req.method === 'HEAD') return {};
	const chunks = [];
	let size = 0;
	for await (const c of req) {
		size += c.length;
		if (size > max) throw new HttpError(413, 'Request too large.');
		chunks.push(c);
	}
	if (size === 0) return {};
	try {
		const v = JSON.parse(Buffer.concat(chunks).toString('utf8'));
		if (any) return v;
		return v && typeof v === 'object' && !Array.isArray(v) ? v : {};
	} catch {
		throw new HttpError(400, 'Body is not valid JSON.');
	}
}

export function send(res, status, data, cache = 'no-store') {
	if (res.destroyed) return; // the caller hung up (a host's long poll, say)
	const body = JSON.stringify(data);
	res.writeHead(status, {
		'Content-Type': 'application/json; charset=utf-8',
		'Content-Length': Buffer.byteLength(body),
		'Cache-Control': cache,
		'Access-Control-Allow-Origin': '*',
	});
	res.end(body);
}

export const lobbyToken = (req) => String(req.headers['x-lobby-token'] || '');

export const bearer = (req) => {
	const h = String(req.headers.authorization || '');
	return h.startsWith('Bearer ') ? h.slice(7).trim() : '';
};

export const sameSecret = (a, b) => {
	const x = Buffer.from(String(a));
	const y = Buffer.from(String(b));
	return x.length === y.length && timingSafeEqual(x, y);
};

export const suspendedMessage = (s) => `This account is suspended${s.forever ? '' : ` until ${s.until.slice(0, 10)}`}${s.reason ? `: ${s.reason}` : '.'}`;
