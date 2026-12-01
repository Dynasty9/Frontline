// The middle of town (TownGen._terrace): along both main streets, from the
// crossroads to the side streets, the houses stand shoulder to shoulder on
// narrow plots, their fronts on the back of the pavement: shops for the most
// part, two and three storeys high, with a party wall between each and the
// next (blind: no window or door in it) and a passage through to the yards
// behind every few. The playground, the park, the car park, the allotments
// and the bombed site are further out, and the square is where it was.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { Game } from "./lib/game.mjs";

const S = 40; // between the town's parallel streets (TownGen.S)
const LANE = 2.2; // a main street's parking lane (TownGen.PARK_LANE)
const PAVEMENT = 4.8 + LANE; // the back of a main street's pavement, from its middle (TownGen.WALK)
const LOT_D = 14.5; // a lot's depth (TownGen.LOT_D)
const GROUND = 3.0; // a house's ground floor (BuildingStoreys.GROUND)
const STOREY = 2.8; // and each floor over it (BuildingStoreys.STOREY)

let game;
before(async () => {
  game = await Game.start();
});
after(async () => {
  if (game) assert.equal(await game.close(), 0, "the game's exit code");
});

// The houses (their floors) fronting the main streets' inner stretches:
// which street (its axis), which side of it, which way out from the
// crossroads (arm), how far along, the house's width along the street and
// how far its front stands from the street's middle.
function fronting(floors, town) {
  const out = [];
  for (const f of floors) {
    const dx = f.pos[0] - town[0];
    const dz = f.pos[1] - town[1];
    for (const [axis, along, across] of [
      ["x", dx, dz],
      ["z", dz, dx],
    ]) {
      // (a floor's own x runs along the street it fronts)
      const alongStreet = Math.abs(Math.sin(f.yaw)) < 0.1 ? axis === "x" : axis === "z";
      if (!alongStreet || Math.abs(along) > S || Math.abs(across) > PAVEMENT + LOT_D) continue;
      const front = Math.abs(across) - f.size[2] / 2;
      if (front < PAVEMENT - 0.5 || front > PAVEMENT + 1.0) continue;
      out.push({ f, axis, side: Math.sign(across), arm: Math.sign(along), along, w: f.size[0], front });
    }
  }
  return out;
}

test("the main streets through the middle of town are lined with terraces of shops, two and three storeys high", async () => {
  const report = [];
  // (FL_TOWN_SEEDS=1,2,3 looks over more towns than the one CI builds)
  const seeds = (process.env.FL_TOWN_SEEDS || "3").split(",").map(Number);
  for (const seed of seeds) {
    await game.load({ battle: true, seed, static: true });
    const world = await game.query("world");
    const town = world.key_points.find((k) => k.kind === "town").pos;
    const { counters } = await game.stats();
    const { structures: floors } = await game.query("structures", { kind: "floor" });
    const { structures: roofs } = await game.query("structures", { kind: "roof" });
    const { structures: walls } = await game.query("structures", { kind: "house_wall" });
    const { decor: square } = await game.query("decor", { kind: "pave" });
    const units = fronting(floors, town);

    // the square, still on a corner of the crossroads
    assert.equal(square.length, 1, "the square");
    const q = [Math.sign(square[0].pos[0] - town[0]), Math.sign(square[0].pos[1] - town[1])];
    for (const v of [square[0].pos[0] - town[0], square[0].pos[1] - town[1]]) {
      assert.ok(Math.abs(Math.abs(v) - (PAVEMENT + 10)) < 0.05, `the square fills the corner of the crossroads (${v.toFixed(2)})`);
    }

    // every frontage built up but where the square is, and most of each
    let built = 0;
    let room = 0;
    for (const axis of ["x", "z"]) {
      for (const side of [-1, 1]) {
        for (const arm of [-1, 1]) {
          const bySquare = axis === "x" ? side === q[1] && arm === q[0] : side === q[0] && arm === q[1];
          if (bySquare) continue;
          const row = units.filter((u) => u.axis === axis && u.side === side && u.arm === arm);
          const length = row.reduce((sum, u) => sum + u.w, 0);
          assert.ok(row.length >= 2, `houses front the main street along ${axis}, side ${side}, arm ${arm} (${row.length})`);
          built += length;
          room += S - PAVEMENT - 5; // (corner to side street, give or take)
        }
      }
    }
    assert.ok(built / room > 0.6, `the main streets near the middle are mostly built up (${((built / room) * 100).toFixed(0)}% of their length)`);
    assert.ok(counters.terrace_unit >= 16, `houses in the terraces (${counters.terrace_unit})`);

    // on the back of the pavement, shoulder to shoulder
    for (const u of units) {
      assert.ok(Math.abs(u.front - (PAVEMENT + 0.2)) < 0.05, `house ${u.f.id}'s front wall on the back of the pavement (its floor's edge ${u.front.toFixed(2)} m out)`);
    }
    let pairs = 0;
    let touching = 0;
    for (const axis of ["x", "z"]) {
      for (const side of [-1, 1]) {
        const row = units.filter((u) => u.axis === axis && u.side === side).sort((a, b) => a.along - b.along);
        for (let i = 1; i < row.length; i++) {
          const gap = row[i].along - row[i].w / 2 - (row[i - 1].along + row[i - 1].w / 2);
          assert.ok(gap > -0.05, `houses ${row[i - 1].f.id} and ${row[i].f.id} don't overlap (${gap.toFixed(2)} m)`);
          pairs++;
          if (gap < 0.05) touching++;
        }
      }
    }
    assert.ok(touching / pairs > 0.5, `most share a party wall with the next (${touching} of ${pairs})`);
    assert.ok(touching < pairs, "with passages and corners between some");
    assert.ok(counters.terrace_alley >= 1, `passages through to the yards (${counters.terrace_alley})`);

    // a party wall is blind: no window or door in the wall between two
    for (const axis of ["x", "z"]) {
      for (const side of [-1, 1]) {
        const row = units.filter((u) => u.axis === axis && u.side === side).sort((a, b) => a.along - b.along);
        for (let i = 1; i < row.length; i++) {
          const line = row[i].along - row[i].w / 2;
          if (Math.abs(line - (row[i - 1].along + row[i - 1].w / 2)) > 0.05) continue;
          const at = (w) => {
            const dx = w.pos[0] - town[0];
            const dz = w.pos[1] - town[1];
            return axis === "x" ? [dx, dz] : [dz, dx];
          };
          const open = walls.filter((w) => {
            const [along, across] = at(w);
            return Math.abs(along - line) < 0.05 && Math.sign(across) === side && Math.abs(across) > PAVEMENT && Math.abs(across) < PAVEMENT + 12 && w.variant !== 0;
          });
          assert.equal(open.length, 0, `the party wall between houses ${row[i - 1].f.id} and ${row[i].f.id} is blind`);
        }
      }
    }

    // mostly shops, mostly two and three storeys
    const standing = units.filter((u) => u.f.variant !== 1);
    const shops = standing.filter((u) => u.f.variant === 3);
    assert.ok(shops.length / standing.length > 0.6, `mostly shops (${shops.length} of ${standing.length})`);
    const heights = standing.map((u) => roofs.find((r) => Math.hypot(r.pos[0] - u.f.pos[0], r.pos[1] - u.f.pos[1]) < 0.05)).filter((r) => r);
    for (const r of heights) {
      const floorsUp = (r.size[1] - GROUND) / STOREY;
      assert.ok(Math.abs(floorsUp - Math.round(floorsUp)) < 0.01 && floorsUp <= 2, `roof ${r.id} on a ground floor and up to two storeys (eaves ${r.size[1]})`);
    }
    const tall = heights.filter((r) => r.size[1] > GROUND + 0.5);
    assert.ok(tall.length / heights.length > 0.75, `most of them over two or three floors (${tall.length} of ${heights.length})`);
    assert.ok(
      heights.some((r) => r.size[1] > GROUND + STOREY + 0.5),
      "some over three",
    );
    // every one with its door on the street
    for (const u of standing) {
      const door = walls.find((w) => w.variant === 2 && Math.hypot(w.pos[0] - u.f.pos[0], w.pos[1] - u.f.pos[1]) < u.f.size[0] / 2 + u.f.size[2] / 2 + 0.3);
      assert.ok(door, `house ${u.f.id} has a door`);
    }

    // the outskirts' lots, not here
    for (const kind of ["garden", "soft", "lot_pave", "yard"]) {
      const { decor } = await game.query("decor", { kind });
      const near = decor.filter((d) => {
        const dx = Math.abs(d.pos[0] - town[0]);
        const dz = Math.abs(d.pos[1] - town[1]);
        return (dx < S - 6 && dz > PAVEMENT && dz < PAVEMENT + LOT_D - 2) || (dz < S - 6 && dx > PAVEMENT && dx < PAVEMENT + LOT_D - 2);
      });
      assert.equal(near.length, 0, `no ${kind} on the main streets' frontage near the middle (${near.map((d) => d.pos.join(",")).join(" ")})`);
    }
    report.push(`seed ${seed}: ${counters.terrace_unit} houses, ${((built / room) * 100).toFixed(0)}% built up, ${touching}/${pairs} touching, ${shops.length}/${standing.length} shops, ${tall.length}/${heights.length} tall`);
  }
  console.log(report.join("\n"));
});
