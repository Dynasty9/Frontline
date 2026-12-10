// The game updates itself by patch: from a release's manifest and pack
// (tools/patch_pack.mjs) it fetches only the pieces it doesn't have, rebuilds
// the release's files and installs them, and takes the whole zip whenever a
// patch can't be trusted or isn't worth it (scripts/autoload/updater.gd,
// update_patch.gd). Each test serves two releases from a local stand-in for
// GitHub, starts the game as the older one over a stand-in executable, and
// looks at what it fetched and what it installed.

import { test } from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import { createHash } from "node:crypto";
import { mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import http from "node:http";
import os from "node:os";
import path from "node:path";
import { pack } from "../tools/patch_pack.mjs";
import { ROOT } from "./lib/game.mjs";
import { noise, zip } from "./lib/patch-fixtures.mjs";

const sha256 = (data) => createHash("sha256").update(data).digest("hex");

// the game this computer would be sent: Linux's has the same shape as Windows's
const PLATFORM = { win32: "windows", darwin: "macos" }[process.platform] ?? "linux";
const EXE = PLATFORM === "windows" ? "Frontline.exe" : "Frontline.x86_64";
const LIBRARY = PLATFORM === "windows" ? "frontline_sim.dll" : "libfrontline_sim.so";

// v1.0.0, and v1.0.1 a day later: the executable grew a little near its start
// and changed a little near its end, and the library is as it was
const OLD_EXE = noise(6 << 20, 10);
const NEW_EXE = Buffer.concat([OLD_EXE.subarray(0, 1 << 20), noise(3000, 11), OLD_EXE.subarray(1 << 20, 5 << 20), noise(1 << 16, 12), OLD_EXE.subarray((5 << 20) + (1 << 16))]);
const LIB = noise(1 << 19, 13);
const release = (exe) => [
  { path: EXE, data: exe },
  { path: LIBRARY, data: LIB },
  { path: "LICENSE", data: Buffer.from("MIT") },
];

/**
 * Serves releases as GitHub does: /vX.Y.Z/<file>, the big files by way of a
 * redirect, ranges honoured. `files` is {"/v1.0.1/name": Buffer}; `requests`
 * collects what was asked for ({path, range, bytes}).
 */
async function serve(files) {
  const requests = [];
  const server = http.createServer((req, res) => {
    const url = new URL(req.url, "http://x");
    let where = url.pathname;
    if (where.startsWith("/storage")) where = where.slice(8);
    else if (/\.(pack|zip)$/.test(where)) {
      res.writeHead(302, { location: `/storage${where}` }).end();
      return;
    }
    const data = files[where];
    if (!data) {
      requests.push({ path: where, range: null, bytes: 0 });
      res.writeHead(404).end();
      return;
    }
    const m = /^bytes=(\d+)-(\d+)$/.exec(req.headers.range ?? "");
    const body = m ? data.subarray(Number(m[1]), Number(m[2]) + 1) : data;
    requests.push({ path: where, range: m ? [Number(m[1]), Number(m[2])] : null, bytes: body.length });
    res.writeHead(m ? 206 : 200, { "content-length": body.length, "content-type": "application/octet-stream" }).end(body);
  });
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  return { url: `http://127.0.0.1:${server.address().port}`, requests, close: () => server.close() };
}

/** What a release puts on GitHub for this platform, under /v<version>/. */
function published(version, files) {
  const { manifest, parts } = pack(files, { platform: PLATFORM, version });
  const at = `/v${version}/Frontline-${PLATFORM}`;
  return { [`${at}.zip`]: zip(files), [`${at}.manifest.json`]: Buffer.from(JSON.stringify(manifest)), [`${at}.pack`]: Buffer.concat(parts) };
}

/** The matchmaker's release.json for v1.0.1, as release_json.py writes it. */
function releaseJson(base, files) {
  const entry = (name) => {
    const data = files[`/v1.0.1/${name}`];
    return { name, url: `${base}/v1.0.1/${name}`, size: data.length, sha256: sha256(data) };
  };
  return {
    version: "1.0.1",
    assets: { [PLATFORM]: entry(`Frontline-${PLATFORM}.zip`) },
    patches: { [PLATFORM]: { manifest: entry(`Frontline-${PLATFORM}.manifest.json`), pack: entry(`Frontline-${PLATFORM}.pack`) } },
  };
}

/**
 * Runs the game as v1.0.0 over a stand-in installation (`installed`:
 * {name: Buffer}) until it has updated itself or given up. Returns what the
 * updater said, what the server was asked for and the folder's files after.
 */
async function update(files, installed, { mangle = (r) => r } = {}) {
  const server = await serve(files);
  files["/release.json"] = Buffer.from(JSON.stringify(mangle(releaseJson(server.url, files))));
  const dir = mkdtempSync(path.join(os.tmpdir(), "frontline-update-"));
  for (const [name, data] of Object.entries(installed)) writeFileSync(path.join(dir, name), data);
  const args = ["--headless", "--path", ROOT, "--", "--game-version=1.0.0", `--update-api=${server.url}/release.json`, `--update-target=${path.join(dir, EXE)}`, `--matchmaker=${server.url}`, `--port=0`];
  const child = spawn(process.env.GODOT || "godot", args, { stdio: ["ignore", "pipe", "pipe"], env: { ...process.env, FL_DEBUG_ONLINE: "1" } });
  let output = "";
  try {
    await new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(new Error(`the update never finished:\n${output.slice(-3000)}`)), 90_000);
      const read = (d) => {
        output += d;
        if (/UPDATER (v\S+ installed|update failed)/.test(output)) {
          clearTimeout(timer);
          resolve();
        }
      };
      child.stdout.on("data", read);
      child.stderr.on("data", read);
      child.once("error", reject);
      child.once("exit", () => reject(new Error(`the game quit before it updated:\n${output.slice(-3000)}`)));
    });
    const said = output.split("\n").filter((line) => line.startsWith("UPDATER "));
    const after = Object.fromEntries([EXE, LIBRARY].map((name) => [name, readFileSync(path.join(dir, name))]));
    return { said, requests: server.requests, after };
  } finally {
    child.removeAllListeners("exit");
    child.kill("SIGKILL");
    server.close();
    rmSync(dir, { recursive: true, force: true });
  }
}

const both = () => ({ ...published("1.0.0", release(OLD_EXE)), ...published("1.0.1", release(NEW_EXE)) });
const fetchedFrom = (requests, suffix) => requests.filter((r) => r.path.endsWith(suffix)).reduce((a, r) => a + r.bytes, 0);

test("an update fetches only the pieces that changed", { timeout: 120_000 }, async () => {
  const r = await update(both(), { [EXE]: OLD_EXE, [LIBRARY]: LIB });
  assert.ok(r.after[EXE].equals(NEW_EXE), `the new executable wasn't installed\n${r.said.join("\n")}`);
  assert.ok(r.after[LIBRARY].equals(LIB));
  assert.match(r.said.join("\n"), /patched from v1\.0\.0/);
  assert.equal(fetchedFrom(r.requests, ".zip"), 0, "the whole download was fetched as well");
  const fetched = fetchedFrom(r.requests, ".pack");
  // 3000 new bytes and 64 KB of changed ones, and the pieces they sit in
  assert.ok(fetched > 60_000 && fetched < 700_000, `fetched ${fetched} bytes of a ${NEW_EXE.length} byte game`);
  assert.ok(r.requests.filter((q) => q.path.endsWith(".pack")).every((q) => q.range), "the pack was asked for whole");
});

test("a copy whose files aren't the release's takes the whole download", { timeout: 120_000 }, async () => {
  // someone (or a failing disk) has changed the executable: none of it is trusted
  const mine = Buffer.from(OLD_EXE);
  mine[12345] ^= 1;
  const r = await update(both(), { [EXE]: mine, [LIBRARY]: LIB });
  assert.ok(r.after[EXE].equals(NEW_EXE), `the new executable wasn't installed\n${r.said.join("\n")}`);
  assert.match(r.said.join("\n"), /no patch: it would fetch/);
  assert.equal(fetchedFrom(r.requests, ".pack"), 0);
  assert.ok(fetchedFrom(r.requests, ".zip") > NEW_EXE.length);
});

test("a release from before patches is updated by the whole download", { timeout: 120_000 }, async () => {
  const files = both();
  delete files[`/v1.0.0/Frontline-${PLATFORM}.manifest.json`];
  const r = await update(files, { [EXE]: OLD_EXE, [LIBRARY]: LIB });
  assert.ok(r.after[EXE].equals(NEW_EXE), `the new executable wasn't installed\n${r.said.join("\n")}`);
  assert.match(r.said.join("\n"), /no patch: v1\.0\.0 has no manifest/);
  assert.equal(fetchedFrom(r.requests, ".pack"), 0);
});

test("a patch that comes out wrong is thrown away for the whole download", { timeout: 120_000 }, async () => {
  // the pack on the server isn't the one the manifest describes
  const files = both();
  const key = `/v1.0.1/Frontline-${PLATFORM}.pack`;
  files[key] = Buffer.from(files[key]).fill(7);
  const r = await update(files, { [EXE]: OLD_EXE, [LIBRARY]: LIB });
  assert.ok(r.after[EXE].equals(NEW_EXE), `the new executable wasn't installed\n${r.said.join("\n")}`);
  assert.match(r.said.join("\n"), /no patch: (A part of the update|The patched game)/);
  assert.ok(fetchedFrom(r.requests, ".zip") > NEW_EXE.length);
});

test("a missing library is fetched on its own", { timeout: 120_000 }, async () => {
  const r = await update(both(), { [EXE]: OLD_EXE });
  assert.match(r.said.join("\n"), /patched from v1\.0\.0/);
  const fetched = fetchedFrom(r.requests, ".pack");
  assert.ok(fetched > LIB.length && fetched < LIB.length + 700_000, `fetched ${fetched} bytes`);
  assert.ok(r.after[EXE].equals(NEW_EXE) && r.after[LIBRARY].equals(LIB), "the executable and the library weren't both installed");
});
