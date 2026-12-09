import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import dgram from "node:dgram";
import { ROOT } from "./lib/game.mjs";

// A hosted battle runs its simulation in a process of its own (LocalServer
// relay): the host's game keeps the public port and passes every player's
// traffic through. The host's game joins it with the host's rights (its lobby
// settings and password reach it, and it starts the battle), and a player
// joining through the host's port, with the password, plays on the side they
// asked for. A wrong password is still turned away.

async function freePort() {
  const socket = dgram.createSocket("udp4");
  await new Promise((resolve) => socket.bind(0, "127.0.0.1", resolve));
  const port = socket.address().port;
  await new Promise((resolve) => socket.close(resolve));
  return port;
}

function run(args, env = {}) {
  const executable = process.env.GODOT || "godot";
  const proc = spawn(executable, ["--headless", "--path", ROOT, "--", "--no-stun", ...args],
    { env: { ...process.env, FL_DEBUG_NET: "1", ...env } });
  let output = "";
  proc.stdout.on("data", (d) => { output += d; });
  proc.stderr.on("data", (d) => { output += d; });
  const done = new Promise((resolve, reject) => {
    proc.on("error", reject);
    proc.on("exit", (code) => resolve({ code, output }));
  });
  return { proc, done, out: () => output };
}

const until = async (f, ms) => {
  const t0 = Date.now();
  while (!f() && Date.now() - t0 < ms) await new Promise((r) => setTimeout(r, 250));
  return f();
};

test("a hosted battle's simulation runs apart, and players join it through the host's port", { timeout: 420_000 }, async (t) => {
  const port = await freePort();
  const host = run(["--host", "--relay", `--port=${port}`, "--team=0", "--players=2", "--password=abc", "--quit-after=70"],
    { FL_DEBUG_LOCAL_SERVER: "1" });
  t.after(() => host.proc.kill());
  assert.ok(await until(() => /relay door open on/.test(host.out()), 180_000), host.out());
  // (the simulation's own words go to its log file on Windows, not here:
  // what the host's game says is what's checked)
  assert.ok(await until(() => /connected to the host, registering as/.test(host.out()), 60_000), host.out());
  const wrong = run([`--join=127.0.0.1`, `--port=${port}`, "--team=1", "--password=nope", "--quit-after=10"]);
  t.after(() => wrong.proc.kill());
  assert.ok(await until(() => /wants a password \(wrong: true\)/.test(wrong.out()), 60_000), wrong.out());
  wrong.proc.kill();
  const client = run([`--join=127.0.0.1`, `--port=${port}`, "--team=1", "--password=abc", "--quit-after=30"]);
  t.after(() => client.proc.kill());
  const [h, c] = await Promise.all([host.done, client.done]);
  const hostLine = h.output.match(/^CLIENT entities=.*$/m)?.[0];
  const clientLine = c.output.match(/^CLIENT entities=.*$/m)?.[0];
  assert.ok(hostLine, h.output);
  assert.ok(clientLine, c.output);
  assert.match(hostLine, / team=0 mine=[1-9]/);
  assert.match(clientLine, / team=1 mine=[1-9]/);
  // the simulation goes once the host's game has: not left running
  const pid = Number(h.output.match(/launched pid=(\d+)/)?.[1] ?? 0);
  assert.ok(pid > 0, h.output);
  const alive = () => { try { process.kill(pid, 0); return true; } catch { return false; } };
  assert.ok(await until(() => !alive(), 20_000), `the battle's simulation (pid ${pid}) outlived the host's game`);
  assert.doesNotMatch(h.output + c.output, /SCRIPT ERROR/);
});
