// The bot side of the arena's wire (tools/arena/lib/bot.mjs): reads the
// runner's lines on stdin and answers every "observe" with {"orders": [...]}.
// A bot in another language does the same with its own JSON and stdin.
//
//   import { runBot } from "./protocol.mjs";
//   runBot({
//     start(info) { ... },              // team, side, seed, rules, decision_seconds, time_limit
//     decide(obs, results) { return [{ t: "move", squads: [1], pos: [0, 0] }]; },
//     end(info) { ... },                // winner, score
//   });

import readline from "node:readline";

export function runBot(bot) {
  const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
  rl.on("line", async (line) => {
    let msg;
    try {
      msg = JSON.parse(line);
    } catch {
      return;
    }
    if (msg.type === "start") bot.start?.(msg);
    else if (msg.type === "observe") {
      let orders = [];
      try {
        orders = (await bot.decide(msg.obs, msg.results ?? [])) ?? [];
      } catch (err) {
        console.error(err?.stack ?? String(err));
      }
      process.stdout.write(JSON.stringify({ orders }) + "\n");
    } else if (msg.type === "end") {
      bot.end?.(msg);
      rl.close();
    }
  });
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
