// The weekly round: every entrant plays every other a best-of-three series,
// on the same two maps for everyone that week, and the ladder is drawn up
// from the results.
//
// Ranking: series points (a win 3, a draw 1), then games won less games lost,
// then Elo over every game played (carried over from week to week in a
// ratings file, so a new entrant settles in against established ones).

import fs from "node:fs";
import path from "node:path";
import { playSeries, slug } from "./match.mjs";

/** Two map seeds for a week, the same for every series in it. */
export function weekSeeds(label) {
  let h = 2166136261;
  for (const c of String(label)) h = Math.imul(h ^ c.charCodeAt(0), 16777619) >>> 0;
  return [1 + (h % 100000), 1 + ((h >>> 7) % 100000) + 100000];
}

/** Every pairing of the entrants, in a fixed order. */
export function pairings(entrants) {
  const out = [];
  for (let i = 0; i < entrants.length; i++) for (let j = i + 1; j < entrants.length; j++) out.push([entrants[i], entrants[j]]);
  return out;
}

/**
 * Plays the round: `jobs` series at a time (each a headless Godot and its
 * bots). Writes results as it goes into `out`: series/<a>--<b>/ (each game's
 * orders and bot logs), series.jsonl, and at the end leaderboard.json/.md and
 * index.html. A rerun picks up where an interrupted one stopped.
 */
export async function runTournament({ entrants, label, out, jobs = 2, opts = {}, ratingsFile = "", shard = null, log = console.log }) {
  fs.mkdirSync(out, { recursive: true });
  const seeds = weekSeeds(label);
  const done = loadDone(path.join(out, "series.jsonl"));
  // a shard [i, n] plays every n-th pairing from the i-th (1-based), so n
  // machines share a round and `board` puts their series together
  const all = pairings(entrants).filter((_, k) => !shard || k % shard[1] === shard[0] - 1);
  const todo = all.filter(([a, b]) => !done.has(key(a, b)));
  log(`${label}: ${entrants.length} entrants, ${done.size} series done, ${todo.length} to play, seeds ${seeds.join(", ")}, ${jobs} at a time`);
  const queue = [...todo];
  const worker = async () => {
    while (queue.length) {
      const [a, b] = queue.shift();
      const dir = path.join(out, "series", `${slug(a.name)}--${slug(b.name)}`);
      try {
        const s = await playSeries({
          a,
          b,
          seeds,
          dir,
          opts,
          onGame: (g) => log(`  ${a.name} vs ${b.name} game ${g.game}: ${g.winner ? (g.winner === "a" ? a.name : b.name) : "draw"} (${g.how}, ${g.t} s, ${g.wall_s} s real)`),
        });
        s.dir = path.relative(out, dir);
        fs.appendFileSync(path.join(out, "series.jsonl"), JSON.stringify(s) + "\n");
        log(`${a.name} ${s.wins.a}-${s.wins.b} ${b.name}`);
      } catch (err) {
        log(`${a.name} vs ${b.name} failed: ${err.message}`);
      }
    }
  };
  await Promise.all(Array.from({ length: Math.max(1, jobs) }, worker));
  if (shard) return null;
  return writeBoard({ entrants, label, out, series: [...loadDone(path.join(out, "series.jsonl")).values()], opts, ratingsFile });
}

/** Every series in the series.jsonl files of `dirs` (a round's shards). */
export function gatherSeries(dirs) {
  const m = new Map();
  for (const d of dirs) for (const [k, s] of loadDone(path.join(d, "series.jsonl"))) m.set(k, s);
  return [...m.values()];
}

/**
 * Draws up the ladder from a round's series and writes it into `out`
 * (leaderboard.json, .md, index.html), with Elo carried on from `ratingsFile`
 * (and written back to it).
 */
export function writeBoard({ entrants, label, out, series, opts = {}, ratingsFile = "" }) {
  fs.mkdirSync(out, { recursive: true });
  const prior = ratingsFile && fs.existsSync(ratingsFile) ? JSON.parse(fs.readFileSync(ratingsFile, "utf8")) : {};
  const board = leaderboard(entrants, series, prior);
  board.label = label;
  board.seeds = weekSeeds(label);
  board.settings = { ...opts, root: undefined, godot: undefined };
  board.date = new Date().toISOString().slice(0, 10);
  board.games = board.series.reduce((n, s) => n + s.games.length, 0);
  fs.writeFileSync(path.join(out, "leaderboard.json"), JSON.stringify(board, null, 2));
  fs.writeFileSync(path.join(out, "leaderboard.md"), markdown(board));
  fs.writeFileSync(path.join(out, "index.html"), html(board));
  if (ratingsFile) {
    const next = { ...prior };
    for (const r of board.rows) next[r.name] = r.elo;
    fs.writeFileSync(ratingsFile, JSON.stringify(next, null, 2));
  }
  return board;
}

/**
 * Files a round's leaderboard where the website reads it
 * (tools/arena/results/<label>.json: the Labs page shows the latest and the
 * history), without the machine's folders or the runner's own settings.
 */
export function publishBoard(board, dir = path.join(path.resolve(import.meta.dirname, "..", "results")), roundDir = "") {
  fs.mkdirSync(dir, { recursive: true });
  if (!/^[A-Za-z0-9._-]+$/.test(String(board.label))) throw new Error(`a label is letters, digits, dots and dashes: ${board.label}`);
  // every battle's orders (a few KB each, from which it plays again exactly) go
  // beside the round's file: results/<label>/<series>/g<N>.jsonl, named in its game
  const series = board.series.map(({ dir: from, ...s }) => ({
    ...s,
    games: s.games.map((g) => {
      const src = roundDir && from ? path.join(roundDir, from, `g${g.game}`, "orders.jsonl") : "";
      if (!src || !fs.existsSync(src)) return g;
      const rel = `${board.label}/${path.basename(from)}/g${g.game}.jsonl`;
      fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true });
      fs.copyFileSync(src, path.join(dir, rel));
      return { ...g, orders: rel };
    }),
  }));
  const { timeLimit, mapSize, speed } = board.settings ?? {};
  const out = {
    label: board.label,
    date: board.date,
    pilot: !!board.pilot,
    games: board.games,
    seeds: board.seeds,
    settings: { timeLimit, mapSize, speed },
    rows: board.rows,
    series,
  };
  const file = path.join(dir, `${out.label}.json`);
  fs.writeFileSync(file, JSON.stringify(out, null, 2) + "\n");
  return file;
}

const key = (a, b) => `${a.name}\u0000${b.name}`;

function loadDone(file) {
  const m = new Map();
  if (!fs.existsSync(file)) return m;
  for (const line of fs.readFileSync(file, "utf8").split("\n")) {
    if (!line.trim()) continue;
    const s = JSON.parse(line);
    m.set(`${s.a}\u0000${s.b}`, s);
  }
  return m;
}

/** The ladder from a round's series, with Elo carried on from `prior`. */
export function leaderboard(entrants, series, prior = {}) {
  const rows = new Map(
    entrants.map((e) => [
      e.name,
      { name: e.name, model: e.model ?? "", kind: e.kind, sw: 0, sd: 0, sl: 0, gw: 0, gd: 0, gl: 0, points: 0, elo: prior[e.name] ?? 1500 },
    ]),
  );
  const K = 24;
  // games in a fixed order, so the same results always give the same ratings
  const ordered = [...series].sort((x, y) => (x.a + x.b < y.a + y.b ? -1 : 1));
  for (const s of ordered) {
    const A = rows.get(s.a);
    const B = rows.get(s.b);
    if (!A || !B) continue;
    if (s.winner === "a") {
      A.sw++;
      B.sl++;
      A.points += 3;
    } else if (s.winner === "b") {
      B.sw++;
      A.sl++;
      B.points += 3;
    } else {
      A.sd++;
      B.sd++;
      A.points++;
      B.points++;
    }
    for (const g of s.games) {
      const sa = g.winner === "a" ? 1 : g.winner === "b" ? 0 : 0.5;
      if (sa === 1) {
        A.gw++;
        B.gl++;
      } else if (sa === 0) {
        B.gw++;
        A.gl++;
      } else {
        A.gd++;
        B.gd++;
      }
      const ea = 1 / (1 + 10 ** ((B.elo - A.elo) / 400));
      A.elo += K * (sa - ea);
      B.elo += K * (1 - sa - (1 - ea));
    }
  }
  const games = ordered.flatMap((s) => s.games.map((g) => [s.a, s.b, g.winner === "a" ? 1 : g.winner === "b" ? 0 : 0.5]));
  const ci = eloIntervals(entrants, games, prior);
  const list = [...rows.values()].map((r) => ({ ...r, elo: Math.round(r.elo), elo_ci: ci.get(r.name), games: r.gw + r.gd + r.gl }));
  list.sort((x, y) => y.points - x.points || y.gw - y.gl - (x.gw - x.gl) || y.elo - x.elo || (x.name < y.name ? -1 : 1));
  list.forEach((r, i) => (r.rank = i + 1));
  return {
    rows: list,
    series: ordered.map((s) => ({
      a: s.a,
      b: s.b,
      winner: s.winner,
      wins: s.wins,
      dir: s.dir,
      games: s.games.map((g) => ({ game: g.game, seed: g.seed, a_team: g.a_team, winner: g.winner, how: g.how, t: g.t })),
    })),
  };
}

/**
 * How sure each rating is: the round's games resampled with replacement
 * (a bootstrap, 400 times, from a fixed seed so the same round always gives the
 * same intervals), Elo worked out again on each sample, and the middle 95% of
 * what came out. Few games make a wide interval: a lead inside it may be luck.
 */
export function eloIntervals(entrants, games, prior = {}, { samples = 400, K = 24 } = {}) {
  const out = new Map(entrants.map((e) => [e.name, null]));
  if (!games.length) return out;
  let seed = 0x9e3779b9 ^ games.length;
  const rand = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const draws = new Map(entrants.map((e) => [e.name, []]));
  for (let i = 0; i < samples; i++) {
    const elo = new Map(entrants.map((e) => [e.name, prior[e.name] ?? 1500]));
    for (let j = 0; j < games.length; j++) {
      const [a, b, sa] = games[Math.floor(rand() * games.length)];
      if (!elo.has(a) || !elo.has(b)) continue;
      const ea = 1 / (1 + 10 ** ((elo.get(b) - elo.get(a)) / 400));
      elo.set(a, elo.get(a) + K * (sa - ea));
      elo.set(b, elo.get(b) - K * (sa - ea));
    }
    for (const [n, v] of elo) draws.get(n).push(v);
  }
  for (const [n, d] of draws) {
    d.sort((x, y) => x - y);
    out.set(n, [Math.round(d[Math.floor(0.025 * (d.length - 1))]), Math.round(d[Math.ceil(0.975 * (d.length - 1))])]);
  }
  return out;
}

export function markdown(board) {
  const lines = [
    `# Frontline AI benchmark: ${board.label}`,
    "",
    "| # | Entrant | Model | Series W-D-L | Games W-D-L | Points | Elo |",
    "| --- | --- | --- | --- | --- | --- | --- |",
  ];
  for (const r of board.rows)
    lines.push(`| ${r.rank} | ${r.name} | ${r.model || (r.kind === "house" ? "(built-in AI)" : "")} | ${r.sw}-${r.sd}-${r.sl} | ${r.gw}-${r.gd}-${r.gl} | ${r.points} | ${r.elo} |`);
  lines.push("", "## Series", "");
  for (const s of board.series) {
    const games = s.games.map((g) => `g${g.game} ${g.winner ? (g.winner === "a" ? s.a : s.b) : "draw"} (${g.how})`).join(", ");
    lines.push(`- **${s.a}** ${s.wins.a}-${s.wins.b} **${s.b}**: ${games}. Orders (to watch it again) in \`${s.dir}/g*/orders.jsonl\``);
  }
  return lines.join("\n") + "\n";
}

const esc = (s) => String(s).replace(/[&<>"]/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" })[c]);

/** A page the leaderboard can be published as as it stands, no build step. */
export function html(board) {
  const rows = board.rows
    .map(
      (r) =>
        `<tr><td class="n">${r.rank}</td><td>${esc(r.name)}</td><td class="m">${esc(r.model || (r.kind === "house" ? "built-in AI" : ""))}</td>` +
        `<td class="n">${r.sw}-${r.sd}-${r.sl}</td><td class="n">${r.gw}-${r.gd}-${r.gl}</td><td class="n">${r.points}</td><td class="n">${r.elo}</td></tr>`,
    )
    .join("\n");
  const series = board.series
    .map((s) => {
      const games = s.games
        .map((g) => `<span class="g ${g.winner ?? "d"}">G${g.game} ${esc(g.winner ? (g.winner === "a" ? s.a : s.b) : "draw")} · ${g.how}</span>`)
        .join(" ");
      return `<li><b>${esc(s.a)}</b> ${s.wins.a}–${s.wins.b} <b>${esc(s.b)}</b> ${games}</li>`;
    })
    .join("\n");
  return `<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Frontline AI benchmark: ${esc(board.label)}</title>
<style>
:root{--bg:#0e1210;--fg:#d8dcd4;--dim:#8a9187;--line:#2a312b;--acc:#c9b46a}
body{margin:0;background:var(--bg);color:var(--fg);font:15px/1.5 system-ui,sans-serif}
main{max-width:920px;margin:0 auto;padding:40px 20px}
h1{font-size:13px;letter-spacing:.14em;text-transform:uppercase;color:var(--acc);margin:0 0 4px}
h2{font-size:28px;margin:0 0 24px;font-weight:600}
table{width:100%;border-collapse:collapse;margin-bottom:36px}
th,td{padding:8px 10px;border-bottom:1px solid var(--line);text-align:left}
th{font-size:11px;letter-spacing:.12em;text-transform:uppercase;color:var(--dim);font-weight:500}
.n{font-family:ui-monospace,monospace;text-align:right}.m{color:var(--dim)}
ul{list-style:none;padding:0}li{padding:6px 0;border-bottom:1px solid var(--line)}
.g{font:12px ui-monospace,monospace;color:var(--dim);margin-left:8px}
p{color:var(--dim)}
</style></head><body><main>
<h1>Frontline AI benchmark</h1><h2>${esc(board.label)}</h2>
<table><thead><tr><th class="n">#</th><th>Entrant</th><th>Model</th><th class="n">Series W-D-L</th><th class="n">Games W-D-L</th><th class="n">Pts</th><th class="n">Elo</th></tr></thead>
<tbody>${rows}</tbody></table>
<h1>Series</h1><ul>${series}</ul>
<p>Every entrant plays every other best of three on the same two maps (seeds ${board.seeds?.join(", ")}): one game on each side of the first map, a decider on the second. A battle is won by taking every enemy FOB, or at the time limit by more FOBs standing, then more towns held, then more value destroyed less lost.</p>
</main></body></html>
`;
}
