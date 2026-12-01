import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { ROOT } from "./lib/game.mjs";

test("vehicles sent together form a column, go through a gap in turn and fan out at the end", async () => {
  const { stdout, stderr } = await promisify(execFile)(process.env.GODOT || "godot", [
    "--headless", "--fixed-fps", "30", "--path", ROOT, "--quit-after", "4000",
    "res://tests/fixtures/vehicle-column.tscn", "--", "--scenario=convoy", "--seed=3", "--static",
  ], { timeout: 240_000 });
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error/);
  assert.match(stdout, /VEHICLE_COLUMN passed/);
});
