// How run.mjs splits the test files between CI's shards (no Godot here).

import { test } from "node:test";
import assert from "node:assert/strict";
import { limitFor, plan, testFiles } from "./run.mjs";

test("the shards come out about even, the longest file first in each", () => {
  const times = { "a.test.mjs": 150, "b.test.mjs": 100, "c.test.mjs": 60, "d.test.mjs": 50, "e.test.mjs": 40, "f.test.mjs": 10 };
  const shards = plan(Object.keys(times), times, 2);
  assert.deepEqual(
    shards.map((s) => s.total),
    [210, 200],
  );
  assert.deepEqual(shards[0].files, ["a.test.mjs", "d.test.mjs", "f.test.mjs"]);
  assert.deepEqual(shards[1].files, ["b.test.mjs", "c.test.mjs", "e.test.mjs"]);
});

test("every file is in exactly one shard, and a file with no time yet counts as a middling one", () => {
  const files = testFiles();
  const shards = plan([...files, "new.test.mjs"], { "unit.test.mjs": 150, "run.test.mjs": 1, "attack.test.mjs": 30 }, 4);
  const dealt = shards.flatMap((s) => s.files).sort();
  assert.deepEqual(dealt, [...files, "new.test.mjs"].sort());
  const newShard = shards.find((s) => s.files.includes("new.test.mjs"));
  assert.ok(newShard.total > 0);
});

test("every job splits the same way, whatever order the files were listed in", () => {
  const times = { "a.test.mjs": 5, "b.test.mjs": 5, "c.test.mjs": 5, "d.test.mjs": 5 };
  assert.deepEqual(plan(["d.test.mjs", "c.test.mjs", "b.test.mjs", "a.test.mjs"], times, 2), plan(Object.keys(times), times, 2));
});

test("a file is taken to have hung at four times its usual time, and never sooner than five minutes", () => {
  const times = { "slow.test.mjs": 200, "quick.test.mjs": 10 };
  assert.equal(limitFor("slow.test.mjs", times), 800);
  assert.equal(limitFor("quick.test.mjs", times), 300);
  assert.equal(limitFor("new.test.mjs", times), 300);
  assert.equal(limitFor("slow.test.mjs", times, 60), 60, "--file-timeout overrides it");
});
