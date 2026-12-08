// A bot: a program that commands one side of an arena battle. It runs as a
// process of its own, in any language, and talks JSON, one object per line:
//
//   runner -> bot   {"type":"start", "team":0, "side":"Coalition", "seed":7, "rules":{...}, "decision_seconds":2, "time_limit":1800}
//   runner -> bot   {"type":"observe", "obs":{...}, "results":[...]}     (results: what came of its last orders)
//   bot -> runner   {"orders":[...]}                                     (one line for every observe)
//   runner -> bot   {"type":"end", "winner":0, "score":{...}}
//
// Anything else a bot prints on stdout is ignored, and stderr is kept in its
// log. A bot that answers late gives no orders that decision (its men fight on
// under their own leaders); one that crashes gives none for the rest of the
// battle. The game holds still while it thinks, so a slow bot only loses the
// orders it was late with, never game time.

import { spawn } from "node:child_process";
import fs from "node:fs";
import path from "node:path";

export class BotProcess {
  /**
   * `command`: [program, ...args], run in `cwd`. `log`: a file for its stderr
   * and the runner's notes on it.
   */
  constructor({ command, cwd, log, env = {} }) {
    this.name = command.join(" ");
    this.lateCount = 0;
    this.badCount = 0;
    this.dead = false;
    this.#log = log ? fs.createWriteStream(log, { flags: "a" }) : null;
    this.#proc = spawn(command[0], command.slice(1), {
      cwd,
      stdio: ["pipe", "pipe", "pipe"],
      env: { ...process.env, ...env },
    });
    this.#proc.on("error", (err) => this.#die(`could not start: ${err.message}`));
    this.#proc.on("exit", (code, sig) => this.#die(`exited (code ${code}${sig ? `, ${sig}` : ""})`));
    this.#proc.stdin.on("error", () => {});
    this.#proc.stderr.on("data", (c) => this.#log?.write(c));
    this.#proc.stdout.on("data", (c) => this.#onData(c));
  }

  #proc;
  #log;
  #buf = "";
  #waiting = null; // resolve of the decision being waited for

  note(text) {
    this.#log?.write(`[runner] ${text}\n`);
  }

  #die(why) {
    if (this.dead) return;
    this.dead = true;
    this.note(why);
    this.#waiting?.(null);
    this.#waiting = null;
  }

  #onData(chunk) {
    this.#buf += chunk.toString();
    if (this.#buf.length > 4_000_000) {
      this.note("more than 4 MB of output without a line end: cut");
      this.#buf = "";
    }
    let nl;
    while ((nl = this.#buf.indexOf("\n")) >= 0) {
      const line = this.#buf.slice(0, nl).trim();
      this.#buf = this.#buf.slice(nl + 1);
      if (!line.startsWith("{")) continue;
      let msg;
      try {
        msg = JSON.parse(line);
      } catch {
        this.badCount++;
        this.note(`not JSON: ${line.slice(0, 200)}`);
        continue;
      }
      if (!("orders" in msg)) continue;
      const resolve = this.#waiting;
      this.#waiting = null;
      if (resolve) resolve(msg);
      // (an answer with nobody waiting is a late one: dropped)
    }
  }

  #send(msg) {
    if (this.dead) return;
    this.#proc.stdin.write(JSON.stringify(msg) + "\n");
  }

  start(info) {
    this.#send({ type: "start", ...info });
  }

  /**
   * Shows the bot the battle and waits up to `timeoutMs` for its orders.
   * Late, crashed or garbled: no orders. Returns { orders, ms, late }.
   */
  async decide(obs, results, timeoutMs) {
    if (this.dead) return { orders: [], ms: 0, late: false, dead: true };
    const t0 = performance.now();
    const answer = new Promise((resolve) => {
      this.#waiting = resolve;
    });
    this.#send({ type: "observe", obs, results });
    let timer;
    const late = new Promise((resolve) => {
      timer = setTimeout(() => resolve("late"), timeoutMs);
    });
    const got = await Promise.race([answer, late]);
    clearTimeout(timer);
    const ms = Math.round(performance.now() - t0);
    if (got === "late") {
      this.#waiting = null;
      this.lateCount++;
      this.note(`t=${obs.t}: no orders within ${timeoutMs} ms`);
      return { orders: [], ms, late: true };
    }
    if (got === null) return { orders: [], ms, late: false, dead: true };
    if (!Array.isArray(got.orders)) {
      this.badCount++;
      return { orders: [], ms, late: false };
    }
    return { orders: got.orders, ms, late: false, note: typeof got.note === "string" ? got.note.slice(0, 500) : undefined };
  }

  end(info) {
    this.#send({ type: "end", ...info });
    setTimeout(() => this.kill(), 2000).unref();
  }

  kill() {
    if (!this.dead) this.#proc.kill();
    this.#log?.end();
  }
}

/** The command an entrant's bot runs as, relative to its own folder. */
export function botCommand(entrant, root) {
  const cwd = path.resolve(root, entrant.dir ?? ".");
  return { command: entrant.command, cwd };
}
