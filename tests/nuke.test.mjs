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

// Everything round ground zero used to come down in the tick of the burst,
// and over a town that held the battle up for half a second.
test("what stands round ground zero goes down over a second, and all of it goes", async () => {
  // (scenario "nuke": the missile is on its way to a hamlet at (0, -40) as it starts)
  await game.load({ scenario: "nuke", seed: 3 });
  const from = (st) => Math.hypot(st.pos[0], st.pos[1] + 40);
  const standing = async () => {
    const out = new Set();
    for (const [kind, r] of [["tree", 118], ["house_wall", 74], ["roof", 74], ["floor", 74], ["low_wall", 74], ["fence", 74], ["car", 74]]) {
      for (const st of (await game.query("structures", { kind })).structures) if (from(st) < r) out.add(st.id);
    }
    return out;
  };
  const before = await standing();
  assert.ok(before.size >= 60, `there's a hamlet and its trees to bring down (${before.size})`);
  await game.step(9.5);
  const left = [(await standing()).size];
  for (let i = 0; i < 75; i++) {
    await game.step(1 / 30);
    left.push((await standing()).size);
  }
  const most = Math.max(...left.slice(1).map((n, i) => left[i] - n));
  assert.ok(most <= 32, `no tick brings down more than a few of them (${most} of ${before.size}: ${left.join(" ")})`);
  assert.equal(left.at(-1), 0, `nothing is left standing (${left.join(" ")})`);
  const { counters } = await game.stats();
  assert.equal(counters.nuke_burst, 1);
});

test("the houses it flattens are strewn about, not left as neat rings of rubble", async () => {
  await game.load({ scenario: "nuke", seed: 3 });
  await game.step(20);
  const { structures: heaps } = await game.query("structures", { kind: "rubble" });
  assert.ok(heaps.length >= 10, `it leaves rubble (${heaps.length} heaps)`);
  // (a heap where its wall stood lies square to the house, as every house here is built)
  const square = heaps.filter((h) => Math.abs(Math.sin(2 * h.yaw)) < 0.05).length;
  assert.ok(square < heaps.length * 0.4, `most lie every way round (${square} of ${heaps.length} square)`);
});
