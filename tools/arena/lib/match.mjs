// One arena battle, and a best-of-three series, between two entrants.
//
// An entrant is a bot ({ kind: "bot", command: [...], dir }) or the game's own
// AI commander ({ kind: "house", level: "recruit" | "regular" | "veteran" }),
// which anchors the ladder: the same opponent every week.
//
// A battle is won outright by taking every enemy FOB (the game's own victory).
// One still going at the time limit goes to the side with more FOBs standing,
// then more towns held, then more value destroyed less lost (Arena.score):
// a draw only if all three are level.

import fs from "node:fs";
import path from "node:path";
import { ArenaGame } from "./game.mjs";
import { BotProcess } from "./bot.mjs";

export const DEFAULTS = {
  timeLimit: 1800, // s of game time
  decision: 2, // s of game time between decisions (the regular AI commander looks every 2 s)
  decisionMs: 2000, // real ms a bot has to answer each decision
  mapSize: 1024,
};

/**
 * Plays one battle: entrant `a` commands side `aTeam`, `b` the other.
 * Returns { winner: "a" | "b" | null, how: "fobs" | "time" | "draw", ... }.
 */
export async function playGame({ a, b, aTeam, seed, replay = "", logDir = "", opts = {} }) {
  const o = { ...DEFAULTS, ...opts };
  const ents = aTeam === 0 ? [a, b] : [b, a]; // by team
  const agents = [0, 1].filter((t) => ents[t].kind !== "house");
  const levels = [0, 1].filter((t) => ents[t].kind === "house").map((t) => `${t}:${ents[t].level ?? "regular"}`);
  if (replay) fs.mkdirSync(replay, { recursive: true });
  if (logDir) fs.mkdirSync(logDir, { recursive: true });
  const t0 = Date.now();
  const game = await ArenaGame.start({ replay, godot: o.godot });
  const bots = [null, null];
  try {
    await game.load({
      battle: true,
      seed,
      agents,
      names: ents.map((e) => e.name),
      map_size: o.mapSize,
      ...(levels.length ? { ai_difficulty: levels.join(",") } : {}),
    });
    for (const t of agents) {
      const e = ents[t];
      bots[t] = new BotProcess({
        command: e.command,
        cwd: path.resolve(o.root ?? process.cwd(), e.dir ?? "."),
        log: logDir ? path.join(logDir, `${t === aTeam ? "a" : "b"}-${slug(e.name)}.log`) : "",
      });
      const rules = await game.rules(t);
      delete rules.ok;
      delete rules.id;
      delete rules.errors;
      bots[t].start({ team: t, side: rules.side, seed, rules, decision_seconds: o.decision, time_limit: o.timeLimit });
    }
    const results = [[], []];
    const think = [[], []];
    let orders = [0, 0];
    let rejected = [0, 0];
    let t = 0;
    let winner = -1;
    let turn = 0;
    while (t < o.timeLimit) {
      // both sides look at the same moment and decide together; whose orders
      // go in first alternates, so neither always moves first
      const decisions = await Promise.all(
        [0, 1].map(async (team) => {
          if (!bots[team]) return null;
          const obs = await game.observe(team);
          for (const k of ["ok", "id", "errors"]) delete obs[k];
          obs.time_limit = o.timeLimit;
          return bots[team].decide(obs, results[team], o.decisionMs);
        }),
      );
      for (const team of turn % 2 === 0 ? [0, 1] : [1, 0]) {
        const d = decisions[team];
        if (!d) continue;
        think[team].push(d.ms);
        results[team] = d.orders.length ? await game.act(team, d.orders) : [];
        orders[team] += d.orders.length;
        rejected[team] += results[team].filter((r) => !r.ok).length;
      }
      turn++;
      const s = await game.step(o.decision);
      t = s.t;
      if (s.winner >= 0) {
        winner = s.winner;
        break;
      }
    }
    const score = await game.score();
    let how = "fobs";
    if (winner < 0) {
      winner = score.leader;
      how = winner < 0 ? "draw" : "time";
    }
    const stats = await game.stats();
    for (const team of [0, 1]) bots[team]?.end({ winner, score: score.sides });
    const res = {
      seed,
      a_team: aTeam,
      winner: winner < 0 ? null : winner === aTeam ? "a" : "b",
      winner_team: winner,
      how,
      t: Math.round(score.t),
      score: score.sides,
      report: stats.report,
      orders: { a: orders[aTeam], b: orders[1 - aTeam] },
      rejected: { a: rejected[aTeam], b: rejected[1 - aTeam] },
      late: { a: bots[aTeam]?.lateCount ?? 0, b: bots[1 - aTeam]?.lateCount ?? 0 },
      crashed: { a: bots[aTeam]?.dead ?? false, b: bots[1 - aTeam]?.dead ?? false },
      think_ms_p50: { a: p50(think[aTeam]), b: p50(think[1 - aTeam]) },
      wall_s: Math.round((Date.now() - t0) / 1000),
      replay,
    };
    return res;
  } finally {
    for (const bot of bots) bot?.kill();
    const code = await game.close();
    if (code !== 0 && game.errors > 0) console.warn(`(game exited ${code} with ${game.errors} script errors)`);
  }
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
      replay: dir ? path.join(dir, `g${i + 1}`, "replay") : "",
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

function p50(xs) {
  if (!xs.length) return 0;
  const s = [...xs].sort((x, y) => x - y);
  return s[s.length >> 1];
}

export function slug(s) {
  return String(s)
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-|-$/g, "")
    .slice(0, 48);
}
