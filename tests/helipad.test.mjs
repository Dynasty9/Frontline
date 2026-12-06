// Building round a helipad (scenario "heli": a Coalition pad already built).
// A pad keeps a ring 5 m wide clear round its edge (Defs.PAD_CLEAR) for its
// windsock, its fuel point and the rotors' sweep: nothing goes up inside it,
// however close to the pad's footprint it would otherwise be allowed.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

test("nothing is built within 5 m of a helipad's edge, and past that it is", async () => {
  await game.load({ scenario: "heli", seed: 1, static: true });
  const { structures: pads } = await game.query("structures", { team: 0, kind: "helipad" });
  assert.equal(pads.length, 1, "the scenario's pad");
  const [x, z] = pads[0].pos;
  const sandbags = async () => (await game.query("structures", { team: 0, kind: "sandbags" })).structures.length;

  // a 4 m run of sandbags lying 0.5 m off the pad's side, inside its ring
  await game.order(0, "build", { kind: "sandbags", pos: v3(x + 7.5, z), yaw: 0 });
  await game.step(1);
  assert.equal(await sandbags(), 0, "none inside the ring");

  // the same run 0.6 m past the ring
  await game.order(0, "build", { kind: "sandbags", pos: v3(x + 12.6, z), yaw: 0 });
  await game.step(1);
  assert.equal(await sandbags(), 1, "but past it they go up");
});
