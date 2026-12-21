// Holds a battle's worst frames to a budget (hitch-budget.json), so a new
// stutter can't creep in unnoticed: a model built in one go as it comes into
// view, a mesh read back from the renderer, a rebuild that does everything
// at once. It plays an AI battle with the views on (the dummy renderer on a
// virtual screen: the game's own scripts are what's measured, not the GPU),
// with --hitch-log, whose last line is the battle's tally (PerfProbe.summary):
// each view system's worst frame and how many frames it took more than 16 ms
// of, and the meshes read back once the battle was on.
//
// It needs a quiet machine (timings), so it runs in a job of its own in CI
// (check.yml, "Hitch guard"), and elsewhere only with FL_HITCH_GUARD=1. A
// shared CI runner still stalls now and then for reasons of its own (a frame
// of 70 ms one run and 88 the next, in systems nothing had touched), so a
// battle over budget is played again, and only what's over in both fails it:
// a hitch the code makes comes back, a runner's stall doesn't.
//
//   FL_HITCH_GUARD=1 GODOT=godot node --test hitch-guard.test.mjs
//
// On Linux without a screen it runs under xvfb-run. FL_HITCH_LOG=PATH keeps
// the log (CI uploads it when the test fails; a second battle's goes beside
// it, -again.jsonl).
import test from "node:test";
import assert from "node:assert/strict";
import { spawn } from "node:child_process";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { ROOT } from "./lib/game.mjs";

const budget = JSON.parse(fs.readFileSync(new URL("./hitch-budget.json", import.meta.url), "utf8"));
const on = process.env.FL_HITCH_GUARD === "1";

/** The tally from the end of a hitch log (null if the game never wrote one). */
export function summaryOf(text) {
  const lines = text.trim().split("\n").reverse();
  for (const line of lines) {
    try {
      const row = JSON.parse(line);
      if (row.summary) return row.summary;
    } catch {
      // (a line cut short as the game was stopped)
    }
  }
  return null;
}

/** Every way the tally is over budget, by what's over (system and measure), in words. */
export function overBudgetBy(summary, b = budget) {
  const out = new Map();
  for (const [system, v] of Object.entries(summary.views)) {
    const worst = b.worst_ms[system] ?? b.worst_ms.default;
    if (v.worst_ms > worst) out.set(`${system} worst`, `${system}: a ${v.worst_ms} ms frame at ${v.at} s (budget ${worst} ms)`);
    const over = b.frames_over_16ms[system] ?? b.frames_over_16ms.default;
    if (v.over > over) out.set(`${system} over`, `${system}: ${v.over} frames over 16 ms (budget ${over})`);
  }
  if (summary.readbacks > b.readbacks) out.set("readbacks", `${summary.readbacks} meshes read back from the renderer (budget ${b.readbacks})`);
  return out;
}

/** Every way the tally is over budget, in words (none: within it). */
export function overBudget(summary, b = budget) {
  return [...overBudgetBy(summary, b).values()];
}

/** What's over budget in both battles, in words. */
export function overInBoth(first, second, b = budget) {
  const a = overBudgetBy(first, b);
  return [...overBudgetBy(second, b)].filter(([k]) => a.has(k)).map(([k, v]) => `${v}; first battle: ${a.get(k)}`);
}

test("the budget check names what's over it", () => {
  const s = { views: { grass: { worst_ms: 10, at: 5, over: 0 }, "new thing": { worst_ms: 120, at: 61.2, over: 9 } }, readbacks: 0 };
  assert.deepEqual(overBudget(s), [
    "new thing: a 120 ms frame at 61.2 s (budget 40 ms)",
    "new thing: 9 frames over 16 ms (budget 5)",
  ]);
  assert.equal(summaryOf('{"second":1}\n{"summary":{"views":{}}}\n').views.constructor, Object);
  // a stall in one battle only passes; one in both fails
  const again = { views: { grass: { worst_ms: 95, at: 7, over: 0 }, "new thing": { worst_ms: 110, at: 60, over: 2 } }, readbacks: 0 };
  assert.deepEqual(overInBoth(s, again), [
    "new thing: a 110 ms frame at 60 s (budget 40 ms); first battle: new thing: a 120 ms frame at 61.2 s (budget 40 ms)",
  ]);
});

/** Plays the battle once, its hitch log at `log`: the battle's tally. */
async function battle(log) {
  const godot = process.env.GODOT || "godot";
  const game = ["--path", ROOT, "--rendering-driver", "dummy", "--audio-driver", "Dummy", "--resolution", "640x360", "--",
    "--local-server", "--map-size=2048", "--team=-1", "--seed=3", `--hitch-log=${log}`, "--hitch-ms=50", `--quit-after=${budget.battle_s}`];
  const virtual = process.platform === "linux" && !process.env.DISPLAY;
  const [cmd, args] = virtual ? ["xvfb-run", ["-a", "-s", "-screen 0 1280x720x24", godot, ...game]] : [godot, game];
  const out = [];
  const live = log + '.out';
  const sam = log + '.stalls';
  fs.writeFileSync(live, '');
  const sampler = spawn('sudo', ['-n', 'python3', '-I', path.join(ROOT, 'tools/stall_sampler.py'), sam, live], { stdio: 'inherit' });
  const sampled = new Promise((r) => sampler.on('close', r));
  // (a battle that hangs is stopped well before the job's own timeout, and
  // what the game printed last is shown, so the hang can be found)
  const limit_s = budget.battle_s + 420;
  let stuck = false;
  const code = await new Promise((resolve) => {
    const p = spawn(cmd, args, { stdio: ["ignore", "pipe", "pipe"], detached: true, env: { ...process.env, FL_DEBUG_SLOW_BUILD: "1", FL_DEBUG_MODELS: "1", MALLOC_TOP_PAD_: "67108864", MALLOC_TRIM_THRESHOLD_: "4294967296", MALLOC_MMAP_THRESHOLD_: "33554432", GLIBC_TUNABLES: "glibc.pthread.stack_cache_size=1073741824" } });
    const timer = setTimeout(() => {
      stuck = true;
      try {
        process.kill(-p.pid, "SIGKILL");
      } catch {
        p.kill("SIGKILL");
      }
    }, limit_s * 1000);
    p.stdout.on("data", (d) => { out.push(d); fs.appendFileSync(live, d); });
    p.stderr.on("data", (d) => out.push(d));
    p.on("close", (c, signal) => {
      clearTimeout(timer);
      resolve(c ?? signal);
    });
  });
  const text = Buffer.concat(out).toString();
  await Promise.race([sampled, new Promise((r) => setTimeout(r, 90000))]);
  if (fs.existsSync(sam)) for (const l of fs.readFileSync(sam, 'utf8').split('\n')) console.log(`SAM ${l.slice(0, 420)}`);
  for (const l of text.split("\n")) if (/^(VJOB|STALL|BEAT|HAND|TP|SLOW SCENERY|SLOW BUILD|MODELPIECE|DECOR slow|DECOR slices|ENV)/.test(l) && !/t=0\.[01]/.test(l)) console.log(`TRACE ${l.slice(0, 900)}`);
  for (const l of fs.readFileSync(log, "utf8").split("\n")) if (l && !l.includes("\"second\"")) console.log(`HITCH ${l.slice(0, 700)}`);
  const tail = () => `\n--- the game's last output ---\n${text.split("\n").slice(-80).join("\n")}`;
  assert.ok(!stuck, `the battle was still going after ${limit_s} s, so it was stopped (hung?)${tail()}`);
  assert.doesNotMatch(text, /SCRIPT ERROR|Parse Error/, `the battle ran without script errors${tail()}`);
  assert.equal(code, 0, `the game quit cleanly${tail()}`);
  const summary = summaryOf(fs.readFileSync(log, "utf8"));
  assert.ok(summary && summary.frames > 1000, "the battle was measured");
  const worst = Object.entries(summary.views).sort((a, b) => b[1].worst_ms - a[1].worst_ms).slice(0, 8);
  console.log(`hitch guard: ${summary.frames} frames, ${summary.from}-${summary.to} s, frames over 33/50/100 ms ${Object.values(summary.frames_over_ms).join("/")}, readbacks ${summary.readbacks}`);
  for (const [k, v] of worst) console.log(`  ${k}: worst ${v.worst_ms} ms at ${v.at} s, ${v.over} frames over 16 ms`);
  return summary;
}

test("a battle's frames keep within the hitch budget", { skip: !on && "FL_HITCH_GUARD=1 runs it (it needs a quiet machine)", timeout: 30 * 60_000 }, async () => {
  const log = process.env.FL_HITCH_LOG || path.join(fs.mkdtempSync(path.join(os.tmpdir(), "hitch-")), "hitch.jsonl");
  const first = await battle(log);
  if (overBudget(first).length === 0) return;
  console.log(`over the hitch budget, so the battle is played again:\n  ${overBudget(first).join("\n  ")}`);
  const second = await battle(log.replace(/(\.jsonl)?$/, "-again.jsonl"));
  const over = overInBoth(first, second);
  assert.deepEqual(over, [], `over the hitch budget in both battles (tests/hitch-budget.json):\n  ${over.join("\n  ")}`);
});
