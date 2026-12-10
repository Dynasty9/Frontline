// The machine-gun sections and the sniper pairs (mapgen.gd scenario()): what
// each is there to do, as an expectation. See lib/expect.mjs for how a row
// works.

import assert from "node:assert/strict";
import { scenarioTests, out } from "./lib/expect.mjs";

scenarioTests([
  {
    scenario: "mgsection",
    seed: 1,
    secs: 30,
    every: 1,
    does: "a machine-gun section laid on a wall sets its gun up and pins everyone behind it",
    during: async (f) => {
      const cell = await f.soldiers({ team: 1 });
      const supp = cell.filter((s) => !out(s)).map((s) => s.supp);
      const mean = supp.length ? supp.reduce((a, b) => a + b, 0) / supp.length : 0;
      f.peak = Math.max(f.peak ?? 0, mean);
    },
    check: async (f) => {
      f.atLeast("mg_suppress_order", 1, "the section was laid on the wall");
      f.atLeast("mg_set_up", 1, "the gun was set up before it fired");
      f.atLeast("t0_shots", 100, "it swept the wall with long bursts");
      assert.ok(f.peak >= 55, `the men behind the wall were pinned (mean suppression peaked at ${Math.round(f.peak)})`);
      const gun = await f.soldiers({ team: 0, kind: "gpmg_gunner" });
      assert.equal(gun.length, 1);
      assert.equal(gun[0].posture, "PRONE", "the gunner fires lying behind the gun");
    },
  },
  {
    scenario: "snipers",
    seed: 1,
    secs: 45,
    does: "a sniper pair picks the gunner off a patrol 90 m away without being seen",
    check: async (f) => {
      f.atLeast("sniper_kill", 2, "the sniper dropped men off the patrol");
      const [pkm] = await f.soldiers({ team: 1, kind: "pkm" });
      assert.ok(out(pkm), "the PKM gunner was among the first he picked");
      const pair = await f.soldiers({ team: 0 });
      assert.ok(pair.every((s) => s.life === "ALIVE"), "nobody got a round back at the pair");
      assert.ok(pair.every((s) => !s.seen_by[1]), "the enemy never made them out");
    },
  },
]);
