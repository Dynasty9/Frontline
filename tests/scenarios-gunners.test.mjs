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
    does: "a machine-gun section sets its gun up on sandbags and, unbidden, pins a cell caught in the open",
    during: async (f) => {
      const men = (await f.soldiers({ team: 1 })).filter((s) => !out(s));
      const mean = men.length ? men.reduce((a, b) => a + b.supp, 0) / men.length : 0;
      f.peak = Math.max(f.peak ?? 0, mean);
    },
    check: async (f) => {
      f.atLeast("mg_set_up", 1, "the gun was set up before it fired");
      f.atLeast("t0_shots", 100, "it opened up on its own with long bursts");
      assert.ok(f.peak >= 75, `the men caught in the open were pinned (mean suppression peaked at ${Math.round(f.peak)})`);
      const [gun] = await f.soldiers({ team: 0, kind: "gpmg_gunner" });
      assert.ok(gun.cover >= 0, "the gunner set the gun down on cover");
      assert.ok(Math.abs(gun.pos[1] - 30) < 3, `on the sandbags beside his place (z ${gun.pos[1]})`);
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
