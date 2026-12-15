import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import dgram from "node:dgram";
import { ROOT } from "./lib/game.mjs";

test("an ENet client fights in the host's country, with the same bogs", { timeout: 240_000 }, async (t) => {
  const socket = dgram.createSocket("udp4");
  await new Promise((resolve) => socket.bind(0, "127.0.0.1", resolve));
  const port = socket.address().port;
  await new Promise((resolve) => socket.close(resolve));
  // (the render thread safe, as the unit tests run: headless Godot's dummy
  // meshes aren't thread-safe, and a client streaming the map in raced the
  // render thread into a crash on CI)
  const args = ["--headless", "--render-thread", "safe", "--path", ROOT, "--script", "tests/fixtures/biome-peer.gd", "--", "--no-stun", `--port=${port}`];
  const executable = process.env.GODOT || "godot";
  let hostOutput = "", clientOutput = "", client;
  const host = spawn(executable, [...args, "--aivai", "--seed=3", "--biome=marsh", "--listen", "--land-host"]);
  t.after(() => { host.kill(); client?.kill(); });
  host.stdout.on("data", (data) => {
    hostOutput += data;
    if (hostOutput.includes("LAND HOST ready") && !client) {
      client = spawn(executable, [...args, "--join=127.0.0.1", "--team=-1"]);
      client.stdout.on("data", (data) => { clientOutput += data; });
      client.stderr.on("data", (data) => { clientOutput += data; });
      // (the host stays up till the client has loaded and answered, or gone)
      client.on("exit", () => host.kill());
    }
  });
  host.stderr.on("data", (data) => { hostOutput += data; });
  await new Promise((resolve, reject) => { host.on("exit", resolve); host.on("error", reject); });
  if (client && client.exitCode === null) await new Promise((resolve) => client.on("exit", resolve));
  const hosted = JSON.parse(hostOutput.match(/LAND HOST (\{.*)/)?.[1] || "null");
  const joined = JSON.parse(clientOutput.match(/LAND CLIENT (\{.*)/)?.[1] || "null");
  assert.ok(hosted && joined, hostOutput + clientOutput);
  assert.equal(hosted.biome, "marsh");
  assert.ok(hosted.soft > 10000, "the fen has its bogs");
  assert.deepEqual(joined, hosted);
  assert.doesNotMatch(hostOutput + clientOutput, /SCRIPT ERROR/);
});
