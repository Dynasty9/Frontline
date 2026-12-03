// The main streets' parking lanes (TownGen.PARK_LANE, TownGen.kerbside): a
// battle's town has its two main streets a parking lane wider each side than
// the side streets, marked off from the traffic lanes by a solid line; runs of
// bays are marked out down them wherever a car may stand, a car in about half,
// each run with its P sign, kerb build-outs with street trees at their ends,
// and no car is parked in the street anywhere else. The runs keep out of the
// junctions' mouths, and both traffic lanes stay open past them. The junctions
// and crossings are marked (TownGen.crossings): stop lines, and dropped kerbs
// with tactile paving at the zebras.

import { test, before, after } from "node:test";
import assert from "node:assert/strict";
import { Game } from "./lib/game.mjs";

const S = 40; // between the town's parallel streets (TownGen.S)
const REACH = 56; // how far its main streets run from the middle (TownGen.REACH)
const CURB = 2.9; // a side street's kerb, and the edge of a main street's traffic lanes, from its middle (TownGen.CURB)
const LANE = 2.2; // a main street's parking lane (TownGen.PARK_LANE)
const PARK_OUT = CURB + LANE / 2; // a parked car's middle from the middle of its street (TownGen.PARK_OUT)
const BAY = 5.8; // a bay's length along the kerb (TownGen.BAY_L)
const CAR = 4.2; // a car's length
const BUILD_DEPTH = LANE - 0.25; // a kerb build-out across the parking lane (TownGen._buildouts)
const ZEBRA = 7.0 + LANE; // the zebras round the crossroads, from its middle

let game;
before(async () => {
  game = await Game.start();
});
after(async () => {
  if (game) assert.equal(await game.close(), 0, "the game's exit code");
});

// Things standing in the town's streets, up to `reach` from the middle of
// one: which street (its axis and the line it runs along), where along it,
// which side of it, how far out, and how they're turned against it. (Its
// streets run along x and z, every S from the middle.) A car's yaw points its
// nose (its -z) along its street; decor's, its +x.
function inStreet(things, town, isDecor, reach) {
  const out = [];
  for (const it of things) {
    const dx = it.pos[0] - town[0];
    const dz = it.pos[1] - town[1];
    if (Math.abs(dx) > REACH || Math.abs(dz) > REACH) continue;
    let best = null;
    for (const [axis, across, along] of [
      ["x", dz, dx],
      ["z", dx, dz],
    ]) {
      const line = Math.round(across / S) * S;
      const off = across - line;
      const street = (axis === "x") !== isDecor ? Math.PI / 2 : 0;
      const turn = Math.abs(((((it.yaw - street + Math.PI / 2) % Math.PI) + Math.PI) % Math.PI) - Math.PI / 2);
      if (Math.abs(off) < reach && Math.abs(line) <= S && turn < 0.6 && (!best || Math.abs(off) < best.off)) {
        best = { id: it.id, axis, line, along, side: Math.sign(off), off: Math.abs(off), turn };
      }
    }
    if (best) out.push(best);
  }
  return out;
}

test("the main streets have parking lanes, bays down them half taken between build-outs, and no car parks anywhere else in the street", async () => {
  await game.load({ battle: true, seed: 3, static: true });
  const world = await game.query("world");
  const town = world.key_points.find((k) => k.kind === "town").pos;
  const { counters } = await game.stats();
  const { structures } = await game.query("structures", { kind: "car" });
  const { decor: bayDecor } = await game.query("decor", { kind: "bays" });
  const { decor: lineDecor } = await game.query("decor", { kind: "lane_edge" });
  const { decor: kerbDecor } = await game.query("decor", { kind: "curb" });
  const { decor: wide } = await game.query("decor", { kind: "street_wide" });
  const { decor: buildDecor } = await game.query("decor", { kind: "buildout" });
  const { decor: signDecor } = await game.query("decor", { kind: "sign_park" });
  const { structures: trees } = await game.query("structures", { kind: "tree" });
  const reach = CURB + LANE;
  const parked = inStreet(structures, town, false, reach);
  const bays = inStreet(bayDecor, town, true, reach);
  const lines = inStreet(lineDecor, town, true, reach);
  const kerbs = inStreet(kerbDecor, town, true, reach + 0.5);

  // the street plan: the main streets (through the middle) a parking lane wider each side
  assert.equal(wide.length, 2, "both main streets are drawn wide");
  assert.ok(kerbs.length > 8, `the kerbs (${kerbs.length})`);
  for (const k of kerbs) {
    const want = (k.line === 0 ? reach : CURB) + 0.09;
    assert.ok(Math.abs(k.off - want) < 0.05, `the kerb along ${k.axis} ${k.line} stands ${want.toFixed(2)} m out (${k.off.toFixed(2)})`);
  }
  for (const axis of ["x", "z"]) {
    for (const side of [-1, 1]) {
      assert.ok(
        lines.some((l) => l.axis === axis && l.line === 0 && l.side === side),
        `a line marks off the parking lane down side ${side} of the main street along ${axis}`,
      );
    }
  }
  for (const l of lines) {
    assert.ok(l.line === 0, `lane lines only on the main streets (${l.axis} ${l.line})`); // (=== since a line just short of 0 is -0)
    assert.ok(Math.abs(l.off - (CURB + 0.06)) < 0.05, `between the traffic and the parking lane (${l.off.toFixed(2)} m out)`);
  }

  // the bays, and the cars in them
  assert.equal(bays.length, counters.parking_bay, "every bay is marked out in one of the town's streets");
  assert.ok(bays.length >= 12, `bays down the parking lanes (${bays.length})`);
  assert.ok(counters.kerb_car >= 2, `cars in some of them (${counters.kerb_car})`);
  assert.ok(counters.kerb_car < bays.length, `but not in all of them (${counters.kerb_car} cars, ${bays.length} bays)`);
  assert.equal(parked.length, counters.kerb_car, "no car is parked in the street but in a bay");
  for (const b of bays) {
    assert.ok(b.line === 0, `bay ${b.along.toFixed(1)} is on a main street (${b.axis} ${b.line})`);
    assert.ok(Math.abs(b.off - PARK_OUT) < 0.05, `the bays are marked out in the parking lane (${b.off.toFixed(2)} m out)`);
    assert.ok(Math.abs(b.along) > BAY * 0.5 + 8.0, `the bays keep out of the crossroads' mouth (${b.along.toFixed(1)} m from it)`);
  }
  for (const c of parked) {
    const bay = bays.find((b) => b.axis === c.axis && b.line === c.line && b.side === c.side && Math.abs(b.along - c.along) < (BAY - CAR) * 0.5 + 0.05);
    assert.ok(bay, `car ${c.id} stands in a bay (${c.axis} ${c.line} ${c.along.toFixed(1)})`);
    assert.ok(c.turn < 0.05, `car ${c.id} lies straight in it (turned ${c.turn.toFixed(2)})`);
    assert.ok(Math.abs(c.off - PARK_OUT) < 0.05, `car ${c.id} is out of the traffic lanes (${c.off.toFixed(2)} m out)`);
  }

  // each run's P sign on the pavement just behind the kerb
  const signs = inStreet(signDecor, town, false, reach + 1.0);
  assert.equal(signs.length, signDecor.length, "every P sign stands by a main street");
  assert.ok(signs.length >= 4, `the runs have their signs (${signs.length})`);
  for (const sg of signs) {
    assert.ok(sg.line === 0 && sg.off > reach + 0.2 && sg.off < reach + 0.8, `P sign by ${sg.axis} ${sg.along.toFixed(1)} on the pavement (${sg.off.toFixed(2)} m out)`);
  }

  // the build-outs across the parking lane, clear of the bays, a street tree in most
  const outs = inStreet(buildDecor, town, true, reach);
  assert.equal(outs.length, counters.kerb_buildout, "every build-out is in a main street");
  assert.ok(outs.length >= 2, `build-outs at the ends of runs (${outs.length})`);
  for (const o of outs) {
    assert.ok(o.line === 0 && Math.abs(o.off - (reach - BUILD_DEPTH / 2)) < 0.05, `build-out at ${o.axis} ${o.along.toFixed(1)} fills the parking lane (${o.off.toFixed(2)} m out)`);
    assert.ok(!bays.some((b) => b.axis === o.axis && b.side === o.side && Math.abs(b.along - o.along) < BAY / 2 + 1.3 - 0.05), `build-out at ${o.axis} ${o.along.toFixed(1)} keeps off the bays`);
  }
  const streetTrees = trees.filter((t) => {
    const dx = Math.abs(t.pos[0] - town[0]);
    const dz = Math.abs(t.pos[1] - town[1]);
    return (dx < reach && dz < REACH) || (dz < reach && dx < REACH);
  });
  assert.equal(streetTrees.length, counters.street_tree, "the only trees in the main streets are the street trees");
  assert.ok(streetTrees.length >= 1, `street trees (${streetTrees.length})`);
  for (const t of streetTrees) {
    assert.ok(buildDecor.some((o) => Math.hypot(o.pos[0] - t.pos[0], o.pos[1] - t.pos[1]) < 0.05), `tree ${t.id} stands in a build-out`);
  }
});

test("the junctions and crossings are marked: stop lines, and dropped kerbs with tactile paving at the zebras", async () => {
  await game.load({ battle: true, seed: 3, static: true });
  const world = await game.query("world");
  const town = world.key_points.find((k) => k.kind === "town").pos;
  const { decor: stops } = await game.query("decor", { kind: "stop_line" });
  const { decor: signs } = await game.query("decor", { kind: "sign_stop" });
  const { decor: pads } = await game.query("decor", { kind: "tactile" });
  const { decor: dropped } = await game.query("decor", { kind: "curb_crossing" });
  const near = (a, b, r) => Math.hypot(a.pos[0] - b.pos[0], a.pos[1] - b.pos[1]) < r;

  // a stop line by every STOP sign, across its lane, and one before each zebra at the lights
  assert.equal(stops.length, signs.length + 4, `stop lines (${stops.length}) for ${signs.length} STOP signs and the four approaches to the lights`);
  for (const sg of signs) {
    assert.ok(stops.some((st) => near(st, sg, 4.0)), `a stop line by the STOP sign at ${sg.pos.map((v) => v.toFixed(1))}`);
  }
  const atLights = stops.filter((st) => Math.hypot(st.pos[0] - town[0], st.pos[1] - town[1]) < ZEBRA + 4.0);
  assert.equal(atLights.length, 4, "one stop line on each approach to the lights");
  for (const st of atLights) {
    const along = Math.max(Math.abs(st.pos[0] - town[0]), Math.abs(st.pos[1] - town[1]));
    const across = Math.min(Math.abs(st.pos[0] - town[0]), Math.abs(st.pos[1] - town[1]));
    assert.ok(Math.abs(along - (ZEBRA + 2.8)) < 0.05, `short of the zebra (${along.toFixed(2)} m from the middle)`);
    assert.ok(Math.abs(across - CURB / 2) < 0.05, `across the traffic lane coming in (${across.toFixed(2)} m out)`);
  }

  // at each end of each zebra, the kerb dropped and the tactile pad behind it
  assert.equal(pads.length, 8, "a tactile pad at each end of the four zebras");
  for (const p of pads) {
    const along = Math.max(Math.abs(p.pos[0] - town[0]), Math.abs(p.pos[1] - town[1]));
    const across = Math.min(Math.abs(p.pos[0] - town[0]), Math.abs(p.pos[1] - town[1]));
    assert.ok(Math.abs(along - ZEBRA) < 0.05 && Math.abs(across - (CURB + LANE + 0.58)) < 0.05, `pad at ${p.pos.map((v) => v.toFixed(1))} behind the zebra's kerb`);
    assert.ok(dropped.some((k) => near(k, p, 1.0)), `the kerb is dropped at the zebra by ${p.pos.map((v) => v.toFixed(1))}`);
  }
});
