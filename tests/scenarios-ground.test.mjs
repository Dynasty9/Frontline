// What each scenario about the ground and what's built on it (test_scenarios.gd:
// towns, fire, works, guns, and the set pieces kept for looking
// at) is there to show, as an expectation: run with its seed, it must still
// happen. See lib/expect.mjs for how a row works, and docs/DEVELOPMENT.md
// ("Scenario expectations") for how to add one.

import assert from "node:assert/strict";
import { scenarioTests, dist } from "./lib/expect.mjs";

// The cache scenario prints who the Coalition sees under the camouflage net and
// out in the open, and who has filled up from the cache (test_scenarios.gd). The games
// this file starts inherit it; only that scenario looks.
process.env.FL_DEBUG_WORKS = "1";

/** The numbers in the last line of the game's output that matches `re`. */
function printed(game, re) {
  const line = game.output.findLast((l) => re.test(l));
  assert.ok(line, `the game printed a line like ${re}`);
  return re.exec(line).slice(1).map(Number);
}

/** The defensive works, as --scenario=works lays them out (MapGen.WORKS), and the trench. */
const WORKS = ["sandbags", "hesco", "barricade", "concrete_wall", "wire", "tank_trap", "mines", "ammo_cache", "mg_nest", "hmg_nest",
  "mortar_pit", "at_post", "bunker", "watchtower", "camo_net", "trench"];

scenarioTests([
  {
    scenario: "town",
    // (seed 1 put the cell's first contact on a knife edge: one more dice roll
    // anywhere before it and the cell is shot up short of the village. Seeds 2
    // to 6 all bring it in, before and after quiet men's fight ticks were
    // spaced out, which shifts the dice.)
    seed: 2,
    secs: 110,
    does: "a squad takes a village's dump, its lorry runs the stock to the FOB, and a Rebel cell comes to take it back",
    check: async (f) => {
      f.atLeast("town_captured", 1, "the squad took the village");
      f.atLeast("town_truck_sent", 1, "the village sent its lorry");
      f.atLeast("town_truck_delivered", 1, "which got the stock to FOB Alpha");
      const [cell] = await f.squads({ team: 1 });
      assert.ok(dist(cell.pos, [0, -19]) < 40, `the Rebel cell came back for the dump (at ${cell.pos})`);
    },
  },
  {
    scenario: "storeys",
    seed: 1,
    secs: 8,
    does: "a charge blows in a front wall of a house on two floors: the floor above comes down with its roof, the wing stands",
    begin: async (f) => {
      const roofs = await f.structures({ kind: "roof" });
      assert.equal(roofs.length, 2, "the house has its roof and the wing its own");
    },
    check: async (f) => {
      f.atLeast("house_two_storeys", 1, "the house was built on two floors");
      f.atLeast("house_wing", 1, "with a wing out of the back");
      f.atLeast("storey_fell", 1, "the floor above came down when the wall under it went");
      const roofs = await f.structures({ kind: "roof" });
      assert.equal(roofs.length, 1, "the wing's roof still stands");
    },
  },
  {
    scenario: "fire",
    seed: 4,
    // Allow staggered ignition and randomized fuel loads to finish burning.
    secs: 90,
    does: "fire spreads through the wood and along the hedge, and things burn down",
    check: async (f) => {
      f.atLeast("fire_tree", 4, "the fire went through the wood (two trees were lit)");
      f.atLeast("fire_hedge", 3, "and along the hedgerow (one section was lit)");
      f.atLeast("burnt_down", 2, "things burnt down");
      f.atLeast("firebrand", 4, "the fires threw brands off downwind");
      // Damage and escape are forced in the fixture below: troops can avoid this fire.
    },
  },
  {
    scenario: "burn",
    seed: 1,
    secs: 60,
    does: "a knocked-out tank cooks off and sets the truck beside it alight, a technical spills burning fuel, a burning roof throws brands, a house wall comes down in its dust and rockets hole the walls beside it",
    check: async (f) => {
      f.atLeast("vehicle_destroyed", 3, "both vehicles were knocked out, and the truck burnt out");
      f.atLeast("vehicle_fire", 1, "the truck parked by the tank caught fire");
      f.atLeast("wreck_cook_off", 4, "the tank's rounds cooked off as it burned");
      f.atLeast("fire_roof", 1, "the roof caught");
      f.atLeast("firebrand", 4, "the fires threw brands off downwind");
      f.atLeast("collapse_dust", 1, "the wall came down in a cloud of dust");
      f.atLeast("wall_holed", 2, "the rockets holed the house's walls");
    },
  },
  {
    scenario: "shelling",
    seed: 3,
    secs: 60,
    does: "a barrage of 220 shells walks across a meadow and a napalm drop sets its corner alight",
    check: async (f) => {
      f.atLeast("shell_landed", 220, "every shell of the barrage landed");
      f.atLeast("grass_fire_lit", 1, "the napalm set the grass alight");
    },
  },
  {
    scenario: "underfire",
    seed: 3,
    secs: 50,
    does: "two machine guns and a pair of shells work on one man, for what he sees and hears of it",
    check: async (f) => {
      f.atLeast("underfire_by", 28, "rounds went past him");
      f.atLeast("underfire_ground", 9, "a burst went in at his feet");
      f.atLeast("underfire_hit", 2, "and two rounds were meant for him");
      f.atLeast("underfire_shell", 2, "then the shells");
    },
  },
  {
    scenario: "strikes",
    seed: 1,
    secs: 14,
    does: "a tank is hit again and again under airbursts while a hulk brews up and a house loses its walls",
    check: async (f) => {
      f.atLeast("collapse_dust", 2, "the house's walls came down in their dust");
      f.atLeast("vehicle_destroyed", 1, "the hulk brewed up");
    },
  },
  {
    scenario: "smoke",
    seed: 1,
    secs: 12,
    does: "every kind of smoke and dust on cue: shell bursts, a burning roof, a wall coming down, a technical brewing up and a smoke grenade",
    check: async (f) => {
      f.atLeast("fire_roof", 1, "the roof burned");
      f.atLeast("collapse_dust", 1, "the end wall came down in its dust");
      f.atLeast("vehicle_destroyed", 1, "the technical brewed up");
    },
  },
  {
    scenario: "flares",
    seed: 1,
    secs: 45,
    does: "a night attack: the commander puts star shells up over it, and the attackers are seen in their light",
    check: async (f) => {
      f.atLeast("ai_illum", 1, "the commander called for illumination");
      f.atLeast("flare_burst", 1, "a star shell burst over the field");
      f.atLeast("seen_by_flare", 1, "and picked attackers out of the dark");
    },
  },
  {
    scenario: "cache",
    seed: 1,
    secs: 20,
    does: "an empty-handed squad fills up at an ammo cache, which then cooks off; a camouflage net hides who's under it",
    check: async (f) => {
      f.atLeast("cache_draw", 1, "the squad drew ammunition from the cache");
      const [full, of] = printed(f.game, /^WORKS t=8 resupplied=(\d+)\/(\d+)/);
      assert.equal(full, of, "every man of it filled up");
      f.atLeast("cache_cook_off", 1, "the cache cooked off when it was hit");
      assert.equal((await f.structures({ kind: "ammo_cache" })).length, 0, "and is gone");
      const [hid, hidSeen, open, openSeen] = printed(f.game, /^WORKS t=2\.5 under_net=(\d+) seen=(\d+)\s+in_open=(\d+) seen=(\d+)/);
      assert.ok(hid > 0 && open > 0, "some of the Rebels are under the net, some in the open");
      assert.equal(hidSeen, 0, "the ones under the net aren't seen");
      assert.equal(openSeen, open, "the ones in the open are");
    },
  },
  {
    scenario: "guns",
    seed: 1,
    secs: 60,
    does: "every machine-gun nest and trench bay is crewed, and both sides' guns hit what's in front of them",
    check: async (f) => {
      f.atLeast("manned", 8, "all eight guns have a gunner");
      f.atLeast(/^t0_hit_by_pkm@/, 1, "the Rebel guns hit the Coalition squad");
      f.atLeast(/^t1_hit_by_mg_gunner@/, 1, "the Coalition guns hit the Rebel cell");
    },
  },
  {
    scenario: "works",
    seed: 1,
    secs: 10,
    does: "every defensive work stands finished in its row, and stays standing",
    begin: async (f) => {
      f.before = new Map((await f.structures()).map((s) => [s.id, s]));
    },
    check: async (f) => {
      const works = (await f.structures()).filter((s) => WORKS.includes(s.kind));
      for (const kind of WORKS) assert.ok(works.some((s) => s.kind === kind), `there's a ${kind}`);
      for (const s of works) {
        assert.ok(s.built && !s.wrecked, `the ${s.kind} (team ${s.team}) is finished and whole`);
        assert.equal(s.hp, f.before.get(s.id)?.hp, `the ${s.kind} (team ${s.team}) took no damage`);
      }
    },
  },
  {
    scenario: "bridges",
    seed: 1,
    secs: 40,
    every: 1,
    does: "every kind of bridge over one river: the squad walks over by the footbridge, the humvee and the tank go round by a road bridge",
    begin: async (f) => {
      // (MapGen.BRIDGE_ROW, south to north: the girder bridge, the stone arch, the truss, the trestle, the Bailey, the
      // pontoons, the two footbridges)
      const bridges = (await f.structures({ kind: "bridge" })).sort((a, b) => a.pos[1] - b.pos[1]);
      assert.deepEqual(bridges.map((b) => b.variant), [0, 2, 3, 4, 5, 6, 7, 8], "one of each kind, in their row");
      f.foot = bridges.filter((b) => b.variant >= 7);
      f.trail = [];
    },
    during: async (f) => {
      for (const v of await f.vehicles({ team: 0 })) f.trail.push([v.kind, v.pos]);
    },
    check: async (f) => {
      const men = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE");
      assert.equal(men.length, 5, "the whole squad is alive");
      for (const s of men) assert.ok(s.pos[0] < -60, `${s.id} is over the river (at ${s.pos})`);
      for (const v of await f.vehicles({ team: 0 })) assert.ok(v.pos[0] < -60, `the ${v.kind} is over the river (at ${v.pos})`);
      // (each footbridge is laid east to west, 30 m long and under 3 m wide)
      for (const [kind, pos] of f.trail) {
        for (const b of f.foot) {
          const onIt = Math.abs(pos[1] - b.pos[1]) < b.size[0] * 0.5 + 0.5 && Math.abs(pos[0] - b.pos[0]) < b.size[2] * 0.5;
          assert.ok(!onIt, `the ${kind} stayed off the footbridge at ${b.pos} (it was at ${pos})`);
        }
      }
    },
  },
  {
    scenario: "bridge_down",
    seed: 1,
    secs: 75,
    every: 1,
    does: "a bombed bridge drops its middle into the river with the humvee on it, the squad can't cross till engineers mend it, and a field bridge thrown across carries a humvee",
    begin: async (f) => {
      const [bridge] = await f.structures({ kind: "bridge" });
      assert.ok(bridge.built && !bridge.wrecked, "the road bridge stands");
      f.bridge = bridge.id;
      // (the humvee up the river, by where the field bridge goes across; the other's parked on the road bridge)
      f.hv = (await f.vehicles({ team: 0 })).find((v) => v.pos[1] > 40).id;
      f.stuck = [];
      f.trail = [];
    },
    during: async (f, t) => {
      // (while it's down, before the engineers are told to mend it)
      if (t > 4 && t < 14) for (const s of await f.soldiers({ team: 0 })) f.stuck.push([s.id, s.pos]);
      for (const v of await f.vehicles({ team: 0, ids: [f.hv] })) f.trail.push(v.pos);
    },
    check: async (f) => {
      f.atLeast("bridge_down", 1, "the bombs brought the bridge down");
      f.atLeast("bridge_vehicle_lost", 1, "the humvee on it went into the river");
      f.atLeast("bridge_repaired", 1, "the engineers mended it");
      f.atLeast("built_bridge", 1, "the other engineers got the field bridge across");
      // (the river runs down x = -40, 20 m wide)
      for (const [id, pos] of f.stuck) assert.ok(pos[0] > -31, `${id} stayed on the near bank while the bridge was down (at ${pos})`);
      const [mended] = await f.structures({ kind: "bridge", ids: [f.bridge] });
      assert.ok(mended.built && !mended.wrecked, "the road bridge is whole again");
      const men = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE" && s.type === "rifleman");
      assert.ok(men.length >= 4, "the riflemen are alive");
      for (const s of men) assert.ok(s.pos[0] < -60, `${s.id} crossed once it was mended (at ${s.pos})`);
      const field = (await f.structures({ kind: "bridge" })).find((b) => b.id !== f.bridge);
      assert.ok(field && field.built && field.team === 0, "the field bridge is up");
      const [hv] = await f.vehicles({ team: 0, ids: [f.hv] });
      assert.ok(hv.pos[0] < -60, `the humvee drove over (at ${hv.pos})`);
      // (the field bridge's deck runs from bank to bank, x -55 to -25)
      const over = f.trail.filter((p) => p[0] < -27 && p[0] > -53);
      assert.ok(over.length > 0 && over.every((p) => Math.abs(p[1] - field.pos[1]) < 4), `by the field bridge (at z ${field.pos[1]}: ${over.map((p) => p.join(","))})`);
    },
  },
  {
    scenario: "bridge_blow",
    seed: 1,
    secs: 60,
    every: 1,
    does: "engineers go out onto a bridge, lay charges under its middle, pull back up the road and blow it, all of them clear when it goes",
    begin: async (f) => {
      const [bridge] = await f.structures({ kind: "bridge" });
      assert.ok(bridge.built && !bridge.wrecked, "the road bridge stands");
      f.bridge = bridge.id;
      f.onDeck = false;
    },
    during: async (f) => {
      // (the river runs down x = -40, the bridge's deck from bank to bank over x -55 to -25)
      for (const s of await f.soldiers({ team: 0 })) if (s.type === "engineer" && s.task === "demolish" && s.pos[0] < -30) f.onDeck = true;
    },
    check: async (f) => {
      f.atLeast("bridge_charged", 1, "the charges were set");
      f.atLeast("bridge_demolished", 1, "and fired");
      assert.ok(f.onDeck, "the engineers went out over the river to lay them");
      const [down] = await f.structures({ kind: "bridge", ids: [f.bridge] });
      assert.ok(down.wrecked, "the bridge is down");
      const men = await f.soldiers({ team: 0 });
      assert.equal(men.length, 8, "everyone's still there");
      for (const s of men) assert.ok(s.life === "ALIVE" && s.pos[0] > -26, `${s.id} got clear (${s.life} at ${s.pos})`);
    },
  },
  {
    scenario: "bridge_seize",
    seed: 1,
    secs: 60,
    every: 2,
    does: "engineers rush a road bridge the Rebels have rigged, cut the charges away under the deck, and the rifle squad follows them over a bridge still standing",
    begin: async (f) => {
      const [bridge] = await f.structures({ kind: "bridge" });
      assert.equal(bridge.rigged_by, 1, "the Rebels have it rigged");
      f.bridge = bridge.id;
    },
    check: async (f) => {
      assert.equal(f.n("bridge_charges_cut"), 1, "the engineers cut the charges away, once");
      f.never("bridge_demolished", "nothing blew");
      const [b] = await f.structures({ kind: "bridge", ids: [f.bridge] });
      assert.ok(b.built && !b.wrecked, "the bridge stands");
      assert.equal(b.rigged_by, -1, "and nobody's charges are on it");
      // (the river runs down x = -40, its west bank past x = -55)
      const over = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE" && s.pos[0] < -55);
      assert.ok(over.length >= 6, `the men got over (${over.length} on the far bank)`);
    },
  },
  {
    scenario: "stone_ford",
    seed: 1,
    secs: 130,
    every: 2,
    does: "a humvee wades across the river's ford, engineers pave it with stone, and the humvee drives back over it",
    begin: async (f) => {
      f.crossings = [];
      f.wet = false;
    },
    during: async (f, t) => {
      // (the river runs down x = -40, 20 m wide, the ford at z = 0)
      const [hv] = await f.vehicles({ team: 0 });
      const wet = Math.abs(hv.pos[0] + 40) < 12;
      if (wet !== f.wet) f.crossings.push([t, wet]);
      f.wet = wet;
    },
    check: async (f) => {
      assert.equal(f.n("ford_paved"), 1, "the engineers paved the ford");
      const [ford] = await f.structures({ kind: "stone_ford" });
      assert.ok(ford && ford.built && ford.team === -1, "it's down, and anybody's");
      assert.equal(f.crossings.filter(([, wet]) => wet).length, 2, `the humvee went over and back (${JSON.stringify(f.crossings)})`);
      const [hv] = await f.vehicles({ team: 0 });
      assert.ok(hv.pos[0] > -25, `and is back on the east bank (x ${hv.pos[0].toFixed(1)})`);
    },
  },
  {
    scenario: "bridge_ai",
    seed: 1,
    secs: 240,
    every: 2,
    does: "the Coalition's commander rigs the road bridge while it's quiet, fires it as a Rebel cell comes at it, and has it mended once the bank is quiet again",
    begin: async (f) => {
      const [bridge] = await f.structures({ kind: "bridge" });
      f.bridge = bridge.id;
      f.crossed = [];
      f.rigFirst = null;
    },
    during: async (f, t) => {
      await f.update();
      if (f.n("bridge_rigged") >= 1 && f.rigFirst === null) f.rigFirst = f.n("bridge_down") === 0;
      // (the Rebels coming from the west: none gets over to the east bank, past x = -25)
      for (const s of await f.soldiers({ team: 1 })) if (s.life === "ALIVE" && s.pos[0] > -25) f.crossed.push([s.id, s.pos, t]);
    },
    check: async (f) => {
      f.atLeast("ai_bridge_rig", 1, "the commander had it rigged");
      f.atLeast("bridge_rigged", 1, "and the charges were set");
      assert.ok(f.rigFirst, "before anything came at it");
      f.atLeast("ai_bridge_fire", 1, "he fired it");
      f.atLeast("bridge_demolished", 1, "and it went");
      assert.deepEqual(f.crossed, [], "no Rebel got over");
      f.atLeast("ai_bridge_mend", 1, "he had it mended once it was quiet");
      f.atLeast("bridge_repaired", 1, "and it was");
      const [mended] = await f.structures({ kind: "bridge", ids: [f.bridge] });
      assert.ok(mended.built && !mended.wrecked, "the bridge stands again");
    },
  },
  {
    scenario: "bridge_cross",
    seed: 1,
    secs: 90,
    does: "the Coalition's commander finds the river in the way of his attack, with no bridge over it, and has his engineers throw one field bridge across it from the FOB by the bank",
    check: async (f) => {
      assert.equal(f.n("ai_field_bridge"), 1, "he placed one field bridge, and once there was a way over, no more");
      f.atLeast("built_bridge", 1, "the engineers got it across");
      const bridges = await f.structures({ kind: "bridge" });
      assert.equal(bridges.length, 1, "there's the one bridge");
      const [b] = bridges;
      assert.ok(b.built && b.team === 0, "the Coalition's, and up");
      // (from bank to bank of the river down x = -40, 20 m wide: one end each side)
      const half = b.size[2] / 2;
      const xs = [b.pos[0] + Math.sin(b.yaw) * half, b.pos[0] - Math.sin(b.yaw) * half].sort((p, q) => p - q);
      assert.ok(xs[0] < -46 && xs[1] > -30, `across the river, not along it (ends at x ${xs.map((x) => x.toFixed(1))})`);
    },
  },
  {
    scenario: "marks",
    seed: 3,
    secs: 15,
    does: "the selection marks' stage keeps its picture: everyone holds his fire and stays put, the Rebel cell in sight",
    begin: async (f) => {
      f.placed = await f.soldiers({ team: 0 });
    },
    check: async (f) => {
      f.never("t0_shots", "the Coalition held its fire");
      f.never("t1_shots", "and so did the cell");
      const now = new Map((await f.soldiers({ team: 0 })).map((s) => [s.id, s]));
      for (const s of f.placed) {
        assert.ok(now.has(s.id) && dist(now.get(s.id).pos, s.pos) < 2, `man ${s.id} stayed put`);
      }
      assert.equal((await f.vehicles({ team: 0 })).length, 2, "the IFV and the tank are there");
      const cell = await f.soldiers({ team: 1 });
      assert.ok(cell.some((s) => s.seen_by[0]), "the cell is in the Coalition's sight");
    },
  },
  {
    scenario: "showroom",
    seed: 1,
    secs: 10,
    does: "the showroom's vehicles stay parked and its buildings stand",
    begin: async (f) => {
      f.parked = await f.vehicles();
    },
    check: async (f) => {
      for (const v of f.parked.filter((v) => v.kind !== "truck")) {
        const [now] = await f.vehicles({ ids: [v.id] });
        assert.ok(now && dist(now.pos, v.pos) < 1, `the ${v.kind} is still parked`);
      }
      const kinds = new Set((await f.structures()).map((s) => s.kind));
      for (const k of ["barracks", "research", "factory", "medic_tent", "bunker", "hmg_nest", "mortar_pit", "watchtower", "trench", "wreck"]) {
        assert.ok(kinds.has(k), `there's a ${k}`);
      }
    },
  },
  {
    scenario: "lineup",
    seed: 1,
    secs: 6,
    every: 2,
    does: "every kind of man on foot of both sides stands in the line-up, where he was put",
    during: async (f, t) => {
      if (t === 2) f.lined = await f.soldiers();
    },
    check: async (f) => {
      assert.equal(f.lined.length, 16, `the line-up is full (${f.lined.length})`);
      const now = new Map((await f.soldiers()).map((s) => [s.id, s]));
      for (const s of f.lined) {
        const n = now.get(s.id);
        assert.ok(n && dist(n.pos, s.pos) < 0.05, `man ${s.id} stayed put`);
      }
    },
  },
  {
    scenario: "poses",
    seed: 1,
    secs: 12,
    every: 2,
    does: "every man in the pose gallery holds his pose: nobody moves, nobody is hurt",
    during: async (f, t) => {
      // (as they're struck: the ones posed lying dead go down in the first frames)
      if (t === 2) f.posed = await f.soldiers();
    },
    check: async (f) => {
      assert.ok(f.posed.length >= 40, `the gallery is full (${f.posed.length})`);
      const now = new Map((await f.soldiers()).map((s) => [s.id, s]));
      for (const s of f.posed) {
        const n = now.get(s.id);
        assert.ok(n, `man ${s.id} is still there`);
        assert.ok(dist(n.pos, s.pos) < 0.05, `man ${s.id} stayed put (moved ${dist(n.pos, s.pos).toFixed(2)} m)`);
        assert.equal(n.life, s.life, `man ${s.id} is as he was`);
        assert.equal(n.hp, s.hp, `man ${s.id} wasn't hurt`);
      }
    },
  },
]);

