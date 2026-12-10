// A bot: a program that commands one side of an arena battle. It runs as a
// process of its own, in any language, and plays through the game's bot API
// (scripts/game/bots/bot_api.gd) as any program on the machine could: it connects
// to 127.0.0.1:FL_GAME_PORT, says hello with FL_SIDE and FL_TOKEN, and from
// then on looks (observe) and gives orders (act) whenever it likes.
//
// The battle doesn't wait for it. A bot that thinks for two seconds has lost
// two seconds of battle; one that crashes leaves its men to fight on under
// their own leaders. Its stdout and stderr are kept in its log.

import { spawn } from "node:child_process";
import fs from "node:fs";

export class BotProcess {
  /**
   * `command`: [program, ...args], run in `cwd`, told where the game is by
   * `game` ({ port, side, token, name }). `log`: a file for its output.
   */
  constructor({ command, cwd, log, game, env = {} }) {
    this.name = command.join(" ");
    this.dead = false;
    this.#log = log ? fs.createWriteStream(log, { flags: "a" }) : null;
    this.#proc = spawn(command[0], command.slice(1), {
      cwd,
      stdio: ["ignore", "pipe", "pipe"],
      env: {
        ...process.env,
        ...env,
        FL_GAME_PORT: String(game.port),
        FL_SIDE: String(game.side),
        FL_TOKEN: game.token,
        FL_NAME: game.name ?? "",
      },
    });
    this.#proc.on("error", (err) => this.#die(`could not start: ${err.message}`));
    this.#proc.on("exit", (code, sig) => this.#die(`exited (code ${code}${sig ? `, ${sig}` : ""})`));
    this.#proc.stdout.on("data", (c) => this.#log?.write(c));
    this.#proc.stderr.on("data", (c) => this.#log?.write(c));
  }

  #proc;
  #log;

  #die(why) {
    if (this.dead) return;
    this.dead = true;
    this.#log?.write(`\n[runner] bot ${why}\n`);
  }

  kill() {
    if (!this.dead) this.#proc.kill();
    this.dead = true;
    this.#log?.end();
  }
}
