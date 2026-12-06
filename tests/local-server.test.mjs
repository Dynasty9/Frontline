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
  // The battlefield was built before the battle was handed over (the
  // simulation says how long it then held it), not after. (Not judged by the
  // clock: with other tests running, either wait can be anything.)
  assert.match(ahead.output, /LOAD \(held for its battle\)/, "the battlefield was laid out before Start");
  assert.doesNotMatch(after.output, /LOAD \(held for its battle\)/);
});
