import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { promisify } from "node:util";
import { ROOT } from "./lib/game.mjs";

test("men on the march veer to cover they pass and the squad still arrives together", async () => {
  const { stdout, stderr } = await promisify(execFile)(process.env.GODOT || "godot", [
    "--headless", "--fixed-fps", "30", "--path", ROOT, "--quit-after", "3000",
    "res://tests/fixtures/squad-leapfrog.tscn", "--", "--static", "--scenario=trenches", "--seed=3",
  ], { timeout: 180_000 });
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error/);
  assert.match(stdout, /SQUAD_LEAPFROG passed/);
});
