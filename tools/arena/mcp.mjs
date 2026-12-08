#!/usr/bin/env node
// The AI benchmark's MCP server (docs/AI_BENCHMARK.md): lets a model - in
// any MCP client, a coding agent's included - play Frontline battles by hand and
// write, save and test the bot it enters. It speaks MCP over stdio (JSON-RPC,
// one message per line) with no dependencies.
//
//   <client> mcp add frontline-arena -- node tools/arena/mcp.mjs
//
// Hands-on tools work on one battle at a time, in one headless Godot this
// server starts on first use: new_battle, observe, act, step, find_spot,
// score, get_rules. Bot tools: save_bot writes a bot to
// tools/arena/entries/local/<name>/bot.mjs; test_bot plays a whole battle
// between a saved bot and an opponent in a Godot of its own and reports how
// it went, with the replay's folder.
//
// GODOT names the Godot 4.7 executable.

import fs from "node:fs";
import path from "node:path";
import readline from "node:readline";
import { ArenaGame, ROOT } from "./lib/game.mjs";
import { playGame, slug } from "./lib/match.mjs";

const ENTRIES = path.join(ROOT, "tools/arena/entries/local");
const LEVELS = ["recruit", "regular", "veteran"];

let game = null;
let battle = null; // { team, seed, opponent }

async function ensureGame() {
  if (!game) game = await ArenaGame.start({});
  return game;
}

function needBattle() {
  if (!battle) throw new Error("no battle loaded: call new_battle first");
}

function strip(r) {
  const o = { ...r };
  for (const k of ["ok", "id", "errors"]) delete o[k];
  return o;
}

function opponentEntrant(spec) {
  spec = String(spec ?? "regular");
  if (LEVELS.includes(spec)) return { name: `House AI (${spec})`, kind: "house", level: spec };
  if (spec === "starter" || spec === "idle") return { name: `${spec} bot`, kind: "bot", command: ["node", path.join(ROOT, `tools/arena/bots/${spec}.mjs`)] };
  const file = path.join(ENTRIES, slug(spec.replace(/^bot:/, "")), "bot.mjs");
  if (fs.existsSync(file)) return { name: spec, kind: "bot", command: ["node", file] };
  throw new Error(`opponent is one of ${LEVELS.join(", ")}, starter, idle, or the name of a saved bot`);
}

const pos = { type: "array", items: { type: "number" }, minItems: 2, maxItems: 2, description: "[x, z] in metres" };

const TOOLS = [
  {
    name: "guide",
    description: "How the benchmark works, the observation and every order, and the starter bot's source. Read this first.",
    inputSchema: { type: "object", properties: {} },
    run: async () => {
      const doc = fs.readFileSync(path.join(ROOT, "docs/AI_BENCHMARK.md"), "utf8");
      const i = doc.indexOf("## For entrants");
      const starter = fs.readFileSync(path.join(ROOT, "tools/arena/bots/starter.mjs"), "utf8");
      const proto = fs.readFileSync(path.join(ROOT, "tools/arena/bots/protocol.mjs"), "utf8");
      return `${i >= 0 ? doc.slice(i) : doc}\n\n## protocol.mjs\n\n\`\`\`js\n${proto}\`\`\`\n\n## starter.mjs\n\n\`\`\`js\n${starter}\`\`\``;
    },
  },
  {
    name: "new_battle",
    description: "Load a fresh battle to command by hand. You command `team` (0 Coalition, 1 Rebels); the other side is the built-in AI at `opponent` (recruit, regular, veteran) or nobody (idle). Same seed, same map.",
    inputSchema: {
      type: "object",
      properties: {
        seed: { type: "integer", default: 7 },
        team: { type: "integer", enum: [0, 1], default: 0 },
        opponent: { type: "string", enum: [...LEVELS, "idle"], default: "regular" },
        map_size: { type: "integer", default: 1024 },
      },
    },
    run: async ({ seed = 7, team = 0, opponent = "regular", map_size = 1024 }) => {
      const g = await ensureGame();
      const agents = opponent === "idle" ? [0, 1] : [team];
      const r = await g.load({
        battle: true,
        seed,
        agents,
        map_size,
        names: team === 0 ? ["You", ""] : ["", "You"],
        ...(LEVELS.includes(opponent) ? { ai_difficulty: `${1 - team}:${opponent}` } : {}),
      });
      battle = { team, seed, opponent };
      return { ...strip(r), team, opponent };
    },
  },
  {
    name: "get_rules",
    description: "What your side can build, train, research and call in, and what each costs.",
    inputSchema: { type: "object", properties: {} },
    run: async () => (needBattle(), strip(await game.rules(battle.team))),
  },
  {
    name: "observe",
    description: "The battle as your side sees it now: your squads, vehicles, buildings and supply, the towns, your fire support, and the enemy you can see (plus enemy buildings seen before).",
    inputSchema: { type: "object", properties: {} },
    run: async () => (needBattle(), strip(await game.observe(battle.team))),
  },
  {
    name: "act",
    description: "Give orders, as a bot does each decision. Each is {t: ..., ...}: move/assault/defend {squads, vehicles, pos}, build {kind, pos, yaw, squads, search}, train/research {building, item}, support {kind, pos, dir}, attack {squads, vehicles, target}, and the rest in the guide. Returns what came of each.",
    inputSchema: { type: "object", properties: { orders: { type: "array", items: { type: "object" } } }, required: ["orders"] },
    run: async ({ orders }) => (needBattle(), await game.act(battle.team, orders)),
  },
  {
    name: "step",
    description: "Let the battle run on for some seconds of game time (at most 120), then see where it stands.",
    inputSchema: { type: "object", properties: { seconds: { type: "number", minimum: 0.1, maximum: 120, default: 10 } } },
    run: async ({ seconds = 10 }) => {
      needBattle();
      const s = await game.step(Math.min(120, Math.max(0.1, seconds)));
      return { t: Math.round(s.t * 10) / 10, winner: s.winner };
    },
  },
  {
    name: "find_spot",
    description: "Somewhere within `radius` m of `near` where your side may put a building of `kind` right now, or null. (A build order's `search` field does the same search.)",
    inputSchema: { type: "object", properties: { kind: { type: "string" }, near: pos, yaw: { type: "number", default: 0 }, radius: { type: "number", default: 40 } }, required: ["kind", "near"] },
    run: async ({ kind, near, yaw = 0, radius = 40 }) => (needBattle(), { pos: await game.spot(battle.team, kind, near, { yaw, radius }) }),
  },
  {
    name: "score",
    description: "How the battle stands for the ruling at the time limit: FOBs standing, towns held, value destroyed and lost, per side, and who leads.",
    inputSchema: { type: "object", properties: {} },
    run: async () => (needBattle(), strip(await game.score())),
  },
  {
    name: "save_bot",
    description: "Save your bot: a whole Node.js (ES module) program that speaks the bot protocol on stdin/stdout. It may import ./protocol.mjs (saved beside it). Saved as tools/arena/entries/local/<name>/bot.mjs; saving again replaces it.",
    inputSchema: { type: "object", properties: { name: { type: "string" }, source: { type: "string" } }, required: ["name", "source"] },
    run: async ({ name, source }) => {
      const dir = path.join(ENTRIES, slug(name));
      fs.mkdirSync(dir, { recursive: true });
      fs.writeFileSync(path.join(dir, "bot.mjs"), source);
      fs.copyFileSync(path.join(ROOT, "tools/arena/bots/protocol.mjs"), path.join(dir, "protocol.mjs"));
      return { saved: path.relative(ROOT, path.join(dir, "bot.mjs")), bytes: Buffer.byteLength(source) };
    },
  },
  {
    name: "test_bot",
    description: "Play a whole battle between a saved bot and an opponent (recruit, regular, veteran, starter, idle, or another saved bot) and report the result, the score, how many of its orders were refused, and the end of its log. A 10-minute battle takes about a minute and a half.",
    inputSchema: {
      type: "object",
      properties: {
        name: { type: "string" },
        opponent: { type: "string", default: "regular" },
        seed: { type: "integer", default: 7 },
        team: { type: "integer", enum: [0, 1], default: 0 },
        minutes: { type: "number", minimum: 1, maximum: 30, default: 10 },
      },
      required: ["name"],
    },
    run: async ({ name, opponent = "regular", seed = 7, team = 0, minutes = 10 }) => {
      const file = path.join(ENTRIES, slug(name), "bot.mjs");
      if (!fs.existsSync(file)) throw new Error(`no saved bot "${name}": save_bot first`);
      const a = { name, kind: "bot", command: ["node", file] };
      const b = opponentEntrant(opponent);
      const out = path.join(ROOT, "build/arena/tests", `${slug(name)}-vs-${slug(b.name)}-${seed}-${team}-${Date.now()}`);
      const g = await playGame({ a, b, aTeam: team, seed, replay: path.join(out, "replay"), logDir: out, opts: { timeLimit: minutes * 60, root: ROOT } });
      const logs = fs.readdirSync(out).filter((f) => f.startsWith("a-") && f.endsWith(".log"));
      const tail = logs.length ? fs.readFileSync(path.join(out, logs[0]), "utf8").split("\n").slice(-40).join("\n") : "";
      return { result: g.winner === "a" ? "won" : g.winner === "b" ? "lost" : "draw", ...g, log_tail: tail };
    },
  },
];

// --- MCP over stdio ---------------------------------------------------------------------

function send(msg) {
  process.stdout.write(JSON.stringify(msg) + "\n");
}

async function handle(msg) {
  const { id, method, params } = msg;
  if (method === "initialize") {
    return send({
      jsonrpc: "2.0",
      id,
      result: {
        protocolVersion: params?.protocolVersion ?? "2025-06-18",
        capabilities: { tools: {} },
        serverInfo: { name: "frontline-arena", version: "0.1.0" },
        instructions: "Frontline AI benchmark: call guide first. Command a side by hand with new_battle/observe/act/step, then write a bot (save_bot) and test it (test_bot).",
      },
    });
  }
  if (method === "tools/list") {
    return send({ jsonrpc: "2.0", id, result: { tools: TOOLS.map(({ name, description, inputSchema }) => ({ name, description, inputSchema })) } });
  }
  if (method === "tools/call") {
    const tool = TOOLS.find((t) => t.name === params?.name);
    if (!tool) return send({ jsonrpc: "2.0", id, error: { code: -32602, message: `unknown tool ${params?.name}` } });
    try {
      const r = await tool.run(params.arguments ?? {});
      const text = typeof r === "string" ? r : JSON.stringify(r);
      return send({ jsonrpc: "2.0", id, result: { content: [{ type: "text", text }] } });
    } catch (err) {
      return send({ jsonrpc: "2.0", id, result: { content: [{ type: "text", text: String(err.message ?? err) }], isError: true } });
    }
  }
  if (method === "ping") return send({ jsonrpc: "2.0", id, result: {} });
  if (id !== undefined) send({ jsonrpc: "2.0", id, error: { code: -32601, message: `no method ${method}` } });
}

const rl = readline.createInterface({ input: process.stdin, crlfDelay: Infinity });
rl.on("line", (line) => {
  if (!line.trim()) return;
  let msg;
  try {
    msg = JSON.parse(line);
  } catch {
    return send({ jsonrpc: "2.0", id: null, error: { code: -32700, message: "parse error" } });
  }
  handle(msg).catch((err) => console.error(err));
});
rl.on("close", async () => {
  if (game) await game.close();
  process.exit(0);
});
