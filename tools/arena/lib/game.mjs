// A headless Frontline driven through its test port (scripts/test/test_port.gd),
// for the AI benchmark: the same wire as tests/lib/game.mjs, without the test
// runner's hooks, plus the arena's commands (observe, act, rules, spot, score).
//
//   const game = await ArenaGame.start({ replay: "results/w50/replays/m01-g1" });
//   await game.load({ battle: true, seed: 7, agents: [0, 1] });
//   const obs = await game.observe(0);
//   await game.act(0, [{ t: "move", squads: [1], pos: [10, 40] }]);
//   await game.step(2);
//   await game.close();
//
// GODOT names the Godot 4.7 executable (on Windows, the _console.exe build).

import { spawn } from "node:child_process";
import net from "node:net";
import path from "node:path";
import os from "node:os";

export const ROOT = path.resolve(import.meta.dirname, "..", "..", "..");
const READY = /TESTPORT listening 127\.0\.0\.1:(\d+)/;

export class ArenaGame {
  /**
   * Starts a headless game with its test port open. `replay`: a folder to
   * record the battle into (the game's own recording, played back with
   * `godot --path . -- --replay=FOLDER`). `args` go after the `--`.
   */
  static async start({ replay = "", args = [], godot = process.env.GODOT || "godot", timeout = 180_000, nice = true } = {}) {
    const extra = replay ? [`--record-replay=${path.resolve(replay)}`] : [];
    const proc = spawn(godot, ["--headless", "--fixed-fps", "30", "--path", ROOT, "--", "--test-port=0", ...extra, ...args], {
      stdio: ["ignore", "pipe", "pipe"],
    });
    // a tournament runs several at once: keep out of the way of whoever uses the machine
    if (nice && proc.pid) {
      try {
        os.setPriority(proc.pid, os.constants.priority.PRIORITY_BELOW_NORMAL);
      } catch {}
    }
    const game = new ArenaGame(proc);
    try {
      await game.#connect(await game.#waitForPort(timeout));
    } catch (err) {
      proc.kill();
      throw err;
    }
    return game;
  }

  #proc;
  #closed = null;
  #sock = null;
  #inbuf = "";
  #pending = [];
  #exit;
  #nextId = 1;
  /** The game's last few hundred lines of output. */
  output = [];
  errors = 0;

  constructor(proc) {
    this.#proc = proc;
    this.#exit = new Promise((resolve) => proc.on("exit", (code) => resolve(code)));
    const keep = (chunk) => {
      for (const line of chunk.toString().split(/\r?\n/)) {
        if (line === "") continue;
        this.output.push(line);
        if (process.env.FL_ARENA_VERBOSE) console.log(`[game] ${line}`);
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
    err.message += `\n--- the game's last output ---\n${this.output.slice(-30).join("\n")}`;
    return err;
  }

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

  /**
   * An AI-vs-AI battle with an agent commanding each side in `agents` (the
   * other keeps its AI commander): { battle: true, seed, agents: [0, 1],
   * ai_difficulty: "1:veteran", map_size }.
   */
  load(what) {
    return this.send("load", what);
  }

  /** Runs the battle on `seconds` of game time. */
  step(seconds) {
    return this.send("step", { seconds });
  }

  /** The battle as side `team` sees it. */
  observe(team) {
    return this.send("observe", { team });
  }

  /** Gives side `team`'s orders; one result for each. */
  async act(team, orders) {
    return (await this.send("act", { team, orders })).results;
  }

  /** What side `team` can build, train, research and call in. */
  rules(team) {
    return this.send("rules", { team });
  }

  /** A spot near [x, z] where side `team` may put a `kind` of building, or null. */
  async spot(team, kind, near, { yaw = 0, radius = 40 } = {}) {
    return (await this.send("spot", { team, kind, near, yaw, radius })).pos;
  }

  /** How the battle stands: FOBs, towns, value destroyed and lost per side, and who leads. */
  score() {
    return this.send("score");
  }

  stats() {
    return this.send("stats");
  }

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
