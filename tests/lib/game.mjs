// Drives the game through its test port (scripts/test/test_port.gd): starts a
// headless copy with --test-port=0, reads the port it took from its output,
// connects, and sends one JSON command per line. Game time moves only on step(),
// in exact 1/30 s ticks, so a seed replays the same battle every time.
//
//   const game = await Game.start();
//   await game.load({ scenario: "attack", seed: 3 });
//   await game.step(30);
//   const { squads } = await game.query("squads", { team: 1 });
//   await game.close();
//
// Starting a game is the dearest thing a test does (the engine compiles every
// script first: several seconds), and each load builds a whole new battle, so
// a test file starts one game and loads it afresh for each of its tests:
//
//   const game = sharedGame();   // started before the file's tests, closed after
//   test("...", async () => { await game.load(...); ... });
//
// Where a test needs games of its own, Game.startMany starts them together, so
// their start-ups overlap.
//
// A check that fails throws before the test's own close(), and a game left
// running holds its socket open, which keeps node --test waiting for ever. So
// this module adds an `after` hook to every file that uses it, which closes
// whatever games the file's tests left running. It runs before the file's own
// `after` hooks, and a second close() just returns the exit code, so their
// checks of it still work. A test can close its game sooner, failed or not,
// with t.after(() => game.close()).
//
// GODOT names the Godot 4.7 executable (on Windows, the _console.exe build).

import { spawn } from "node:child_process";
import net from "node:net";
import path from "node:path";
import assert from "node:assert/strict";
import { after, before } from "node:test";

export const ROOT = path.resolve(import.meta.dirname, "..", "..");
const READY = /TESTPORT listening 127\.0\.0\.1:(\d+)/;

/** Every game started that hasn't quit yet. */
const running = new Set();
after(() => Promise.all([...running].map((game) => game.close())));

// The tests' expectations are what the game does with its native extension
// (tools/build_native.py), as CI builds it. Without it the game falls back on
// GDScript perception and AStar3D routes: the same rules, but a close fight
// can go another way (a breacher caught by a grenade thrown back out of the
// door, where in CI he got in), so a scenario's counters can fall short. The
// first game a file starts says so, rather than leave a failure unexplained.
let nativeChecked = false;
async function checkNative(game) {
  if (nativeChecked) return;
  nativeChecked = true;
  const { native } = await game.hello();
  if (native === false)
    console.warn(
      "The native extension isn't loaded, so these games run its GDScript fallbacks (as on macOS and in a browser), " +
        "and a close fight can go another way than in CI. On Windows or Linux, build it with " +
        "`python tools/build_native.py` and re-import (`godot --headless --path . --import`).",
    );
}

/** A position for an order: [x, z] on the ground. */
export const v3 = (x, z) => ({ v3: [x, z] });

/**
 * One game for every test in the file: started before them, and closed after,
 * where it must exit cleanly (code 0: no script error anywhere in the file).
 * Use it as the game itself; it's there from the first test on.
 */
export function sharedGame(options) {
  let game;
  before(async () => {
    game = await Game.start(options);
  });
  after(async () => {
    if (game) assert.equal(await game.close(), 0, "the game's exit code");
  });
  return new Proxy(
    {},
    {
      get(_, key) {
        if (!game) throw new Error("the shared game starts in before(): use it inside a test");
        const v = game[key];
        return typeof v === "function" ? v.bind(game) : v;
      },
    },
  );
}

export class Game {
  /**
   * Starts a headless game and connects to its test port. `args` go after the `--`.
   * `arena` (256 or 512): every scenario it loads is laid out on a square that
   * many metres across rather than the full map, unless the load says
   * otherwise (`map_size: 1024`). A scenario's set piece is the same there, and
   * the load takes a few hundred milliseconds rather than a few seconds (most
   * of a load is building the routes over the whole map). FL_NO_ARENA=1 loads
   * full maps anyway, to see a test hold on both.
   */
  static async start({ args = [], godot = process.env.GODOT || "godot", timeout = 120_000, arena = 0 } = {}) {
    const proc = spawn(godot, ["--headless", "--fixed-fps", "30", "--path", ROOT, "--", "--test-port=0", ...args], {
      stdio: ["ignore", "pipe", "pipe"],
    });
    const game = new Game(proc);
    game.arena = process.env.FL_NO_ARENA ? 0 : arena;
    try {
      await game.#connect(await game.#waitForPort(timeout));
    } catch (err) {
      proc.kill(); // (one that opened its port but couldn't be reached would wait there for nobody)
      throw err;
    }
    running.add(game);
    game.#exit.then(() => running.delete(game));
    await checkNative(game);
    return game;
  }

  /**
   * Starts `n` games at once, with the same options as start(): their
   * start-ups overlap, so two take hardly longer than one. If any fails to
   * start, the others are closed again and the error thrown.
   */
  static async startMany(n, options = {}) {
    const started = await Promise.allSettled(Array.from({ length: n }, () => Game.start(options)));
    const failed = started.find((r) => r.status === "rejected");
    if (failed) {
      await Promise.all(started.filter((r) => r.status === "fulfilled").map((r) => r.value.close()));
      throw failed.reason;
    }
    return started.map((r) => r.value);
  }

  /** The arena its scenarios load on (0: the full map). */
  arena = 0;
  #proc;
  #closed = null;
  #sock = null;
  #inbuf = "";
  #pending = []; // [resolve, reject, timer, cmd] in the order sent: replies come back in order
  #exit;
  #nextId = 1;
  /** The game's output so far (the last few hundred lines), for failure messages. */
  output = [];
  /** Script errors the game has counted since it started (every reply carries it). */
  errors = 0;

  constructor(proc) {
    this.#proc = proc;
    this.#exit = new Promise((resolve) => proc.on("exit", (code) => resolve(code)));
    const keep = (chunk) => {
      for (const line of chunk.toString().split(/\r?\n/)) {
        if (line === "") continue;
        this.output.push(line);
        if (process.env.FL_TEST_VERBOSE) console.log(`[game] ${line}`);
      }
      if (this.output.length > 400) this.output.splice(0, this.output.length - 400);
    };
    proc.stdout.on("data", keep);
    proc.stderr.on("data", keep);
  }

  #waitForPort(timeout) {
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => fail(new Error("the game never opened its test port")), timeout);
      const fail = (err) => {
        clearTimeout(timer);
        this.#proc.kill();
        reject(this.#withOutput(err));
      };
      const look = (chunk) => {
        const m = READY.exec(chunk.toString());
        if (m) {
          clearTimeout(timer);
          this.#proc.stdout.off("data", look);
          resolve(Number(m[1]));
        }
      };
      this.#proc.stdout.on("data", look);
      this.#proc.on("error", (err) => fail(err));
      this.#exit.then((code) => fail(new Error(`the game quit (exit code ${code}) before opening its test port`)));
    });
  }

  #connect(port) {
    return new Promise((resolve, reject) => {
      this.#sock = net.createConnection({ host: "127.0.0.1", port }, resolve);
      this.#sock.setNoDelay(true);
      this.#sock.on("error", reject);
      this.#sock.on("data", (chunk) => this.#onData(chunk));
      this.#sock.on("close", () => {
        for (const [, reject, timer, cmd] of this.#pending.splice(0)) {
          clearTimeout(timer);
          reject(this.#withOutput(new Error(`the game hung up during "${cmd}"`)));
        }
      });
    });
  }

  #onData(chunk) {
    this.#inbuf += chunk.toString();
    let nl;
    while ((nl = this.#inbuf.indexOf("\n")) >= 0) {
      const line = this.#inbuf.slice(0, nl);
      this.#inbuf = this.#inbuf.slice(nl + 1);
      const p = this.#pending.shift();
      if (!p) continue;
      const [resolve, reject, timer, cmd] = p;
      clearTimeout(timer);
      const reply = JSON.parse(line);
      this.errors = reply.errors ?? this.errors;
      if (reply.ok) resolve(reply);
      else reject(new Error(`${cmd}: ${reply.error}`));
    }
  }

  #withOutput(err) {
    err.message += `\n--- the game's last output ---\n${this.output.slice(-40).join("\n")}`;
    return err;
  }

  /**
   * Sends a command and waits for its reply (rejecting if the game says it
   * failed). A long step on a big map takes a while: `timeout` is in real ms.
   */
  send(cmd, fields = {}, { timeout = 600_000 } = {}) {
    return new Promise((resolve, reject) => {
      const timer = setTimeout(() => reject(this.#withOutput(new Error(`no reply to "${cmd}" in ${timeout} ms`))), timeout);
      this.#pending.push([resolve, reject, timer, cmd]);
      this.#sock.write(JSON.stringify({ cmd, id: this.#nextId++, ...fields }) + "\n");
    });
  }

  hello() {
    return this.send("hello");
  }

  /** A fresh battle: { scenario } | { mission } | { battle: true } (AI against AI), with seed, play, static, map_size... */
  load(what) {
    if (this.arena && what.scenario && what.map_size === undefined) what = { ...what, map_size: this.arena };
    return this.send("load", what);
  }

  /** Runs the game on: `seconds` of game time (or { ticks }). */
  step(seconds) {
    return this.send("step", typeof seconds === "object" ? seconds : { seconds });
  }

  /** Gives an order as team 0's or team 1's commander: order(0, "move", { squads: [1], pos: v3(10, 40) }). */
  order(team, t, fields = {}) {
    return this.send("order", { team, t, ...fields });
  }

  /** Damage done outright to a soldier, a vehicle or a structure (all it has, unless `amount`). */
  hurt(entity, amount) {
    return this.send("hurt", amount === undefined ? { entity } : { entity, amount });
  }

  /** What's on the field: "world", "squads", "soldiers", "vehicles" or "structures", with { team, kind, ids }. */
  query(what, filters = {}) {
    return this.send("query", { what, ...filters });
  }

  /** The behaviour counters (world.stat) and the after-action summary. */
  stats() {
    return this.send("stats");
  }

  /** A fingerprint of the whole simulation: two runs from one seed agree on it tick for tick. */
  async hash() {
    return (await this.send("hash")).hash;
  }

  /** Types a line into the in-game console and returns what it printed, a line a string. */
  async console(line) {
    return (await this.send("console", { line })).out;
  }

  /** Script errors counted so far, and the last few of them. */
  scriptErrors() {
    return this.send("errors");
  }

  /**
   * Quits the game and returns its exit code (0: no script errors, no failed
   * checks). Closing it again only returns the code again.
   */
  close() {
    this.#closed ??= this.#quit();
    return this.#closed;
  }

  async #quit() {
    if (this.#sock && !this.#sock.destroyed) {
      await this.send("quit", {}, { timeout: 30_000 }).catch(() => {});
      this.#sock.end();
    }
    const killer = setTimeout(() => this.#proc.kill(), 30_000);
    const code = await this.#exit;
    clearTimeout(killer);
    return code;
  }
}
