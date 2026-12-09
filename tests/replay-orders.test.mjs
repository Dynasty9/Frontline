import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { ROOT } from "./lib/game.mjs";

// Every battle is kept as its orders (BattleOrders: its start settings and
// every input a player gave), and plays again from them exactly, StarCraft's
// way. A battle is played as a person would (scripts/test/orders_test.gd:
// orders with positions no round number reaches, a ping an AI ally answers,
// the battle sped up and slowed down; in a single-player battle also a
// commander dropped and walked by hand, a tank driven by hand, and the
// player's connection dropped and taken up again), recorded as it's played;
// then it's played again from its orders and compared with that recording at
// every checkpoint, every soldier and vehicle byte for byte.

function run(args, extra = []) {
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

const feed = (output) => output.split("\n").filter((l) => /ORDERFEED (done|drift|checkpoint.*(differ=[1-9]|missing=[1-9]))/.test(l)).join("\n");

async function playedAgain(dir, orders) {
  const kinds = {};
  for (const line of fs.readFileSync(orders, "utf8").split("\n").slice(1).filter(Boolean)) {
    const kind = JSON.parse(line)[2];
    kinds[kind] = (kinds[kind] ?? 0) + 1;
  }
  const again = await run([`--play-orders=${orders}`, `--check-replay=${path.join(dir, "rec")}`], ["--headless", "--fixed-fps", "30"]);
  assert.equal(again.code, 0, again.output);
  assert.doesNotMatch(again.output, /SCRIPT ERROR/);
  assert.match(again.output, /ORDERFEED done checkpoints=([1-9]\d*) diverged_at=never/, feed(again.output));
  // The orders file's own fingerprints (one every 2 s of battle) all match too.
  const sums = again.output.match(/fingerprints=(\d+)\/(\d+) drift=(\S+)/);
  assert.ok(sums && Number(sums[2]) > 0 && sums[1] === sums[2] && sums[3] === "never", feed(again.output));
  return kinds;
}

test("a single-player battle plays again exactly from its orders", { timeout: 600_000 }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const played = await run(["--local-server", "--seed=3", "--team=0", "--orders-test", `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ walked=[1-9]\d* flew=[1-9]\d* pings=1 reconnected=yes/, played.output);
  const kinds = await playedAgain(dir, path.join(dir, "rec", "orders.flr"));
  for (const kind of ["move", "assault", "@ping", "@pilot", "@dt", "@left", "@joined", "drop", "pilot", "god_place"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});

test("a hosted battle plays again exactly from its orders", { timeout: 600_000 }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const orders = path.join(dir, "battle.flr");
  const played = await run(["--host", "--port=27791", "--team=0", "--orders-test", `--record-orders=${orders}`, `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ .* reconnected=host/, played.output);
  const kinds = await playedAgain(dir, orders);
  for (const kind of ["move", "@ping", "@dt", "@end"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});

test("a hosted battle run in a process of its own plays again exactly from its orders", { timeout: 600_000 }, async () => {
  // (as hosting from the menu runs it: the host's game is one of its players,
  // and drops out and comes back like any other)
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "fl-orders-"));
  const played = await run(["--host", "--relay", "--port=27793", "--team=0", "--orders-test", `--record-replay=${path.join(dir, "rec")}`], ["--headless"]);
  assert.equal(played.code, 0, played.output);
  assert.doesNotMatch(played.output, /SCRIPT ERROR/);
  assert.match(played.output, /ORDERS TEST gave=\d+ walked=[1-9]\d* flew=[1-9]\d* pings=1 reconnected=yes/, played.output);
  const kinds = await playedAgain(dir, path.join(dir, "rec", "orders.flr"));
  for (const kind of ["move", "@ping", "@pilot", "@dt", "@left", "@rejoined", "god_place"]) {
    assert.ok(kinds[kind] > 0, `the orders kept ${kind}: ${JSON.stringify(kinds)}`);
  }
  fs.rmSync(dir, { recursive: true, force: true });
});
