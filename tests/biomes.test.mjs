// The country a battle is fought over (Biomes, the menu's Country): the same
// seed laid out in each, and what makes each one itself. A fen is level,
// full of meres and bog; the steppe rolls, nearly treeless; a pine forest is
// woods, most of them pines; the desert has no river and no mud. The valley
// is the map every battle had before.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { Game } from "./lib/game.mjs";

let game;
const land = {};
before(async () => {
  game = await Game.start();
  for (const biome of ["valley", "marsh", "steppe", "forest", "desert"]) {
    await game.load({ battle: true, seed: 3, biome });
    land[biome] = await game.query("land");
  }
});
after(async () => {
  if (game) assert.equal(await game.close(), 0, "the game's exit code");
});

test("each battle is fought in the country it was set in", () => {
  for (const biome of Object.keys(land)) assert.equal(land[biome].biome, biome);
});

test("the valley is laid out as it always was", () => {
  const v = land.valley;
  assert.equal(v.bog, 0, "no bog in the valley");
  assert.equal(v.lowland, false, "mountains round it");
  assert.ok(v.peak > 20, `hills in the valley (peak ${v.peak} m)`);
  assert.ok(v.mud > 0, "its muddy patches");
});

test("a fen is level, wet and boggy", () => {
  const m = land.marsh;
  assert.ok(m.peak < 6, `a fen is level (peak ${m.peak} m)`);
  assert.ok(m.ponds >= land.valley.ponds + 3, `meres (${m.ponds} ponds)`);
  assert.ok(m.bog > 15000, `wide bogs (${m.bog} m²)`);
  assert.equal(m.lowland, true, "lowland round it");
});

test("the steppe rolls and is nearly treeless", () => {
  const s = land.steppe;
  assert.ok(s.peak < land.valley.peak, `lower hills than the valley (${s.peak} m)`);
  assert.ok(s.trees < land.valley.trees * 0.5, `few trees (${s.trees}, the valley ${land.valley.trees})`);
  assert.equal(s.lowland, true);
});

test("a pine forest is woods, most of them pines", () => {
  const f = land.forest;
  assert.ok(f.trees > land.valley.trees * 2, `woods everywhere (${f.trees}, the valley ${land.valley.trees})`);
  assert.ok(f.pines > f.trees * 0.6, `mostly pines (${f.pines} of ${f.trees})`);
});

test("the desert has no river, no mud and no woods", () => {
  const d = land.desert;
  assert.equal(d.rivers, 0, "no river");
  assert.equal(d.mud, 0, "no mud");
  assert.ok(d.trees < land.valley.trees * 0.25, `few trees, only in the town and its yards (${d.trees}, the valley ${land.valley.trees})`);
  assert.equal(d.lowland, true);
});

test("what each country holds (for the log)", () => {
  console.log(JSON.stringify(land));
});
