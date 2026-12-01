import { test } from "node:test";
import assert from "node:assert/strict";
import { Game } from "./lib/game.mjs";

// Four hundred men ordered off at once. Followers keeping their places ask
// for short routes all the time: a short clear step must not wait in the
// route queue behind everyone else's, and a man whose place moves on keeps
// walking while his new route's worked out. Standing still for want of a
// route was about 16 seconds a man in the first minute; now it's a blink.
test("a mass move doesn't leave men standing waiting for routes", async (t) => {
  const game = await Game.start();
  t.after(() => game.close());
  await game.load({ scenario: "stress", units: 400, stress_mode: "march", seed: 3 });
  await game.step(30);
  const { counters } = await game.stats();
  const waited = counters.path_wait ?? 0;
  // (soldier-ticks: 400 men standing a quarter of a second each would be 3000)
  assert.ok(waited < 3000, `men stood waiting for routes for ${waited} soldier-ticks`);
  assert.equal(game.errors, 0);
});
