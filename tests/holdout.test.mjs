// Holdout, the wave defence (mission "holdout", "holdout_r" as the Rebels):
// an HQ and three outposts on a small valley of its own, waves down its
// lanes, and an offer of three to pick from between them, at a level and
// with the perks the host brings (holdout_level, holdout_perks). Loaded with play: true, nothing is picked and no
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

test("before the first wave the intel says what's coming, and where", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  const h = await hold();
  assert.ok(Array.isArray(h.intel), "intel on the next wave");
  const [lanes, foot, veh, lead] = h.intel;
  assert.equal(lanes.length, 1, `the first comes down one lane (${lanes})`);
  assert.ok(foot > 0, "on foot");
  assert.equal(veh, 0, "no vehicles yet");
  assert.equal(lead, "", "and nobody named leads it");
  await game.order(0, "holdout", { ready: true, ...ME });
  await game.step(8);
  const f = await hold();
  assert.deepEqual(f.lanes, lanes, "and it comes where the intel said");
});

test("played as the Rebels, the Redoubt holds against the Coalition", async () => {
  await game.load({ mission: "holdout_r", play: true });
  await game.step(2);
  const h = await hold();
  assert.equal(h.side, 1);
  assert.equal(h.cards.length, 3);
  const texts = h.objs.map((o) => o[1]);
  assert.ok(texts.includes("Hold The Redoubt"), texts.join(" | "));
  const { structures } = await game.query("structures", { team: 1, kind: "fob" });
  assert.equal(structures.length, 4, "the Redoubt and three outposts");
  const kinds = (await game.query("squads", { team: 1 })).squads.map((q) => q.kind);
  assert.ok(kinds.includes("fighter_cell") && kinds.includes("digger_team"), `the Rebels' own force (${kinds})`);
  await game.order(1, "holdout", { ready: true, ...ME });
  await game.step(30);
  const f = await hold();
  assert.equal(f.wave, 1);
  const { soldiers } = await game.query("soldiers", { team: 0 });
  assert.ok(soldiers.length >= 5, `the Coalition is on the way (${soldiers.length})`);
  for (const s of soldiers) assert.ok(s.pos[1] < -100, `from the north end (${s.pos})`);
  assert.equal((await game.scriptErrors()).count, 0, "no script errors");
});

test("the level and the perks the host brings change the run", async () => {
  await game.load({ mission: "holdout", play: true });
  await game.step(2);
  const plain = { supply: (await game.query("world")).supply[0], squads: (await game.query("squads", { team: 0 })).squads.length };
  await game.load({ mission: "holdout", play: true, holdout_level: 4, holdout_perks: "supply,extra,four,redraw,wire,heavy_guns" });
  await game.step(2);
  const h = await hold();
  assert.equal(h.level, 4, "Nightmare");
  assert.equal(h.cards.length, 4, "Wider Choice: four offers");
  assert.ok(h.redraw, "and one redraw");
  const { squads } = await game.query("squads", { team: 0 });
  assert.equal(squads.length, plain.squads + 1, "Extra Squad");
  const supply = (await game.query("world")).supply[0];
  assert.ok(supply < plain.supply, `less supply on Nightmare, even with Forward Stocks (${plain.supply} -> ${supply})`);
  const hmg = (await game.query("structures", { team: 0, kind: "hmg_nest" })).structures;
  assert.equal(hmg.length, 3, "a .50 cal nest at every outpost");
  const wire = (await game.query("structures", { team: 0, kind: "wire" })).structures;
  assert.ok(wire.length >= 12, `wire in front of them (${wire.length})`);
  const before = JSON.stringify(h.cards);
  await game.order(0, "holdout", { redraw: true, ...ME });
  await game.step(1);
  const r = await hold();
  assert.equal(r.cards.length, 4);
  assert.ok(!r.redraw, "the redraw is spent");
  assert.notEqual(JSON.stringify(r.cards), before, "new offers");
});
