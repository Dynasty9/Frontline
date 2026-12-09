// Holdout, the wave defence (mission "holdout"): an HQ and three outposts on a
// small valley of its own, waves down its lanes, and an offer of three to
// pick from between them. Loaded with play: true, nothing is picked and no
// wave is called on until these tests do it; on autopilot the mission's own
// driver plays it, picks included.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame } from "./lib/game.mjs";

const game = sharedGame();
const ME = { peer: 1 };

async function hold() {
  const { mission_info: info, winner } = await game.query("world");
  return { ...info.hold, objs: info.objs, winner };
}

test("it opens dug in: the HQ, three outposts, and an offer to pick from", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  const h = await hold();
  assert.equal(h.wave, 0, "no wave yet");
  assert.equal(h.phase, "break");
  assert.equal(h.of, 12, "twelve waves to hold");
  assert.equal(h.cards.length, 3, `three offers (${JSON.stringify(h.cards)})`);
  const texts = h.objs.map((o) => o[1]);
  assert.ok(texts.includes("Hold FOB Bastion"), texts.join(" | "));
  assert.equal(texts.filter((t) => t.startsWith("Keep Outpost")).length, 3, "an outpost on each lane");
  const { structures } = await game.query("structures", { team: 0, kind: "fob" });
  assert.equal(structures.length, 4, "the HQ and the three outposts are FOBs");
  const { soldiers } = await game.query("soldiers", { team: 1 });
  assert.equal(soldiers.length, 0, "nobody's coming yet");
});

test("a pick is the player's, and is carried out", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  const before = (await game.query("squads", { team: 0 })).squads.length;
  const supply0 = (await game.query("world")).supply[0];
  const h = await hold();
  const unit = h.cards.find((c) => c[1] === "unit");
  assert.ok(unit, "one of the three is men");
  await game.order(0, "holdout", { pick: unit[0], ...ME });
  await game.step(2);
  const after = await hold();
  assert.equal(after.cards.length, 0, "the offer is off the table once taken");
  const { squads } = await game.query("squads", { team: 0 });
  const { vehicles } = await game.query("vehicles", { team: 0 });
  assert.ok(squads.length > before || vehicles.length > 0, `the men came (${before} -> ${squads.length} squads)`);
  assert.ok((await game.query("world")).supply[0] >= supply0, "for nothing");
});

test("called on early, a wave comes down the lanes and counts down", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  await game.order(0, "holdout", { ready: true, ...ME });
  await game.step(30);
  const h = await hold();
  assert.equal(h.wave, 1, "the first wave is on");
  assert.equal(h.phase, "fight");
  assert.equal(h.cards.length, 0, "the offer nobody picked was taken for them");
  assert.ok(h.left > 0, "with men in the field");
  const { soldiers } = await game.query("soldiers", { team: 1 });
  assert.ok(soldiers.length >= 6, `the Rebels are on the way (${soldiers.length})`);
  for (const s of soldiers) assert.ok(s.pos[1] < -100, `from the north end (${s.pos})`);
  assert.equal((await game.scriptErrors()).count, 0, "no script errors");
});

test("a wrecked HQ still stands; shelled flat, the run is over", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  const { structures } = await game.query("structures", { team: 0, kind: "fob" });
  const hq = structures.reduce((a, b) => (b.pos[1] > a.pos[1] ? b : a));
  await game.hurt(hq.id, 999999);
  await game.step(3);
  assert.equal((await hold()).winner, -1, "a wreck can be repaired: the run goes on");
  await game.hurt(hq.id, 999999);
  await game.step(3);
  assert.equal((await hold()).winner, 1, "razed, Bastion has fallen and the Rebels win");
});
