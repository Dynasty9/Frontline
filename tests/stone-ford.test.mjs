// A stone ford (scenario "stone_ford", loaded with static: true so nobody has
// orders: a river with one natural ford, a Coalition FOB by it, an engineer
// team and a humvee on the east bank). Engineers pave the ford with stone;
// the humvee that waded across it before drives over it far quicker after,
// and the paving is anybody's: a shell can't take it away.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

// (the river runs down x = -40, 20 m wide; the ford is at z = 0)
const across = async (hv, toX) => {
  await game.order(0, "move", { vehicles: [hv], pos: v3(toX, 0) });
  let into = -1;
  for (let t = 0; t < 120; t++) {
    await game.step(0.5);
    const [v] = (await game.query("vehicles", { ids: [hv] })).vehicles;
    const inRiver = Math.abs(v.pos[0] + 40) < 12;
    if (inRiver && into < 0) into = t;
    if (into >= 0 && !inRiver) return (t - into) * 0.5;
  }
  return Infinity;
};

test("engineers pave a ford, and a humvee crosses it far faster", async () => {
  await game.load({ scenario: "stone_ford", seed: 1, static: true });
  const [hv] = (await game.query("vehicles", { team: 0 })).vehicles;
  const before = await across(hv.id, -70);
  assert.ok(Number.isFinite(before), "it waded across the ford");

  const { squads } = await game.query("squads", { team: 0, kind: "engineer_team" });
  await game.order(0, "build", { kind: "stone_ford", pos: v3(-38, 4), yaw: 0, squads: [squads[0].id] });
  await game.step(1);
  const fords = (await game.query("structures", { kind: "stone_ford" })).structures;
  assert.equal(fords.length, 1, "a click near the ford lays one on it");
  assert.ok(Math.abs(fords[0].pos[1]) < 1.5, `snapped onto the ford (z ${fords[0].pos[1]})`);
  for (let t = 0; t < 120 && !(await game.stats()).counters.ford_paved; t++) await game.step(1);
  const [ford] = (await game.query("structures", { kind: "stone_ford" })).structures;
  assert.ok(ford.built, "the engineers finished it");
  assert.equal(ford.team, -1, "and it's nobody's once it's down");

  const after = await across(hv.id, -10);
  assert.ok(after < before * 0.7, `the humvee crossed in ${after} s, against ${before} s wading`);

  await game.hurt(ford.id, 100000);
  await game.step(1);
  const [still] = (await game.query("structures", { kind: "stone_ford" })).structures;
  assert.ok(still && !still.wrecked, "shellfire can't take the stone away");
});

test("a stone ford goes only on a ford", async () => {
  await game.load({ scenario: "stone_ford", seed: 1, static: true });
  await game.order(0, "build", { kind: "stone_ford", pos: v3(-40, 60), yaw: 0 });
  await game.step(1);
  assert.equal((await game.query("structures", { kind: "stone_ford" })).structures.length, 0, "not on deep water away from the ford");
});
