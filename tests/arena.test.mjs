// The bot API and the AI benchmark (docs/AI_BENCHMARK.md): a program commands
// a side of an ordinary battle (BotView, served by BotApi), sees only what its
// side sees and can give only its own side's orders; the battle runs at its
// own pace whatever the program does; the runner plays bots against each
// other and the built-in AI and draws up the ladder. The view's checks go
// through the test port's copy of it, where time stands still between steps.

import { test } from "node:test";
import { execFileSync } from "node:child_process";
import assert from "node:assert/strict";
import path from "node:path";
import fs from "node:fs";
import os from "node:os";
import { sharedGame, ROOT } from "./lib/game.mjs";
import { playGame } from "../tools/arena/lib/match.mjs";
import { LiveGame } from "../tools/arena/lib/game.mjs";
import { BotApi, sleep } from "../tools/arena/lib/api.mjs";
import { leaderboard, weekSeeds } from "../tools/arena/lib/tournament.mjs";

const game = sharedGame();
const BATTLE = { battle: true, seed: 7, map_size: 512 };

test("a bot's side has no AI commander, and the other side keeps its own", async () => {
  await game.load({ ...BATTLE, bot_sides: [0] });
  const { ai } = await game.query("world");
  assert.deepEqual(
    ai.map((c) => c.team),
    [1],
    "only the Rebels' AI commander is left",
  );
  await game.step(90);
  const built = async (team) => (await game.query("structures", { team })).structures.filter((s) => !["depot", "fob", "town"].includes(s.kind));
  assert.equal((await built(0)).length, 0, "nobody builds for the bot's side unless it says so");
  assert.ok((await built(1)).length > 0, "the AI commander builds for its own");
});

test("a bot sees its own forces, the towns, and no enemy it can't see", async () => {
  await game.load({ ...BATTLE, bot_sides: [0, 1] });
  const obs = await game.send("observe", { team: 0 });
  assert.equal(obs.side, "Coalition");
  assert.ok(obs.squads.length >= 2, "its starting squads");
  assert.ok(obs.structures.some((s) => s.kind === "fob"), "its FOB");
  assert.ok(obs.towns.length > 0, "the towns, held by nobody yet");
  assert.ok(Array.isArray(obs.enemy_hq), "where the enemy HQ is");
  assert.equal(obs.enemy.soldiers.length, 0, "the enemy half a map away is out of sight");
  const { squads } = await game.query("squads", { team: 1 });
  for (const sq of obs.squads) assert.ok(!squads.some((e) => e.id === sq.id), "none of the enemy's squads are listed as its own");
});

test("a bot's orders are checked and carried out", async () => {
  await game.load({ ...BATTLE, bot_sides: [0, 1] });
  const obs = await game.send("observe", { team: 0 });
  const foes = await game.send("observe", { team: 1 });
  const fob = obs.structures.find((s) => s.kind === "fob");
  const eng = obs.squads.find((s) => s.kind === "engineer_team");
  const rifles = obs.squads.find((s) => s.kind === "rifle_squad");
  const town = obs.towns.reduce((a, b) => (Math.hypot(a.pos[0] - fob.pos[0], a.pos[1] - fob.pos[1]) < Math.hypot(b.pos[0] - fob.pos[0], b.pos[1] - fob.pos[1]) ? a : b));
  const { results } = await game.send("act", {
    team: 0,
    orders: [
      { t: "build", kind: "barracks", pos: [fob.pos[0] + 30, fob.pos[1]], search: 30, squads: [eng.id] },
      { t: "assault", squads: [rifles.id], pos: town.pos },
      { t: "move", squads: [foes.squads[0].id], pos: [0, 0] },
      { t: "pilot", vehicle: 1 },
      { t: "build", kind: "barracks", pos: [0, 0] },
      { t: "move", squads: [null], pos: [0, 0] },
    ],
  });
  assert.equal(results[0].ok, true, `the barracks is placed (${results[0].error ?? ""})`);
  assert.equal(results[1].ok, true, "the squad takes the assault order");
  assert.equal(results[2].ok, false, "the enemy's squads aren't the bot's to command");
  assert.match(results[3].error, /unknown order/, "taking the controls by hand isn't a bot's order");
  assert.equal(results[4].ok, false, "nor is building in the middle of the map, far from any FOB");
  assert.match(results[5].error, /list of ids/, "a malformed order gets a reason back");
  await game.step(60);
  const after = await game.send("observe", { team: 0 });
  assert.ok(after.structures.some((s) => s.kind === "barracks" && s.progress > 0), "the engineers are building it");
  const moved = after.squads.find((s) => s.id === rifles.id);
  assert.equal(moved.order, "assault");
  assert.ok(Math.hypot(moved.pos[0] - rifles.pos[0], moved.pos[1] - rifles.pos[1]) > 20, "the rifle squad is on its way");
});

test("the score rules on a battle at its time limit", async () => {
  await game.load({ ...BATTLE, bot_sides: [0, 1] });
  const s = await game.send("score");
  assert.equal(s.sides.length, 2);
  assert.equal(s.sides[0].fobs, 1);
  assert.equal(s.leader, -1, "level at the start: a draw");
  const spot = await game.send("spot", { team: 0, kind: "barracks", near: s.sides && (await game.send("observe", { team: 0 })).hq, radius: 60 });
  assert.ok(Array.isArray(spot.pos), "somewhere near the HQ takes a barracks");
});

test("a bot plays a battle against the built-in AI through the runner, faster than the clock, and it plays again from its orders", { timeout: 540_000 }, async () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "arena-"));
  const r = await playGame({
    a: { name: "Starter", kind: "bot", command: ["node", path.join(ROOT, "tools/arena/bots/starter.mjs")] },
    b: { name: "House AI (recruit)", kind: "house", level: "recruit" },
    aTeam: 1,
    seed: 7,
    replay: path.join(dir, "replay"),
    logDir: dir,
    opts: { timeLimit: 60, mapSize: 512, speed: 4, root: ROOT },
  });
  assert.ok(r.t >= 60, "it ran to the time limit");
  assert.ok(r.wall_s < 60, `played faster than the clock (${r.wall_s} s for 60 s of battle)`);
  assert.ok(r.bots.a.orders > 0, "the bot gave orders");
  assert.equal(r.crashed.a, false, fs.readdirSync(dir).filter((f) => f.endsWith(".log")).map((f) => fs.readFileSync(path.join(dir, f), "utf8")).join("\n"));
  assert.match(r.report, /Starter\(Rebels\)/, "the report names the entrant");
  const index = JSON.parse(fs.readFileSync(path.join(dir, "replay", "index.json"), "utf8"));
  assert.ok(index.chunks.length > 0, "the battle was recorded");
  // kept as its orders, it plays again exactly: every soldier and vehicle as recorded at every checkpoint
  const names = ["", ""];
  for (const line of fs.readFileSync(r.orders, "utf8").split("\n").slice(1).filter(Boolean)) {
    const [, , kind, note] = JSON.parse(line);
    if (kind === "@name") names[note.side] = note.name;
  }
  assert.deepEqual(names, ["House AI (recruit)", "Starter"], "the orders say who played each side");
  const again = execFileSync(process.env.GODOT || "godot", ["--headless", "--fixed-fps", "30", "--path", ROOT, "--", `--play-orders=${r.orders}`, `--check-replay=${path.join(dir, "replay")}`], { encoding: "utf8", timeout: 240_000 });
  assert.match(again, /ORDERFEED done checkpoints=\d+ diverged_at=never orders_given=(\d+)\/\1/, again.split("\n").filter((l) => l.includes("ORDERFEED")).join("\n"));
  fs.rmSync(dir, { recursive: true, force: true });
});

test("the bot API serves a battle that runs at its own pace, a seat to each token", { timeout: 300_000 }, async () => {
  const game = await LiveGame.start({ seed: 3, mapSize: 512, botSides: [0], levels: ["1:recruit"] });
  try {
    const api = await BotApi.connect(game.port);
    const wrong = await api.call("hello", { side: 0, token: "guess" });
    assert.equal(wrong.ok, false, "a seat takes only its own token");
    assert.equal((await api.call("hello", { side: 1, token: game.tokens[1] })).ok, false, "the AI's side has no seat");
    const hi = await api.hello({ side: 0, token: game.tokens[0], name: "Tester" });
    assert.equal(hi.side, "Coalition");
    const other = await BotApi.connect(game.port);
    assert.equal((await other.call("hello", { side: 0, token: game.tokens[0] })).ok, false, "one program to a side");
    const s0 = await api.running();
    await sleep(3000);
    const s1 = await api.status();
    assert.ok(s1.t - s0.t > 2, `the battle ran on while nobody asked anything (${s0.t} -> ${s1.t})`);
    const obs = await api.observe();
    assert.ok(obs.squads.length >= 2, "the bot's side mustered its starting squads");
    const flood = await api.act(Array.from({ length: 60 }, () => ({ t: "stop", squads: [obs.squads[0].id] })));
    assert.ok(flood.filter((r) => !r.ok && /too many orders/.test(r.error)).length >= 20, "orders come at a commander's pace");
    const ref = await BotApi.connect(game.port);
    await ref.hello({ side: "referee", token: game.tokens.referee });
    const end = await ref.finish();
    assert.match(end.report, /Tester\(Coalition\)/, "the report names the bot");
    assert.ok(end.bots[0].orders >= 60, "the referee hears what each side ordered");
    assert.equal(await game.close(), 0, game.output.filter((l) => l.includes("SCRIPT ERROR")).join("\n"));
  } finally {
    if (!game.exited) await game.kill();
  }
});

test("the ladder ranks by series, then games, and carries Elo", () => {
  const entrants = [{ name: "A" }, { name: "B" }, { name: "C" }];
  const g = (winner) => ({ winner });
  const series = [
    { a: "A", b: "B", winner: "a", wins: { a: 2, b: 0 }, games: [g("a"), g("a")] },
    { a: "A", b: "C", winner: null, wins: { a: 1, b: 1 }, games: [g("a"), g("b"), g(null)] },
    { a: "B", b: "C", winner: "b", wins: { a: 0, b: 2 }, games: [g("b"), g("b")] },
  ];
  const board = leaderboard(entrants, series, { C: 1600 });
  assert.deepEqual(
    board.rows.map((r) => r.points),
    [4, 4, 0],
  );
  assert.equal(board.rows[2].name, "B");
  // A and C are level on points and on games (3-1 each): the higher rating goes first
  assert.ok(board.rows[0].elo >= board.rows[1].elo, "level on points and games: Elo decides");
  assert.ok(board.rows.find((r) => r.name === "B").elo < 1500, "the loser's rating falls");
  assert.deepEqual(weekSeeds("2026-W50"), weekSeeds("2026-W50"), "a week's maps are fixed");
  assert.notDeepEqual(weekSeeds("2026-W50"), weekSeeds("2026-W51"), "and change every week");
});
