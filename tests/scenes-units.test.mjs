// Soldiers, squads and trenches: their decisions, formations and bookkeeping,
// each a scene that runs its own checks and says when they all held
// (lib/scene.mjs runs one). A new one is a row: its title, the scene, and the
// line it prints when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("units", { concurrency: 3 }, () => {
  scene("mission climaxes wait for their promised outcome", "fixtures/mission-pacing.tscn", /MISSION_PACING passed/, { engine: ["--quit-after", "3"] });
  scene("blocked sight reuse requires unchanged geometry and never caches smoke", "fixtures/perception-recheck.tscn", /PERCEPTION_RECHECK passed/);
  scene("men on the march veer to cover they pass and the squad still arrives together", "fixtures/squad-leapfrog.tscn", /SQUAD_LEAPFROG passed/, { engine: ["--fixed-fps", "30", "--quit-after", "3000"], args: ["--static", "--scenario=trenches", "--seed=3"], timeout: 180_000 });
  scene("marking from a man's own eyes marks the enemy in sight, never himself, and the ground where he looks", "fixtures/field-marks.tscn", /FIELD_MARKS passed/, { engine: ["--quit-after", "2000"], args: ["--static", "--scenario=tank", "--seed=3"] });
  scene("followers choose nearby places on the new heading when a long order reverses", "fixtures/squad-turn.tscn", /SQUAD_TURN passed/, { engine: ["--fixed-fps", "30", "--quit-after", "300"], args: ["--static", "--scenario=trenches", "--seed=3"] });
});
