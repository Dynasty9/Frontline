// The starter bot: the example every entrant is shown, and the first rung of
// the ladder above "idle". A plain plan any commander would recognise:
//
//   - the engineers put up a Barracks behind the FOB, then a Factory;
//   - the Barracks trains rifle squads and anti-tank teams while supply lasts;
//   - every fighting squad goes to take the nearest town nobody (or the
//     enemy) holds; once there are six of them, they all assault the nearest
//     enemy building they've seen, else the enemy's HQ.
//
// It's deliberately simple: a model's bot should beat it.
import { runBot, dist, nearest } from "./protocol.mjs";

let team = 0;
let rules = null;

const BUILDERS = ["engineer_team", "digger_team"];
// where, beside the FOB (metres across, metres towards the enemy): to its
// flanks, so the men have room to walk round to every side of the site
const OPENING = [
  ["barracks", 30, -8],
  ["factory", -36, -8],
];

// (it looks once a second: its plan changes no faster than that)
runBot({
  start(info) {
    team = info.team;
    rules = info.rules;
  },

  decide(obs) {
    const orders = [];
    const fob = obs.structures.find((s) => s.kind === "fob" && s.built && !s.wrecked);
    if (!fob) return orders;
    const fwd = Math.sign(obs.enemy_hq[1] - fob.pos[1]) || (team === 0 ? -1 : 1); // which way the enemy is
    const have = (kind) => obs.structures.filter((s) => s.kind === kind);

    // the engineers build the opening, one building at a time
    const engineers = obs.squads.filter((s) => BUILDERS.includes(s.kind));
    const idle = engineers.filter((s) => !s.building);
    for (const [kind, across, ahead] of OPENING) {
      if (have(kind).length) continue;
      if (obs.supply < rules.buildings[kind].cost || !idle.length) break;
      orders.push({ t: "build", kind, pos: [fob.pos[0] + across, fob.pos[1] + fwd * ahead], search: 30, squads: [idle[0].id] });
      break;
    }

    // the Barracks trains: three riflemen to every AT team, while there's supply for it
    const [rifle, , , at] = rules.buildings.barracks.produces;
    for (const b of have("barracks").filter((s) => s.built)) {
      if ((b.queue?.length ?? 0) >= 2) continue;
      const fighters = obs.squads.filter((s) => !BUILDERS.includes(s.kind)).length;
      const item = fighters % 4 === 3 ? at : rifle;
      if (obs.supply >= rules.squads[item].cost + 60) orders.push({ t: "train", building: b.id, item });
    }

    // the Factory builds the first vehicle its side can have without research
    const ready = rules.buildings.factory.produces.filter((k) => rules.vehicles[k] && !rules.vehicles[k].needs);
    for (const f of have("factory").filter((s) => s.built)) {
      const item = ready[0];
      if (item && !(f.queue?.length) && obs.supply >= rules.vehicles[item].cost + 100) orders.push({ t: "train", building: f.id, item });
    }

    // the fighting squads: towns first, then everything at the enemy
    const fighters = obs.squads.filter((s) => !BUILDERS.includes(s.kind) && !s.riding);
    if (fighters.length >= 6) {
      const seen = obs.enemy.structures.filter((s) => !s.wrecked);
      const target = nearest(seen, fob.pos)?.pos ?? obs.enemy_hq;
      const elsewhere = fighters.filter((s) => s.order !== "assault" || dist(s.goal, target) > 30);
      const cars = obs.vehicles.filter((v) => !v.auto && dist(v.pos, target) > 40);
      if (elsewhere.length || cars.length)
        orders.push({ t: "assault", squads: elsewhere.map((s) => s.id), vehicles: cars.map((v) => v.id), pos: target });
    } else {
      const open = obs.towns.filter((tn) => tn.owner !== team);
      for (const sq of fighters) {
        // already on its way to a town it's to take, or holding one of ours
        if (sq.order === "assault" && open.some((tn) => dist(tn.pos, sq.goal) < 5)) continue;
        if (obs.towns.some((tn) => tn.owner === team && dist(tn.pos, sq.pos) < tn.r)) continue;
        const tn = nearest(open, sq.pos);
        if (tn) orders.push({ t: "assault", squads: [sq.id], pos: tn.pos });
      }
    }
    return orders;
  },
}, { every: 1000 });
