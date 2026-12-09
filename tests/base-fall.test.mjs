// How a base falls. A FOB knocked out (wrecked) by armour can be shelled on
// until it is razed and gone: vehicles alone can finish a base, and a side
// with none left has lost. A side's HQ can't be knocked down, but men in its
// yard with none of its own there take it, and that wins the battle.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });
const PLAYER = 1;

// The attack scenario with nobody left in it: the two HQs and a FOB each.
async function emptyField() {
  await game.load({ scenario: "attack", seed: 3, static: true });
  const ids = [
    ...(await game.query("soldiers")).soldiers.map((s) => s.id),
    ...(await game.query("vehicles")).vehicles.map((v) => v.id),
  ];
  await game.order(0, "god_remove", { peer: PLAYER, ids });
  await game.step(11); // (no battle is decided in its first ten seconds)
  const fob = (await game.query("structures", { team: 1, kind: "fob" })).structures[0];
  const hq = (await game.query("structures", { team: 1, kind: "depot" })).structures[0];
  return { fob, hq };
}

test("a tank on its own wrecks a FOB, shells the ruin flat and wins the battle", async () => {
  const { fob } = await emptyField();
  const [fx, fz] = fob.pos;
  await game.order(0, "god_place", { peer: PLAYER, what: "vehicle", key: "tank", pos: v3(fx, fz + 38), yaw: Math.PI });
  let wrecked = false;
  let gone = false;
  for (let i = 0; i < 60 && !gone; i++) {
    await game.step(10);
    const [st] = (await game.query("structures", { ids: [fob.id] })).structures;
    if (!st) gone = true;
    else if (st.wrecked) wrecked = true;
  }
  assert.ok(wrecked, "the FOB was wrecked first");
  assert.ok(gone, "then razed: it's gone");
  const { counters } = await game.stats();
  assert.equal(counters.fob_razed, 1);
  assert.equal((await game.query("world")).winner, 0, "the Rebels had no other FOB: the Coalition won");
});

test("engineers repairing a wrecked FOB clear the rubble back before it's razed", async () => {
  const { fob } = await emptyField();
  await game.hurt(fob.id, 99999); // wrecked
  await game.hurt(fob.id, 900); // nine tenths razed
  let [st] = (await game.query("structures", { ids: [fob.id] })).structures;
  assert.ok(st && st.wrecked, "wrecked, still standing");
  const [fx, fz] = fob.pos;
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "digger_team", pos: v3(fx + 9, fz), yaw: 0 });
  const sq = (await game.query("squads", { team: 1, kind: "digger_team" })).squads.at(-1);
  await game.order(1, "work", { squads: [sq.id], target: fob.id });
  await game.step(30);
  await game.hurt(fob.id, 200); // would have razed it, had nobody worked on it
  [st] = (await game.query("structures", { ids: [fob.id] })).structures;
  assert.ok(st, "it still stands");
});

test("men in the enemy HQ's yard take it, and that wins the battle", async () => {
  const { hq } = await emptyField();
  const [hx, hz] = hq.pos;
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "rifle_squad", pos: v3(hx, hz + 14), yaw: Math.PI });
  await game.step(20);
  assert.equal((await game.query("world")).winner, -1, "not in twenty seconds");
  await game.step(40);
  assert.equal((await game.query("world")).winner, 0, "the Coalition took the Rebel HQ");
  const { counters } = await game.stats();
  assert.equal(counters.hq_captured, 1);
});

test("one defender left in the yard holds the HQ", async () => {
  const { hq } = await emptyField();
  const [hx, hz] = hq.pos;
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "rifle_squad", pos: v3(hx, hz + 14), yaw: Math.PI });
  await game.order(0, "god_place", { peer: PLAYER, what: "soldier", key: "fighter", pos: v3(hx + 12, hz - 4), yaw: 0 });
  await game.step(60);
  assert.equal((await game.query("world")).winner, -1, "the HQ still stands");
});
