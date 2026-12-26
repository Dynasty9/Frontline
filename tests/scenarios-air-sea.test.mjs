// What each air, sea and support scenario (test_scenarios.gd) is there to
// show, as an expectation: run with its seed, it must still happen. See
// lib/expect.mjs for how a row works, and docs/DEVELOPMENT.md ("Scenario
// expectations") for how to add one.

import assert from "node:assert/strict";
import { scenarioTests, out, fighting, dist } from "./lib/expect.mjs";

scenarioTests([
  {
    scenario: "air",
    // Now and then (about one seed in ten) a cell holds out. On 11 the
    // gunship takes damage and clears both cells on either layout.
    seed: 11,
    secs: 45,
    does: "a gunship takes on an AA truck, a technical and two fighter cells, and comes through",
    check: async (f) => {
      f.atLeast(/^t1_hit_by_gunship_/, 1, "its guns and rockets hit");
      const [gunship] = await f.vehicles({ kind: "gunship" });
      assert.ok(gunship && gunship.hp > 0, "it's still flying");
      assert.ok(gunship.hp < gunship.max_hp, "though the AA truck hit it");
      const rebels = (await f.vehicles({ team: 1 })).filter((v) => v.kind !== "truck");
      assert.deepEqual(rebels.map((v) => v.kind), [], "the AA truck and the technical are destroyed");
      const cells = await f.soldiers({ team: 1 });
      assert.ok(cells.filter(fighting).length <= 2, `the cells are broken (${cells.filter(fighting).length} still fighting)`);
    },
  },
  {
    scenario: "nuke",
    seed: 1,
    secs: 25,
    does: "a nuclear strike on three Rebel cells: the squads under it run, the burst kills those it catches and leaves the ground hot",
    check: async (f) => {
      f.atLeast("nuke_launch", 1, "the missile was launched");
      f.atLeast("nuke_clear", 3, "the squads in the warning ring ran for it");
      f.atLeast("nuke_burst", 1, "it burst");
      const rebels = await f.soldiers({ team: 1 });
      assert.ok(rebels.filter(out).length >= 12, `the cells were caught (${rebels.filter(out).length} of 18 out of the fight)`);
      // (the tank 60 m out is only battered: armour outside the fireball can live through it)
      const light = (await f.vehicles({ team: 1 })).filter((v) => v.kind !== "truck" && v.kind !== "tank");
      assert.deepEqual(light.map((v) => v.kind), [], "the technical and the humvees in the blast ring are gone");
      const watchers = (await f.soldiers({ team: 0 })).filter((s) => s.pos[1] > 150);
      assert.ok(watchers.length >= 5 && watchers.every((s) => s.life === "ALIVE"), "the squad watching from 220 m is untouched");
    },
  },
  {
    scenario: "support",
    seed: 1,
    secs: 30,
    does: "an airstrike falls on the Rebel cells, and the Coalition squad gets out from under a barrage",
    check: async (f) => {
      f.atLeast("support_airstrike", 1, "the airstrike came in");
      f.atLeast("support_barrage", 1, "the barrage came in");
      const rebels = await f.soldiers({ team: 1 });
      assert.ok(rebels.filter(out).length >= 3, `the airstrike hit them (${rebels.filter(out).length} out of the fight)`);
      f.atLeast("displace", 1, "the squad moved out from under the shells");
      const squad = await f.soldiers({ team: 0 });
      assert.equal(squad.filter((s) => s.life === "DEAD").length, 0, "and lost nobody");
    },
  },
  {
    scenario: "airdef",
    seed: 1,
    secs: 60,
    does: "missile trucks and shoulder-fired teams bring down three helicopters through their flares, and drive two gunships off station",
    check: async (f) => {
      f.atLeast("sam_launch", 3, "the missile trucks fired");
      f.atLeast("sam_kill", 2, "and brought down a gunship helicopter each");
      f.atLeast("manpads_launch", 2, "the shoulder-fired teams fired");
      f.atLeast("manpads_kill", 1, "and one brought down the helicopter with no flares");
      f.atLeast("flares_popped", 3, "the helicopters and the AC-130 popped flares");
      f.atLeast("flare_decoy", 1, "which drew a heat-seeker off");
      f.atLeast("sortie_hit", 2, "the fixed-wing gunships were hit");
      f.atLeast("sortie_driven_off", 2, "and both broke off");
      const helis = (await f.vehicles({})).filter((v) => ["blackfoot", "kajman", "orca"].includes(v.kind) && v.hp > 0);
      assert.deepEqual(helis.map((v) => v.kind), [], "no helicopter is left flying");
      const trucks = (await f.vehicles({})).filter((v) => ["hemtt_sam", "tempest_sam"].includes(v.kind) && v.hp > 0);
      assert.equal(trucks.length, 2, "both missile trucks came through");
    },
  },
  {
    scenario: "recon",
    seed: 1,
    secs: 30,
    does: "eyes on: a lookout goes up the tower, a recon pass photographs the cells, the Rebel spotters come on station",
    check: async (f) => {
      f.atLeast("tower_manned", 1, "a man went up the watchtower");
      f.atLeast("support_gryphon_recon", 1, "the recon pass flew");
      f.atLeast("recon_photo", 1, "and photographed what it passed over");
      f.atLeast("support_caesar_spotter", 1, "the Rebel spotter plane came over");
      f.atLeast("support_fenghuang_watch", 1, "and their drone");
    },
  },
  {
    scenario: "paradrop",
    seed: 1,
    secs: 40,
    does: "an Airborne Section jumps and forms up on its field; a Xi'an is shot down over a Cheetah with its stick aboard",
    check: async (f) => {
      f.atLeast("support_blackfish_drop", 1, "the Blackfish came in");
      f.atLeast("para_jumped", 6, "six men jumped");
      f.atLeast("para_landed", 6, "and six landed");
      const section = await f.soldiers({ team: 0 });
      assert.equal(section.length, 6, "the Airborne Section is on the field");
      assert.ok(section.every((s) => !s.chute && s.height < 0.5), "all of it on the ground");
      f.atLeast("veh_sam", 1, "the Cheetah fired on the Xi'an");
      f.atLeast("para_plane_down", 1, "and shot it down");
      f.atLeast("para_lost", 1, "with men still aboard");
    },
  },
  {
    scenario: "heli",
    seed: 1,
    secs: 50,
    does: "a helipad builds a supply helicopter, and it flies a load to the FOB",
    check: async (f) => {
      const helis = await f.vehicles({ kind: "heli", team: 0 });
      assert.equal(helis.length, 1, "the helicopter was built");
      f.atLeast("heli_delivered", 1, "and delivered");
    },
  },
  {
    scenario: "sling",
    seed: 1,
    secs: 45,
    does: "a Mohawk and a Taru each carry a vehicle 150 m on the sling and set it down where sent",
    check: async (f) => {
      f.atLeast("sling_hooked", 2, "both hooked on");
      f.atLeast("sling_delivered", 2, "both set down");
      const [humvee] = await f.vehicles({ kind: "humvee" });
      const [btr] = await f.vehicles({ kind: "btr" });
      assert.ok(dist(humvee.pos, [-60, -120]) < 10, `the Humvee is where the Mohawk was sent (at ${humvee.pos})`);
      assert.ok(dist(btr.pos, [220, 60]) < 10, `the BTR is where the Taru was sent (at ${btr.pos})`);
      assert.equal(humvee.hp, humvee.max_hp, "the Humvee came down in one piece");
      assert.equal(btr.hp, btr.max_hp, "and the BTR");
    },
  },
  {
    scenario: "fastrope",
    seed: 1,
    secs: 55,
    does: "helicopters hover and put their men down the ropes: into a walled yard, short of a hut the Rebel commander wants, and one is shot down mid-rope",
    check: async (f, t) => {
      f.atLeast("fast_rope_start", 3, "all three came to the hover and kicked the ropes out");
      f.never("dismount", "nobody landed to let them out");
      await t.test("the Ghost Hawk's squad is in the yard, unhurt", async () => {
        const [hawk] = await f.vehicles({ kind: "ghosthawk" });
        assert.equal(hawk.passengers, 0, "nobody left aboard");
        const squad = (await f.soldiers({ team: 0 })).filter((s) => dist(s.pos, [-20, -50]) < 25);
        assert.equal(squad.length, 5, `the whole squad is by the yard (${squad.length} of 5)`);
        assert.ok(squad.every((s) => s.life === "ALIVE" && s.hp >= 100), "nobody was hurt coming down");
      });
      await t.test("the Rebel commander ropes its cell in short of the hut, and they take it", async () => {
        f.atLeast("ai_fast_rope", 1, "the commander chose the ropes over a landing");
        f.atLeast("plan_assault", 1, "the cell attacked from the foot of the ropes");
        const cell = await f.soldiers({ team: 1 });
        assert.equal(cell.filter((s) => s.life === "ALIVE").length, 6, "all six down safely");
        assert.ok(cell.every((s) => dist(s.pos, [190, 70]) < 30), "and up at the hut");
      });
      await t.test("the Hummingbird is shot down with men on the ropes: they fall, the rest go down with her", async () => {
        const birds = await f.vehicles({ kind: "hummingbird" });
        assert.ok(birds.every((v) => v.hp <= 0), "she's down");
        f.atLeast("fast_rope_fell", 2, "the two on the ropes fell");
        f.atLeast("heli_going_down", 1, "and she went in");
      });
      assert.equal(f.n("fast_roped") + f.n("fast_rope_fell"), f.n("fast_rope_man"), "every man who took a rope reached the ground one way or the other");
    },
  },
  {
    scenario: "naval",
    seed: 1,
    secs: 60,
    arena: false, // (the sea and the boats' runs reach past an arena's edge)
    does: "boats on the sea: the patrol ship sinks the Rebel boats, the RHIB lands its squad",
    check: async (f, t) => {
      await t.test("the patrol ship sinks the Rebel boats and stays afloat", async () => {
        f.atLeast("boat_sunk", 2, "both Rebel boats went down");
        const boats = (await f.vehicles({ team: 1 })).filter((v) => v.kind !== "truck");
        assert.deepEqual(boats.map((v) => v.kind), [], "no Rebel boat is left");
        const [ship] = await f.vehicles({ kind: "patrol_ship" });
        assert.ok(ship && ship.hp > 0, "the patrol ship is afloat");
      });
      await t.test("the RHIB lands its squad on the beach", async () => {
        f.atLeast("dismount", 1, "the squad got out");
        const ashore = (await f.soldiers({ team: 0 })).filter((s) => s.life === "ALIVE" && s.riding === 0);
        assert.ok(ashore.length >= 3, `the squad is ashore (${ashore.length} of 5)`);
      });
    },
  },
  {
    scenario: "fleet",
    seed: 1,
    secs: 90,
    arena: false, // (the ships' runs reach the whole length of the sea)
    does: "warships close: torpedoes run and sink ships, and the cruiser and battleship shell the Rebel cell on the beach",
    check: async (f, t) => {
      await t.test("torpedoes are fired and they sink ships", async () => {
        f.atLeast("torpedo_away", 4, "fish in the water");
        f.atLeast("torpedo_hit", 2, "some of them hit");
        f.atLeast("boat_sunk", 2, "and sent ships to the bottom");
      });
      await t.test("the big guns shell the beach and break the cell", async () => {
        f.atLeast("arty_round", 6, "the cruiser and battleship fired on the shore");
        const cell = await f.soldiers({ team: 1 });
        assert.ok(cell.filter(out).length >= 4, `the cell on the beach is broken (${cell.filter(out).length} out of the fight)`);
      });
      await t.test("the battleship comes through", async () => {
        const [bb] = await f.vehicles({ kind: "battleship" });
        assert.ok(bb && bb.hp > 0, "she's afloat");
      });
    },
  },
  {
    scenario: "navy",
    seed: 2,
    secs: 420,
    arena: false,
    does: "each side's AI navy builds warships at its dock, and against the enemy's big ships a torpedo boat too, then hunts and torpedoes them",
    check: async (f) => {
      const built = (await f.vehicles({})).map((v) => v.kind);
      f.atLeast("ai_boat_hunt", 2, "the ships went after each other");
      f.atLeast("torpedo_away", 2, "and fired torpedoes");
      f.atLeast("torpedo_hit", 1, "which hit");
      assert.ok(f.n("boat_sunk") >= 1 || built.some((k) => k.startsWith("torpedo_boat")), `a ship went down or a torpedo boat was built (${built})`);
    },
  },
  {
    scenario: "tunnel",
    seed: 1,
    secs: 25,
    does: "a fighter cell goes down one tunnel and comes up out of the other, 90 m away",
    check: async (f) => {
      f.atLeast("tunnel_in", 6, "all six went in");
      const cell = await f.soldiers({ team: 1 });
      assert.ok(cell.every((s) => s.life === "ALIVE"), "they all came out again");
      for (const s of cell) assert.ok(dist(s.pos, [30, 10]) < 12, `at the far tunnel (one is at ${s.pos})`);
    },
  },
]);
