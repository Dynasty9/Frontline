import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { ROOT } from "./lib/game.mjs";

test("wheeled vehicles turn round in a street and back along a bridge to a spot behind them", async () => {
  const { stdout, stderr } = await promisify(execFile)(process.env.GODOT || "godot", [
    "--headless", "--fixed-fps", "30", "--path", ROOT, "--quit-after", "3000",
    "res://tests/fixtures/vehicle-turnaround.tscn", "--", "--scenario=trenches", "--seed=3", "--static",
  ], { timeout: 180_000 });
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error/);
  assert.match(stdout, /VEHICLE_TURNAROUND passed/);
});
