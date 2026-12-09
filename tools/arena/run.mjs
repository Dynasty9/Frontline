#!/usr/bin/env node
// The AI benchmark's runner (docs/AI_BENCHMARK.md). From the repository root:
//
//   node tools/arena/run.mjs game   --a starter --b house:regular [--seed 7] [--side 0]
//   node tools/arena/run.mjs series --a starter --b idle
//   node tools/arena/run.mjs round  [--entrants tools/arena/entrants.json] [--label 2026-W50] [--jobs 2] [--shard 1/4]
//   node tools/arena/run.mjs board  --label 2026-W50 --out DIR [--ratings FILE] SHARD_DIR...
//   node tools/arena/run.mjs publish [--pilot] ROUND_DIR   (its leaderboard and every battle's orders into
//                                                          tools/arena/results/, for the website)
//
// A round split with --shard I/N plays every N-th pairing from the I-th (on N
// machines at once); board puts the shards' series together into one ladder.
//
// An entrant is a name from the entrants file, "house:recruit|regular|veteran"
// (the game's own AI commander), or "bot:path/to/bot.mjs" (any bot file, run
// with node). Options for every command:
//
//   --time-limit S   seconds of battle before it's ruled on (default 1800)
//   --speed X        seconds of battle to a second of the clock (default 1: the
//                    game's own pace); the same ticks, run faster
//   --map-size M     the battlefield's size in metres (default 1024)
//   --out DIR        where results, orders and logs go (default build/arena/...)
//   --replays        also record each battle for the website's viewer (large;
//                    it can be made later from the battle's orders instead)
//
// GODOT names the Godot 4.7 executable. Every battle is kept as its orders
// (orders.jsonl: its settings and every order the bots gave), and plays again
// exactly from them, watched in a window or recorded for the website's viewer:
//   godot --path . -- --play-orders=<orders.jsonl> [--record-replay=FOLDER]

import fs from "node:fs";
import path from "node:path";
import { parseArgs } from "node:util";
import { ROOT } from "./lib/game.mjs";
import { playGame, playSeries, slug } from "./lib/match.mjs";
import { runTournament, gatherSeries, writeBoard, publishBoard } from "./lib/tournament.mjs";

const { positionals, values } = parseArgs({
  allowPositionals: true,
  options: {
    a: { type: "string" },
    b: { type: "string" },
    seed: { type: "string", default: "7" },
    side: { type: "string", default: "0" },
    entrants: { type: "string", default: path.join(ROOT, "tools/arena/entrants.json") },
    label: { type: "string" },
    jobs: { type: "string", default: "2" },
    "time-limit": { type: "string", default: "1800" },
    "map-size": { type: "string", default: "1024" },
    speed: { type: "string", default: "1" },
    out: { type: "string" },
    ratings: { type: "string" },
    shard: { type: "string" },
    pilot: { type: "boolean", default: false },
    replays: { type: "boolean", default: false },
  },
});

const opts = {
  timeLimit: Number(values["time-limit"]),
  mapSize: Number(values["map-size"]),
  speed: Number(values.speed),
  replays: values.replays,
  root: ROOT,
};

const listed = fs.existsSync(values.entrants) ? JSON.parse(fs.readFileSync(values.entrants, "utf8")).entrants : [];

function entrant(spec) {
  if (!spec) throw new Error("name both sides: --a and --b");
  if (spec.startsWith("house:")) return { name: `House AI (${spec.slice(6)})`, kind: "house", level: spec.slice(6) };
  if (spec.startsWith("bot:")) return { name: path.basename(spec.slice(4)).replace(/\.\w+$/, ""), kind: "bot", command: ["node", path.resolve(spec.slice(4))] };
  const e = listed.find((x) => x.name === spec || slug(x.name) === slug(spec));
  if (!e) throw new Error(`no entrant "${spec}" in ${values.entrants} (or use house:LEVEL, bot:FILE)`);
  return e;
}

function isoWeek(d = new Date()) {
  const t = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
  t.setUTCDate(t.getUTCDate() + 4 - (t.getUTCDay() || 7));
  const y = t.getUTCFullYear();
  const w = Math.ceil(((t - Date.UTC(y, 0, 1)) / 86400000 + 1) / 7);
  return `${y}-W${String(w).padStart(2, "0")}`;
}

const cmd = positionals[0];
if (cmd === "game") {
  const a = entrant(values.a);
  const b = entrant(values.b);
  const out = values.out ?? path.join(ROOT, "build/arena/games", `${slug(a.name)}--${slug(b.name)}-${values.seed}-${values.side}`);
  const g = await playGame({ a, b, aTeam: Number(values.side), seed: Number(values.seed), replay: values.replays ? path.join(out, "replay") : "", logDir: out, opts });
  fs.writeFileSync(path.join(out, "result.json"), JSON.stringify(g, null, 2));
  console.log(JSON.stringify(g, null, 2));
} else if (cmd === "series") {
  const a = entrant(values.a);
  const b = entrant(values.b);
  const out = values.out ?? path.join(ROOT, "build/arena/series", `${slug(a.name)}--${slug(b.name)}`);
  const s = await playSeries({
    a,
    b,
    seeds: [Number(values.seed), Number(values.seed) + 100000],
    dir: out,
    opts,
    onGame: (g) => console.log(`game ${g.game}: ${g.winner ? (g.winner === "a" ? a.name : b.name) : "draw"} (${g.how}, ${g.t} s)`),
  });
  fs.writeFileSync(path.join(out, "series.json"), JSON.stringify(s, null, 2));
  console.log(`${a.name} ${s.wins.a}-${s.wins.b} ${b.name}`);
} else if (cmd === "round") {
  const label = values.label ?? isoWeek();
  const out = values.out ?? path.join(ROOT, "build/arena/rounds", label);
  const shard = values.shard ? values.shard.split("/").map(Number) : null;
  if (shard && !(shard[0] >= 1 && shard[0] <= shard[1])) throw new Error("--shard I/N, with I from 1 to N");
  await runTournament({
    entrants: listed.filter((e) => e.enabled !== false),
    label,
    out,
    jobs: Number(values.jobs),
    opts,
    ratingsFile: values.ratings ?? "",
    shard,
  });
  if (!shard) console.log(fs.readFileSync(path.join(out, "leaderboard.md"), "utf8"));
} else if (cmd === "board") {
  const label = values.label ?? isoWeek();
  const out = values.out ?? path.join(ROOT, "build/arena/rounds", label);
  const dirs = positionals.slice(1);
  if (!dirs.length) throw new Error("board: name the shards' folders");
  writeBoard({ entrants: listed.filter((e) => e.enabled !== false), label, out, series: gatherSeries(dirs), opts, ratingsFile: values.ratings ?? "" });
  console.log(fs.readFileSync(path.join(out, "leaderboard.md"), "utf8"));
} else if (cmd === "publish") {
  const dir = positionals[1];
  if (!dir) throw new Error("publish: name the round's folder (the one with leaderboard.json)");
  const board = JSON.parse(fs.readFileSync(path.join(dir, "leaderboard.json"), "utf8"));
  // --pilot: a trial round (short battles, no models yet), shown as one
  if (values.pilot) board.pilot = true;
  const file = publishBoard(board, undefined, dir);
  console.log(`published ${path.relative(ROOT, file)}`);
} else {
  console.log(fs.readFileSync(new URL(import.meta.url), "utf8").split("\n").slice(1, 28).join("\n").replace(/^\/\/ ?/gm, ""));
  process.exit(cmd ? 1 : 0);
}
