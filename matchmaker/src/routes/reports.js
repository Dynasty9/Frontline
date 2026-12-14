// Error, crash and performance reports from players' games (errors.js,
// telemetry.js), and reading them back for the website's /reports page.

import { HttpError } from '../http.js';
import { isUuid } from '../records.js';
import { crashRow, KINDS as REPORT_KINDS, perfRow } from '../telemetry.js';

export function reportRoutes(ctx) {
	const { log, errors, telemetry, limits, staff } = ctx;
	// Reports already taken, by the id the game gives each one: a game sends a
	// report again until it hears it arrived, so one whose answer was lost on
	// the way back comes twice. The latest few thousand are remembered.
	const reportIds = new Set();
	const firstTime = (body) => {
		const id = typeof body?.report_id === 'string' ? body.report_id.slice(0, 40) : '';
		if (!id) return true;
		if (reportIds.has(id)) return false;
		reportIds.add(id);
		if (reportIds.size > 5000) reportIds.delete(reportIds.values().next().value);
		return true;
	};
	// A report kept: a store that's down loses it (and says so in the log) rather
	// than failing the game's request, which would only send it again.
	const keep = async (row) => {
		try {
			return await telemetry.add(row);
		} catch (e) {
			log(`report not kept (${row.kind}, ${row.version || 'no version'}): ${e.message}`);
			return null;
		}
	};

	return {
		// errors from players' games (see errors.js): anyone may send them, and
		// only whoever holds ERRORS_TOKEN can read the tally back
		'POST /errors': async ({ ip, body }) => {
			limits.hit('errors', ip, 12);
			if (!firstTime(body)) return { ok: true, duplicate: true };
			const r = errors.add(body);
			// each crash kept whole too, with the frame times before it (telemetry.js)
			for (const rep of body.reports) if (rep && typeof rep === 'object' && rep.kind === 'crash') await keep(crashRow(body, rep));
			return r;
		},

		'GET /errors': async ({ req }) => {
			await staff(req);
			return errors.summary();
		},

		// a battle's performance: its frame times, stutters and settings (telemetry.js)
		'POST /perf': async ({ ip, body }) => {
			limits.hit('perf', ip, 6);
			if (!firstTime(body)) return { ok: true, duplicate: true };
			const r = await keep(perfRow(body));
			return { ok: true, id: r?.id ?? null };
		},

		// the reports, newest first, for the website's /reports page: ?kind=crash|perf&before=<received_at>
		'GET /reports': async ({ req, url }) => {
			await staff(req);
			const kind = url.searchParams.get('kind') || '';
			if (kind && !REPORT_KINDS.includes(kind)) throw new HttpError(400, 'No such kind of report.');
			const before = url.searchParams.get('before') || '';
			if (before && Number.isNaN(Date.parse(before))) throw new HttpError(400, 'That is not a time.');
			const limit = Math.min(100, Math.max(1, Number(url.searchParams.get('limit')) || 50));
			return { store: telemetry.name, reports: await telemetry.list({ kind, before, limit }) };
		},

		'GET /reports/:id': async ({ req, params }) => {
			await staff(req);
			if (!isUuid(params.id)) throw new HttpError(404, 'No such report.');
			const r = await telemetry.get(params.id);
			if (!r) throw new HttpError(404, 'No such report.');
			return { report: r };
		},
	};
}
