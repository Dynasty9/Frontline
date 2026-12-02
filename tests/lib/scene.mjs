// Runs a Godot scene, or the game with switches, as one test: it passes when
// the run ends by itself with exit code 0, prints none of the engine's error
// lines, and prints the line `pass` names (the scene's own word that it got to
// the end and every check held). Most test scenes say so with a line such as
// `NAV_LRU passed` or `AIRCRAFT FLIGHT 40 checks, 0 failures`, so the line is
// the proof the checks ran, not only that nothing crashed.
//
//   scene("the navigation cache keeps LRU order", "fixtures/navigation-lru.tscn", /NAV_LRU passed/);
//   scene("a mission plays itself", "--", /^FINAL/m, { engine: ["--fixed-fps", "30"], args: ["--mission=skyhook"] });
//
// `path` is relative to tests/ (or res://..., or "--" for the game itself);
// `args` go to the game after `--`, `engine` to Godot before the scene.
// `strict` also fails on any engine `ERROR:` line (the mocap scenes, whose
// assets must import cleanly). Tables of these live in scenes-*.test.mjs.

import { spawn } from "node:child_process";
import assert from "node:assert/strict";
import { test } from "node:test";
import { ROOT } from "./game.mjs";

const ERRORS = /SCRIPT ERROR|SHADER ERROR|Parse Error|Assertion failed|TESTRUN failed/;

export function run(path, { engine = [], args = [], timeout = 120_000 } = {}) {
  const target = path === "--" ? [] : [path.startsWith("res://") ? path : `res://tests/${path}`];
  const argv = ["--headless", "--path", ROOT, ...engine, ...target, ...(args.length ? ["--", ...args] : [])];
  return new Promise((resolve, reject) => {
    const child = spawn(process.env.GODOT || "godot", argv, { stdio: ["ignore", "pipe", "pipe"] });
    let output = "";
    child.stdout.on("data", (d) => { output += d; });
    child.stderr.on("data", (d) => { output += d; });
    const timer = setTimeout(() => child.kill("SIGKILL"), timeout);
    child.once("error", reject);
    child.once("exit", (code, signal) => {
      clearTimeout(timer);
      resolve({ code: signal ? `killed (${signal}, after ${timeout / 1000} s?)` : code, output });
    });
  });
}

export function scene(title, path, pass, options = {}) {
  test(title, { timeout: (options.timeout ?? 120_000) + 10_000 }, async () => {
    const { code, output } = await run(path, options);
    const tail = output.slice(-6000);
    assert.equal(code, 0, `exit code ${code}\n${tail}`);
    assert.doesNotMatch(output, options.strict ? new RegExp(`${ERRORS.source}|ERROR:`) : ERRORS, tail);
    assert.match(output, pass, tail);
  });
}
