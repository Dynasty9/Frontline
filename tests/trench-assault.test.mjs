// Trench Assault (missions "trench_assault", and "trench_defend" from the
// other side): five trench positions taken one at a time, men and guns
// already dug in, supply over time that buys special units, and a drop into
// the trench on foot. Loaded with play: true, nobody spends the player's
// supply or sends their men on until these tests do.

import { test } from "node:test";
import assert from "node:assert/strict";
import { sharedGame } from "./lib/game.mjs";

const game = sharedGame();
const ME = { peer: 1 };

async function look() {
  const { mission_info: info, winner, supply } = await game.query("world");
  return { ...info.trench, winner, supply };
}

test("it opens with the line dug, manned and armed, and one position to take", async () => {
  await game.load({ mission: "trench_assault", play: true });
  await game.step(2);
  const s = await look();
  assert.equal(s.names.length, 5, "five positions");
  assert.equal(s.active, 0, "and the first is the one being fought for");
  assert.equal(s.side, 0, "the player attacks");
  const count = async (kind, team) => (await game.query("structures", { kind, team })).structures.length;
  assert.ok((await count("trench", 1)) > 200, "the defenders' trenches are there");
  assert.ok((await count("trench", 0)) > 20, "and the trench the attack starts from");
  assert.ok((await count("hmg_nest", 1)) > 0, "guns in the line");
  const men = async (team) => (await game.query("soldiers", { team })).soldiers.length;
  assert.ok((await men(0)) >= 15, "attackers already in their trench");
  assert.ok((await men(1)) >= 30, "and the defenders in theirs");
});

test("supply comes in over time and buys a special unit", async () => {
  await game.load({ mission: "trench_assault", play: true });
  await game.step(2);
  const early = (await look()).supply[0];
  await game.step(10);
  const s = await look();
  assert.ok(s.supply[0] > early + 10, `it comes in by itself (${early} -> ${s.supply[0]})`);
  const mg = s.shop.find((it) => it[0] === "mg");
  const squads = async () => (await game.query("squads", { team: 0 })).squads.length;
  const before = await squads();
  await game.order(0, "trench", { buy: "mg", ...ME });
  await game.step(1);
  const after = await look();
  assert.equal(await squads(), before + 1, "the machine-gun team is on its way up");
  assert.ok(after.supply[0] < s.supply[0] - mg[3] + 10, "and is paid for");
  await game.order(0, "trench", { buy: "tank", ...ME });
  await game.step(1);
  assert.equal((await game.query("vehicles", { team: 0 })).vehicles.length, 0, "a tank costs more than there is");
});

test("you drop into the trench on foot", async () => {
  await game.load({ mission: "trench_defend", play: true });
  await game.step(2);
  assert.equal((await look()).side, 1, "the player defends");
  const { soldiers: before } = await game.query("soldiers", { team: 1 });
  const ids = new Set(before.map((s) => s.id));
  await game.order(1, "trench", { deploy: true, ...ME });
  await game.step(1);
  const { soldiers } = await game.query("soldiers", { team: 1 });
  const me = soldiers.find((s) => !ids.has(s.id));
  assert.ok(me, "a man of the player's own");
  const near = Math.min(...before.map((s) => Math.hypot(s.pos[0] - me.pos[0], s.pos[1] - me.pos[1])));
  assert.ok(near < 25, `among his own (${near.toFixed(0)} m from the nearest)`);
});

test("both sides played by the AI: the smoke goes in and the first position is fought over", async () => {
  await game.load({ mission: "trench_assault" });
  let s = await look();
  for (let t = 0; t < 180 && s.active === 0 && s.winner < 0; t += 5) {
    await game.step(5);
    s = await look();
  }
  assert.equal(s.active, 1, "the attack takes the first and moves on to the second");
  assert.equal((await game.scriptErrors()).count, 0, "no script errors");
});
