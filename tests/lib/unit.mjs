// The unit tests (tests/unit/*.gd, scripts/test/unit_runner.gd) as node
// tests: one Godot runs a set of the files, and each test it reports shows
// up here as a test of its own, with the errors that failed it.
//
// They're split between four Godots, so that they run side by side and no one
// of them holds CI up: every other file (HALVES) in unit.test.mjs and
// unit-half.test.mjs, and the slow few (those that look over every vehicle's
// model, which they share: RosterModels) in unit-slow.test.mjs. A file that
// grows slow joins SLOW.
// The few that check building in slices on a thread of its own (SLICED) run
// in the fourth, unit-sliced.test.mjs, with the render thread left on: the
// others run with the renderer on the main thread, where slicing is off.

import assert from "node:assert/strict";
import { readdirSync } from "node:fs";
import { run } from "./scene.mjs";

export const SLOW = ["vehicle_materials", "gun_crews", "model_lod", "vehicle_sockets"];
export const SLICED = ["vehicle_stock", "client_loading", "decor_box_grid", "sliced_packing", "sliced_bases", "vehicles_ahead"];

/** The rest, dealt out by name to two Godots: a new file lands in one or the other by itself. */
export const HALVES = [[], []];
readdirSync(new URL("../unit/", import.meta.url))
  .filter((f) => f.endsWith(".gd"))
  .map((f) => f.slice(0, -3))
  .filter((f) => !SLOW.includes(f) && !SLICED.includes(f))
  .sort()
  .forEach((f, i) => HALVES[i % 2].push(f));

/** FL_UNIT's files (unset: null) that `pick` keeps. */
export function named(pick) {
  return process.env.FL_UNIT ? process.env.FL_UNIT.split(",").filter(pick) : null;
}

/** Runs the unit test files `args` pick (--only=, --skip=), as subtests of `t`.
 * renderThread keeps Godot's own render thread (SlicedBuild needs it). */
export async function unitTests(t, args, { renderThread = false } = {}) {
  if (process.env.FL_UNIT_GREP) args.push(`--grep=${process.env.FL_UNIT_GREP}`);
  // (the renderer on the main thread: headless, Godot's stand-in renderer
  // keeps its meshes in lists that aren't safe from two threads, and with a
  // render thread of its own a mesh made on the main thread while the render
  // thread filled another now and then lost one, or crashed the run. The unit
  // tests check what's built, not the render thread, so they don't need it,
  // all but SLICED's)
  const engine = renderThread ? [] : ["--render-thread", "safe"];
  const { code, output } = await run("res://scripts/test/unit_runner.tscn", { engine, args, timeout: 590_000 });
  const results = [];
  let running = null;
  for (const line of output.split("\n")) {
    const m = line.match(/^UNIT (run |ok  |FAIL|!   ) (.*)$/);
    if (!m) continue;
    if (m[1] === "run ") running = m[2];
    else if (m[1] === "!   ") results.at(-1)?.errors.push(m[2]);
    else {
      const [, name, ms] = m[2].match(/^(\S+) (\d+) ms$/) ?? [undefined, m[2], 0];
      results.push({ name, ok: m[1] === "ok  ", ms: Number(ms), errors: [] });
      running = null;
    }
  }
  for (const r of results) {
    await t.test(r.name, () => assert.ok(r.ok, r.errors.join("\n") || "failed"));
  }
  assert.equal(running, null, `${running} never finished (exit code ${code})\n${output.slice(-4000)}`);
  assert.match(output, /^UNIT DONE/m, output.slice(-4000));
  assert.equal(code, 0, `exit code ${code}`);
}
