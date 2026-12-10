// Crash and performance reports from players' games, kept one by one so the
// developers can open any of them (the website's /reports page): a crash with
// its call stack, the log lines before it and the minutes of frame times that
// led up to it, or a battle's performance summary (frame times, stutters and
// what caused them, on what kind of machine and settings).
//
// errors.js keeps a running tally of every distinct error; this keeps the
// reports themselves. They go in the database (the telemetry_reports table,
// supabase/migrations/) when the matchmaker has the service key, which is the
// only key that can read or write that table. Without it the latest few
// hundred are kept in memory, until the next deploy.
//
// Nothing in a report says who sent it: the game strips paths, names and
// addresses before sending, and we never record where a report came from.

import { randomUUID } from 'node:crypto';
import { cleanText } from './lobbies.js';

export const PERF_BODY = 96 * 1024;
export const MAX_SAMPLES = 600; // one a second: the last ten minutes
export const MAX_HITCHES = 20;
export const MAX_ERRORS = 12;
const MEMORY_KEEP = 300;
export const KINDS = ['crash', 'perf'];

export class TelemetryError extends Error {
	constructor(message, status = 400) {
		super(message);
		this.status = status;
	}
}

const num = (v, lo = -1e9, hi = 1e9) => {
	const n = Number(v);
	return Number.isFinite(n) ? Math.min(hi, Math.max(lo, Math.round(n * 100) / 100)) : 0;
};

// {name: number} with only the keys listed
const numbers = (o, keys) => Object.fromEntries(keys.filter((k) => o && o[k] !== undefined).map((k) => [k, num(o[k])]));

const SUMMARY = [
	'seconds',
	'frames',
	'fps',
	'ms_p50',
	'ms_p95',
	'ms_p99',
	'ms_max',
	'low1',
	'sim_ms',
	'view_ms',
	'rcpu_ms',
	'gpu_ms',
	'hitches',
	'hitches_100',
	'hitches_250',
	'mem_mb',
	'units',
	'tick_ms',
];
const SETTINGS_TEXT = ['quality', 'resolution', 'window', 'renderer', 'thread_model', 'mode', 'map', 'context', 'vsync', 'cpu'];
const SETTINGS_NUM = ['render_scale', 'map_m', 'units', 'fps_cap', 'cores', 'seed'];

// [[name, ms], ...]: what a stutter's time went on, biggest first (the view
// scripts that frame, the battle's systems)
const spans = (a) =>
	Array.isArray(a)
		? a
				.filter(Array.isArray)
				.slice(0, 6)
				.map(([name, ms]) => [cleanText(name, 40), num(ms, 0, 1e6)])
		: [];

// What the game measured: a summary, the settings it ran with, a second-by-second
// trail ({columns, rows}), the stutters and the errors logged along the way.
export function cleanPerf(raw) {
	if (!raw || typeof raw !== 'object') return null;
	const columns = Array.isArray(raw.columns) ? raw.columns.slice(0, 12).map((c) => cleanText(c, 16)) : [];
	const rows = Array.isArray(raw.rows)
		? raw.rows
				.slice(-MAX_SAMPLES)
				.filter(Array.isArray)
				.map((r) => r.slice(0, columns.length).map((v) => num(v)))
		: [];
	const s = raw.settings && typeof raw.settings === 'object' ? raw.settings : {};
	const settings = {
		...Object.fromEntries(SETTINGS_TEXT.filter((k) => s[k] !== undefined).map((k) => [k, cleanText(s[k], 40)])),
		...numbers(s, SETTINGS_NUM),
	};
	const hitches = Array.isArray(raw.hitches)
		? raw.hitches.slice(-MAX_HITCHES).map((h) => ({
				...numbers(h, ['t', 'ms', 'median', 'sim', 'view', 'rcpu', 'gpu', 'ticks', 'compiles', 'errors', 'nodes']),
				cause: cleanText(h?.cause, 200),
				views: spans(h?.views),
				sims: spans(h?.sims),
			}))
		: [];
	const errors = Array.isArray(raw.errors)
		? raw.errors.slice(0, MAX_ERRORS).map((e) => ({ text: cleanText(e?.text, 200), where: cleanText(e?.where, 120), count: num(e?.count, 0, 1e7) }))
		: [];
	return { summary: numbers(raw.summary, SUMMARY), settings, columns, rows, hitches, errors };
}

const meta = (body) => ({
	version: cleanText(body.game_version, 20),
	os: cleanText(body.os, 60),
	gpu: cleanText(body.gpu, 80),
	driver: cleanText(body.driver, 80),
	session: cleanText(body.session, 32),
});

// A battle's performance report, as POST /perf takes it:
// {game_version, os, gpu, driver, session, reason, perf: {...}}.
export function perfRow(body) {
	if (!body || typeof body !== 'object') throw new TelemetryError('No report.');
	const perf = cleanPerf(body.perf);
	if (!perf || !perf.summary.seconds) throw new TelemetryError('That report has no measurements.');
	const s = perf.summary;
	const reason = cleanText(body.reason, 40) || 'battle';
	// bad: a stutter of a quarter second or more, or mostly under 30 frames a second
	const bad = s.hitches_250 > 0 || s.ms_p95 > 50 || (s.fps > 0 && s.fps < 30);
	return { kind: 'perf', ...meta(body), title: reason, bad, body: perf };
}

// A crash as errors.js took it (its cleaned fields), with the game's perf trail if it sent one.
export function crashRow(body, report) {
	const perf = cleanPerf(report.perf);
	return {
		kind: 'crash',
		...meta(body),
		title: cleanText(report.message, 200) || 'Crash',
		bad: true,
		body: {
			message: cleanText(report.message, 500),
			where: cleanText(report.where, 200),
			context: cleanText(report.context, 20),
			backtrace: Array.isArray(report.backtrace) ? report.backtrace.slice(0, 24).map((s) => cleanText(s, 200)) : [],
			log: Array.isArray(report.log) ? report.log.slice(0, 40).map((s) => cleanText(s, 300)) : [],
			perf,
		},
	};
}

// what a list shows of each report
const head = ({ body, ...r }) => ({ ...r, summary: body?.perf?.summary ?? body?.summary ?? null, where: body?.where ?? '' });

export class MemoryTelemetry {
	constructor({ now = Date.now } = {}) {
		this.name = 'memory';
		this.now = now;
		this.rows = []; // oldest first
	}
	async add(row) {
		const r = { id: randomUUID(), received_at: new Date(this.now()).toISOString(), ...row };
		this.rows.push(r);
		if (this.rows.length > MEMORY_KEEP) this.rows.shift();
		return { id: r.id };
	}
	async list({ kind = '', before = '', limit = 50 } = {}) {
		const out = [];
		for (let i = this.rows.length - 1; i >= 0 && out.length < limit; i--) {
			const r = this.rows[i];
			if ((kind && r.kind !== kind) || (before && r.received_at >= before)) continue;
			out.push(head(r));
		}
		return out;
	}
	async get(id) {
		return this.rows.find((r) => r.id === id) || null;
	}
}

const COLUMNS = 'id,received_at,kind,version,os,gpu,driver,session,title,bad';

export class SupabaseTelemetry {
	constructor(url, secretKey) {
		this.name = 'supabase';
		this.url = url.replace(/\/+$/, '');
		this.key = secretKey;
	}
	async call(path, { method = 'GET', body, headers = {} } = {}) {
		let res;
		try {
			res = await fetch(this.url + path, {
				method,
				headers: { apikey: this.key, Authorization: `Bearer ${this.key}`, 'Content-Type': 'application/json', ...headers },
				body: body === undefined ? undefined : JSON.stringify(body),
			});
		} catch {
			throw new TelemetryError('The report store is unreachable.', 503);
		}
		const text = await res.text();
		let data = null;
		try {
			data = text ? JSON.parse(text) : null;
		} catch {
			data = null;
		}
		if (!res.ok)
			throw new TelemetryError(
				(data && (data.message || data.error)) || 'The report store turned that down.',
				res.status >= 500 || res.status === 404 ? 503 : 400,
			);
		return data;
	}
	async add(row) {
		const data = await this.call('/rest/v1/telemetry_reports?select=id', { method: 'POST', body: row, headers: { Prefer: 'return=representation' } });
		return { id: data?.[0]?.id ?? null };
	}
	async list({ kind = '', before = '', limit = 50 } = {}) {
		// the summary and crash site straight out of the jsonb, not the whole trail
		let q = `/rest/v1/telemetry_reports?select=${COLUMNS},summary:body->perf->summary,perf_summary:body->summary,where:body->>where&order=received_at.desc&limit=${limit}`;
		if (kind) q += `&kind=eq.${encodeURIComponent(kind)}`;
		if (before) q += `&received_at=lt.${encodeURIComponent(before)}`;
		const rows = await this.call(q);
		return (rows || []).map(({ perf_summary, summary, where, ...r }) => ({ ...r, summary: summary ?? perf_summary ?? null, where: where ?? '' }));
	}
	async get(id) {
		const rows = await this.call(`/rest/v1/telemetry_reports?select=*&id=eq.${encodeURIComponent(id)}`);
		return rows?.[0] || null;
	}
}

export function createTelemetry(env = process.env) {
	const url = env.SUPABASE_URL;
	const secret = env.SUPABASE_SECRET_KEY || env.SUPABASE_SERVICE_ROLE_KEY;
	if (url && secret) return new SupabaseTelemetry(url, secret);
	return new MemoryTelemetry();
}
