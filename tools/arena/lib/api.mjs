// A client for the game's bot API (scripts/game/bots/bot_api.gd): one JSON object a
// line each way over a local socket. Bots, the runner's referee and the MCP
// server all talk to the game through it.
//
//   const api = await BotApi.connect(port);
//   await api.hello({ side: 0, token, name: "My bot" });
//   const obs = await api.observe();
//   await api.act([{ t: "move", squads: [1], pos: [10, 40] }]);
//
// The battle doesn't wait for anyone: every call is answered at once, and the
// battle has moved on by however long the caller took.

import net from "node:net";

export class BotApi {
  /** Connects to the game's bot API on 127.0.0.1:`port`. */
  static connect(port, { host = "127.0.0.1", timeout = 30_000 } = {}) {
    return new Promise((resolve, reject) => {
      const sock = net.connect({ host, port: Number(port) });
      const timer = setTimeout(() => {
        sock.destroy();
        reject(new Error(`no bot API on ${host}:${port}`));
      }, timeout);
      sock.once("connect", () => {
        clearTimeout(timer);
        sock.setNoDelay(true);
        resolve(new BotApi(sock));
      });
      sock.once("error", (err) => {
        clearTimeout(timer);
        reject(err);
      });
    });
  }

  #sock;
  #buf = "";
  #pending = new Map();
  #next = 1;
  closed = false;

  constructor(sock) {
    this.#sock = sock;
    sock.setEncoding("utf8");
    sock.on("data", (chunk) => {
      this.#buf += chunk;
      let nl;
      while ((nl = this.#buf.indexOf("\n")) >= 0) {
        const line = this.#buf.slice(0, nl).trim();
        this.#buf = this.#buf.slice(nl + 1);
        if (!line) continue;
        let msg;
        try {
          msg = JSON.parse(line);
        } catch {
          continue;
        }
        const p = this.#pending.get(msg.id);
        if (p) {
          this.#pending.delete(msg.id);
          p.resolve(msg);
        }
      }
    });
    const gone = () => {
      this.closed = true;
      for (const p of this.#pending.values()) p.reject(new Error("the game closed the connection"));
      this.#pending.clear();
    };
    sock.on("close", gone);
    sock.on("error", gone);
  }

  /** Sends one request; resolves with its reply (ok: false replies included). */
  call(cmd, args = {}) {
    if (this.closed) return Promise.reject(new Error("the game closed the connection"));
    const id = this.#next++;
    return new Promise((resolve, reject) => {
      this.#pending.set(id, { resolve, reject });
      this.#sock.write(JSON.stringify({ ...args, cmd, id }) + "\n");
    });
  }

  /** Takes a seat: side 0, 1 or "referee". Throws if the game refuses it. */
  async hello({ side, token = "", name = "" }) {
    const r = await this.call("hello", { side, token, name });
    if (!r.ok) throw new Error(`hello refused: ${r.error}`);
    return r;
  }

  status() {
    return this.call("status");
  }
  rules() {
    return this.call("rules");
  }
  observe() {
    return this.call("observe");
  }
  /** Orders, given at once: resolves with a result for each ({ ok, error? }). */
  async act(orders) {
    const r = await this.call("act", { orders });
    return r.results ?? orders.map(() => ({ ok: false, error: r.error }));
  }
  spot(kind, near, { yaw = 0, radius = 40 } = {}) {
    return this.call("spot", { kind, near, yaw, radius });
  }
  score() {
    return this.call("score");
  }
  /** (the referee) Ends the battle: its score and report; the game then quits. */
  finish() {
    return this.call("finish");
  }

  /** Waits until the battle is running (it loads for a while after launch). */
  async running({ timeout = 300_000, every = 250 } = {}) {
    const until = Date.now() + timeout;
    for (;;) {
      const s = await this.status();
      if (s.state !== "loading") return s;
      if (Date.now() > until) throw new Error("the battle never started");
      await sleep(every);
    }
  }

  close() {
    this.closed = true;
    this.#sock.end();
  }
}

export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
