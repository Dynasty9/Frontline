import assert from "node:assert/strict";
import fs from "node:fs";

// Check the whole order log, including inputs and fingerprints between the
// last observer checkpoint and the end. Return the kinds for scenario checks.
export function checkReplay(output, orders) {
  const kinds = {};
  for (const line of fs.readFileSync(orders, "utf8").split("\n").slice(1).filter(Boolean)) {
    const kind = JSON.parse(line)[2];
    kinds[kind] = (kinds[kind] ?? 0) + 1;
  }
  assert.doesNotMatch(output, /SCRIPT ERROR/);
  const feed = output.split("\n").filter((l) => /ORDERFEED (done|drift|checkpoint.*(differ=[1-9]|missing=[1-9]))/.test(l)).join("\n");
  const result = feed.match(/ORDERFEED done checkpoints=([0-9]+) diverged_at=never orders_given=(\d+)\/(\d+) fingerprints=(\d+)\/(\d+) drift=never/);
  assert.ok(result, feed);
  const [, checkpoints, given, total, matched, checked] = result;
  assert.ok(Number(checkpoints) > 0, feed);
  assert.equal(given, total, feed);
  assert.ok(Number(checked) > 0, feed);
  assert.equal(matched, checked, feed);
  assert.equal(Number(checked), kinds["@sum"], feed);
  return kinds;
}
