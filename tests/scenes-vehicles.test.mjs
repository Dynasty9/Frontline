// Vehicles, aircraft and boats: their models, parts, driving and flying, each a
// scene that runs its own checks and says when they all held (lib/scene.mjs
// runs one). A new one is a row: its title, the scene, and the line it prints
// when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("vehicles", { concurrency: 3 }, () => {
  scene("support aircraft bend onto the pass and ease into the climb", "fixtures/banked-flyovers.tscn", /BANKED_FLYOVERS passed/, { engine: ["--fixed-fps", "30", "--quit-after", "900"], args: ["--scenario=trenches", "--seed=3", "--static"] });
  scene("vehicles beside a bridge parapet's end get round it and onto the deck", "fixtures/bridge-approach.tscn", /BRIDGE_APPROACH passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--scenario=trenches", "--seed=3", "--static"], timeout: 180_000 });
  scene("a tank clears a house and stops its hull at a solid parapet", "fixtures/tracked-building-contact.tscn", /TRACKED_CONTACT passed/, { engine: ["--fixed-fps", "30", "--quit-after", "900"], args: ["--scenario=trenches", "--seed=3", "--static"] });
  scene("vehicles sent together form a column, go through a gap in turn and fan out at the end", "fixtures/vehicle-column.tscn", /VEHICLE_COLUMN passed/, { engine: ["--fixed-fps", "30", "--quit-after", "4000"], args: ["--scenario=convoy", "--seed=3", "--static"], timeout: 240_000 });
  // Parked cars and hulks are copies of finished models, by look, and the first
  // of a look is built a piece at a time: none of it may change a model.
  scene("wheeled vehicles turn round in a street and back along a bridge to a spot behind them", "fixtures/vehicle-turnaround.tscn", /VEHICLE_TURNAROUND passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--scenario=trenches", "--seed=3", "--static"], timeout: 180_000 });
  scene("vehicle handling", "fixtures/vehicle-motion.tscn", /VEHICLE_MOTION failures=0/);
  scene("vehicle model sockets", "fixtures/vehicle-sockets.tscn", /VEHICLE_SOCKETS passed/);
});
