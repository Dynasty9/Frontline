// Soldiers, squads and trenches: their decisions, formations and bookkeeping,
// each a scene that runs its own checks and says when they all held
// (lib/scene.mjs runs one). A new one is a row: its title, the scene, and the
// line it prints when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("units", { concurrency: 3 }, () => {
  scene("contact markers reuse geometry without changing their shape", "fixtures/contact-burst.tscn", /CONTACT_BURST passed/);
  scene("stationary units avoid transform updates while movement and teleports stay exact", "fixtures/entity-smoothing.tscn", /ENTITY_SMOOTHING passed/);
  scene("compact formations retain cover, trenches and map boundaries", "fixtures/formation-occupancy.tscn", /FORMATION_OCCUPANCY passed/);
  scene("gunners stand on their vehicle's floor behind the grips and pickup guns clear the cab", "fixtures/gun-crews.tscn", /GUN_CREWS passed/);
  scene("mission climaxes wait for their promised outcome", "fixtures/mission-pacing.tscn", /MISSION_PACING passed/, { engine: ["--quit-after", "3"] });
  scene("blocked sight reuse requires unchanged geometry and never caches smoke", "fixtures/perception-recheck.tscn", /PERCEPTION_RECHECK passed/);
  scene("selection clears previous members and follows deaths, ownership and new members", "fixtures/selection-cache.tscn", /SELECTION_CACHE passed/);
  scene("shared smoothing coefficient preserves movement across uneven frames and teleports", "fixtures/smoothing-coefficient.tscn", /SMOOTHING_COEFFICIENT passed/);
  scene("soldier batches distinguish poses, teams and cells and expire hidden instances", "fixtures/soldier-batches.tscn", /SOLDIER_BATCHES passed/);
  scene("direct soldier decisions preserve tree priority and short-circuit behavior", "fixtures/soldier-decisions.tscn", /SOLDIER_DECISIONS passed 60/);
  scene("men on the march veer to cover they pass and the squad still arrives together", "fixtures/squad-leapfrog.tscn", /SQUAD_LEAPFROG passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--static", "--scenario=trenches", "--seed=3"], timeout: 180_000 });
  scene("squad overview caches live, wounded and lost status without delaying selection", "fixtures/squad-overview.tscn", /SQUAD_OVERVIEW passed/);
  scene("tactical contact checks use owned buildings and preserve visibility and distance", "fixtures/tactical-contacts.tscn", /TACTICAL_CONTACTS passed/);
  scene("terrain traversal keeps movement classes and water crossings safe", "fixtures/traversal.tscn", /TRAVERSAL passed/);
  scene("trench queries preserve geometry through building, moving and removal", "fixtures/trench-queries.tscn", /TRENCH_QUERIES passed/);
  scene("soldiers and a side's vehicles stand out from the ground; wrecks and scenery don't", "fixtures/unit-readability.tscn", /UNIT_READABILITY passed/);
  scene("trenches excavate, collapse, repair and replicate consistently", "fixtures/trench-realism.tscn", /TRENCH_REALISM failures=0/);
});
