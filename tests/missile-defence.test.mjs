// Missile defence at work (scenarios "cram" and "aps", loaded with static:
// true, so nothing is fired but what these tests order): a gun truck against a
// rocket truck's ripple, its drums and the ammo truck that refills them, and
// what an active protection system is and isn't asked to stop.
//
// One game serves the whole file, loaded afresh for each test.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

/** The Rebels' rocket truck fires `n` ripples at the squad the gun truck guards. */
async function ripples(n) {
  const { vehicles } = await game.query("vehicles", { team: 1, kind: "zamak_mrl" });
  for (let i = 0; i < n; i++) {
    const r = await game.order(1, "fire_mission", { vehicles: [vehicles[0].id], pos: v3(0, -16) });
    assert.equal(r.vehicles, 1, "the order reaches the rocket truck");
  }
}

test("a gun truck thins a rocket ripple out but can't stop it all", async () => {
  await game.load({ scenario: "cram", seed: 2, static: true });
  await ripples(1);
  await game.step(30);
  const { counters } = await game.stats();
  assert.equal(counters.arty_round, 8, "the whole ripple was fired");
  assert.ok(counters.cram_burst >= 3, `the gun truck fired on it (${counters.cram_burst} bursts)`);
  assert.ok(counters.cram_intercept >= 1, `and shot rockets down (${counters.cram_intercept})`);
  assert.ok(counters.cram_leak >= 2, `but eight in three seconds saturate it (${counters.cram_leak ?? 0} landed)`);
  assert.equal((counters.cram_intercept ?? 0) + (counters.cram_leak ?? 0), 8, "every rocket was either shot down or landed");
  const { vehicles } = await game.query("vehicles", { team: 0, kind: "hemtt_cram" });
  assert.equal(vehicles[0].cram, 30 - counters.cram_burst, "each burst came out of its drums");
});

test("on the move it shoots nothing down, and an ammo truck refills its drums", async () => {
  await game.load({ scenario: "cram", seed: 2, static: true });
  const [gun] = (await game.query("vehicles", { team: 0, kind: "hemtt_cram" })).vehicles;
  const [ammo] = (await game.query("vehicles", { team: 0, kind: "hemtt_ammo" })).vehicles;
  // driving up and down behind the position while the ripple comes in
  await ripples(1);
  await game.step(2);
  await game.order(0, "move", { vehicles: [gun.id], pos: v3(0, 110) });
  await game.step(14);
  let { counters } = await game.stats();
  assert.equal(counters.arty_round, 8, "the ripple was fired");
  assert.equal(counters.cram_burst ?? 0, 0, "the mount is stowed on the move: not a burst");
  // halted again, it fights the next one
  await game.order(0, "stop", { vehicles: [gun.id] });
  await game.order(0, "move", { vehicles: [gun.id], pos: v3(0, 12) });
  await game.step(22);
  await ripples(2);
  await game.step(75);
  ({ counters } = await game.stats());
  assert.ok(counters.cram_burst >= 6, `halted, it fired on the next two (${counters.cram_burst} bursts)`);
  let [now] = (await game.query("vehicles", { ids: [gun.id] })).vehicles;
  assert.ok(now.cram < 30, `its drums are down (${now.cram} of 30)`);
  await game.order(0, "move", { vehicles: [ammo.id], pos: v3(7, 20) });
  await game.step(25);
  [now] = (await game.query("vehicles", { ids: [gun.id] })).vehicles;
  assert.equal(now.cram, 30, "the ammo truck filled them");
  ({ counters } = await game.stats());
  assert.ok(counters.cram_rearmed >= 1, "and it counted");
});

test("a tank's active protection is loaded as built and reported with it", async () => {
  await game.load({ scenario: "aps", seed: 1, static: true });
  const { vehicles } = await game.query("vehicles");
  const by = Object.fromEntries(vehicles.map((v) => [v.kind, v]));
  assert.equal(by.slammer_up.aps, 4, "the Slammer UP has its four charges");
  assert.equal(by.angara.aps, 6, "the Angara its six");
  assert.equal(by.hemtt_ammo.aps, 0, "a truck has none");
  await game.step(10);
  const { counters } = await game.stats();
  assert.equal(counters.aps_shot ?? 0, 0, "with nothing fired at them, none is spent");
});
