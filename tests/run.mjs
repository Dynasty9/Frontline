// Runs the test files the way CI does: split into shards of about equal
// length by how long each file took last time (timings.json), and within a
// shard the longest first, so the long files don't start last and hold the
// whole run up. Node's own --test-shard deals the files out by name instead,
// which once left one shard six minutes long and another under two.
//
//   node run.mjs --shard=2/4     this shard's files (CI runs one per job)
//   node run.mjs                 every file
//   node run.mjs a.test.mjs ...  those files
//   node run.mjs --plan=4        print how 4 shards would split, run nothing
//   node run.mjs --write-times   also record each file's time in timings.json
//
// A file that runs far past its usual time (4 times it, or 5 minutes: --file-timeout=S
// sets one for all) is stopped, games and all, and its output so far printed,
// so a hang names itself in minutes rather than holding the shard until the
// job's timeout with nothing said. Every two minutes a line says what's running.
//
// Each file runs in its own `node --test`, as many at once as node would
// (a core spare), and its output is printed whole when it finishes. (Run
// with --import ./lib/low-priority.mjs, as npm test is, its files inherit
// the lower priority.) A file
// timings.json doesn't know yet counts as a middling one; it learns it at
// the next --write-times run (on a quiet machine, so the times are fair).

import { spawn } from "node:child_process";
import { readFileSync, readdirSync, writeFileSync } from "node:fs";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const TIMES = path.join(here, "timings.json");

const named = process.argv.slice(2).filter((a) => !a.startsWith("--"));
const opt = Object.fromEntries(
  process.argv
    .slice(2)
    .filter((a) => a.startsWith("--"))
    .map((a) => {
    const [k, v] = a.replace(/^--/, "").split("=");
    return [k, v ?? true];
  }),
);

/** Every test file node --test would find here. */
export function testFiles(dir = here) {
  return readdirSync(dir)
    .filter((f) => f.endsWith(".test.mjs"))
    .sort();
}

/**
 * Deals `files` into `n` shards of about equal length: longest first, each
 * onto the shard with least so far (ties by name, so every job agrees).
 * Each shard's list is longest first, the order to start them in.
 */
export function plan(files, times, n) {
  const known = files.map((f) => times[f]).filter((t) => t > 0).sort((a, b) => a - b);
  const middling = known.length ? known[known.length >> 1] : 10;
  const cost = (f) => (times[f] > 0 ? times[f] : middling);
  const order = [...files].sort((a, b) => cost(b) - cost(a) || a.localeCompare(b));
  const shards = Array.from({ length: n }, () => ({ files: [], total: 0 }));
  for (const f of order) {
    const s = shards.reduce((best, s) => (s.total < best.total ? s : best));
    s.files.push(f);
    s.total += cost(f);
  }
  return shards;
}

/** How long a file may run before it's taken to have hung (seconds). */
export function limitFor(file, times, override = 0) {
  return override > 0 ? override : Math.max(300, 4 * (times[file] ?? 0));
}

function readTimes() {
  try {
    return JSON.parse(readFileSync(TIMES, "utf8"));
  } catch {
    return {};
  }
}

const running = new Map(); // file -> start time

/**
 * Runs one file in its own node --test (a process group of its own, so the
 * games it starts go with it if it's stopped); resolves with its output and
 * time, and whether it ran out of time.
 */
function runFile(file, limit) {
  return new Promise((resolve) => {
    const start = Date.now();
    running.set(file, start);
    const child = spawn(process.execPath, ["--test", file], { cwd: here, env: process.env, detached: true });
    let out = "";
    let hung = false;
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (out += d));
    const timer = setTimeout(() => {
      hung = true;
      try {
        process.kill(-child.pid, "SIGKILL");
      } catch {
        child.kill("SIGKILL");
      }
    }, limit * 1000);
    child.on("close", (code) => {
      clearTimeout(timer);
      running.delete(file);
      resolve({ file, code: hung ? `timed out after ${limit} s` : code, out, secs: (Date.now() - start) / 1000 });
    });
  });
}

async function main() {
  const times = readTimes();
  const files = named.length ? named.map((f) => path.basename(f)) : testFiles();
  if (opt.plan) {
    for (const [i, s] of plan(files, times, Number(opt.plan)).entries()) {
      console.log(`shard ${i + 1}: ~${Math.round(s.total)} s of files`);
      for (const f of s.files) console.log(`  ${String(times[f] ?? "?").padStart(6)}  ${f}`);
    }
    return;
  }
  let mine = [...files].sort((a, b) => (times[b] ?? 0) - (times[a] ?? 0) || a.localeCompare(b));
  if (opt.shard) {
    const [i, n] = String(opt.shard).split("/").map(Number);
    mine = plan(files, times, n)[i - 1].files;
  }
  const jobs = Number(opt.jobs) || Math.max(1, os.availableParallelism() - 1);
  const results = [];
  const queue = [...mine];
  const t0 = Date.now();
  const beat = setInterval(() => {
    const now = Date.now();
    const list = [...running].map(([f, t]) => `${f} ${Math.round((now - t) / 1000)} s`).join(", ");
    console.log(`… ${Math.round((now - t0) / 1000)} s in, running: ${list || "nothing"}`);
  }, 120_000);
  await Promise.all(
    Array.from({ length: Math.min(jobs, queue.length) }, async () => {
      while (queue.length) {
        const f = queue.shift();
        const r = await runFile(f, limitFor(f, times, Number(opt["file-timeout"]) || 0));
        results.push(r);
        const why = typeof r.code === "string" ? `, TIMED OUT: stopped, ${r.code}` : r.code ? `, FAILED: exit ${r.code}` : "";
        process.stdout.write(`\n── ${r.file} (${r.secs.toFixed(1)} s${why})\n${r.out}`);
      }
    }),
  );
  clearInterval(beat);
  console.log(`\n── ${results.length} files in ${((Date.now() - t0) / 1000).toFixed(0)} s, ${jobs} at a time`);
  for (const r of [...results].sort((a, b) => b.secs - a.secs)) {
    console.log(`${typeof r.code === "string" ? "HUNG" : r.code ? "FAIL" : "  ok"}  ${r.secs.toFixed(1).padStart(6)} s  ${r.file}`);
  }
  if (opt["write-times"]) {
    for (const r of results) if (typeof r.code !== "string") times[r.file] = Math.round(r.secs);
    const sorted = Object.fromEntries(
      Object.keys(times)
        .filter((f) => testFiles().includes(f))
        .sort()
        .map((f) => [f, times[f]]),
    );
    writeFileSync(TIMES, JSON.stringify(sorted, null, 2) + "\n");
  }
  process.exitCode = results.some((r) => r.code) ? 1 : 0;
}

if (process.argv[1] && fileURLToPath(import.meta.url) === path.resolve(process.argv[1])) {
  await main();
}
