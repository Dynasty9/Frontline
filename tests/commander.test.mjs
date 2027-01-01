// A player's commander (Pilot, CommanderBody): one soldier a player, dropped
// by parachute where the player points ("drop": he comes down as the
// paratroopers do, Paradrop), steered down, walked and
// fought by the player's own hands, and able to climb into a vehicle of his
// side and take its controls ("pilot" / "unpilot"). Here a side's AI peer is
// the player: its hands are held with "pilot_input", as a vehicle's are.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

const commanders = async (team) => (await game.query("soldiers", { team, kind: team === 0 ? "commander" : "r_commander" })).soldiers;
const commander = async (team = 0) => (await commanders(team))[0];
const far = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1]);
const DROP = [60, 80];
// (from the paratroopers' 75 m: a second's free fall, 13.5 s under the canopy
// at 5.2 m/s, then 1.6 s on the ground getting out of his harness)
const DESCENT = 17;

test("he comes down where he's dropped, and where he's steered", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  let he = await commander();
  assert.ok(he, "a commander is in the air");
  assert.equal(he.chute, true, "under his canopy");
  assert.equal(he.ctl, -1, "in the hands of the player who dropped him");
  assert.ok(he.height > 70, `high in the air (${he.height} m)`);
  // (he jumps upwind of the spot, by what the wind will carry him on the way down, so as to land on it)
  const upwind = far(he.pos, DROP);
  assert.ok(upwind > 10 && upwind < 25 && he.pos[0] < DROP[0], `upwind of the spot (${he.pos})`);

  await game.step(6);
  he = await commander();
  assert.ok(Math.abs(he.height - 42.5) < 3, `a second's free fall and five under the canopy at 5.2 m/s (${he.height} m)`);

  await game.step(DESCENT - 6);
  he = await commander();
  assert.equal(he.chute, false, "down, the canopy off him");
  assert.ok(he.height < 0.2, `on the ground (${he.height} m)`);
  assert.ok(far(he.pos, DROP) < 3, `unsteered, the wind sets him down within a few metres of the spot (${he.pos})`);
  assert.equal(he.life, "ALIVE");
  let { counters } = await game.stats();
  assert.equal(counters.commander_drop, 1);
  assert.equal(counters.commander_landed, 1);

  // again, slipping the canopy to the west (he looks west and pushes forward) all the way down
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: Math.PI / 2 });
  await game.step(DESCENT);
  he = await commander();
  assert.equal(he.chute, false, "down");
  assert.ok(he.pos[0] < DROP[0] - 30, `well west of where he'd have fallen (${he.pos})`);
  assert.ok(Math.abs(he.pos[1] - DROP[1]) < 3, "and no further north or south");
});

test("on foot he walks, runs, crouches and fires as his player has him", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.step(DESCENT);
  const landed = await commander();

  // hands off, he stands where he is
  await game.step(2);
  let he = await commander();
  assert.ok(far(he.pos, landed.pos) < 0.05, `he hasn't moved (${he.pos})`);

  // forward, looking up the field (-z)
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: 0 });
  await game.step(3);
  he = await commander();
  const walked = landed.pos[1] - he.pos[1];
  assert.ok(walked > 8 && walked < 11, `three seconds at a walk (${walked.toFixed(1)} m)`);
  assert.ok(Math.abs(he.pos[0] - landed.pos[0]) < 0.5, "straight");
  assert.ok(Math.abs(he.yaw) < 0.01, "facing the way he looks");

  // sideways he walks, still looking up the field
  await game.order(0, "pilot_input", { strafe: 1, aim_yaw: 0 });
  await game.step(2);
  let now = await commander();
  const stepped = now.pos[0] - he.pos[0];
  assert.ok(stepped > 5 && stepped < 8, `two seconds' walk, to his right (${stepped.toFixed(1)} m)`);

  // forward, the sprint key held: a run
  he = now;
  await game.order(0, "pilot_input", { throttle: 1, lift: 1, aim_yaw: 0 });
  await game.step(2);
  now = await commander();
  const ran = he.pos[1] - now.pos[1];
  assert.ok(ran > 9, `two seconds at a sprint (${ran.toFixed(1)} m)`);

  // with his rifle up he can't sprint: a walk, slower than his usual
  he = now;
  await game.order(0, "pilot_input", { throttle: 1, lift: 1, aim: true, aim_yaw: 0 });
  await game.step(2);
  now = await commander();
  const aimed = he.pos[1] - now.pos[1];
  assert.ok(aimed > 2.5 && aimed < 5.5, `aiming, he walks (${aimed.toFixed(1)} m)`);

  // bent double he's slower, and low
  he = now;
  await game.order(0, "pilot_input", { throttle: 1, lift: -0.5, aim_yaw: 0 });
  await game.step(2);
  now = await commander();
  assert.equal(now.posture, "CROUCH");
  const crept = he.pos[1] - now.pos[1];
  assert.ok(crept > 2.5 && crept < 5, `crouched, slower (${crept.toFixed(1)} m)`);

  // flat on the ground, a crawl
  he = now;
  await game.order(0, "pilot_input", { throttle: 1, lift: -1, aim_yaw: 0 });
  await game.step(2);
  now = await commander();
  assert.equal(now.posture, "PRONE");
  const crawled = he.pos[1] - now.pos[1];
  assert.ok(crawled > 0.8 && crawled < 2.5, `prone, a crawl (${crawled.toFixed(1)} m)`);

  // a jump: up off the ground and down again
  await game.order(0, "pilot_input", { jump: true, aim_yaw: 0 });
  await game.step(0.3);
  const up = await commander();
  assert.ok(up.height > 0.25, `in the air (${up.height} m)`);
  await game.order(0, "pilot_input", { aim_yaw: 0 });
  await game.step(1.5);
  assert.ok((await commander()).height < 0.1, "and down again");

  // crouching out of a sprint he slides, a good way further than a crouched walk
  await game.order(0, "pilot_input", { throttle: 1, lift: 1, aim_yaw: 0 });
  await game.step(1.5);
  he = await commander();
  await game.order(0, "pilot_input", { throttle: 1, lift: -0.5, aim_yaw: 0 });
  await game.step(0.5);
  now = await commander();
  assert.equal(now.posture, "CROUCH");
  const slid = he.pos[1] - now.pos[1];
  assert.ok(slid > 2.0, `a slide, not a crouched walk (${slid.toFixed(1)} m in half a second)`);
  assert.equal((await game.stats()).counters.commander_slide, 1, "one slide");
  await game.order(0, "pilot_input", { aim_yaw: 0 });
  await game.step(1);
  now = await commander();

  // the trigger, held: his rifle at its own rate until the magazine's empty, then he reloads
  await game.order(0, "pilot_input", { fire: true, aim_yaw: 0 });
  await game.step(2);
  now = await commander();
  const { counters } = await game.stats();
  assert.ok(counters.commander_shot >= 8, `he fired (${counters.commander_shot} rounds)`);
  assert.ok(counters.commander_shot <= 30, `no faster than the rifle fires (${counters.commander_shot} rounds in 2 s)`);
  assert.equal(now.mag + now.reserve, landed.mag + landed.reserve - counters.commander_shot, "each round out of his own magazine");

  // his player's hands off him, he's a soldier holding his ground, and can be given back
  await game.order(0, "unpilot");
  assert.equal((await commander()).ctl, 0, "left to himself");
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: 0 });
  await game.step(3);
  he = await commander();
  assert.ok(far(he.pos, now.pos) < 2, `he holds where he was left (${he.pos})`);
  await game.order(0, "drop", { pos: v3(0, 100) });
  he = await commander();
  assert.equal((await commanders(0)).length, 1, "the drop order with him alive doesn't drop another");
  assert.equal(he.ctl, -1, "it puts his player back in him");
  assert.equal(he.chute, false);
});

test("aimed, his rounds go where his sight is, and a head shot tells", async () => {
  // men standing in a row up the field, and he drops 60 m short of them
  await game.load({ scenario: "lineup", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(0, -60) });
  await game.step(DESCENT);
  const us = async () => (await commanders(0)).find((s) => s.ctl !== 0);
  const he = await us();
  const row = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.life === "ALIVE");
  const counters = async () => (await game.stats()).counters;
  // one click with the sight laid `up` metres above the feet of the man at `at`
  const click = async (at, up, across = 0) => {
    const [x, z] = [at.pos[0] + across - he.pos[0], at.pos[1] - he.pos[1]];
    const lay = { aim: true, aim_yaw: Math.atan2(-x, -z), aim_pitch: Math.atan2(at.height + up - he.height - 1.62, Math.hypot(x, z)) };
    await game.order(0, "pilot_input", lay);
    await game.step(0.6);
    const before = await counters();
    await game.order(0, "pilot_input", { ...lay, fire: true });
    await game.step(1 / 30);
    await game.order(0, "pilot_input", lay);
    await game.step(0.4);
    const after = await counters();
    const more = (k) => (after[k] ?? 0) - (before[k] ?? 0);
    return { shots: more("commander_shot"), hits: more("commander_hit"), heads: more("commander_headshot"), kills: more("commander_kill") };
  };
  // six clicks at six chests: every one of them hits
  for (const man of row.slice(0, 6)) {
    const { shots, hits, heads } = await click(man, 1.15);
    assert.deepEqual({ shots, hits, heads }, { shots: 1, hits: 1, heads: 0 }, `one round, one hit (${man.type})`);
  }
  // a metre wide of a man there's nothing to hit
  assert.equal((await click(row[7], 1.15, 1.1)).hits, 0, "beside him");
  // and the head
  const head = await click(row[7], 1.68);
  assert.equal(head.heads, 1, "a head shot");
  assert.equal(head.kills, 1, "puts him down");
});

test("one a player, and only his own", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.order(0, "drop", { pos: v3(-60, 80) });
  assert.equal((await commanders(0)).length, 1, "he can't be dropped twice");

  // the enemy's order drops the enemy's own, and his hands move only his own
  await game.order(1, "drop", { pos: v3(-60, 80) });
  assert.equal((await commanders(0)).length, 1, "an enemy's order drops none of yours");
  const theirs = await commander(1);
  assert.ok(theirs, "it drops theirs");
  assert.equal(theirs.team, 1);
  assert.equal(theirs.ctl, -2);
  await game.order(1, "pilot_input", { throttle: 1, aim_yaw: Math.PI / 2 });
  await game.step(DESCENT);
  const ours = await commander(0);
  assert.ok(far(ours.pos, DROP) < 3, `ours came straight down (${ours.pos})`);
  assert.ok((await commander(1)).pos[0] < -90, "theirs went where their hands took him");

  // nowhere a man can't land
  await game.load({ scenario: "tank", seed: 3, static: true });
  const halfWidth = (game.arena || 1024) / 2;
  await game.order(0, "drop", { pos: v3(halfWidth + 1, 0) });
  assert.equal((await commanders(0)).length, 0, "not off the map");
  await game.load({ scenario: "naval", seed: 1, static: true, map_size: 0 });
  const rhib = (await game.query("vehicles", { kind: "rhib" })).vehicles[0];
  await game.order(0, "drop", { pos: v3(rhib.pos[0] + 40, rhib.pos[1]) });
  assert.equal((await commanders(0)).length, 0, "not into deep water");
});

test("he climbs into a vehicle, drives it, and gets out beside it", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  const vehicle = async () => (await game.query("vehicles", { kind: "tank" })).vehicles[0];
  let tank = await vehicle();
  await game.order(0, "stop", { vehicles: [tank.id] });
  await game.order(0, "drop", { pos: v3(tank.pos[0] + 25, tank.pos[1] + 10) });
  await game.order(0, "pilot", { vehicle: tank.id });
  assert.equal((await vehicle()).piloted, 0, "not from under his canopy");
  await game.step(DESCENT);

  tank = await vehicle();
  let he = await commander();
  const off = far(he.pos, tank.pos);
  assert.ok(off > 15, `he's down well away from it (${off.toFixed(1)} m)`);
  await game.order(0, "pilot", { vehicle: tank.id });
  assert.equal((await vehicle()).piloted, 0, "nor from that far off");

  // he walks up to it and climbs in
  const bearing = Math.atan2(he.pos[0] - tank.pos[0], he.pos[1] - tank.pos[1]);
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: bearing });
  await game.step((off - 4.5) / 3.4);
  await game.order(0, "pilot_input", {});
  he = await commander();
  await game.order(0, "pilot", { vehicle: tank.id });
  let now = await vehicle();
  assert.equal(now.piloted, -1, `beside it he takes its controls (he was at ${he.pos}, it at ${now.pos})`);
  he = await commander();
  assert.equal(he.life, "HIDDEN", "inside it");
  assert.equal(he.riding, tank.id);
  assert.equal(now.passengers, 0, "in none of its passengers' seats");
  tank = now;

  // (it starts facing up the field with a wall ahead: back away)
  await game.order(0, "pilot_input", { throttle: -1 });
  await game.step(5);
  now = await vehicle();
  assert.ok(now.pos[1] > tank.pos[1] + 2, `it drives as his hands have it (${now.pos})`);
  he = await commander();
  assert.ok(far(he.pos, now.pos) < 0.5, "and he goes with it");

  await game.order(0, "pilot_input", { brake: true });
  await game.step(3);
  await game.order(0, "unpilot");
  now = await vehicle();
  he = await commander();
  assert.equal(now.piloted, 0, "handed back to its crew");
  assert.equal(he.life, "ALIVE", "and he's out");
  assert.equal(he.riding, 0);
  assert.equal(he.ctl, -1, "still in his player's hands");
  const gap = far(he.pos, now.pos);
  assert.ok(gap > 1.5 && gap < 6, `on the ground beside it (${gap.toFixed(1)} m off)`);

  // and walks off on his own feet, away from it
  const away = Math.atan2(now.pos[0] - he.pos[0], now.pos[1] - he.pos[1]);
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: away });
  await game.step(2);
  assert.ok(far((await commander()).pos, he.pos) > 5, "on foot again");

  // back in, and it's knocked out under him: he's thrown out of the wreck, hurt, with whoever lives
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: away + Math.PI });
  await game.step(2);
  await game.order(0, "pilot", { vehicle: tank.id });
  assert.equal((await commander()).riding, tank.id, "aboard again");
  await game.hurt(tank.id);
  await game.step(0.5);
  he = (await game.query("soldiers", { kind: "commander" })).soldiers[0];
  assert.equal(he.riding, 0, "out of the wreck");
  assert.notEqual(he.life, "HIDDEN");
  assert.ok(he.hp < 130, `not unhurt (${he.hp} hp, ${he.life})`);
  if (he.life === "ALIVE") assert.equal(he.ctl, -1, "alive, he's still his player's");
  else assert.equal(he.ctl, 0, "down or dead, he's lost to him");
});

test("out of a helicopter in the air he comes down under his canopy", async () => {
  await game.load({ scenario: "sling", seed: 3, static: true });
  const vehicle = async () => (await game.query("vehicles", { kind: "mohawk" })).vehicles[0];
  let heli = await vehicle();
  await game.order(0, "stop", { vehicles: [heli.id] });
  await game.order(0, "drop", { pos: v3(heli.pos[0] + 12, heli.pos[1]) });
  await game.step(DESCENT);
  heli = await vehicle();
  let he = await commander();
  assert.ok(heli.height < 1, `she's still on the ground for him (${heli.height} m up)`);
  const bearing = Math.atan2(he.pos[0] - heli.pos[0], he.pos[1] - heli.pos[1]);
  await game.order(0, "pilot_input", { throttle: 1, aim_yaw: bearing });
  await game.step(Math.max(0, far(he.pos, heli.pos) - 5) / 3.4);
  await game.order(0, "pilot_input", {});
  await game.order(0, "pilot", { vehicle: heli.id });
  assert.equal((await vehicle()).piloted, -1, "he has her controls");

  await game.order(0, "pilot_input", { lift: 1, hover: true });
  await game.step(20);
  heli = await vehicle();
  assert.ok(heli.height > 20, `up she goes (${heli.height} m)`);
  await game.order(0, "unpilot");
  he = await commander();
  assert.equal((await vehicle()).piloted, 0, "handed back to her crew");
  assert.equal(he.life, "ALIVE", "out of her");
  assert.equal(he.chute, true, "under his canopy");
  assert.equal(he.ctl, -1, "still his player's");
  assert.ok(he.height > 15, `where he left her (${he.height} m)`);

  await game.step(heli.height / 5 + 3);
  he = await commander();
  assert.equal(he.chute, false, "down");
  assert.ok(he.height < 0.2 && he.life === "ALIVE", `on his feet (${he.height} m, ${he.life})`);
  const { counters } = await game.stats();
  assert.equal(counters.commander_bailed, 1);
  assert.equal(counters.vehicle_destroyed ?? 0, 0, "and she flies on");
});

test("killed, he can be dropped again after the wait", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.step(DESCENT);
  const first = await commander();
  await game.hurt(first.id);
  await game.step(0.2);
  const fallen = (await game.query("soldiers", { ids: [first.id] })).soldiers[0];
  assert.notEqual(fallen.life, "ALIVE");
  assert.equal(fallen.ctl, 0, "out of his player's hands");
  assert.equal((await game.stats()).counters.commander_lost, 1);

  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.step(30);
  await game.order(0, "drop", { pos: v3(...DROP) });
  let alive = (await commanders(0)).filter((s) => s.id !== first.id);
  assert.equal(alive.length, 0, "not within the minute");

  await game.step(31);
  await game.order(0, "drop", { pos: v3(...DROP) });
  alive = (await commanders(0)).filter((s) => s.id !== first.id);
  assert.equal(alive.length, 1, "after it, another comes down");
  assert.equal(alive[0].chute, true);
  assert.equal(alive[0].ctl, -1);
});

// (what he picked, a number a slot as Loadout lists them: his side's rifle, a red dot, a suppressor, a vertical grip, 40 rounds, a laser, heavy plates, grenadier's pouches)
const KIT = [0, 1, 1, 1, 2, 1, 2, 1];

test("he goes in with what he took from the barracks, by its door or by parachute", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  const issued = await commander();
  assert.deepEqual([issued.mag, issued.frags], [30, 2], "with no word of it, what he's issued");

  await game.load({ scenario: "tank", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP), kit: KIT });
  let he = await commander();
  assert.deepEqual([he.mag, he.frags], [40, 5], "a long magazine and five grenades");
  assert.ok(he.hp > issued.hp + 25, `behind heavy plates (${he.hp})`);

  // out of the door of his own Barracks
  await game.load({ mission: "tutorial", play: true });
  const [hut] = (await game.query("structures", { team: 0, kind: "barracks" })).structures;
  assert.ok(hut, "Boot Camp has one");
  await game.order(0, "drop", { from: hut.id, pos: v3(...DROP), kit: KIT });
  he = await commander();
  assert.ok(he, "he's on the field");
  assert.equal(he.chute, false, "on foot");
  assert.ok(he.height < 0.3, `on the ground (${he.height} m)`);
  assert.ok(far(he.pos, hut.pos) < 14, `at its door (${he.pos}, the Barracks at ${hut.pos})`);
  assert.equal(he.mag, 40);
  assert.equal((await game.stats()).counters.commander_deploy, 1);

  // nobody walks out of somebody else's
  await game.order(1, "drop", { from: hut.id, pos: v3(...DROP) });
  assert.equal(await commander(1), undefined);
});

test("a shotgun strikes with nine pellets and is loaded a shell at a time", async () => {
  await game.load({ scenario: "lineup", seed: 3, static: true });
  const man = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.life === "ALIVE")[7];
  const us = async () => (await commanders(0)).find((s) => s.ctl !== 0);
  await game.order(0, "drop", { pos: v3(man.pos[0], man.pos[1] + Math.sign(-60 - man.pos[1]) * 9), kit: [1] });
  await game.step(DESCENT);
  let he = await us();
  assert.equal(he.mag, 8, "eight shells");
  const lay = () => {
    const [x, z] = [man.pos[0] - he.pos[0], man.pos[1] - he.pos[1]];
    return { aim: true, aim_yaw: Math.atan2(-x, -z), aim_pitch: Math.atan2(man.height + 1.1 - he.height - 1.62, Math.hypot(x, z)) };
  };
  await game.order(0, "pilot_input", lay());
  await game.step(0.6);
  await game.order(0, "pilot_input", { ...lay(), fire: true });
  await game.step(0.1);
  await game.order(0, "pilot_input", lay());
  await game.step(0.5);
  const { counters } = await game.stats();
  assert.equal(counters.commander_shot, 1, "one shot");
  assert.equal(counters.commander_kill, 1, `at nine metres it puts a man down (${JSON.stringify(counters)})`);

  // the trigger held: a shell each time the pump is home, till there are none
  await game.order(0, "pilot_input", { aim_yaw: Math.PI, fire: true });
  await game.step(0.82 * 3);
  he = await us();
  assert.ok(he.mag === 4 || he.mag === 3, `no faster than he can pump it (${he.mag})`);
  await game.step(0.82 * 4);
  he = await us();
  assert.equal(he.mag, 0, "dry");
  // loaded: one at the open port, then up the tube one after another
  await game.order(0, "pilot_input", { aim_yaw: Math.PI });
  await game.step(0.1);
  await game.order(0, "pilot_input", { aim_yaw: Math.PI, missile: true });
  await game.step(0.1);
  await game.order(0, "pilot_input", { aim_yaw: Math.PI });
  const seen = [];
  for (let i = 0; i < 14; i++) {
    await game.step(0.25);
    seen.push((await us()).mag);
  }
  assert.ok(seen[2] === 0 && seen.includes(1) && seen.includes(2) && seen.includes(3), `one at a time (${seen})`);
  assert.ok(seen.at(-1) < 5, `and no quicker than his hand (${seen})`);
  // he'd rather shoot: that shell and no more, and it goes off
  const loaded = seen.at(-1);
  const before = (await game.stats()).counters.commander_shot;
  await game.order(0, "pilot_input", { aim_yaw: Math.PI, fire: true });
  await game.step(1.1);
  assert.ok((await game.stats()).counters.commander_shot > before, "he shoots without filling it");
  assert.ok((await us()).mag <= loaded, "with what was in it");
});

test("his pistol comes out, fires once a pull and keeps its own rounds", async () => {
  await game.load({ scenario: "lineup", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.step(DESCENT);
  const us = async () => (await commanders(0)).find((s) => s.ctl !== 0);
  const hands = async (more, seconds) => {
    await game.order(0, "pilot_input", { aim_yaw: Math.PI, ...more });
    await game.step(seconds);
  };
  const rifle = (await us()).mag;
  assert.equal(rifle, 30);
  await hands({ sidearm: true }, 0.1);
  assert.equal((await us()).mag, 15, "the pistol's own fifteen");
  // the trigger down as he draws it: nothing goes till it's up, and that pull is long over
  await hands({ sidearm: true, fire: true }, 0.8);
  assert.equal((await us()).mag, 15, "not while he's drawing it");
  await hands({ sidearm: true }, 0.2);
  await hands({ sidearm: true, fire: true }, 1.0);
  assert.equal((await us()).mag, 14, "held down, one round");
  for (let i = 0; i < 4; i++) {
    await hands({ sidearm: true }, 0.1);
    await hands({ sidearm: true, fire: true }, 0.1);
  }
  assert.equal((await us()).mag, 10, "four pulls, four rounds");
  // his rifle again: as he left it, and it runs on with the trigger held
  await hands({}, 0.1);
  assert.equal((await us()).mag, rifle);
  await hands({}, 0.7);
  await hands({ fire: true }, 0.5);
  assert.ok((await us()).mag < rifle - 3, "it fires on");
  await hands({ sidearm: true }, 0.8);
  assert.equal((await us()).mag, 10, "and the pistol as he left that");
  await hands({ sidearm: true, missile: true }, 0.1);
  await hands({ sidearm: true }, 1.9);
  assert.equal((await us()).mag, 15, "loaded again");
});

test("he pulls the pin and throws a grenade the way he looks, or keeps it back while it burns", async () => {
  await game.load({ scenario: "lineup", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.step(DESCENT);
  const us = async () => (await commanders(0)).find((s) => s.ctl !== 0);
  const hands = async (more, seconds) => {
    await game.order(0, "pilot_input", { aim_yaw: Math.PI, aim_pitch: 0.2, ...more });
    await game.step(seconds);
  };
  const thrown = async () => (await game.stats()).counters.commander_frag ?? 0;
  const before = await us();
  assert.equal(before.frags, 2);
  await hands({ smoke: true, fire: true }, 0.1);
  await hands({ fire: true }, 0.3);
  assert.equal(await thrown(), 0, "the pin first");
  assert.equal((await us()).mag, before.mag, "and no hand for his rifle meanwhile");
  await hands({}, 0.7);
  assert.equal(await thrown(), 1, "away");
  assert.equal((await us()).frags, 1);
  await hands({}, 0.6);
  await hands({ smoke: true }, 2.5);
  assert.equal(await thrown(), 1, "held back");
  assert.equal((await us()).frags, 1, "still in his hand");
  await hands({}, 0.6);
  assert.equal(await thrown(), 2, "thrown as he lets go");
  assert.equal((await us()).frags, 0);
  await hands({ smoke: true }, 1.5);
  assert.equal(await thrown(), 2, "and that was the last");
});

test("the butt of his rifle lands on the man in front of him, one blow a press, without stopping him", async () => {
  await game.load({ scenario: "lineup", seed: 3, static: true });
  await game.order(0, "drop", { pos: v3(...DROP) });
  await game.order(1, "drop", { pos: v3(DROP[0], DROP[1] - 1.5) });
  await game.step(DESCENT);
  const ours = async () => (await commanders(0)).find((s) => s.ctl !== 0);
  const theirs = async () => (await commanders(1)).find((s) => s.ctl !== 0);
  const he = await ours();
  const foe = await theirs();
  assert.ok(far(he.pos, foe.pos) < 2, `within arm's reach (${he.pos}, ${foe.pos})`);
  const yaw = Math.atan2(-(foe.pos[0] - he.pos[0]), -(foe.pos[1] - he.pos[1]));
  const strikes = async () => (await game.stats()).counters.commander_melee ?? 0;
  await game.order(0, "pilot_input", { aim_yaw: yaw, melee: true });
  await game.step(0.1);
  assert.equal((await theirs()).hp, foe.hp, "not before it lands");
  await game.step(0.2);
  const hurt = (await theirs()).hp;
  assert.ok(hurt < foe.hp - 30, `a heavy blow (${foe.hp} to ${hurt})`);
  await game.step(1.5);
  assert.equal(await strikes(), 1, "the key held down is one blow");
  assert.equal((await theirs()).hp, hurt);

  // walking away as he swings at the air: he keeps going, and has no hand for the trigger
  const from = await ours();
  await game.order(0, "pilot_input", { aim_yaw: yaw + Math.PI, throttle: 1 });
  await game.step(0.3);
  await game.order(0, "pilot_input", { aim_yaw: yaw + Math.PI, throttle: 1, melee: true, fire: true });
  await game.step(0.4);
  const now = await ours();
  assert.equal(await strikes(), 2);
  assert.ok(far(now.pos, from.pos) > 1.5, `still walking (${far(now.pos, from.pos).toFixed(2)} m)`);
  assert.equal(now.mag, from.mag, "not a round fired");
  await game.step(0.5);
  assert.ok((await ours()).mag < from.mag, "till it's done");
});

test("a wall stops him an arm's breadth from it, he slides along it, and a doorway lets him by", async () => {
  const walk = async (aim, seconds) => {
    for (let t = 0; t < seconds; t += 0.6) {
      await game.order(0, "pilot_input", { throttle: 1, aim_yaw: aim });
      await game.step(0.6);
    }
    return (await commander()).pos;
  };
  // (north into the back of the Barracks, whose wall stands at z = 49)
  await game.load({ scenario: "attack", scenario_barracks: true, seed: 5, static: true });
  await game.order(0, "drop", { pos: v3(16, 55) });
  await game.step(DESCENT + 1);
  const there = await walk(0, 4.2);
  assert.ok(there[1] > 49.42 && there[1] < 49.6, `his face stays out of the wall (${there})`);
  const along = await walk(0.6, 0.6);
  assert.ok(along[0] < there[0] - 0.5 && Math.abs(along[1] - there[1]) < 0.05, `and he slides along it (${along})`);

  // (in at the shut door of an empty house: pushed open at a walk, burst open at a run)
  for (const [lift, way] of [[0, "door_opened"], [1, "door_kicked"]]) {
    await game.load({ scenario: "tactics", seed: 3, static: true });
    const { structures: walls } = await game.query("structures", { kind: "house_wall" });
    const house = [-6, -82];
    const door = walls.filter((w) => w.variant === 2).sort((a, b) => far(a.pos, house) - far(b.pos, house))[0];
    const away = far(door.pos, house);
    const out = [(door.pos[0] - house[0]) / away, (door.pos[1] - house[1]) / away];
    // (square on to the wall: along whichever axis it faces)
    const face = Math.abs(Math.sin(door.yaw)) > 0.7 ? [Math.sign(out[0]), 0] : [0, Math.sign(out[1])];
    await game.order(0, "drop", { pos: v3(door.pos[0] + face[0] * 5, door.pos[1] + face[1] * 5) });
    await game.step(DESCENT + 1);
    const inside = async () => {
      const he = (await commander()).pos;
      return (he[0] - door.pos[0]) * face[0] + (he[1] - door.pos[1]) * face[1] < -0.6;
    };
    for (let i = 0; i < 40 && !(await inside()); i++) {
      const he = (await commander()).pos;
      const to = [door.pos[0] - face[0] - he[0], door.pos[1] - face[1] - he[1]];
      await game.order(0, "pilot_input", { throttle: 1, lift, aim_yaw: Math.atan2(-to[0], -to[1]) });
      await game.step(0.2);
    }
    assert.ok(await inside(), `in through the doorway (${(await commander()).pos}, the door at ${door.pos})`);
    assert.equal((await game.stats()).counters[way], 1, way);
  }
});
