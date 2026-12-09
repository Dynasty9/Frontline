// Towers to fight from (scenario "towers", Vantage): the parish church's
// tower, a clock tower, a water tower and a radar mast, hedges across the
// ground beyond them, a Rebel cell lying out past the hedges. Loaded static,
// so the tests give the orders: a rifle squad sent up the clock tower goes
// up, sees the cell no man on the ground can, and comes down the way it went
// up when it's moved on; the other side can't climb a tower it holds; and when
// the tower comes down, its men come down with it.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";
import { dist } from "./lib/expect.mjs";

const game = sharedGame({ arena: 512 });

async function setUp() {
  await game.load({ scenario: "towers", seed: 1, static: true });
  const { structures: [clock] } = await game.query("structures", { kind: "clocktower" });
  const { squads } = await game.query("squads", { team: 0 });
  const rifles = squads.find((s) => s.kind === "rifle_squad");
  return { clock, rifles };
}

async function men(squad) {
  const { soldiers } = await game.query("soldiers", { team: 0 });
  return soldiers.filter((s) => s.squad === squad.id && s.life === "ALIVE");
}

async function upTheClockTower(clock, rifles) {
  await game.order(0, "enter", { squads: [rifles.id], target: clock.id });
  for (let t = 0; t < 40; t += 1) {
    await game.step(1);
    if ((await men(rifles)).filter((m) => m.height > 15).length >= 4) return;
  }
}

test("a squad sent up the clock tower sees what nobody on the ground can", async () => {
  const { clock, rifles } = await setUp();
  await upTheClockTower(clock, rifles);
  const up = (await men(rifles)).filter((m) => m.height > 15);
  assert.equal(up.length, 4, "four men are up on the gallery");
  for (const m of up) assert.ok(dist(m.pos, clock.pos) < 2.0, `on the tower (${m.id} ${dist(m.pos, clock.pos).toFixed(1)} m off)`);
  await game.step(2);
  const { soldiers: cell } = await game.query("soldiers", { team: 1 });
  const { soldiers: ours } = await game.query("soldiers", { team: 0 });
  const ground = ours.filter((m) => m.height < 1);
  const nearest = Math.min(...cell.flatMap((r) => ground.map((m) => dist(r.pos, m.pos))));
  assert.ok(nearest > 56, `the cell is out of sight of every man on the ground (${nearest.toFixed(0)} m)`);
  assert.ok(cell.some((r) => r.seen_by[0]), "and seen from the tower");
  const { counters } = await game.stats();
  assert.ok((counters.vantage_ai ?? 0) >= 1, "the gun team by the water tower put its gunner up it of itself");
});

test("men come down the way they went up when they're moved on", async () => {
  const { clock, rifles } = await setUp();
  await upTheClockTower(clock, rifles);
  await game.order(0, "move", { squads: [rifles.id], pos: v3(-10, 50) });
  await game.step(2);
  assert.ok((await men(rifles)).some((m) => m.height > 3), "nobody drops straight to the ground");
  await game.step(25);
  const all = await men(rifles);
  assert.ok(all.every((m) => m.height < 0.5), `all down (${all.map((m) => m.height).join(", ")})`);
  const { counters } = await game.stats();
  assert.ok((counters.vantage_down ?? 0) >= 4, "the four on the gallery climbed down");
});

test("a tower the other side holds can't be climbed", async () => {
  const { clock, rifles } = await setUp();
  await upTheClockTower(clock, rifles);
  const { squads } = await game.query("squads", { team: 1 });
  await game.order(1, "enter", { squads: [squads[0].id], target: clock.id });
  await game.step(20);
  const { soldiers: cell } = await game.query("soldiers", { team: 1 });
  assert.equal(cell.filter((s) => s.height > 1 || s.task === "man").length, 0, "no Rebel goes up");
});

test("when the tower comes down, its men come down with it", async () => {
  const { clock, rifles } = await setUp();
  await upTheClockTower(clock, rifles);
  await game.hurt(clock.id);
  await game.step(1);
  const all = await men(rifles);
  assert.ok(all.every((m) => m.height < 0.5), "nobody is left in the air");
  const { counters } = await game.stats();
  assert.ok((counters.vantage_fall ?? 0) >= 4, "the four up it fell");
});

test("a player's commander climbs the clock tower with the use key, holds his place up there and comes down", async () => {
  const { clock } = await setUp();
  // the foot of its stairs: at its door, 2.5 m off its -z face
  const foot = [clock.pos[0], clock.pos[1] - 2.5];
  await game.order(0, "drop", { pos: v3(foot[0] - 3, foot[1] - 4) });
  await game.step(18);
  let { soldiers: [he] } = await game.query("soldiers", { team: 0, kind: "commander" });
  assert.equal(he.chute, false, "down");
  // walk to the door
  const dx = foot[0] - he.pos[0];
  const dz = foot[1] - he.pos[1];
  await game.order(0, "pilot_input", { throttle: 0.5, aim_yaw: Math.atan2(-dx, -dz) });
  for (let i = 0; i < 20 && dist(he.pos, foot) > 1.5; i++) {
    await game.step(0.25);
    ({ soldiers: [he] } = await game.query("soldiers", { team: 0, kind: "commander" }));
  }
  await game.order(0, "pilot_input", {});
  assert.ok(dist(he.pos, foot) < 4, `at the door (${dist(he.pos, foot).toFixed(1)} m)`);
  await game.order(0, "climb", { target: clock.id });
  await game.step(4);
  ({ soldiers: [he] } = await game.query("soldiers", { team: 0, kind: "commander" }));
  assert.ok(he.height > 2 && he.height < 15, `on the stairs (${he.height} m)`);
  await game.step(10);
  // up: his keys don't walk him off the gallery
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: 0 });
  await game.step(3);
  ({ soldiers: [he] } = await game.query("soldiers", { team: 0, kind: "commander" }));
  assert.ok(he.height > 16, `up on the gallery (${he.height} m)`);
  assert.ok(dist(he.pos, clock.pos) < 2, "and still on it, pushing forward");
  await game.order(0, "pilot_input", {});
  await game.order(0, "climb", {});
  await game.step(14);
  ({ soldiers: [he] } = await game.query("soldiers", { team: 0, kind: "commander" }));
  assert.ok(he.height < 0.5, `down again (${he.height} m)`);
  assert.ok(dist(he.pos, foot) < 2, "at the door");
  const { counters } = await game.stats();
  assert.equal(counters.commander_climb, 1);
});
