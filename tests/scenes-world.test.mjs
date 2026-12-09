// The world: terrain, weather, light, water, maps and the interface, each a
// scene that runs its own checks and says when they all held (lib/scene.mjs
// runs one). A new one is a row: its title, the scene, and the line it prints
// when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("world", { concurrency: 3 }, () => {
  scene("time passes: the light is a pure function of battle time and mood, and stands still with the setting off", "fixtures/time-of-day.tscn", /TIME_OF_DAY passed/, { timeout: 180_000 });
  scene("volumetric clouds go in and out of every sky cleanly, photo mode's choice over the setting", "fixtures/volumetric-clouds.tscn", /VOLUMETRIC_CLOUDS passed/);
  scene("atmospheric haze stays thin at every zoom and world symbols use transparent atlas cells", "res://scripts/test/visibility_test.tscn", /VISIBILITYTEST \d+ checks, 0 failures/);
  scene("terrain material arrays preserve packed channels and mipmaps", "fixtures/terrain-materials.tscn", /TERRAIN_MATERIALS passed/);
  // GPU visibility and colour checks also run when this fixture is launched natively.
  // Layout checks instantiate the real controls offline. Scale calculations use
  // physical window sizes even though no display is needed for these assertions.
  scene("large interface scale keeps menus and lobby actions reachable", "res://scripts/test/ui_layout_test.tscn", /UILAYOUT (\d+)\/\1 passed/, { engine: ["--fixed-fps", "60"], args: ["--ui-layout-test", "--matchmaker=http://127.0.0.1:1", "--no-stun"] });
});
