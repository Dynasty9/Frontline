import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { playedAgain, run } from "./lib/replay-orders.mjs";

// Every battle is kept as its orders (BattleOrders: its start settings and
// every input a player gave), and plays again from them exactly, StarCraft's
// way. A battle is played as a person would (scripts/test/orders_test.gd:
// orders with positions no round number reaches, a ping an AI ally answers,
// the battle sped up and slowed down; in a single-player battle also a
// commander dropped and walked by hand, a tank driven by hand, and the
// player's connection dropped and taken up again), recorded as it's played;
// then it's played again from its orders and compared with that recording at
// every checkpoint, every soldier and vehicle byte for byte.
//
// Hosted battles: replay-orders-hosted.test.mjs and replay-orders-relay.test.mjs.

test("a single-player battle plays again exactly from its orders", { timeout: 600_000 }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const played = await run(["--local-server", "--seed=3", "--team=0", "--orders-test", `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ walked=[1-9]\d* flew=[1-9]\d* pings=1 reconnected=yes/, played.output);
  const kinds = await playedAgain(dir, path.join(dir, "rec", "orders.flr"));
  for (const kind of ["move", "assault", "@ping", "@pilot", "@dt", "@left", "@joined", "drop", "pilot", "god_place"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});
