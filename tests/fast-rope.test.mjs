// Fast-roping (scenario "fastrope"): troop helicopters with their sections
// aboard. Loaded with static: true nobody has been given orders, so these
// tests give the helicopter hers, as a commander would: the "rope" order.
//
// One game serves the whole file (see attack.test.mjs).

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

// The walled yard the scenario builds: too tight to land in.
const YARD = [-20, -50];

const game = sharedGame({ arena: 512 });

const dist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);

async function hawk() {
  const { vehicles } = await game.query("vehicles", { team: 0, kind: "ghosthawk" });
  return vehicles[0];
}

/** The Ghost Hawk's squad: the men riding in her as the battle loads. */
async function squadOf(id) {
  const { soldiers } = await game.query("soldiers", { team: 0 });
  return soldiers.filter((s) => s.riding === id).map((s) => s.id);
}

test("ordered to fast-rope, she hovers over the yard and the squad goes down the ropes", async () => {
  await game.load({ scenario: "fastrope", seed: 1, static: true });
  const heli = await hawk();
  assert.equal(heli.passengers, 5, "the rifle squad is aboard");
  const men = await squadOf(heli.id);

  const r = await game.order(0, "rope", { vehicles: [heli.id], pos: v3(...YARD) });
  assert.equal(r.vehicles, 1, "the order reaches her");

  // partway: over the yard, men out of the cabin but she hasn't gone anywhere
  await game.step(23);
  let now = await hawk();
  assert.ok(dist(now.pos, YARD) < 3, `she is over the yard (${dist(now.pos, YARD).toFixed(1)} m off)`);
  assert.ok(Math.hypot(...now.vel) < 1, "holding the hover");
  let { counters } = await game.stats();
  assert.equal(counters.fast_rope_start, 1, "the ropes are out");
  assert.ok(counters.fast_rope_man >= 2, "and the first men are on them");

  await game.step(12);
  now = await hawk();
  assert.equal(now.passengers, 0, "the cabin is empty");
  assert.deepEqual(now.pax, [], "and the command card knows it");
  ({ counters } = await game.stats());
  assert.equal(counters.fast_roped, 5, "all five reached the ground down the ropes");
  assert.equal(counters.fast_rope_done, 1, "and the ropes came in");
  assert.equal(counters.fast_rope_fell ?? 0, 0, "nobody fell");
  assert.equal(counters.dismount ?? 0, 0, "she never landed to let them out");
  const { soldiers } = await game.query("soldiers", { ids: men });
  assert.ok(soldiers.every((s) => s.life === "ALIVE" && s.riding === 0 && s.hp >= 100), "every man is on his feet, unhurt");
  assert.ok(soldiers.every((s) => dist(s.pos, YARD) < 20), "formed up at the foot of the ropes");
});

test("ordered away mid-rope, the men on the ropes get down and the rest stay aboard", async () => {
  await game.load({ scenario: "fastrope", seed: 1, static: true });
  const heli = await hawk();
  const men = await squadOf(heli.id);
  await game.order(0, "rope", { vehicles: [heli.id], pos: v3(...YARD) });
  let counters = {};
  for (let i = 0; i < 80 && !(counters.fast_rope_man >= 2); i++) {
    await game.step(0.5);
    ({ counters } = await game.stats());
  }
  assert.equal(counters.fast_rope_man, 2, "the first pair are on the ropes");

  await game.order(0, "move", { vehicles: [heli.id], pos: v3(-20, 60) });
  await game.step(5);
  ({ counters } = await game.stats());
  assert.equal(counters.fast_rope_waved_off, 1, "the pilot was waved off");
  assert.equal(counters.fast_rope_man, 2, "nobody else left the cabin");
  assert.equal(counters.fast_roped, 2, "the two on the ropes were let down first");
  assert.equal(counters.fast_rope_fell ?? 0, 0, "not dropped");
  const now = await hawk();
  assert.equal(now.passengers, 3, "three are still aboard");
  const { soldiers } = await game.query("soldiers", { ids: men });
  const down = soldiers.filter((s) => s.riding === 0);
  assert.equal(down.length, 2);
  assert.ok(down.every((s) => s.life === "ALIVE" && s.hp >= 100 && dist(s.pos, YARD) < 20), "the pair are in the yard, unhurt");

  // she flies where she was sent and lands the rest, as any move does
  await game.step(40);
  const after = await hawk();
  assert.ok(dist(after.pos, [-20, 60]) < 20, `she went where she was sent (${dist(after.pos, [-20, 60]).toFixed(0)} m off)`);
  assert.equal(after.passengers, 0, "and landed the others there");
});

test("a helicopter with nobody aboard does not take the order", async () => {
  await game.load({ scenario: "sling", seed: 1, static: true });
  const { vehicles } = await game.query("vehicles", { team: 0, kind: "mohawk" });
  assert.equal(vehicles[0].passengers, 0, "the Mohawk is empty");
  await game.order(0, "rope", { vehicles: [vehicles[0].id], pos: v3(-60, -60) });
  await game.step(8);
  const { counters } = await game.stats();
  assert.equal(counters.fast_rope_order ?? 0, 0, "no ropes without men to send down them");
  const [still] = (await game.query("vehicles", { ids: [vehicles[0].id] })).vehicles;
  assert.ok(dist(still.pos, vehicles[0].pos) < 1, "she stays where she is");
});
