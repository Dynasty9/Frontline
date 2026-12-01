import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { Game, ROOT, v3 } from "./lib/game.mjs";

const run = promisify(execFile);

test("the whole squad stacks behind one wall during contact", async (t) => {
  const game = await Game.start();
  t.after(() => game.close());
  await game.load({ scenario: "lean", seed: 2 });
  await game.step(12);
  const { soldiers } = await game.query("soldiers", { team: 0 });
  // (under fire a man can be hit where he stacks: he's still there)
  const men = soldiers.filter((s) => s.life !== "DEAD");
  assert.equal(men.length, 5);
  for (const man of men) {
    assert.ok(Math.abs(man.pos[0]) < 3.5, "every soldier stays within the middle wall's width");
    assert.ok(man.pos[1] > -10 && man.pos[1] < -6.5, "every soldier shelters within a pace of the front row");
  }
  assert.equal(game.errors, 0);
});

test("squad formations remain compact and on the same side of walls", async () => {
  const { stdout, stderr } = await run(process.env.GODOT || "godot", [
    "--headless", "--path", ROOT, "res://scripts/test/squad_cohesion_test.tscn",
  ], { timeout: 120_000, maxBuffer: 2 * 1024 * 1024 });
  assert.match(stdout, /SQUADCOHESION \d+ checks, 0 failures/);
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error|TESTRUN failed/);
});


test("moving squads stay together and arrive as a compact group", async (t) => {
  const game = await Game.start();
  t.after(() => game.close());
  for (const seed of [3, 7]) {
    await game.load({ scenario: "attack", seed, static: true });
    const { squads } = await game.query("squads", { team: 0, kind: "rifle_squad" });
    const squad = squads[0];
    await game.order(0, "move", { squads: [squad.id], pos: v3(-40, 20) });
    for (let elapsed = 2; elapsed <= 40; elapsed += 2) {
      await game.step(2);
      const { soldiers } = await game.query("soldiers", { team: 0 });
      const men = soldiers.filter((s) => s.squad === squad.id && s.life === "ALIVE");
      assert.equal(men.length, squad.alive, "the quiet flank keeps the whole squad available");
      for (const a of men) for (const b of men) {
        const distance = Math.hypot(a.pos[0] - b.pos[0], a.pos[1] - b.pos[1]);
        assert.ok(distance < 16, `seed ${seed}, t=${elapsed}: squad split by ${distance.toFixed(1)} m`);
      }
      if (elapsed === 40) for (const man of men) {
        assert.ok(Math.hypot(man.pos[0] + 40, man.pos[1] - 20) < 7, "every man reaches the destination circle");
      }
    }
    assert.equal(game.errors, 0);
  }
});


// Marching formations follow the ground, as Company of Heroes squads do: a
// staggered column on a road, a wedge in the open.
test("a squad marching down a road falls into a column, and into a wedge in the open", async (t) => {
  const game = await Game.start();
  t.after(() => game.close());
  await game.load({ scenario: "town", seed: 3, static: true });
  const { squads } = await game.query("squads", { team: 0 });
  const squad = squads[0];
  // (the village street runs north-south along x = 0)
  await game.order(0, "move", { squads: [squad.id], pos: v3(0, 95), face: v3(0, 1) });
  await game.step(12);
  const { soldiers } = await game.query("soldiers", { team: 0 });
  const men = soldiers.filter((s) => s.squad === squad.id && s.life === "ALIVE");
  const xs = men.map((m) => m.pos[0]);
  const zs = men.map((m) => m.pos[1]);
  const wide = Math.max(...xs) - Math.min(...xs);
  const long = Math.max(...zs) - Math.min(...zs);
  assert.ok(men.every((m) => Math.abs(m.pos[0]) < 4), "every man keeps to the street");
  assert.ok(long > wide * 1.5, `strung along the street (${long.toFixed(1)} m long, ${wide.toFixed(1)} m wide)`);
  let { counters } = await game.stats();
  assert.ok((counters.march_column ?? 0) >= 4, "it marched as a column on the road");

  await game.load({ scenario: "attack", seed: 3, static: true });
  const rifles = (await game.query("squads", { team: 0, kind: "rifle_squad" })).squads[0];
  await game.order(0, "move", { squads: [rifles.id], pos: v3(-40, 20) });
  await game.step(10);
  ({ counters } = await game.stats());
  assert.ok((counters.march_wedge ?? 0) > (counters.march_column ?? 0), "across the fields it marched as a wedge");
  assert.equal(game.errors, 0);
});


test("followers choose nearby places on the new heading when a long order reverses", async () => {
  const { stdout, stderr } = await run(process.env.GODOT || "godot", [
    "--headless", "--fixed-fps", "30", "--path", ROOT, "--quit-after", "300",
    "res://tests/fixtures/squad-turn.tscn", "--", "--static", "--scenario=trenches", "--seed=3",
  ], { timeout: 120_000 });
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error/);
  assert.match(stdout, /SQUAD_TURN passed/);
});
