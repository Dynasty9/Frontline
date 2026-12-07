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

test("a mounted machine gun laid on men in the open hits them", async () => {
  // (soldiers are no bodies the physics rays strike: the sight has to find
  // the man standing in its line, or every round flies on past him)
  await game.load({ scenario: "roster", seed: 3, static: true });
  const car = await one({ kind: "hunter_hmg" });
  const men = (await game.query("soldiers", { team: 1 })).soldiers;
  const man = men.reduce((a, b) =>
    Math.hypot(a.pos[0] - car.pos[0], a.pos[1] - car.pos[1]) < Math.hypot(b.pos[0] - car.pos[0], b.pos[1] - car.pos[1]) ? a : b,
  );
  await game.order(0, "pilot", { vehicle: car.id });
  // the yaw that looks at him (forward is -z at yaw 0), laid level
  const dx = man.pos[0] - car.pos[0];
  const dz = man.pos[1] - car.pos[1];
  const yaw = Math.atan2(-dx, -dz);
  await game.order(0, "pilot_input", { aim_yaw: yaw, aim_pitch: -0.01, brake: true });
  await game.step(4);
  await game.order(0, "pilot_input", { aim_yaw: yaw, aim_pitch: -0.01, brake: true, fire: true });
  await game.step(6);
  const { counters } = await game.stats();
  assert.ok(counters.pilot_mg >= 5, `the gun fired (${counters.pilot_mg} rounds)`);
  assert.ok(counters.pilot_mg_on_man >= 1, `laid on a man, the sight is on him (${counters.pilot_mg_on_man ?? 0} rounds at him)`);
  const was = new Map(men.map((s) => [s.id, s.hp]));
  const hurt = (await game.query("soldiers", { team: 1 })).soldiers.filter((s) => s.hp < was.get(s.id) || s.life !== "ALIVE");
  assert.ok(hurt.length > 0, "and the rounds found the men it was laid on");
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
