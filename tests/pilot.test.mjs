// A player at a vehicle's controls (Pilot): he takes one of his side's
// vehicles with the "pilot" order and it does what his hands do, not what its
// crew or its orders would have it do, until he hands it back ("unpilot").
// Here a side's AI peer holds the controls ("pilot_input": held as given until
// changed), which the host flies exactly as it flies a player's ticks.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame, v3 } from "./lib/game.mjs";

const game = sharedGame({ arena: 512 });

const one = async (filters) => (await game.query("vehicles", filters)).vehicles[0];

test("a tank driven and fought by hand", async () => {
  await game.load({ scenario: "tank", seed: 3, static: true });
  const tank = await one({ kind: "tank" });

  await game.order(1, "pilot", { vehicle: tank.id });
  assert.equal((await one({ ids: [tank.id] })).piloted, 0, "the enemy can't take its controls");

  await game.order(0, "pilot", { vehicle: tank.id });
  assert.notEqual((await one({ ids: [tank.id] })).piloted, 0, "its own side can");

  // hands off, it stands where it is: the route it had is dropped, and an
  // order given now passes it by
  await game.order(0, "move", { vehicles: [tank.id], pos: v3(60, 40) });
  await game.step(4);
  let now = await one({ ids: [tank.id] });
  assert.ok(Math.hypot(now.pos[0] - tank.pos[0], now.pos[1] - tank.pos[1]) < 1, `it hasn't moved (${now.pos})`);

  // it starts facing up the field (-z): back away from the wall ahead, turning
  await game.order(0, "pilot_input", { throttle: -1, steer: 1 });
  await game.step(5);
  now = await one({ ids: [tank.id] });
  assert.ok(now.pos[1] > tank.pos[1] + 2, `it backed (${now.pos})`);
  assert.ok(Math.abs(now.yaw - tank.yaw) > 0.2, `turning as it went (${now.yaw})`);

  // lay the gun out to the left and fire
  const bearing = Math.PI / 2;
  await game.order(0, "pilot_input", { aim_yaw: bearing, fire: true, fire2: true, brake: true });
  await game.step(8);
  now = await one({ ids: [tank.id] });
  const off = Math.abs(((now.turret - bearing + Math.PI * 3) % (Math.PI * 2)) - Math.PI);
  assert.ok(off < 0.05, `the gun came round to the sight (${off.toFixed(3)} rad off)`);
  assert.ok(Math.abs(now.speed) < 0.1, "braked to a stop");
  const { counters } = await game.stats();
  assert.ok(counters.pilot_cannon >= 1, "the main gun fired");
  assert.ok(counters.pilot_mg >= 5, `and the coax (${counters.pilot_mg} rounds)`);
  assert.ok(counters.pilot_cannon <= 3, `no faster than it loads (${counters.pilot_cannon} rounds in 8 s)`);

  // handed back, its crew take orders again
  await game.order(0, "unpilot");
  assert.equal((await one({ ids: [tank.id] })).piloted, 0, "handed back");
  await game.order(0, "move", { vehicles: [tank.id], pos: v3(now.pos[0] + 30, now.pos[1] + 30) });
  await game.step(15);
  const after = await one({ ids: [tank.id] });
  assert.ok(Math.hypot(after.pos[0] - now.pos[0], after.pos[1] - now.pos[1]) > 10, `and it drove off as ordered (${after.pos})`);
});

test("a helicopter flown by hand", async () => {
  await game.load({ scenario: "sling", seed: 3, static: true });
  const heli = await one({ kind: "mohawk" });
  await game.order(0, "pilot", { vehicle: heli.id });
  await game.order(0, "pilot_input", { lift: 1, hover: true });
  await game.step(14);
  let now = await one({ ids: [heli.id] });
  assert.ok(now.height > 6, `collective up (once the rotor's at speed), she climbs: ${now.height} m`);
  assert.ok(Math.hypot(now.pos[0] - heli.pos[0], now.pos[1] - heli.pos[1]) < 2, "straight up");

  await game.order(0, "pilot_input", { throttle: 1 });
  await game.step(8);
  const flown = await one({ ids: [heli.id] });
  // (she starts facing +z: yaw is PI)
  assert.ok(flown.pos[1] > now.pos[1] + 20, `stick forward, she goes the way she faces (${flown.pos})`);

  await game.order(0, "pilot_input", { hover: true });
  await game.step(14);
  now = await one({ ids: [heli.id] });
  assert.ok(Math.hypot(...now.vel) < 1.5, `hover hold stops her (${now.vel})`);
  assert.ok(now.height > 4, "still flying");

  // handed back in the air, the crew fly on
  await game.order(0, "unpilot");
  await game.step(5);
  assert.equal((await game.stats()).counters.vehicle_destroyed ?? 0, 0, "nothing fell out of the sky");
});

test("a boat steered by hand", async () => {
  await game.load({ scenario: "naval", seed: 1, static: true, map_size: 0 });
  const rhib = await one({ kind: "rhib" });
  await game.order(0, "pilot", { vehicle: rhib.id });
  // (she lies bows down the coast, +z; open water is to seaward, +x: helm to port)
  await game.order(0, "pilot_input", { throttle: 1, steer: -0.5 });
  await game.step(8);
  const now = await one({ ids: [rhib.id] });
  assert.ok(Math.hypot(now.pos[0] - rhib.pos[0], now.pos[1] - rhib.pos[1]) > 15, `engines ahead, she makes way (${now.pos})`);
  assert.ok(Math.abs(now.yaw - rhib.yaw) > 0.2, "and answers her helm");
});

test("a machine gun laid on men in the open hits them", async () => {
  // (soldiers are no bodies the physics rays strike: the sight has to find
  // the man standing in its line, or every round flies on past him)
  await game.load({ scenario: "tank", seed: 3, static: true });
  const tank = await one({ kind: "tank" });
  const men = (await game.query("soldiers", { team: 1 })).soldiers;
  await game.order(0, "pilot", { vehicle: tank.id });
  // a gunner follows his man: every half second the sight laid afresh on the
  // nearest enemy standing in the open (not inside a vehicle), the coaxial
  // gun's trigger held once the turret has had time to come round
  for (let i = 0; i < 24; i++) {
    const open = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.life === "ALIVE" && !s.riding);
    if (open.length === 0) break;
    const d = (s) => Math.hypot(s.pos[0] - tank.pos[0], s.pos[1] - tank.pos[1]);
    const man = open.reduce((a, b) => (d(a) < d(b) ? a : b));
    const yaw = Math.atan2(-(man.pos[0] - tank.pos[0]), -(man.pos[1] - tank.pos[1]));
    const pitch = Math.atan2(man.height + 1.2 - 2.3, d(man));
    await game.order(0, "pilot_input", { aim_yaw: yaw, aim_pitch: pitch, brake: true, fire2: i >= 8 });
    await game.step(0.5);
  }
  const { counters } = await game.stats();
  assert.ok(counters.pilot_mg >= 5, `the gun fired (${counters.pilot_mg} rounds)`);
  assert.ok(counters.pilot_mg_on_man >= 1, `laid on a man, the sight is on him (${counters.pilot_mg_on_man ?? 0} rounds at him)`);
  const was = new Map(men.map((s) => [s.id, s.hp]));
  const hurt = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.hp < was.get(s.id) || s.life !== "ALIVE");
  assert.ok(hurt.length > 0, "and the rounds found the men it was laid on");
});

test("the main gun's round bursts on a man lying in its path", async () => {
  // (a man is no body the ray strikes: the round used to fly on through him
  // to the ground behind and burst there, and lying flat halved even a round
  // bursting on him; the gunnery range's men are posed and never move)
  await game.load({ scenario: "gunnery", seed: 3, static: true });
  const tank = await one({ kind: "tank" });
  await game.order(0, "pilot", { vehicle: tank.id });
  await game.step(0.2);
  const man = (await game.query("soldiers", { team: 1 })).soldiers.find((s) => s.posture === "PRONE" && Math.hypot(s.pos[0], s.pos[1]) > 40 && Math.hypot(s.pos[0], s.pos[1]) < 50);
  assert.ok(man, "a man lies 45 m up the range");
  // the sight laid on his middle from the gun's muzzle (1.8 m up, its 5 m of
  // barrel out in front), as the player's view lays it (PilotView.lay)
  const d = Math.hypot(man.pos[0] - tank.pos[0], man.pos[1] - tank.pos[1]);
  const aim = { aim_yaw: Math.atan2(-(man.pos[0] - tank.pos[0]), -(man.pos[1] - tank.pos[1])), aim_pitch: Math.atan2(0.25 - 1.82, d - 5), brake: true };
  await game.order(0, "pilot_input", aim);
  await game.step(7);
  await game.order(0, "pilot_input", { ...aim, fire: true });
  await game.step(0.2);
  await game.order(0, "pilot_input", aim);
  await game.step(2);
  const { counters } = await game.stats();
  assert.equal(counters.pilot_cannon, 1, "one round");
  assert.equal(counters.cannon_on_man, 1, "and it struck him");
  const after = (await game.query("soldiers", { ids: [man.id] })).soldiers[0];
  assert.ok(after.hp <= 0, `and killed him (${after.hp} hp left)`);
});

test("a self-propelled gun fired by hand", async () => {
  await game.load({ scenario: "roster", seed: 1, static: true });
  const gun = await one({ kind: "scorcher" });
  await game.order(0, "pilot", { vehicle: gun.id });
  const before = (await game.stats()).counters.arty_round ?? 0;
  await game.order(0, "pilot_input", { fire: true, brake: true });
  await game.step(12);
  const { counters } = await game.stats();
  assert.equal(counters.pilot_arty, 1, "the trigger began one mission (the piece is still loading for the next)");
  assert.ok((counters.arty_round ?? 0) > before, "and its rounds went out");
});
