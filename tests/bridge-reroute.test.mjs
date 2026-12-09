// A bridge blown under a route (scenario "bridge_down", loaded with static: true
// so its bombs don't fall and nobody has orders): those on their way over it
// are told at once, and plan another way rather than drive on to the brink.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

test("a humvee bound over a bridge that's blown turns off before the brink", async () => {
  await game.load({ scenario: "bridge_down", seed: 1, static: true });
  const [bridge] = (await game.query("structures", { kind: "bridge" })).structures;
  // (the humvee up the river; the other's parked on the bridge itself)
  const { vehicles } = await game.query("vehicles", { team: 0 });
  const hv = vehicles.find((v) => v.pos[1] > 40);
  await game.order(0, "move", { vehicles: [hv.id], pos: v3(-80, 2) });
  await game.step(4);
  const [on] = (await game.query("vehicles", { ids: [hv.id] })).vehicles;
  assert.ok(on.pos[0] > -20, `still short of the bridge when it goes (at ${on.pos})`);

  await game.hurt(bridge.id, 5000);
  await game.step(0.5);
  const [down] = (await game.query("structures", { kind: "bridge", ids: [bridge.id] })).structures;
  assert.ok(down.wrecked, "the bridge is down");
  const { counters } = await game.stats();
  assert.ok(counters.bridge_reroute >= 1, "the humvee was told");

  // (no other way over: it pulls up where it is rather than at the water's edge)
  await game.step(10);
  const [after] = (await game.query("vehicles", { ids: [hv.id] })).vehicles;
  assert.ok(after.pos[0] > -22, `it never drove out onto the stub (at ${after.pos})`);
  assert.ok(!((await game.stats()).counters.veh_unstick >= 1), "and never hung at the brink");
});
