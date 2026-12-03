// Engine-level checks that need a Godot of their own (lib/scene.mjs runs one):
// a second process, the bundled infantry animation, the updater and links, and
// the game's own command line playing a scenario and a mission. Logic that
// can be checked on its own classes belongs in tests/unit/ instead.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("engine", { concurrency: 3 }, () => {
  // A local game: the server runs as a second process, as the menu's Play does
  scene("a local game simulates in a separate server process and replicates its world", "local_server_test.tscn", /LOCAL_SERVER_TEST failures=0/);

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
