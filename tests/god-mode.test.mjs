// God mode (the console's god command): the orders its editor sends, as the
// host carries them out. A player alone in a battle puts soldiers, squads and
// vehicles of either side down, facing the way he turned them, and takes them
// off again; an AI commander's orders of the same kind are ignored.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });
const PLAYER = 1;

test("a squad of either side goes down where it's put, facing the way it was turned", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true });
  const before = (await game.query("squads", { team: 1, kind: "rpg_team" })).squads.length;
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "rpg_team", pos: v3(60, 60), yaw: Math.PI / 2 });
  const { squads } = await game.query("squads", { team: 1, kind: "rpg_team" });
  assert.equal(squads.length, before + 1, "a Rebel RPG team more");
  const sq = squads.at(-1);
  assert.equal(sq.men, 2, "both its men");
  assert.equal(sq.owner, -2, "the Rebels' own commander has it");
  const [x, z] = sq.pos;
  assert.ok(Math.hypot(x - 60, z - 60) < 4, `it stands where it was put (${x}, ${z})`);
  const { soldiers } = await game.query("soldiers", { team: 1, kind: "rpg" });
  const mine = soldiers.filter((s) => s.squad === sq.id);
  assert.ok(mine.every((s) => Math.abs(s.yaw - Math.PI / 2) < 0.05), "they face the way they were turned");
  await game.step(2);
  const { counters } = await game.stats();
  assert.equal(counters.god_placed, 1);
});

test("a vehicle and a lone soldier go down, and come off again", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true });
  await game.order(0, "god_place", { peer: PLAYER, what: "vehicle", key: "tank", pos: v3(-60, 40), yaw: 0 });
  await game.order(0, "god_place", { peer: PLAYER, what: "soldier", key: "medic", pos: v3(-50, 40), yaw: 0 });
  const { vehicles } = await game.query("vehicles", { kind: "tank" });
  assert.equal(vehicles.length, 1, "the tank is on the field");
  const { soldiers } = await game.query("soldiers", { kind: "medic" });
  const medic = soldiers.find((s) => Math.hypot(s.pos[0] + 50, s.pos[1] - 40) < 3);
  assert.ok(medic, "the medic is on the field");
  await game.order(0, "god_remove", { peer: PLAYER, ids: [vehicles[0].id, medic.id] });
  assert.equal((await game.query("vehicles", { kind: "tank" })).vehicles.length, 0, "the tank is gone");
  assert.ok(!(await game.query("soldiers", { ids: [medic.id] })).soldiers.length, "the medic is gone");
  await game.step(1);
});

test("an AI commander can't use it, nor can anything off the map or not in the tables", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true });
  const count = async () => (await game.query("soldiers")).soldiers.length;
  const n = await count();
  await game.order(1, "god_place", { what: "squad", key: "fighter_cell", pos: v3(0, 0), yaw: 0 });
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "fighter_cell", pos: v3(4000, 0), yaw: 0 });
  await game.order(0, "god_place", { peer: PLAYER, what: "squad", key: "no_such_squad", pos: v3(0, 0), yaw: 0 });
  await game.order(0, "god_place", { peer: PLAYER, what: "soldier", key: "bearer", pos: v3(0, 0), yaw: 0 });
  assert.equal(await count(), n, "nobody new");
  const { soldiers } = await game.query("soldiers", { team: 1 });
  await game.order(1, "god_remove", { ids: [soldiers[0].id] });
  assert.equal(await count(), n, "and nobody gone");
});

// The console's cheats, typed as a player would: supply for your own FOBs, and
// the battle won or lost there and then.
test("supply typed into the console reaches your FOBs", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  const before = (await game.query("world")).supply[0];
  const out = await game.console("supply 750");
  assert.ok(out.join(" ").includes("750"), out.join("\n"));
  const after = (await game.query("world")).supply[0];
  assert.equal(after - before, 750, `the Coalition's FOBs hold ${after} (from ${before})`);
  assert.ok((await game.console("supply lots")).join(" ").includes("whole number"), "a bad amount is refused");
});

test("win and lose end the battle for your side", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  await game.console("win");
  assert.equal((await game.query("world")).winner, 0, "the Coalition (yours) won");
  assert.ok((await game.console("lose")).join(" ").includes("already over"), "and it stays over");
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  await game.console("lose");
  assert.equal((await game.query("world")).winner, 1, "the Rebels won");
});

test("a building goes down finished, anywhere the ground takes it, and not on top of another", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  const bunkers = async () => (await game.query("structures", { kind: "bunker" })).structures;
  const n = (await bunkers()).length;
  await game.order(0, "god_place", { peer: PLAYER, what: "building", key: "bunker", side: 1, pos: v3(70, -70), yaw: 0 });
  const after = await bunkers();
  assert.equal(after.length, n + 1, "a bunker more");
  const b = after.at(-1);
  assert.equal(b.team, 1, "the Rebels'");
  assert.ok(b.built && b.progress === 1, "built, no engineers needed");
  await game.order(0, "god_place", { peer: PLAYER, what: "building", key: "bunker", side: 1, pos: v3(70, -70), yaw: 0 });
  assert.equal((await bunkers()).length, n + 1, "nothing goes up on top of it");
  await game.order(0, "god_place", { peer: PLAYER, what: "building", key: "concrete_wall", side: 1, pos: v3(60, -60), yaw: 0 });
  assert.equal((await game.query("structures", { kind: "concrete_wall", team: 1 })).structures.length, 0, "nor one the side can't build");
  await game.step(1);
});

test("research from the console: one step with what it needs, then all of it", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  const hp = async () => (await game.query("soldiers", { team: 0, kind: "rifleman" })).soldiers[0].hp;
  const before = await hp();
  assert.ok((await game.console("research armor")).join(" ").includes("Body Armor"));
  assert.ok(Math.abs((await hp()) - before * 1.2) < 0.5, "body armour on the men already in the field");
  await game.console("research all");
  assert.ok((await game.console("research nonsense")).join(" ").includes("No research"), "an unknown step is refused");
  await game.console("research all rebels");
  const { counters } = await game.stats();
  assert.equal(counters.god_research, 3, "three orders that each researched something");
  await game.console("research all");
  assert.equal((await game.stats()).counters.god_research, 3, "and nothing left to research");
});

test("walls, wire and trenches go down as a line, each piece where it fits", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  const count = async (kind) => (await game.query("structures", { kind, team: 0 })).structures.length;
  const bags = await count("sandbags");
  const items = [0, 1, 2, 3].map((i) => [v3(-80 + i * 4, -40), 0, 4]);
  await game.order(0, "god_line", { peer: PLAYER, key: "sandbags", side: 0, items });
  const laid = (await game.query("structures", { kind: "sandbags", team: 0 })).structures.slice(bags);
  assert.equal(laid.length, 4, "four lengths of sandbags");
  assert.ok(laid.every((s) => s.built), "all of them finished");
  // a trench, its pieces cut to the line's zigzag
  const trenches = await count("trench");
  await game.order(0, "god_line", { peer: PLAYER, key: "trench", side: 0, items: [[v3(-80, -60), 0, 4], [v3(-76, -60), 0, 4]] });
  assert.equal(await count("trench"), trenches + 2, "a trench of two pieces");
  // one on top of the sandbags is left out; the line still goes down where it can
  const before = await count("sandbags");
  await game.order(0, "god_line", { peer: PLAYER, key: "sandbags", side: 0, items: [[v3(-80, -40), 0, 4], [v3(-80, -30), 0, 4]] });
  assert.equal(await count("sandbags"), before + 1, "only the piece that fits");
  const { counters } = await game.stats();
  assert.equal(counters.god_placed, 7);
});

// The build menu's field defences go up away from any FOB; the rest still need one.
test("sandbags go up far from a FOB, a bunker doesn't", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true });
  const fobs = (await game.query("structures", { kind: "fob", team: 0 })).structures;
  const far = ([x, z]) => fobs.every((f) => Math.hypot(f.pos[0] - x, f.pos[1] - z) > 100);
  const spot = [[-180, -180], [180, -180], [-180, 180], [180, 180], [0, -180], [0, 180]].find(far);
  assert.ok(spot, "a spot 100 m from every Coalition FOB");
  const count = async (kind) => (await game.query("structures", { kind, team: 0 })).structures.length;
  const bags = await count("sandbags");
  const bunkers = await count("bunker");
  await game.order(0, "build_many", { kind: "sandbags", items: [[v3(...spot), 0]], squads: [] });
  await game.order(0, "build_many", { kind: "bunker", items: [[v3(spot[0] + 12, spot[1]), 0]], squads: [] });
  assert.equal(await count("sandbags"), bags + 1, "the sandbags are laid out to fill");
  assert.equal(await count("bunker"), bunkers, "the bunker needs a FOB");
});

// The weather is the battle's, not a player's: god mode turns it on the host,
// and the rules follow (sight at night, fires in the rain) for everyone.
test("god mode turns the battle's weather, and night and rain change the rules with it", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, mood: "day" });
  let w = await game.query("world");
  assert.equal(w.mood, "day");
  assert.equal(w.dark, false);
  await game.order(0, "god_weather", { peer: PLAYER, mood: "rain_night" });
  w = await game.query("world");
  assert.equal(w.mood, "rain_night", "the host's weather changed");
  assert.equal(w.dark, true, "night: men see a fraction as far");
  assert.equal(w.wet, true, "rain: fires damped");
  await game.order(0, "god_weather", { peer: PLAYER, mood: "no_such_weather" });
  await game.order(1, "god_weather", { mood: "day" });
  assert.equal((await game.query("world")).mood, "rain_night", "nor an unknown one, nor an AI commander's");
  await game.step(1);
  assert.equal((await game.stats()).counters.god_weather, 1);
});

test("weather typed into the console changes it for the battle", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true, mood: "day" });
  assert.ok((await game.console("weather")).join(" ").includes("midday"), "says what it is");
  const out = await game.console("weather snow");
  assert.ok(out.join(" ").toLowerCase().includes("snow"), out.join("\n"));
  assert.equal((await game.query("world")).mood, "snow");
  assert.ok((await game.console("weather tornado")).join(" ").includes("No weather"), "an unknown one is refused");
});

// The console's fog command: the whole map for the player who typed it, and
// nothing changed for the men.
test("fog off shows the player everything, fog on brings the fog of war back", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true, play: true });
  const view = async () => (await game.query("world")).view;
  const seen = async () => (await game.query("soldiers", { team: 1 })).soldiers.map((s) => s.seen_by[0]);
  assert.equal(await view(), 0, "his own side's view");
  const before = await seen();
  assert.ok((await game.console("fog off")).join(" ").includes("Fog of war off"));
  assert.equal(await view(), -1, "everything");
  assert.deepEqual(await seen(), before, "his men see no more than they did");
  assert.ok((await game.console("fog off")).join(" ").includes("already off"));
  assert.ok((await game.console("fog maybe")).join(" ").includes("on or off"), "anything else is refused");
  await game.step(1);
  assert.equal(await view(), -1, "and it stays off");
  await game.console("fog on");
  assert.equal(await view(), 0, "his side's view again");
  await game.console("fog");
  assert.equal(await view(), -1, "alone, it switches");
  const { counters } = await game.stats();
  assert.equal(counters.fog_off, 2);
  assert.equal(counters.fog_on, 1);
  // an AI commander's order for it does nothing
  await game.order(1, "god_fog", { off: true });
  assert.equal((await game.stats()).counters.fog_off, 2);
});
