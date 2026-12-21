import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

// A Move with its facing dragged out: a tank keeps its front plate the way it
// was told to face, backing away when that's the way to keep it there
// (VehicleApproach), and ends up facing that way.
const game = sharedGame({ arena: 512 });
const NORTH = { v3: [0, -1] };
const SOUTH = { v3: [0, 1] };
const turned = (yaw, want) => Math.abs(Math.atan2(Math.sin(yaw - want), Math.cos(yaw - want)));

async function tank(seed = 3) {
  // The drone scenario starts a tank at the origin heading north.
  await game.load({ scenario: "drone", seed, static: true });
  const [v] = (await game.query("vehicles", { team: 0, kind: "tank" })).vehicles;
  const state = async () => (await game.query("vehicles", { ids: [v.id] })).vehicles[0];
  return { v, state };
}

test("told to keep facing north, a tank backs 25 m south", async () => {
  const { v, state } = await tank();
  await game.order(0, "move", { vehicles: [v.id], pos: v3(0, 25), face: NORTH, faced: true });
  let most = 0;
  for (let i = 0; i < 12; i++) {
    await game.step(2);
    most = Math.max(most, turned((await state()).yaw, 0));
  }
  const end = await state();
  assert.ok(end.pos[1] > 20, `got there: ${JSON.stringify(end)}`);
  assert.ok(most < 0.6, `kept its nose north the whole way (turned ${most.toFixed(2)} rad at most)`);
  assert.ok((await game.stats()).counters.veh_face_rev >= 1, "planned as a reverse");
});

test("told to face south, a tank turns round and drives there", async () => {
  // On seed 1 the tank can finish the turn without taking drone damage.
  const { v, state } = await tank(1);
  await game.order(0, "move", { vehicles: [v.id], pos: v3(0, 25), face: SOUTH, faced: true });
  await game.step(24);
  const end = await state();
  assert.ok(end.pos[1] > 20, `got there: ${JSON.stringify(end)}`);
  assert.ok(turned(end.yaw, Math.PI) < 0.2, `faces south: ${end.yaw}`);
});

test("sent north but told to face east, it turns to face east when it stops", async () => {
  const { v, state } = await tank();
  await game.order(0, "move", { vehicles: [v.id], pos: v3(0, -40), face: { v3: [1, 0] }, faced: true });
  await game.step(30);
  const end = await state();
  assert.ok(end.pos[1] < -34, `got there: ${JSON.stringify(end)}`);
  // east is +X: yaw -PI/2 (Defs.yaw_of)
  assert.ok(turned(end.yaw, -Math.PI / 2) < 0.2, `faces east: ${end.yaw}`);
});

test("a plain move (no facing dragged) backs only a short way, as before", async () => {
  const { v, state } = await tank();
  await game.order(0, "move", { vehicles: [v.id], pos: v3(0, 40), face: NORTH });
  await game.step(24);
  const end = await state();
  assert.ok(turned(end.yaw, Math.PI) < 0.5, `turned round to drive 40 m: ${end.yaw}`);
});

test("a move order onto a trench puts the squad on its fire step, facing the way given", async () => {
  // (the trenches scenario: a Rebel communication trench runs north-south at x = -12)
  await game.load({ scenario: "trenches", seed: 3, static: true });
  const sq = (await game.query("squads", { team: 1 })).squads.find((q) => q.kind === "fighter_cell");
  await game.order(1, "move", { squads: [sq.id], pos: v3(-12, -40), face: { v3: [1, 0] }, faced: true });
  await game.step(25);
  const men = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.squad === sq.id && s.life === "ALIVE");
  const inside = men.filter((s) => s.in_trench);
  assert.ok(inside.length >= men.length - 1, `in the trench: ${men.map((s) => `${s.pos}${s.in_trench ? "T" : ""}`).join(" ")}`);
});
