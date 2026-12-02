// Engine-level checks, each a scene of its own or the game run with switches
// (lib/scene.mjs runs one): the indexes, caches and budgets the simulation
// scales by, the bundled infantry animation, the updater and links, and the
// game's own command line playing a scenario and a mission. A new one is a row.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("engine", { concurrency: 3 }, () => {
  // The simulation's indexes, caches and budgets: each scene sets up the work and
  // compares the fast path with doing it the slow, obvious way
  for (const [name, title] of [
    ["aircraft_flight", "support aircraft fly as aeroplanes: stick, banked turns, gun runs and breaks"],
    ["client_loading", "loading shows its progress and client construction follows generation"],
    ["field_manual_entry", "the Field Manual opens on the category and entry asked for"],
    ["grass_stream", "grass keeps its triangle budget, its roots on the ground and its tips in the wind"],
    ["landform_erosion", "the native rain lays out the same hills as the script's own, to the bit"],
    ["impact_response", "hits push the body away, the same at any frame rate, and stay bounded"],
    ["local_server", "a local game simulates in a separate server process and replicates its world"],
    ["map_placement", "indexed placement agrees with exhaustive overlap checks"],
    ["navigation_budget", "navigation connects clusters, shares corridors and keeps routes through danger changes"],
    ["perception_index", "the perception index finds what a full scan finds"],
    ["snapshot_index", "scenery refresh stays bounded and initial state stays private"],
    ["soldier_batch", "soldier batches draw distant poses cheaply, with mesh detail levels and spatial batches"],
    ["squad_assessment", "shared squad assessments expire and new contacts count at once"],
    ["structure_index", "building changes never leave the structure index stale"],
    ["structure_view", "only nearby scenery delays loading, and scenery follows the camera across the map"],
    ["support_demo", "the support demo launches a real aircraft and keeps it in frame"],
    ["support_input", "aiming a support mission follows the drag and sends its direction on release"],
    ["terrain_cover", "bounded cover changes agree with recomputing it all"],
    ["terrain_loading", "a client's ground heights and slopes match the host's"],
    ["terrain_updates", "craters across a texture or collision boundary update both sides"],
    ["update_sidecars", "an update replaces the executable and its native sidecars"],
  ]) {
    scene(`${title} (${name}_test)`, `${name}_test.tscn`, /failures=0\b| 0 failures|passed/);
  }

  // Bundled infantry animation: the pack imports cleanly, and the captured,
  // relaxed and injured actions, the ladder and stepping back all play through.
  // `strict`: any engine error fails them, as a broken asset only warns.
  const mocap = (title, path, pass, options = {}) => scene(title, path, pass, { strict: true, ...options });
  mocap("the infantry pack is complete", "--", /PACK CHECK PASS/, { engine: ["--script", "res://tests/mocap/pack_check.gd"] });
  for (const name of ["captured", "relaxed", "injured"]) {
    mocap(`${name} actions play and recover`, `mocap/${name}_actions.tscn`, /PASS/, { engine: ["--fixed-fps", "60"], args: ["--swat-units"] });
  }
  mocap("a soldier climbs the watchtower ladder and gets off at the top", "mocap/ladder_traversal.tscn", /LIVE LADDER PASS/, { engine: ["--fixed-fps", "30"], args: ["--scenario=motion", "--seed=3", "--skinned-units", "--swat-units", "--port=7981"], timeout: 180_000 });
  mocap("stepping back never walks into danger", "mocap/backstep_safety.tscn", /PASS/, { engine: ["--quit-after", "600"] });
  mocap("animation runs on the simulation's clock", "mocap/simulation_clock.tscn", /PASS/, { engine: ["--quit-after", "600"] });
  mocap("stepping back in a game", "mocap/backstep_game.tscn", /GAME BACKSTEP.*pass=true/, { engine: ["--fixed-fps", "30"], args: ["--scenario=motion", "--seed=3", "--no-stun", "--quit-after=20"], timeout: 180_000 });

  // Installing an update (one executable, or a Mac's app, which is a folder) and
  // reading frontline:// links the way each system hands them over
  scene("updates install and links arrive, on every system", "--", /^PLATFORMTEST (\d+)\/\1 passed/m, { args: ["--platform-test"], timeout: 60_000 });

  // The game's own command line, as a player's shortcut or a script starts it:
  // a scenario, and a mission's first minute on its 1 km map (the sling lift).
  // What happens in them is the scenario and mission tests' business.
  scene("the command line plays a scenario", "--", /^FINAL/m, { engine: ["--fixed-fps", "30"], args: ["--scenario=attack", "--seed=1", "--stats=20", "--quit-after=40"], timeout: 240_000 });
  scene("the command line plays a mission", "--", /^FINAL/m, { engine: ["--fixed-fps", "30"], args: ["--mission=skyhook", "--stats=30", "--quit-after=60"], timeout: 420_000 });
});
