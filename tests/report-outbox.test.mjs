// Reports wait in the outbox until the matchmaker has them: a game that
// couldn't send (the matchmaker down) keeps its report on disk, and the next
// launch sends it, once.
import { test } from "node:test";
import assert from "node:assert/strict";
import { execFile } from "node:child_process";
import { createServer } from "node:http";
import { promisify } from "node:util";
import { mkdtemp, readdir, rm } from "node:fs/promises";
import { tmpdir } from "node:os";
import path from "node:path";
import { ROOT } from "./lib/game.mjs";

// a stand-in matchmaker: answers `status`, and notes every report it's sent
async function matchmaker(status) {
  const got = [];
  const server = createServer((req, res) => {
    let text = "";
    req.on("data", (c) => (text += c));
    req.on("end", () => {
      try {
        got.push({ route: req.url, body: JSON.parse(text) });
      } catch {
        got.push({ route: req.url, body: null });
      }
      res.writeHead(status, { "content-type": "application/json" });
      res.end(status === 200 ? '{"ok":true}' : '{"error":"down"}');
    });
  });
  await new Promise((r) => server.listen(0, "127.0.0.1", r));
  return { got, url: `http://127.0.0.1:${server.address().port}`, close: () => new Promise((r) => { server.close(r); server.closeAllConnections(); }) };
}

async function play(home, url, extra) {
  // (the deliberate error makes the run's own verdict a failure: that's expected)
  const { stdout, stderr } = await promisify(execFile)(process.env.GODOT || "godot", [
    "--headless", "--path", ROOT, "--", "--scenario=stress", "--units=4", "--stress-mode=idle",
    "--port=19493", "--report-errors", `--matchmaker=${url}`, "--no-stun", "--quit-after=12", ...extra,
  ], { timeout: 120_000, env: { ...process.env, XDG_DATA_HOME: home, APPDATA: home } }).catch((e) => {
    if (e.killed || e.stdout === undefined) throw e;
    return e;
  });
  assert.doesNotMatch(stdout + stderr, /SCRIPT ERROR|Parse Error/);
}

async function outbox(home) {
  const found = [];
  async function walk(dir) {
    for (const e of await readdir(dir, { withFileTypes: true }).catch(() => [])) {
      const p = path.join(dir, e.name);
      if (e.isDirectory()) await walk(p);
      else if (path.basename(dir) === "outbox" && e.name.endsWith(".json")) found.push(p);
    }
  }
  await walk(home);
  return found;
}

test("a report the matchmaker couldn't take is kept and sent once at the next launch", { timeout: 300_000 }, async (t) => {
  const home = await mkdtemp(path.join(tmpdir(), "frontline-outbox-"));
  t.after(() => rm(home, { recursive: true, force: true }));

  const down = await matchmaker(503);
  await play(home, down.url, ["--test-error=1"]);
  await down.close();
  const tried = down.got.filter((g) => g.route === "/errors");
  assert.ok(tried.length >= 1, "the game tried to send its error report");
  const id = tried[0].body.report_id;
  assert.match(id, /^[0-9a-f]{16}$/);
  const waiting = await outbox(home);
  assert.ok(waiting.length >= 1, "the report waits in the outbox");

  const up = await matchmaker(200);
  await play(home, up.url, []);
  await up.close();
  const sent = up.got.filter((g) => g.route === "/errors" && g.body?.report_id === id);
  assert.equal(sent.length, 1, "the waiting report arrived, once");
  assert.ok(sent[0].body.reports.some((r) => /Deliberate test error/.test(r.message ?? JSON.stringify(r))));
  assert.deepEqual(await outbox(home), [], "and left the outbox");
});
