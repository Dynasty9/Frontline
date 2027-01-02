// What each armour scenario (test_scenarios.gd) is there to show, as an
// expectation: run with its seed, it must still happen. See lib/expect.mjs for
// how a row works, and docs/DEVELOPMENT.md ("Scenario expectations") for how to
// add one.

import assert from "node:assert/strict";
import { scenarioTests, out, fighting, dist } from "./lib/expect.mjs";

scenarioTests([
  {
    scenario: "tank",
    // On seed 2 the tank fires only twice on the full map. On 9 it
    // trades several shots with the RPG team on both layouts.
    seed: 9,
    secs: 45,
    does: "a tank drives through an RPG team and a fighter cell, takes their rockets and breaks them",
    check: async (f) => {
      f.atLeast("at_hit", 1, "the RPGs hit it");
      f.atLeast("cannon", 3, "it fired its gun");
      const [tank] = await f.vehicles({ kind: "tank" });
      assert.ok(tank && tank.hp > 0, "and came through");
      const rebels = await f.soldiers({ team: 1 });
      // Survivors who withdrew out of contact are also a broken attack.
      const fightingHere = rebels.filter((s) => fighting(s) && dist(s.pos, tank.pos) < 50);
      assert.ok(fightingHere.length <= 1, `the Rebels no longer contest the tank (${fightingHere.length} still in contact)`);
      assert.ok(rebels.filter(out).length >= rebels.length / 2, "the RPG team and cell suffered heavy losses");
    },
  },
  {
    scenario: "modern_armour",
    seed: 1,
    secs: 60,
    does: "the US Army's and the Russian Army's new armour drive at each other and fight it out with their main guns",
    check: async (f) => {
      f.atLeast("cannon", 4, "the tanks fired their guns");
      f.atLeast("vehicle_destroyed", 1, "and somebody lost a vehicle");
    },
  },
  {
    scenario: "wrecks",
    seed: 1,
    secs: 20,
    does: "five knocked-out tanks: shot up wrecks break up and one is blown apart; one is recycled into the ground",
    check: async (f) => {
      f.atLeast("vehicle_destroyed", 5, "all five were knocked out");
      f.atLeast("wreck_battered", 2, "two wrecks were shot up further");
      f.atLeast("wreck_obliterated", 1, "one was blown apart");
      f.atLeast("wreck_recycled", 1, "and one settled into the ground and went");
      const row = (await f.structures({ kind: "wreck" })).filter((w) => dist(w.pos, [0, 0]) < 32);
      assert.equal(row.length, 3, `three of the five still stand (${row.length})`);
    },
  },
  {
    scenario: "gunnery",
    seed: 1,
    secs: 20,
    does: "a tank's crew open up on the men standing, kneeling and lying on the range in front of it",
    check: async (f) => {
      f.atLeast("cannon", 1, "the gun fired");
      const men = await f.soldiers({ team: 1 });
      assert.equal(men.length, 12, "all twelve are on the range");
      const hit = men.filter((s) => s.hp < 100);
      assert.ok(hit.length >= 2, `and hit some of them (${hit.length})`);
    },
  },
  {
    scenario: "mgfire",
    seed: 1,
    secs: 20,
    does: "a Humvee's .50, a strike car's minigun and a technical's gun keep firing on men frozen in the open",
    check: async (f) => {
      f.atLeast("t0_shots", 100, "the Coalition's mounted guns fired long bursts");
      f.atLeast("t1_shots", 30, "and the technical fired back");
    },
  },
  {
    scenario: "rpgs",
    seed: 1,
    secs: 25,
    does: "RPG teams behind a wall fire on a supply column crossing in front of them",
    check: async (f) => {
      f.atLeast("rocket", 4, "one rocket after another");
      f.atLeast("vehicle_destroyed", 1, "and they stop at least one lorry");
    },
  },
  {
    scenario: "convoy",
    seed: 1,
    secs: 30,
    does: "a column of four drives off down the dirt road",
    check: async (f) => {
      const column = await f.vehicles({ team: 0 });
      assert.equal(column.length, 4, "all four are there");
      assert.ok(
        column.every((v) => v.pos[1] < 0),
        `each has driven a good way down the road (${column.map((v) => v.kind + " " + v.pos[1].toFixed(0)).join(", ")})`,
      );
    },
  },
  {
    scenario: "mounted",
    seed: 1,
    secs: 12,
    does: "two halted IFVs drop only some of their men: a fire team from one, one squad of two from the other",
    check: async (f) => {
      f.atLeast("dismount_part", 2, "both dropped part of their load");
      const [one, two] = (await f.vehicles({ kind: "ifv" })).sort((a, b) => a.pos[0] - b.pos[0]);
      assert.equal(one.passengers, 2, "half the mech team is still aboard the first");
      assert.equal(two.pax.length, 1, "one squad is still aboard the second");
      assert.equal(two.passengers, 2, "the MG team, both men");
    },
  },
  {
    scenario: "drone",
    seed: 1,
    secs: 60,
    does: "an FPV team sends drones at a tank: one gets through, and the squad beside it shoots one down",
    check: async (f) => {
      f.atLeast("drone_launch", 2, "drones went up");
      f.atLeast("drone_boom", 1, "one struck");
      f.atLeast("drone_shot_down", 1, "the riflemen shot one down");
      const [tank] = await f.vehicles({ kind: "tank" });
      assert.ok(tank.hp < tank.max_hp, `the tank was hit (${tank.hp} of ${tank.max_hp})`);
    },
  },
  {
    scenario: "defense",
    // (one battle in 16 or so goes against the defenders: seed 1 is one)
    seed: 2,
    secs: 90,
    does: "a dug-in position, crewed, holds off three fighter cells, a technical and an old tank",
    begin: async (f) => {
      const line = await f.structures({ kind: "trench" });
      assert.equal(line.length, 7, "the trench line protects both flank emplacements");
      assert.ok(line.some((s) => s.pos[0] === -18) && line.some((s) => s.pos[0] === 18));
    },
    check: async (f) => {
      f.atLeast("manned", 3, "the crews got on their guns");
      f.atLeast("mortar_round", 1, "the mortar fired");
      f.atLeast("at_launch", 1, "the AT post fired at the armour");
      const armour = (await f.vehicles({ team: 1 })).filter((v) => v.kind !== "truck");
      // The complete protective line can force a withdrawal before half health.
      assert.ok(armour.every((v) => v.hp <= 0 || (v.hp < v.max_hp && v.pos[1] < -70)),
        "enemy armour is destroyed or damaged and driven back beyond the attack");
      // The works occupy x=-20..18. A withdrawn/flanking cell 75 m west
      // is outside the position even if it crosses the front trench's z line.
      const inside = (await f.soldiers({ team: 1 })).filter((s) => fighting(s) && Math.abs(s.pos[0]) < 35 && s.pos[1] > -15);
      assert.equal(inside.length, 0, "no Rebel got into the position");
      const lost = (await f.soldiers({ team: 0 })).filter(out).length;
      assert.ok(lost <= 5, `the defenders held on (${lost} of 16 lost)`);
    },
  },
  {
    scenario: "trenches",
    seed: 2,
    // Grenades now settle on trench floors instead of bouncing at sea level.
    secs: 120,
    does: "tanks, IFVs and two rifle squads assault a Rebel trench system and break into it",
    begin: async (f) => {
      const works = await f.structures({ team: 1 });
      for (const kind of ["bunker", "ammo_cache", "camo_net", "sandbags", "tank_trap", "wire", "mg_nest"]) {
        assert.ok(works.some((s) => s.kind === kind && s.built), `the trench position includes usable ${kind}`);
      }
    },
    check: async (f) => {
      f.atLeast("plan_assault", 1, "the infantry put in an assault");
      f.atLeast("cannon", 10, "the tanks shelled the trenches");
      f.atLeast("dismount", 1, "the IFVs dropped their squads");
      const tanks = await f.vehicles({ kind: "tank" });
      assert.ok(tanks.some((v) => v.pos[1] < -15), `a tank got up to the front trench (tanks at ${tanks.map((v) => v.pos).join(" ")})`);
      const rebels = await f.soldiers({ team: 1 });
      assert.ok(rebels.filter(out).length >= 8, `the defenders lost half their men (${rebels.filter(out).length} of ${rebels.length})`);
    },
  },
  {
    scenario: "roster",
    seed: 1,
    secs: 20,
    does: "every vehicle both sides field takes the field at once, and each kind of weapon gets used",
    check: async (f) => {
      // (twenty seconds of every vehicle at once is chaotic: any change to who
      // dies first moves this by a few rounds, 9 to 12 seen, so it asks for 8)
      f.atLeast("cannon", 8, "the tanks and IFVs fired");
      f.atLeast("at_hit", 10, "anti-tank weapons hit");
      f.atLeast("veh_atgm", 1, "a guided missile was fired");
      f.atLeast("veh_sam", 1, "an anti-aircraft missile was fired");
      f.atLeast("arty_mission", 1, "the artillery fired");
      f.atLeast("dismount", 5, "the carriers dropped their squads");
      f.atLeast("veh_repaired", 1, "a repair truck patched a vehicle up");
      for (const team of [0, 1]) {
        const lost = (await f.soldiers({ team })).filter(out).length;
        assert.ok(lost >= 5, `both sides lost men (team ${team}: ${lost})`);
      }
    },
  },
  {
    scenario: "aps",
    seed: 1,
    secs: 40,
    does: "active protection shoots down single rockets and missiles, and a volley, a blind side and an empty tray get through",
    every: 1,
    during: async (f) => {
      const [slammer] = await f.vehicles({ kind: "slammer_up" });
      f.least = Math.min(f.least ?? 99, slammer.aps);
    },
    check: async (f) => {
      f.atLeast("aps_intercept", 5, "rockets and missiles were shot down");
      f.atLeast("aps_leak_reload", 1, "the second rocket of a volley came in before the next charge was up");
      f.atLeast("aps_leak_empty", 1, "with its last charge gone the Slammer took a rocket");
      f.atLeast("aps_leak_arc", 1, "the Angara has nothing covering its back");
      f.atLeast("aps_leak_top", 1, "nor against a missile diving on its roof");
      f.atLeast("at_hit", 4, "and what got through hit");
      f.atLeast("aps_frag_hit", 1, "the men standing by the Slammer were caught by a burst");
      assert.equal(f.least, 0, "the Slammer ran out of charges");
      f.atLeast("aps_rearmed", 1, "and the ammo truck reloaded it");
      const tanks = await f.vehicles();
      const slammer = tanks.find((v) => v.kind === "slammer_up");
      const angara = tanks.find((v) => v.kind === "angara");
      assert.ok(slammer.hp > 0 && angara.hp > 0, "both tanks came through");
      assert.ok(slammer.aps >= 3, `the Slammer has charges again (${slammer.aps})`);
      assert.ok(angara.aps <= 5, `the Angara spent one and has had no truck (${angara.aps})`);
    },
  },
  {
    scenario: "cram",
    seed: 1,
    secs: 75,
    does: "gun trucks shoot down most of the mortar bombs and shells, a rocket barrage swamps one, and an ammo truck refills it",
    check: async (f) => {
      f.atLeast("support_mortars", 2, "mortar barrages came down on both");
      f.atLeast("support_artillery", 1, "and 155s");
      f.atLeast("support_barrage", 1, "and a rocket barrage");
      f.atLeast("arty_round", 16, "and two ripples from a rocket truck");
      f.atLeast("cram_intercept", 20, "rounds were shot down");
      f.atLeast("cram_miss", 3, "not every burst is a kill");
      f.atLeast("cram_leak", 12, "and the salvoes saturated them: rounds landed");
      assert.ok(f.n("cram_intercept") + f.n("cram_miss") === f.n("cram_burst"), "every burst either killed its round or missed");
      f.atLeast("cram_rearmed", 1, "the ammo truck refilled the Praetorian");
      const trucks = await f.vehicles();
      const gun = trucks.find((v) => v.kind === "hemtt_cram");
      const kashtan = trucks.find((v) => v.kind === "tempest_cram");
      assert.ok(gun && gun.hp > 0, "the Praetorian came through");
      assert.ok(kashtan && kashtan.hp > 0 && kashtan.cram < 26, `the Kashtan fought off its barrage (${kashtan?.cram} bursts left)`);
    },
  },
  {
    scenario: "firemission",
    seed: 1,
    secs: 40,
    does: "a mortar pit lays a linear sheaf on a trench, a howitzer converges on the bunker and the 155s open over the field, the radio calling each splash",
    check: async (f) => {
      f.atLeast("mortar_round", 6, "the pit fired its six rounds");
      f.atLeast("arty_round", 3, "the howitzer fired its three");
      f.atLeast("support_artillery", 1, "and the 155s came in");
      f.atLeast("fm_splash", 3, "splash was called for each mission");
      f.atLeast("fm_complete", 2, "and the crews called rounds complete");
      f.atLeast("killed", 1, "the shells found men");
    },
  },
]);
