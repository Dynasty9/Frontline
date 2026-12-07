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
    .filter((f) => /\.test\.mjs$/.test(f))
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

function readTimes() {
  try {
    return JSON.parse(readFileSync(TIMES, "utf8"));
  } catch {
    return {};
  }
}

/** Runs one file in its own node --test; resolves with its output and time. */
function runFile(file) {
  return new Promise((resolve) => {
    const start = Date.now();
    const child = spawn(process.execPath, ["--test", file], { cwd: here, env: process.env });
    let out = "";
    child.stdout.on("data", (d) => (out += d));
    child.stderr.on("data", (d) => (out += d));
    child.on("close", (code) => resolve({ file, code, out, secs: (Date.now() - start) / 1000 }));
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
  await Promise.all(
    Array.from({ length: Math.min(jobs, queue.length) }, async () => {
      while (queue.length) {
        const r = await runFile(queue.shift());
        results.push(r);
        process.stdout.write(`\n── ${r.file} (${r.secs.toFixed(1)} s${r.code ? `, FAILED: exit ${r.code}` : ""})\n${r.out}`);
      }
    }),
  );
  console.log(`\n── ${results.length} files in ${((Date.now() - t0) / 1000).toFixed(0)} s, ${jobs} at a time`);
  for (const r of [...results].sort((a, b) => b.secs - a.secs)) {
    console.log(`${r.code ? "FAIL" : "  ok"}  ${r.secs.toFixed(1).padStart(6)} s  ${r.file}`);
  }
  if (opt["write-times"]) {
    for (const r of results) times[r.file] = Math.round(r.secs);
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
