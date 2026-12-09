// Paratroopers (scenario "paradrop"): a transport runs in along a line and a
// squad jumps from it, one man after another, to come down under canopies on
// the wind. Loaded with static: true nothing is called in and nobody moves,
// so these tests call the drops, as a commander would.
//
// On the field: a farmhouse at (-10, -66), a wood round (64, -74), a Rebel
// cell at (-30, -150), a Coalition Cheetah (anti-aircraft) at (190, 80).
//
// One game serves the whole file (see attack.test.mjs).

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const FIELD = v3(-30, -20);
const HOUSE = [-10, -66];
const EAST = v3(1, 0);

const game = sharedGame({ arena: 512 });

const dist = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);

/** The men of a side's dropped squad (none until the first is out of the door). */
async function stick(team) {
  const { soldiers } = await game.query("soldiers", { team });
  const kinds = team === 0 ? "para_section" : "para_cell";
  const { squads } = await game.query("squads", { team, kind: kinds });
  const ids = new Set(squads.map((s) => s.id));
  return soldiers.filter((s) => ids.has(s.squad));
}

test("a stick jumps, comes down under its canopies and forms up under command", async () => {
  await game.load({ scenario: "paradrop", seed: 1, static: true });
  assert.equal((await stick(0)).length, 0, "nobody on the ground to begin with");
  await game.order(0, "support", { kind: "blackfish_drop", pos: FIELD, dir: EAST });

  // the aircraft is seven seconds out; then the six go one after another
  let seen = [];
  for (let t = 0; t < 14 && seen.length < 6; t++) {
    await game.step(1);
    seen = await stick(0);
  }
  assert.equal(seen.length, 6, "six men are out of the door");
  assert.ok(seen.every((s) => s.chute), "all in the air");
  assert.ok(seen.every((s) => s.life === "ALIVE"), "and alive");
  const high = Math.max(...seen.map((s) => s.height));
  assert.ok(high > 50, `the last of them still high up (${high} m)`);

  // under the canopy they come down at a few metres a second
  await game.step(2);
  const a = await stick(0);
  await game.step(3);
  const b = await stick(0);
  const last = a.reduce((m, s) => (s.height > m.height ? s : m));
  const later = b.find((s) => s.id === last.id);
  const rate = (last.height - later.height) / 3;
  assert.ok(rate > 3.5 && rate < 7, `coming down at ${rate.toFixed(1)} m/s`);

  await game.step(25);
  const down = await stick(0);
  assert.ok(down.every((s) => !s.chute && s.height < 0.5), "everyone is on the ground");
  assert.equal(down.filter((s) => s.life === "ALIVE").length, 6, "nobody was lost on an open field");
  const { squads } = await game.query("squads", { team: 0, kind: "para_section" });
  assert.equal(squads.length, 1, "they are one squad");
  const off = dist(squads[0].pos, FIELD.v3);
  assert.ok(off < 15, `formed up on the spot they were dropped on (${off.toFixed(1)} m off)`);
  const spread = Math.max(...down.map((s) => dist(s.pos, squads[0].pos)));
  assert.ok(spread < 15, `together (${spread.toFixed(1)} m from the middle at most)`);
  const { counters } = await game.stats();
  assert.equal(counters.para_jumped, 6, "six jumped");
  assert.equal(counters.para_landed, 6, "six landed");

  // and they take orders like any squad
  const r = await game.order(0, "move", { squads: [squads[0].id], pos: v3(10, -10) });
  assert.equal(r.squads, 1, "the order reaches them");
  await game.step(30);
  const { squads: moved } = await game.query("squads", { ids: [squads[0].id] });
  const there = dist(moved[0].pos, [10, -10]);
  assert.ok(there < 12, `they went where they were sent (${there.toFixed(1)} m off)`);
});

test("men hanging under their canopies are shot at, and can't shoot back", async () => {
  await game.load({ scenario: "paradrop", seed: 1, static: true });
  // right on top of the Rebel cell
  await game.order(0, "support", { kind: "blackfish_drop", pos: v3(-30, -135), dir: EAST });
  let hurtInAir = false;
  let firedInAir = false;
  for (let t = 0; t < 30; t++) {
    await game.step(1);
    const men = await stick(0);
    const up = men.filter((s) => s.chute && s.height > 3);
    if (up.some((s) => s.life !== "ALIVE" || s.hp < 95)) hurtInAir = true;
    if (men.length === 6 && up.length === 6) {
      const { counters } = await game.stats();
      if ((counters.t0_shots ?? 0) > 0) firedInAir = true;
    }
  }
  assert.ok(hurtInAir, "the cell hit men who were still in the air");
  assert.ok(!firedInAir, "nobody fired from under a canopy");
  const { counters } = await game.stats();
  assert.equal(counters.para_jumped, 6, "all six jumped");
  const men = await stick(0);
  assert.ok(men.every((s) => !s.chute && s.height < 0.5), "and all of them, alive or not, came to earth");
});

test("a drop called onto a roof comes down round the house", async () => {
  await game.load({ scenario: "paradrop", seed: 2, static: true });
  await game.order(0, "support", { kind: "blackfish_drop", pos: v3(HOUSE[0], HOUSE[1]), dir: EAST });
  await game.step(40);
  const men = await stick(0);
  assert.equal(men.length, 6, "six jumped");
  assert.ok(men.every((s) => !s.chute && s.height < 0.5), "everyone is on the ground");
  const { structures } = await game.query("structures", { kind: "floor" });
  assert.ok(structures.length >= 1, "the farmhouse is there");
  // nobody stuck: sent off across the field, every man who can walk gets there
  const { squads } = await game.query("squads", { team: 0, kind: "para_section" });
  await game.order(0, "move", { squads: [squads[0].id], pos: v3(-50, -20) });
  await game.step(45);
  const walked = (await stick(0)).filter((s) => s.life === "ALIVE");
  assert.ok(walked.length >= 5, `most of them are fit to move (${walked.length})`);
  const far = Math.max(...walked.map((s) => dist(s.pos, [-50, -20])));
  assert.ok(far < 15, `and all of those got clear of the house (${far.toFixed(1)} m from where they were sent)`);
});

test("a transport shot down on the way in takes its men with it", async () => {
  await game.load({ scenario: "paradrop", seed: 1, static: true });
  // from the east, over the Cheetah
  await game.order(1, "support", { kind: "xian_drop", pos: v3(40, 80), dir: v3(-1, 0) });
  await game.step(25);
  const { counters } = await game.stats();
  assert.ok(counters.veh_sam >= 1, "the Cheetah fired a missile at it");
  assert.equal(counters.para_plane_down, 1, "and brought it down");
  assert.ok(counters.para_lost >= 1, `with men still aboard (${counters.para_lost})`);
  assert.equal((counters.para_jumped ?? 0) + counters.para_lost, 6, "everyone aboard either jumped or went down with it");
  const men = await stick(1);
  assert.equal(men.length, counters.para_jumped ?? 0, "only those who jumped are on the field");
});

test("a drop replays the same from its seed", async () => {
  const run = async () => {
    await game.load({ scenario: "paradrop", seed: 5 });
    const out = [];
    for (let t = 0; t < 4; t++) {
      await game.step(10);
      out.push(await game.hash());
    }
    return out;
  };
  const a = await run();
  const b = await run();
  assert.deepEqual(b, a);
});
