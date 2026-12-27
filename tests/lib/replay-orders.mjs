// Plays a battle as a person would and plays it again from its orders: what
// replay-orders*.test.mjs share. (A file for each kind of battle, as each
// takes a minute or more: CI runs them side by side.)

import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import path from "node:path";
import { ROOT } from "./game.mjs";
import { checkReplay } from "./replay.mjs";

export function run(args, extra = []) {
  const executable = process.env.GODOT || "godot";
  return new Promise((resolve, reject) => {
    const game = spawn(executable, [...extra, "--path", ROOT, "--", ...args], { stdio: ["ignore", "pipe", "pipe"] });
    let output = "";
    game.stdout.on("data", (d) => { output += d; });
    game.stderr.on("data", (d) => { output += d; });
    game.on("error", reject);
    game.on("exit", (code) => resolve({ code, output }));
  });
}

/** Plays the battle in `dir` again from its orders: the kinds of order it held. */
export async function playedAgain(dir, orders) {
  const again = await run([`--play-orders=${orders}`, `--check-replay=${path.join(dir, "rec")}`], ["--headless", "--fixed-fps", "30"]);
  assert.equal(again.code, 0, again.output);
  return checkReplay(again.output, orders);
}
