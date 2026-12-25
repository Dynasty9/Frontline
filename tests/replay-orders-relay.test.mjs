import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { playedAgain, run } from "./lib/replay-orders.mjs";

// As replay-orders.test.mjs, for a hosted battle whose simulation runs apart.

test("a hosted battle run in a process of its own plays again exactly from its orders", { timeout: 600_000 }, async () => {
  // (as hosting from the menu runs it: the host's game is one of its players,
  // and drops out and comes back like any other)
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const played = await run(["--host", "--relay", "--port=27793", "--team=0", "--orders-test", `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ walked=[1-9]\d* flew=[1-9]\d* pings=1 reconnected=yes/, played.output);
  const kinds = await playedAgain(dir, path.join(dir, "rec", "orders.flr"));
  for (const kind of ["move", "@ping", "@pilot", "@dt", "@left", "@rejoined", "god_place"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});
