// What each infantry scenario (mapgen.gd scenario()) is there to show, as an
// expectation: run with its seed, it must still happen. See lib/expect.mjs for
// how a row works, and docs/DEVELOPMENT.md ("Scenario expectations") for how to
// add one.

import assert from "node:assert/strict";
import { scenarioTests, fighting, dist, within } from "./lib/expect.mjs";

scenarioTests([
  {
    scenario: "attack",
    seed: 1,
    // Compact defenders hold cover longer before the assault can go in.
    secs: 120,
    does: "two squads and a gun team plan an attack on the walled yard, carry it and win",
    check: async (f) => {
      f.atLeast("plan_assault", 1, "the plan got to the assault");
      f.atLeast("plan_won", 1, "and they won it");
      f.atLeast("t0_hits", 1, "they hit the enemy");
      // (one who fell back out of it, to his own lines, isn't holding it)
      const cell = await f.soldiers({ team: 1 });
      const inYard = (s) => fighting(s) && dist(s.pos, [-2, -42]) < 25;
      assert.equal(cell.filter(inYard).length, 0, "nobody in the yard is still fighting");
    },
  },
  {
    scenario: "solo",
    seed: 1,
    secs: 60,
    does: "one squad against a stronger position goes firm and fixes it rather than charging",
    check: async (f) => {
      f.atLeast("plan_move", 1, "it planned the attack (Alpha to fix, Bravo round the flank)");
      f.atLeast("plan_fix", 1, "outnumbered, it went firm to fix them");
      f.never("plan_assault", "it didn't throw itself at them");
      // Fixing is the decision under test; survival and volley count vary with cover.
      f.atLeast("t0_shots", 1, "it returned fire");
      assert.ok((await f.soldiers({ team: 0 })).every((s) => s.pos[1] > -20), "the squad stayed short of the defenders instead of charging");
    },
  },
  {
    scenario: "breach",
    // (seed 3 sat on a knife edge: men waiting in the fight running every
    // other tick moved its dice, and the drill entered 2 rooms in the minute
    // instead of 5. Over seeds 1-16 it enters 62 rooms against 63 before, and
    // seed 1 passes before and after)
    seed: 1,
    secs: 60,
    does: "two squads and a gun team breach the house and clear the fighter cell out of it",
    check: async (f) => {
      f.atLeast("breach", 1, "they stacked up on the house");
      f.atLeast(/^(door_kicked|breach_door_kick)$/, 1, "and kicked the door in");
      f.atLeast("room_entry", 1, "and went in room by room");
      f.atLeast("house_cleared", 1, "and called the house clear");
      // (one who got out and fell back to his own lines isn't holding it)
      const cell = await f.soldiers({ team: 1 });
      const atHouse = (s) => fighting(s) && dist(s.pos, [7, -31]) < 25;
      assert.equal(cell.filter(atHouse).length, 0, "nobody in the house is still fighting");
    },
  },
  {
    scenario: "towers",
    seed: 1,
    secs: 40,
    does: "a squad sent up the clock tower; a gun team's gunner up the water tower and a man up a roof ladder of their own accord",
    check: async (f) => {
      f.atLeast("vantage_ordered", 1, "the squad was sent up the clock tower");
      f.atLeast("vantage_ai", 2, "the gun team and the squad in the yard each put a man up a tower");
      f.atLeast("vantage_up", 6, "four up the clock tower, one up the water tower, one on the roof");
    },
  },
  {
    scenario: "church",
    seed: 5,
    // (if the pair sent in first never calls it clear, the next go is 45 s on)
    secs: 90,
    does: "two squads and a gun team clear the fighter cell out of the parish church by its west door and its south porch",
    check: async (f) => {
      f.atLeast("church", 1, "the church was built");
      // (after a man seen inside, or to check it: both stack on the door)
      f.atLeast(/^(breach|clear_house)$/, 2, "they stacked up on its doors");
      f.atLeast(/^(door_kicked|breach_door_kick)$/, 2, "and kicked both in");
      f.atLeast("room_entry", 1, "and went in");
      f.atLeast("house_cleared", 1, "and called the church clear");
      f.atLeast("t1_shots", 10, "the cell fought back from its windows");
      // (those who broke and ran off across the fields are out of it)
      const church = [...(await f.structures({ kind: "floor" })), ...(await f.structures({ kind: "church" }))];
      const cell = await f.soldiers({ team: 1 });
      const left = cell.filter((s) => fighting(s) && church.some((st) => within(s.pos, st, 2.5)));
      assert.equal(left.length, 0, `nobody in the church is still fighting (${left.map((s) => `${s.id} at ${s.pos}`).join(", ")})`);
    },
  },
  {
    scenario: "tactics",
    seed: 1,
    secs: 75,
    does: "a squad and a gun team bound 80 m up to a hamlet by teams and clear its houses",
    check: async (f) => {
      f.atLeast("bounding", 1, "they bounded, one team covering the other");
      f.atLeast("house_cleared", 1, "they entered and cleared an unoccupied house");
      const houses = await f.structures({ kind: "floor" });
      const secured = new Set((await f.squads({ team: 0 })).flatMap((s) => s.cleared_houses));
      assert.equal(houses.length, 2, "both houses are present");
      assert.ok(houses.every((h) => secured.has(h.id)), "both houses were checked or already occupied by friendlies");
      const [rifles] = await f.squads({ kind: "rifle_squad" });
      const [guns] = await f.squads({ kind: "mg_team" });
      assert.ok(dist(rifles.pos, [0, -80]) < 10, `the squad is in the hamlet (at ${rifles.pos})`);
      assert.ok(dist(guns.pos, [14, -76]) < 12, `the gun team is in the hamlet (at ${guns.pos})`);
    },
  },
  {
    scenario: "cover",
    seed: 1,
    secs: 60,
    does: "a squad fighting from behind walls, crates and a car is kept alive by its cover",
    check: async (f) => {
      f.atLeast("t1_blocked", 20, "the cover stopped the enemy's rounds");
      f.atLeast("t0_peek", 10, "the men came up from behind it to shoot");
      f.atLeast("t0_shots", 20, "they kept returning fire from cover");
      f.atLeast("t0_hits", 1, "and hit back");
      const squad = await f.soldiers({ team: 0 });
      assert.ok(squad.filter((s) => s.life === "DEAD").length <= 1, "it lost no more than a man");
    },
  },
  {
    scenario: "alley",
    seed: 3,
    secs: 20,
    does: "a gun team holds two houses across a narrow alley with a car in it; men wait in the alley, at its mouth and in the street",
    check: async (f) => {
      const men = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE");
      assert.ok(men.length === 14, `all four squads stand, nobody shooting (${men.length} alive)`);
      const inside = men.filter((s) => Math.abs(s.pos[0]) < 4.5 && s.pos[1] < -26.5 && s.pos[1] > -42);
      assert.ok(inside.length >= 2, `the gun team holds the houses (${inside.length} inside)`);
      assert.ok(men.some((s) => s.pos[1] > -26), "the squad is out in the street");
      assert.ok(men.some((s) => Math.abs(s.pos[1] + 34.25) < 1.2 && Math.abs(s.pos[0]) < 4), "a man stands in the alley");
      assert.ok(men.some((s) => s.pos[0] < -8), "and a squad out in the sun at its mouth");
      const cars = await f.structures({ kind: "car" });
      assert.ok(cars.length >= 1, "the car is parked in the alley");
    },
  },
  {
    scenario: "lean",
    // Seed 1 only shows one direction on the full map. On 9 both
    // ends of the wall see repeated use on either layout.
    seed: 9,
    secs: 30,
    every: 2,
    does: "men behind tall walls lean out round the ends to fire, this way and that",
    during: async (f) => {
      f.leans ??= [];
      const leaning = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE" && s.posture.startsWith("LEAN"));
      if (leaning.length) f.leans.push(...leaning.map((s) => s.posture));
    },
    check: async (f) => {
      assert.ok(f.leans.length >= 5, `they leant out again and again (seen ${f.leans.length} times)`);
      assert.ok(f.leans.includes("LEAN_L") && f.leans.includes("LEAN_R"), "round the left end and the right");
      f.atLeast("t0_hits", 1, "and hit what they fired at");
    },
  },
  {
    scenario: "grenade",
    // Both groups reach grenade range; the winner is not part of this drill.
    seed: 1,
    secs: 45,
    arena: false, // (on an arena this seed's fight throws only one grenade)
    does: "grenades fly over the low walls, and the men they land among dive or throw them back",
    check: async (f) => {
      f.atLeast("frag_auto", 2, "grenades were thrown");
      f.atLeast("dive", 5, "men dived away from them");
      // Handling live grenades is checked across three deliberate drills below.
    },
  },
  {
    scenario: "gdrill",
    seed: 1,
    secs: 60,
    does: "frags landing among a squad round its wounded set off every reflex: dive, kick, throw back, smother",
    check: async (f) => {
      f.atLeast("dive", 5, "men dived away");
      const kinds = ["grenade_kick", "throwback", "smother"];
      const reflexes = new Set(kinds.filter((k) => f.n(k) > 0));
      for (const seed of [2, 3]) {
        await f.game.load({ scenario: "gdrill", seed });
        await f.game.step(60);
        const { counters } = await f.game.stats();
        assert.ok(counters.dive >= 5, `seed ${seed}: men dived away`);
        for (const k of kinds) if (counters[k] > 0) reflexes.add(k);
      }
      assert.equal(reflexes.size, kinds.length, `all handling reflexes across three drills (saw ${[...reflexes].join(", ")})`);
      assert.equal(f.game.errors, 0, "the additional drills have no script errors");
    },
  },
  {
    scenario: "hidden",
    seed: 3,
    secs: 20,
    does: "men and a tank hold their fire behind houses and in a wood, with a Rebel cell behind a far house in sight (the stage for UnitSilhouette)",
    check: async (f) => {
      f.never("t0_shots", "the Coalition held its fire");
      f.never("t1_shots", "and so did the cell");
      const own = await f.soldiers({ team: 0 });
      const behind = own.filter((s) => s.pos[0] < -8 && s.pos[0] > -20 && s.pos[1] < -23);
      assert.ok(behind.length >= 3, `the rifle squad waits behind the first house (${behind.length})`);
      const inWood = own.filter((s) => dist(s.pos, [14, -22]) < 6);
      assert.equal(inWood.length, 2, "the MG team is in the wood");
      const cell = await f.soldiers({ team: 1 });
      assert.ok(cell.some((s) => s.seen_by[0]), "the cell is in the Coalition's sight");
    },
  },
]);
