// The tactical nuclear strike (Nuke, Defs.SUPPORT "nuke"): locked until the
// doctrine tree's last land step is researched, then called like any other
// support. Both sides are warned, the squads under it clear out, the burst
// kills what's left at ground zero, and the ground stays poisoned after.
//
// Scenario "attack" (static: nobody moves on their own orders): a Rebel cell
// holds a walled farmyard round (-2, -42); the Coalition squads start well
// south of it.
//
// One game serves the whole file (see attack.test.mjs).

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const GZ = [-2, -42];
const YARD = v3(...GZ);

const game = sharedGame({ arena: 512 });

const near = (s, r) => Math.hypot(s.pos[0] - GZ[0], s.pos[1] - GZ[1]) < r;

test("the strike is locked until it's researched", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  await game.console("supply 3000 coalition");
  await game.order(0, "support", { kind: "nuke", pos: YARD });
  await game.step(1);
  let { counters } = await game.stats();
  assert.equal(counters.support_nuke ?? 0, 0, "refused without the research");
  assert.ok((await game.console("research c_nuke")).join(" ").includes("Nuclear Release"));
  await game.order(0, "support", { kind: "nuke", pos: YARD });
  await game.step(1);
  ({ counters } = await game.stats());
  assert.equal(counters.support_nuke, 1, "called in once it is");
  assert.equal(counters.nuke_launch, 1, "the missile is away");
});

test("the squads under it run, the burst kills what's left, the ground stays hot", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  await game.console("supply 3000 coalition");
  await game.console("research c_nuke");
  const before = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.life === "ALIVE" && near(s, 30)).length;
  assert.ok(before >= 3, `the cell is in the yard (${before})`);
  await game.order(0, "support", { kind: "nuke", pos: YARD });
  await game.step(4);
  let { counters } = await game.stats();
  assert.ok(counters.nuke_clear >= 1, "the cell clears out of the strike zone when it's warned");
  await game.step(12);
  ({ counters } = await game.stats());
  assert.equal(counters.nuke_burst, 1, "it bursts");
  const { soldiers } = await game.query("soldiers", {});
  const alive30 = soldiers.filter((s) => (s.life === "ALIVE" || s.life === "DOWNED") && near(s, 28));
  assert.equal(alive30.length, 0, "nobody in the open at ground zero lives");
  await game.step(10);
  ({ counters } = await game.stats());
  const inZone = (await game.query("soldiers", {})).soldiers.filter((s) => s.life === "ALIVE" && near(s, 80)).length;
  assert.ok(inZone === 0 || counters.nuke_dose > 0, "anyone on the fallout is dosed");
});
