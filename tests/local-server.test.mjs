import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { ROOT } from "./lib/game.mjs";

// A single-player battle's simulation is a process of its own. One started
// while the menu is up (the standby) lays the battlefield out before Start
// is pressed, and the battle then takes that battlefield over: it must be
// the battle the same seed gives when it's laid out after Start.

function battle(extra, what = ["--seed=3"]) {
  const executable = process.env.GODOT || "godot";
  const args = ["--headless", "--path", ROOT, "--", "--local-server", ...what, "--team=0", "--quit-after=12", ...extra];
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

// The battle laid out after Start, in a simulation started for it: what the
// others must come out as. (Played once, for both tests.) Each test plays its
// battles side by side: they're separate processes, and nothing here goes by
// the clock.
let plain = null;
const fresh = () => (plain ??= battle([]));

test("a battle takes over the battlefield its simulation laid out ahead", { timeout: 420_000 }, async () => {
  const [after, ahead] = await Promise.all([fresh(), battle(["--prewarm=ready"])]);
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

// A battle's simulation has compiled the game, which a fresh one takes
// seconds over: when the battle is left it is kept, and the next battle is
// fought in it. It must be the battle a fresh simulation gives.
test("the next battle is fought in the last one's simulation, and is the same battle", { timeout: 420_000 }, async () => {
  const [first, again] = await Promise.all([fresh(), battle(["--rematch=3"])]);
  assert.equal(again.code, 0, again.output);
  assert.doesNotMatch(again.output, /SCRIPT ERROR/);
  assert.match(again.output, /REMATCH at t=/);
  assert.match(again.output, /battle's simulation kept as the standby/);
  assert.match(again.output, /child standing by again/);
  assert.equal(again.output.match(/LOCAL_SERVER launched pid=/g)?.length, 1, "one simulation process for both battles");
  assert.equal(client(again.output), client(first.output), "the same battle, twelve seconds in");
});

// A mission's ground is laid out ahead too, while its briefing is open; its
// forces and works go onto it, and the routes round them, once it's started.
test("a mission takes over the ground laid out for it, and is the same mission", { timeout: 420_000 }, async () => {
  const mission = ["--mission=bridgehead"];
  const [after, ahead] = await Promise.all([battle([], mission), battle(["--prewarm=ready"], mission)]);
  for (const run of [after, ahead]) {
    assert.equal(run.code, 0, run.output);
    assert.doesNotMatch(run.output, /SCRIPT ERROR/);
  }
  assert.match(ahead.output, /its battlefield laid out ahead/);
  assert.match(ahead.output, /LOAD \(held for its battle\)/);
  assert.doesNotMatch(after.output, /LOAD \(held for its battle\)/);
  assert.ok(client(after.output), after.output);
  assert.equal(client(ahead.output), client(after.output), "the same mission, twelve seconds in");
});
