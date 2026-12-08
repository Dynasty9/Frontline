// Engineers ordered to blow a bridge (scenario "bridge_down", loaded with
// static: true so its bombs don't fall and nobody has orders): they go out
// onto it, lay charges under its middle, pull back up the road while the fuse
// burns, and it comes down without them on it.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

test("engineers lay charges on a bridge, pull back, and it goes", async () => {
  await game.load({ scenario: "bridge_down", seed: 1, static: true });
  const [bridge] = (await game.query("structures", { kind: "bridge" })).structures;
  const { squads } = await game.query("squads", { team: 0, kind: "engineer_team" });
  // (the team by the road bridge, not the one up the river)
  const eng = squads.find((s) => Math.abs(s.pos[1]) < 30);
  const r = await game.order(0, "demolish", { squads: [eng.id], target: bridge.id });
  assert.equal(r.squads, 1, "the order reaches them");

  let laid = 0;
  let onDeck = false;
  for (let t = 0; t < 70; t++) {
    await game.step(1);
    const { soldiers } = await game.query("soldiers", { team: 0 });
    const mine = soldiers.filter((s) => s.squad === eng.id);
    if (mine.some((s) => s.pos[0] < -27 && s.pos[0] > -53 && s.task === "demolish")) onDeck = true;
    const { counters } = await game.stats();
    if (counters.bridge_charged >= 1 && !laid) laid = t;
    if (counters.bridge_demolished >= 1) break;
  }
  const { counters } = await game.stats();
  assert.ok(onDeck, "they went out onto the bridge to lay them");
  assert.ok(counters.bridge_charged >= 1, "the charges were set");
  assert.ok(laid >= 10, `it took them a while (${laid} s)`);
  assert.ok(counters.bridge_demolished >= 1, "and fired");
  const [down] = (await game.query("structures", { kind: "bridge", ids: [bridge.id] })).structures;
  assert.ok(down.wrecked, "the bridge is down");
  const { soldiers } = await game.query("soldiers", { team: 0 });
  for (const s of soldiers.filter((s) => s.squad === eng.id)) assert.equal(s.life, "ALIVE", `${s.id} got clear (${s.life} at ${s.pos})`);
});

test("only engineers can blow a bridge", async () => {
  await game.load({ scenario: "bridge_down", seed: 1, static: true });
  const [bridge] = (await game.query("structures", { kind: "bridge" })).structures;
  const { squads } = await game.query("squads", { team: 0, kind: "rifle_squad" });
  await game.order(0, "demolish", { squads: [squads[0].id], target: bridge.id });
  await game.step(3);
  const { counters } = await game.stats();
  assert.ok(!(counters.bridge_charging >= 1), "a rifle squad isn't given the job");
});
