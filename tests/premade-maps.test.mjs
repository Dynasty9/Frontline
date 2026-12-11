// The premade battlefields (maps/*.json, PremadeMap): each loads as the size
// it was made, with the places its file names, and is fair: everything that
// matters to the fighting on one side's half (the HQs, the starting FOBs, the
// towns and villages, the bridges) has its twin on the other's, turned half
// round the middle or mirrored across it as the file says. And it's the same
// place whichever battle is fought on it: the seed moves the fight, not the map.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { Game } from "./lib/game.mjs";

const MAPS = JSON.parse(readFileSync(new URL("../maps/maps.json", import.meta.url), "utf8"));
const NEAR = 12; // metres: a twin may sit a little off (a dump on the verge where the room is)

let game;
before(async () => {
  game = await Game.start({ timeout: 300_000 });
});
after(async () => {
  if (game) assert.equal(await game.close(), 0, "the game's exit code");
});

function twin([x, z], mirror) {
  return mirror ? [x, -z] : [-x, -z];
}

function hasTwin(points, p, mirror) {
  const [tx, tz] = twin(p, mirror);
  return points.some(([x, z]) => Math.hypot(x - tx, z - tz) < NEAR);
}

async function layout(map, seed) {
  await game.load({ battle: true, map, seed, static: true });
  const world = await game.query("world");
  const { structures: towns } = await game.query("structures", { kind: "town" });
  const { structures: depots } = await game.query("structures", { kind: "depot" });
  const { structures: fobs } = await game.query("structures", { kind: "fob" });
  const { structures: bridges } = await game.query("structures", { kind: "bridge" });
  return { world, towns, depots, fobs, bridges };
}

for (const key of MAPS) {
  const def = JSON.parse(readFileSync(new URL(`../maps/${key}.json`, import.meta.url), "utf8"));
  const mirror = def.symmetry === "mirror";

  test(`${def.name} is laid out as its file draws it, and is the same for both sides`, { timeout: 300_000 }, async () => {
    const a = await layout(key, 3);
    const names = new Set((def.towns || []).flatMap((t) => t.names || [t.name]).concat((def.villages || []).flatMap((v) => v.names || [v.name])));
    assert.equal(a.towns.length, names.size, "a supply dump in every town and village the file names");
    assert.equal(a.depots.length, 2, "an HQ each");
    for (const [what, list] of [
      ["HQ", a.depots],
      ["starting FOB", a.fobs],
      ["bridge", a.bridges],
    ]) {
      const pts = list.map((s) => s.pos);
      for (const p of pts) assert.ok(hasTwin(pts, p, mirror), `the ${what} at ${p} has its twin on the other side`);
    }
    // (each town's and village's ground, where it's held from: its supply dump
    // stands on a verge or a corner of the square, wherever there was room)
    const places = a.world.key_points.filter((k) => k.kind === "town" || k.kind === "village").map((k) => k.pos);
    for (const p of places) assert.ok(hasTwin(places, p, mirror), `the place at ${p} has its twin on the other side`);
    assert.ok(a.bridges.length >= (def.rivers ? 2 : 0), "the river has its bridges");

    // another battle on it: the same place
    const b = await layout(key, 11);
    assert.deepEqual(
      b.towns.map((s) => s.pos),
      a.towns.map((s) => s.pos),
      "the same towns where they were",
    );
    assert.equal(b.world.structures, a.world.structures, "as much built on it");
  });
}
