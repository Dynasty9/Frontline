// A headless Frontline battle, as it plays for everyone, with its bot API open
// (scripts/game/bots/bot_api.gd) for programs to command one side or both. The
// battle runs at its own pace from the moment it's laid out: nothing here
// steps it or holds it still.
//
//   const game = await LiveGame.start({ seed: 7, botSides: [0], levels: ["1:veteran"], replay: "out/g1/replay" });
//   const api = await BotApi.connect(game.port);
//   ...
//   await game.close();
//
// GODOT names the Godot 4.7 executable (on Windows, the _console.exe build).

import { spawn } from "node:child_process";
import crypto from "node:crypto";
import path from "node:path";
import os from "node:os";

export const ROOT = path.resolve(import.meta.dirname, "..", "..", "..");
const READY = /BOTAPI listening 127\.0\.0\.1:(\d+)/;

export class LiveGame {
  /**
   * Starts a battle: AI against AI, except on `botSides`, which programs
   * command through the bot API. `levels`: the AI commanders' levels, as
   * --ai-difficulty takes them ("1:veteran"). `replay`: a folder to record the
   * battle into (watched with `godot --path . -- --replay=FOLDER`). `speed`:
   * how many seconds of battle to a second of the clock (the same ticks). Each seat
   * gets a token of its own (game.tokens), so a bot can take only its side.
   */
  static async start({
    seed = 1,
    mapSize = 1024,
    botSides = [0, 1],
    levels = [],
    replay = "",
    orders = "",
    speed = 1,
    args = [],
    godot = process.env.GODOT || "godot",
    timeout = 180_000,
    nice = true,
  } = {}) {
    const tokens = { 0: token(), 1: token(), referee: token() };
    const extra = [`--seed=${seed}`, `--map-size=${mapSize}`, `--bot-api=0`];
    if (botSides.length) extra.push(`--bot-sides=${botSides.join(",")}`);
    if (levels.length) extra.push(`--ai-difficulty=${levels.join(",")}`);
    if (replay) extra.push(`--record-replay=${path.resolve(replay)}`);
    if (orders) extra.push(`--record-orders=${path.resolve(orders)}`);
    // speed 1: the battle keeps the clock's time, as it does for players
    // (--max-fps keeps a headless game from spinning a core on empty frames).
    // Faster: the same 1/30 s ticks, run `speed` times as often (--fixed-fps
    // 30 makes every frame exactly one tick, --max-fps paces them); a machine
    // that can't keep up plays it slower, never coarser.
    const pace = speed === 1 ? ["--max-fps", "60"] : ["--fixed-fps", "30", "--max-fps", String(Math.round(30 * speed))];
    const proc = spawn(godot, ["--headless", ...pace, "--path", ROOT, "--", "--aivai", ...extra, ...args], {
      stdio: ["ignore", "pipe", "pipe"],
      env: { ...process.env, FL_BOT_TOKENS: Object.entries(tokens).map(([k, v]) => `${k}:${v}`).join(",") },
    });
    // a tournament runs several at once: keep out of the way of whoever uses the machine
    if (nice && proc.pid) {
      try {
        os.setPriority(proc.pid, os.constants.priority.PRIORITY_BELOW_NORMAL);
      } catch {}
    }
    const game = new LiveGame(proc, tokens);
    try {
      game.port = await game.#waitForPort(timeout);
    } catch (err) {
      proc.kill();
      throw err;
    }
    return game;
  }

  #proc;
  #exit;
  port = 0;
  tokens;
  /** The game's last few hundred lines of output. */
  output = [];

  constructor(proc, tokens) {
    this.#proc = proc;
    this.tokens = tokens;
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
      const timer = setTimeout(() => fail(new Error("the game never opened its bot API")), timeout);
      const fail = (err) => {
        clearTimeout(timer);
        reject(this.withOutput(err));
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
      this.#exit.then((code) => fail(new Error(`the game quit (exit code ${code}) before opening its bot API`)));
    });
  }

  withOutput(err) {
    err.message += `\n--- the game's last output ---\n${this.output.slice(-30).join("\n")}`;
    return err;
  }

  /** Whether the game has quit. */
  get exited() {
    return this.#proc.exitCode !== null || this.#proc.signalCode !== null;
  }

  /** Waits for the game to quit (after the referee's finish), killing it if it doesn't. */
  async close({ wait = 60_000 } = {}) {
    const killer = setTimeout(() => this.#proc.kill(), wait);
    const code = await this.#exit;
    clearTimeout(killer);
    return code;
  }

  kill() {
    this.#proc.kill();
    return this.#exit;
  }
}

const token = () => crypto.randomBytes(12).toString("hex");
