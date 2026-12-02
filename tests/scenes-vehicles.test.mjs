// Vehicles, aircraft and boats: their models, parts, driving and flying, each a
// scene that runs its own checks and says when they all held (lib/scene.mjs
// runs one). A new one is a row: its title, the scene, and the line it prints
// when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("vehicles", { concurrency: 3 }, () => {
  scene("the weather grid pools mist, bands rain, takes blasts' smoke and dust, and drifts downwind", "fixtures/air-layers.tscn", /AIR LAYERS passed/);
  scene("support aircraft bend onto the pass and ease into the climb", "fixtures/banked-flyovers.tscn", /BANKED_FLYOVERS passed/, { engine: ["--fixed-fps", "30", "--quit-after", "900"], args: ["--scenario=trenches", "--seed=3", "--static"] });
  scene("vehicles beside a bridge parapet's end get round it and onto the deck", "fixtures/bridge-approach.tscn", /BRIDGE_APPROACH passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--scenario=trenches", "--seed=3", "--static"], timeout: 180_000 });
  scene("helicopters fly by attitude: bank into turns, climb out, glide in, land, supply, sling and replicate at 30/60 Hz", "fixtures/helicopter-flight.tscn", /HELICOPTER FLIGHT \d+ checks, 0 failures/);
  scene("tank traverse accelerates, settles, and reacquires before firing", "fixtures/tank-operation.tscn", /TANK_OPERATION passed/);
  scene("a tank clears a house and stops its hull at a solid parapet", "fixtures/tracked-building-contact.tscn", /TRACKED_CONTACT passed/, { engine: ["--fixed-fps", "30", "--quit-after", "900"], args: ["--scenario=trenches", "--seed=3", "--static"] });
  scene("shared assemblies preserve openings, leaf bounds, axle ownership and wreck materials", "fixtures/vehicle-assemblies.tscn", /VEHICLE_ASSEMBLIES passed/);
  scene("vehicles sent together form a column, go through a gap in turn and fan out at the end", "fixtures/vehicle-column.tscn", /VEHICLE_COLUMN passed/, { engine: ["--fixed-fps", "30", "--quit-after", "4000"], args: ["--scenario=convoy", "--seed=3", "--static"], timeout: 240_000 });
  scene("shared components retain wheel pivots, spare orientation and outward track pads", "fixtures/vehicle-components.tscn", /VEHICLE_COMPONENTS passed/);
  scene("shared detail preserves real openings, equipment sizes and wreck materials", "fixtures/vehicle-detail.tscn", /VEHICLE_DETAIL passed/);
  scene("vehicle distance meshes retain pivots, bounds and detailed near geometry", "fixtures/vehicle-lod.tscn", /VEHICLE_LOD passed/);
  scene("all vehicle models use shared, local-space surface maps", "fixtures/vehicle-materials.tscn", /VEHICLE_MATERIALS passed/, { timeout: 240_000 });
  scene("aircraft stores, engine faces, pylons and hub caps fold, keep their points, stay in their envelopes and drop wreck glass", "fixtures/vehicle-parts-aircraft.tscn", /VEHICLE_PARTS_AIRCRAFT passed/);
  scene("helicopter gear, dispensers, formation lights, receptacles, bombs and chin turrets fold, stay in their envelopes and drop wreck glass", "fixtures/vehicle-parts-airframe.tscn", /VEHICLE_PARTS_AIRFRAME passed/);
  scene("gun, crane and hull fittings fold, register nothing, keep their old envelopes and drop wreck glass", "fixtures/vehicle-parts-arms.tscn", /VEHICLE_PARTS_ARMS passed/);
  scene("benches, tanker tops, gas bottles, roof racks and crate stacks fold and stay in their envelopes", "fixtures/vehicle-parts-cabin.tscn", /VEHICLE_PARTS_CABIN passed/);
  scene("track guards, tow cables, spare links, exhausts, wishbones, air cleaners, searchlights and light bars fold, stay in their envelopes and drop wreck lenses", "fixtures/vehicle-parts-gear.tscn", /VEHICLE_PARTS_GEAR passed/);
  scene("hull parts fold, register nothing, keep their old envelopes and tube places, and drop wreck lenses", "fixtures/vehicle-parts-hull.tscn", /VEHICLE_PARTS_HULL passed/);
  scene("drums and spare-wheel carriers fold, stay in their envelopes and burn on wrecks", "fixtures/vehicle-parts-stowage.tscn", /VEHICLE_PARTS_STOWAGE passed/);
  scene("trim parts fold, register nothing, keep their old envelopes and lettering, and lose their paint on wrecks", "fixtures/vehicle-parts-trim.tscn", /VEHICLE_PARTS_TRIM passed/);
  scene("truck, mount, tubework and launcher parts fold, stay in their envelopes and drop wreck lenses", "fixtures/vehicle-parts-trucks.tscn", /VEHICLE_PARTS_TRUCKS passed/);
  scene("shared rotors retain blade switches, tandem pivots and matte airfoil geometry", "fixtures/vehicle-rotors.tscn", /VEHICLE_ROTORS passed/);
  scene("shared vehicle parts fold, keep muzzles, stay in their envelopes and drop wreck glass", "fixtures/vehicle-shared-parts.tscn", /VEHICLE_SHARED_PARTS passed/);
  // Parked cars and hulks are copies of finished models, by look, and the first
  // of a look is built a piece at a time: none of it may change a model.
  scene("stocked and piecewise vehicle models are the models built at once", "fixtures/vehicle-stock.tscn", /VEHICLE_STOCK passed/, { timeout: 240_000 });
  scene("surface construction preserves openings, curved normals, bake and glazing contracts", "fixtures/vehicle-surfaces.tscn", /VEHICLE_SURFACES passed/);
  scene("wheeled vehicles turn round in a street and back along a bridge to a spot behind them", "fixtures/vehicle-turnaround.tscn", /VEHICLE_TURNAROUND passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--scenario=trenches", "--seed=3", "--static"], timeout: 180_000 });
  scene("a tank whose ammunition goes up loses its turret beside the hull, and every wreck reaches the clients burnt out in its own paint", "fixtures/vehicle-wrecks.tscn", /VEHICLE WRECKS \d+ checks, 0 failures/);
  scene("vehicle handling", "fixtures/vehicle-motion.tscn", /VEHICLE_MOTION failures=0/);
  scene("vehicle model sockets", "fixtures/vehicle-sockets.tscn", /VEHICLE_SOCKETS passed/);
});
