// The lobby's Ready and Start over ENet: a host and two players
// (tests/fixtures/lobby-ready.gd, the lobby without the game around it). One
// player readies up at once; the host presses Start while the other isn't,
// which names them to everyone and starts Net.READY_COUNTDOWN_S of countdown.
import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import dgram from "node:dgram";
import { ROOT } from "./lib/game.mjs";

async function freePort() {
  const socket = dgram.createSocket("udp4");
  await new Promise((resolve) => socket.bind(0, "127.0.0.1", resolve));
  const port = socket.address().port;
  await new Promise((resolve) => socket.close(resolve));
  return port;
}

// Runs the lobby; `readyAfter`: seconds the second player waits, once the
// countdown shows, before pressing Ready (-1: never). Resolves to each one's output.
async function lobby(t, readyAfter) {
  const port = await freePort();
  const exe = process.env.GODOT || "godot";
  const base = ["--headless", "--path", ROOT, "--script", "tests/fixtures/lobby-ready.gd", "--", `--port=${port}`];
  const out = { host: "", able: "", baker: "" };
  const procs = [];
  const run = (key, args) => {
    const p = spawn(exe, [...base, ...args]);
    p.stdout.on("data", (d) => { out[key] += d; });
    p.stderr.on("data", (d) => { out[key] += d; });
    procs.push(new Promise((resolve, reject) => { p.on("exit", resolve); p.on("error", reject); }));
    t.after(() => p.kill());
    return p;
  };
  run("host", ["--role=host"]);
  while (!out.host.includes("LOBBY host listening")) await new Promise((r) => setTimeout(r, 100));
  run("able", ["--role=client", "--name=Able"]);
  // Able in and ready first, so Baker is the one the host waits on
  while (!out.host.includes("Able is ready.")) await new Promise((r) => setTimeout(r, 100));
  run("baker", ["--role=client", "--name=Baker", `--ready-after=${readyAfter}`]);
  await Promise.all(procs);
  const all = out.host + out.able + out.baker;
  assert.doesNotMatch(all, /SCRIPT ERROR/, all);
  return out;
}

function shared(out) {
  const all = out.host + out.able + out.baker;
  // the host is told who isn't ready, and so is everyone else
  assert.match(out.host, /LOBBY host pressed start: waiting on Baker, countdown 25\.0/, all);
  for (const who of ["host", "able", "baker"]) assert.match(out[who], /chat system Not ready: Baker\. The battle starts in 25 seconds/, all);
  // both players see the countdown, and each other's ready state
  for (const who of ["Able", "Baker"]) assert.match(all, new RegExp(`LOBBY ${who} saw countdown 2\\d\\.\\d ready=\\{"Able":true,"Baker":false,"Host":true\\}`), all);
  assert.match(all, /LOBBY Able started/, all);
  assert.match(all, /LOBBY Baker started/, all);
}

test("the battle starts as soon as the last player readies up during the countdown", { timeout: 90_000 }, async (t) => {
  const out = await lobby(t, 3);
  shared(out);
  assert.match(out.able, /chat system Baker is ready\./);
  const s = Number(out.host.match(/LOBBY host started=true after ([\d.]+) s unready=\[\]/)?.[1]);
  assert.ok(s >= 2.5 && s < 10, out.host);
});

test("the battle starts when the countdown runs out, ready or not", { timeout: 90_000 }, async (t) => {
  const out = await lobby(t, -1);
  shared(out);
  const s = Number(out.host.match(/LOBBY host started=true after ([\d.]+) s unready=\["Baker"\]/)?.[1]);
  assert.ok(s >= 24.5 && s < 30, out.host);
});
