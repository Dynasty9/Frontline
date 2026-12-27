import { test } from "node:test";
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { playedAgain, run } from "./lib/replay-orders.mjs";

// As replay-orders.test.mjs, for a battle hosted in the host's own game.

test("a hosted battle plays again exactly from its orders", { timeout: 600_000 }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const orders = path.join(dir, "battle.flr");
  const played = await run(["--host", "--port=27791", "--team=0", "--orders-test", `--record-orders=${orders}`, `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ .* reconnected=host/, played.output);
  const kinds = await playedAgain(dir, orders);
  for (const kind of ["move", "@ping", "@dt", "@end"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});
