import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { ROOT } from "./lib/game.mjs";

// A single-player battle's simulation is a process of its own. One started
// while the menu is up (the standby) lays the battlefield out before Start
// is pressed, and the battle then takes that battlefield over: it must be
// the battle the same seed gives when it's laid out after Start.

function battle(extra) {
  const executable = process.env.GODOT || "godot";
  const args = ["--headless", "--path", ROOT, "--", "--local-server", "--seed=3", "--team=0", "--quit-after=12", ...extra];
  return new Promise((resolve, reject) => {
    const game = spawn(executable, args, { env: { ...process.env, FL_DEBUG_LOCAL_SERVER: "1", FL_DEBUG_LOAD: "1" } });
    let output = "";
    game.stdout.on("data", (data) => { output += data; });
    game.stderr.on("data", (data) => { output += data; });
    game.on("error", reject);
    game.on("exit", (code) => resolve({ code, output }));
  });
}

const client = (output) => output.match(/^CLIENT entities=.*$/m)?.[0];
const builtAfter = (output) => Number(output.match(/LOAD view: \d+ entities built (\d+) ms/)?.[1]);

test("a battle takes over the battlefield its simulation laid out ahead", { timeout: 420_000 }, async () => {
  const after = await battle([]);
  const ahead = await battle(["--prewarm=ready"]);
  for (const run of [after, ahead]) {
    assert.equal(run.code, 0, run.output);
    assert.doesNotMatch(run.output, /SCRIPT ERROR/);
  }
  assert.doesNotMatch(after.output, /laid out ahead/);
  assert.match(ahead.output, /battle handed to the standby/);
  assert.match(ahead.output, /its battlefield laid out ahead/, "the standby's battlefield was the battle's");
  assert.ok(client(after.output), after.output);
  assert.equal(client(ahead.output), client(after.output), "the same battle, twelve seconds in");
  // (laid out after Start the player's copy waits out the laying out: several
  // seconds on any computer. Ahead, it has only its own building to do.)
  assert.ok(builtAfter(ahead.output) < builtAfter(after.output) * 0.6,
    `built ${builtAfter(ahead.output)} ms after Start, laid out ahead; ${builtAfter(after.output)} ms laid out after it`);
});
