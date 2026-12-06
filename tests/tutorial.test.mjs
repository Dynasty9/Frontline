// First Command, the tutorial (mission "tutorial"): a section walked through
// its first fight, one thing at a time. Each step waits for the player to do
// it, so loaded with play: true nothing moves on until these tests give the
// order (or the report from the player's screen) the step is waiting for. On
// autopilot the mission's own driver does what a player would, to the end.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame();

const ACTIVE = 1;
const DONE = 2;
const ME = { peer: 1 };
// the steps, by the words the objectives panel shows for each
const LOOK = "Look around";
// (two of them name the squad by its callsign)
const SELECT = /^Select /;
const COVER = /^Move .* to the wall$/;
const CONTACT = "Win the firefight";
const WALL = v3(2, 44);
const VILLAGE = v3(0, -120);

/** The steps showing, by their text: {text: state}. */
async function steps() {
  const { mission_info: info } = await game.query("world");
  return Object.fromEntries(info.objs.map((o) => [o[1], o[2]]));
}

/** The state of the step whose text matches (undefined: not showing yet). */
const at = (s, re) => Object.entries(s).find(([text]) => re.test(text))?.[1];

async function report(...what) {
  for (const did of what) await game.order(0, "tut", { did, ...ME });
  await game.step(1);
}

async function mine(kind = "") {
  const { squads } = await game.query("squads", { team: 0, ...(kind ? { kind } : {}) });
  return squads.filter((s) => s.owner === 1);
}

test("the autopilot plays it through and wins", { timeout: 300_000 }, async () => {
  await game.load({ mission: "tutorial" });
  let world = await game.query("world");
  for (let t = 0; t < 600 && world.winner < 0; t += 5) {
    await game.step(5);
    world = await game.query("world");
  }
  assert.equal(world.winner, 0, `won (t=${world.t.toFixed(0)}: ${JSON.stringify(await steps())})`);
  const objs = world.mission_info.objs;
  assert.equal(objs.length, 9, "all nine steps were shown");
  for (const o of objs) assert.equal(o[2], DONE, `"${o[1]}" was done`);
  assert.equal(world.key_points.filter((k) => k.kind === "village").length, 1, "on its own small map: one village");
  // the last fight is a real one, but a fair one: three squads that did as
  // they were told come out of it as squads
  const { soldiers } = await game.query("soldiers", { team: 0 });
  const up = soldiers.filter((m) => m.life === "ALIVE" || m.life === "HIDDEN").length;
  assert.ok(up >= 10, `most of his men are still on their feet at the end (${soldiers.map((m) => m.life).join(" ")})`);
  assert.equal((await game.scriptErrors()).count, 0, "no script errors");
});

test("the men go into the last fight patched up", { timeout: 300_000 }, async () => {
  // (played, with the autopilot giving the orders: the player's own squads)
  await game.load({ mission: "tutorial", play: true, autoplay: true });
  let s = {};
  for (let t = 0; t < 500 && !("Hold the village" in s); t += 5) {
    await game.step(5);
    s = await steps();
  }
  assert.ok("Hold the village" in s, "it reached the defence");
  const { soldiers } = await game.query("soldiers", { team: 0 });
  const hurt = soldiers.filter((m) => m.life === "ALIVE" && m.hp < 60);
  assert.equal(hurt.length, 0, `nobody starts it on his last legs (${hurt.map((m) => m.hp).join(" ")})`);
});

test("it waits for the player", async () => {
  await game.load({ mission: "tutorial", play: true });
  await game.step(30);
  const s = await steps();
  assert.equal(s[LOOK], ACTIVE, "still asking him to look around");
  assert.equal(Object.keys(s).length, 1, "and nothing else yet");
  const first = (await game.query("world")).mission_info.objs[0];
  assert.deepEqual(first[8].report, ["pan", "turn", "zoom"], "its prompt asks the screen to say when he has");
});

test("each step moves on when he has done it", async () => {
  await game.load({ mission: "tutorial", play: true });
  await game.step(2);
  await report("pan", "turn");
  assert.equal((await steps())[LOOK], ACTIVE, "panning and turning isn't all of it");
  await report("zoom");
  let s = await steps();
  assert.equal(s[LOOK], DONE, "looked around");
  assert.equal(at(s, SELECT), ACTIVE, "now to select the section");
  await report("select");
  s = await steps();
  assert.equal(at(s, SELECT), DONE, "selected");
  assert.equal(at(s, COVER), ACTIVE, "now to move it");
  const [section] = await mine();
  await game.order(0, "move", { squads: [section.id], pos: WALL, ...ME });
  await game.step(40);
  s = await steps();
  assert.equal(at(s, COVER), DONE, "the section is at the wall");
  assert.ok(CONTACT in s, "and the enemy has opened fire");
});

test("zooming alone is not looking around", async () => {
  await game.load({ mission: "tutorial", play: true });
  await game.step(2);
  await report("zoom");
  assert.equal((await steps())[LOOK], ACTIVE, "the wheel first: still to pan and turn");
  await report("turn", "pan");
  assert.equal((await steps())[LOOK], DONE, "all three, in any order");
});

test("nobody dies while he is learning", async () => {
  await game.load({ mission: "tutorial", play: true });
  await game.step(2);
  await report("pan", "turn", "zoom");
  await report("select"); // (asked for, and so reported, only once the first is done)
  const [section] = await mine();
  // straight up the lane into the farm's fire, and left there
  await game.order(0, "move", { squads: [section.id], pos: v3(4, 8), ...ME });
  await game.step(90);
  const { soldiers } = await game.query("soldiers", { team: 0 });
  const own = soldiers.filter((m) => m.squad === section.id);
  assert.ok(own.length >= 5, "the section is all there");
  assert.ok(own.every((m) => m.life === "ALIVE"), `and all on their feet (${own.map((m) => m.life).join(" ")})`);
  const { counters } = await game.stats();
  assert.ok((counters.soldier_hit_reaction ?? 0) > 0, "though they were hit");
});

test("skipping ahead does not leave it stuck", { timeout: 300_000 }, async () => {
  await game.load({ mission: "tutorial", play: true });
  await game.step(2);
  await report("pan", "turn", "zoom");
  await report("select"); // (asked for, and so reported, only once the first is done)
  // a player who knows the genre: every squad at the village the moment he has it
  const sent = new Set();
  for (let t = 0; t < 420; t += 10) {
    const fresh = (await mine()).filter((q) => !sent.has(q.id));
    if (fresh.length) await game.order(0, "assault", { squads: fresh.map((q) => q.id), pos: VILLAGE, ...ME });
    for (const q of fresh) sent.add(q.id);
    await game.step(10);
    if ("Train a rifle squad" in (await steps())) break;
  }
  const s = await steps();
  assert.ok("Train a rifle squad" in s, `it reached the barracks step (${JSON.stringify(s)})`);
  for (const [text, state] of Object.entries(s)) {
    if (text !== "Train a rifle squad") assert.equal(state, DONE, `"${text}" was done on the way`);
  }
});
