// A bot's side of the arena, for bots written in JavaScript: connects to the
// game's bot API (the runner says where in FL_GAME_PORT, FL_SIDE, FL_TOKEN
// and FL_NAME), then looks and gives orders in a loop until the battle ends.
// A bot in another language does the same over its own socket: one JSON
// object a line, as tools/arena/lib/api.mjs and docs/AI_BENCHMARK.md show.
//
//   import { runBot } from "./protocol.mjs";
//   runBot({
//     start(info) { ... },              // team, side, seed, rules
//     decide(obs, results) { return [{ t: "move", squads: [1], pos: [0, 0] }]; },
//     end(info) { ... },                // the battle's last status
//   });
//
// The battle runs on while decide() thinks: what it sees is already that old
// when its orders arrive. `every` (ms) spaces the looks out; the game also
// answers only so many requests a second.

import { BotApi, sleep } from "../lib/api.mjs";

export async function runBot(bot, { every = 250 } = {}) {
  const port = Number(process.env.FL_GAME_PORT);
  if (!port) {
    console.error("FL_GAME_PORT isn't set: a bot is started by the runner (tools/arena/run.mjs) or the MCP server's test_bot");
    process.exit(2);
  }
  const api = await BotApi.connect(port);
  const hello = await api.hello({ side: Number(process.env.FL_SIDE ?? 0), token: process.env.FL_TOKEN ?? "", name: process.env.FL_NAME ?? "" });
  const rules = await api.rules();
  let status = await api.running();
  bot.start?.({ team: hello.team, side: hello.side, seed: status.seed, rules, limits: hello.limits });
  let results = [];
  try {
    while (status.state === "running") {
      const t0 = Date.now();
      const obs = await api.observe();
      if (!obs.ok) break;
      if (obs.winner >= 0) {
        status = { state: "over", t: obs.t, winner: obs.winner };
        break;
      }
      let orders = [];
      try {
        orders = (await bot.decide(obs, results)) ?? [];
      } catch (err) {
        console.error(err?.stack ?? String(err));
      }
      results = orders.length ? await api.act(orders) : [];
      const rest = every - (Date.now() - t0);
      if (rest > 0) await sleep(rest);
    }
  } catch (err) {
    // the game went (the referee ended the battle): nothing more to do
    if (!api.closed) console.error(err?.stack ?? String(err));
  }
  bot.end?.(status);
  api.close();
  process.exit(0);
}

/** Distance on the ground between two [x, z] places. */
export const dist = (p, q) => Math.hypot(p[0] - q[0], p[1] - q[1]);

/** The one of `items` (each with a pos) nearest `p`. */
export function nearest(items, p) {
  let best = null;
  let bd = Infinity;
  for (const it of items) {
    const d = dist(it.pos, p);
    if (d < bd) {
      bd = d;
      best = it;
    }
  }
  return best;
}
