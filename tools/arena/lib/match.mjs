// One arena battle, and a best-of-three series, between two entrants.
//
// An entrant is a bot ({ kind: "bot", command: [...], dir }) or the game's own
// AI commander ({ kind: "house", level: "recruit" | "regular" | "veteran" }),
// which anchors the ladder: the same opponent every week.
//
// A battle is won outright by taking every enemy FOB (the game's own victory).
// One still going at the time limit goes to the side with more FOBs standing,
// then more towns held, then more value destroyed less lost (BotView.score):
// a draw only if all three are level.

import { execFileSync } from "node:child_process";
import fs from "node:fs";
import path from "node:path";
import { LiveGame } from "./game.mjs";
import { BotApi, sleep } from "./api.mjs";
import { BotProcess } from "./bot.mjs";

export const DEFAULTS = {
  timeLimit: 1800, // s of battle
  mapSize: 1024,
  speed: 1, // s of battle to a second of the clock (the same ticks, run faster)
};

/**
 * Plays one battle: entrant `a` commands side `aTeam`, `b` the other. The
 * battle is the ordinary game at its own pace: the bots connect to it as any
 * program could and play while it runs; nothing waits for them.
 * Returns { winner: "a" | "b" | null, how: "fobs" | "time" | "draw", ... }.
 *
 * The battle is kept as its orders (`orders`, by default orders.jsonl in
 * `logDir`): its settings and every order the bots gave, at the tick they gave
 * it, a few KB from which it plays again exactly (`godot --path . --
 * --play-orders=FILE`). `replay` also records it the way the website's viewer
 * plays it (hundreds of MB for a long battle): that can be made later from the
 * orders, for the battles that need it.
 */
export async function playGame({ a, b, aTeam, seed, replay = "", orders = "", logDir = "", opts = {} }) {
  const o = { ...DEFAULTS, ...opts };
  const ents = aTeam === 0 ? [a, b] : [b, a]; // by team
  const agents = [0, 1].filter((t) => ents[t].kind !== "house");
  const levels = [0, 1].filter((t) => ents[t].kind === "house").map((t) => `${t}:${ents[t].level ?? "regular"}`);
  if (replay) fs.mkdirSync(replay, { recursive: true });
  if (logDir) fs.mkdirSync(logDir, { recursive: true });
  if (!orders && logDir) orders = path.join(logDir, "orders.jsonl");
  const t0 = Date.now();
  const game = await LiveGame.start({ seed, mapSize: o.mapSize, botSides: agents, levels, replay, orders, speed: o.speed, godot: o.godot });
  const bots = [null, null];
  let ref = null;
  let g = null;
  try {
    ref = await BotApi.connect(game.port);
    await ref.hello({ side: "referee", token: game.tokens.referee });
    // the bots start as the battle loads, and take their seats when they're ready
    for (const t of agents) {
      const e = ents[t];
      bots[t] = new BotProcess({
        command: e.command,
        cwd: path.resolve(o.root ?? process.cwd(), e.dir ?? "."),
        log: logDir ? path.join(logDir, `${t === aTeam ? "a" : "b"}-${slug(e.name)}.log`) : "",
        game: { port: game.port, side: t, token: game.tokens[t], name: e.name },
      });
    }
    let s = await ref.running();
    while (s.winner < 0 && s.t < o.timeLimit) {
      await sleep(Math.max(50, Math.min(1000, (o.timeLimit - s.t) * 1000) / o.speed));
      s = await ref.status();
    }
    const end = await ref.finish();
    const score = end.score;
    let winner = score.winner;
    let how = "fobs";
    if (winner < 0) {
      winner = score.leader;
      how = winner < 0 ? "draw" : "time";
    }
    const counts = end.bots ?? [{}, {}];
    const side = (team) => (bots[team] ? counts[team] : null);
    g = {
      seed,
      a_team: aTeam,
      winner: winner < 0 ? null : winner === aTeam ? "a" : "b",
      winner_team: winner,
      how,
      t: Math.round(score.t),
      score: score.sides,
      report: end.report,
      bots: { a: side(aTeam), b: side(1 - aTeam) },
      crashed: { a: bots[aTeam]?.dead ?? false, b: bots[1 - aTeam]?.dead ?? false },
      wall_s: Math.round((Date.now() - t0) / 1000),
      replay,
      orders,
    };
    return g;
  } catch (err) {
    throw game.withOutput(err);
  } finally {
    for (const bot of bots) bot?.kill();
    ref?.close();
    const code = await game.close();
    if (orders) labelOrders(orders, { names: ents.map((e) => e.name), result: g });
    if (code !== 0) console.warn(`(the game exited ${code}${game.output.some((l) => l.includes("SCRIPT ERROR")) ? ", with script errors" : ""})`);
  }
}

/**
 * Puts the entrants' names (by side), the game's commit and the result into
 * a battle's orders file, so a battle watched again says who played it, and
 * on which version of the game it plays again exactly.
 */
function labelOrders(file, { names, result }) {
  if (!fs.existsSync(file)) return;
  const lines = fs.readFileSync(file, "utf8").split("\n");
  const head = JSON.parse(lines[0] || "{}");
  head.names = names;
  try {
    head.commit = execFileSync("git", ["rev-parse", "HEAD"], { cwd: import.meta.dirname, encoding: "utf8" }).trim();
  } catch {}
  if (result) head.result = { winner_team: result.winner_team, how: result.how, t: result.t };
  lines[0] = JSON.stringify(head);
  fs.writeFileSync(file, lines.join("\n"));
}

/**
 * Best of three: a game on each side of the first map, then, if they split,
 * a decider on a second map with sides drawn from its seed. `seeds`: [s1, s2].
 */
export async function playSeries({ a, b, seeds, dir = "", opts = {}, onGame = () => {} }) {
  const games = [];
  const wins = { a: 0, b: 0 };
  const plan = [
    [seeds[0], 0],
    [seeds[0], 1],
    [seeds[1], seeds[1] % 2],
  ];
  for (let i = 0; i < 3; i++) {
    if (wins.a >= 2 || wins.b >= 2) break;
    const [seed, aTeam] = plan[i];
    const g = await playGame({
      a,
      b,
      aTeam,
      seed,
      replay: dir && opts.replays ? path.join(dir, `g${i + 1}`, "replay") : "",
      logDir: dir ? path.join(dir, `g${i + 1}`) : "",
      opts,
    });
    g.game = i + 1;
    games.push(g);
    if (g.winner) wins[g.winner]++;
    onGame(g);
  }
  const winner = wins.a > wins.b ? "a" : wins.b > wins.a ? "b" : null;
  return { a: a.name, b: b.name, winner, wins, games };
}

export function slug(s) {
  return String(s)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 48);
}
