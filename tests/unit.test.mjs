// The unit tests (tests/unit/*.gd): logic checked straight on the classes that
// hold it, every one in a single Godot (scripts/test/unit_runner.gd), so a test
// costs its own code, not an engine start and a battle load. Each shows up here
// as a test of its own, with the errors that failed it.
//
//   FL_UNIT=hnav,flight node --test unit.test.mjs   only those files
//   FL_UNIT_GREP=corridor node --test unit.test.mjs  only tests named so

import { test } from "node:test";
import assert from "node:assert/strict";
import { run } from "./lib/scene.mjs";

test("unit tests", { timeout: 600_000 }, async (t) => {
  const args = [];
  if (process.env.FL_UNIT) args.push(`--only=${process.env.FL_UNIT}`);
  if (process.env.FL_UNIT_GREP) args.push(`--grep=${process.env.FL_UNIT_GREP}`);
  const { code, output } = await run("res://scripts/test/unit_runner.tscn", { args, timeout: 590_000 });
  const results = [];
  let running = null;
  for (const line of output.split("\n")) {
    const m = line.match(/^UNIT (run |ok  |FAIL|!   ) (.*)$/);
    if (!m) continue;
    if (m[1] === "run ") running = m[2];
    else if (m[1] === "!   ") results.at(-1)?.errors.push(m[2]);
    else {
      const [, name, ms] = m[2].match(/^(\S+) (\d+) ms$/) ?? [, m[2], 0];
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
});
