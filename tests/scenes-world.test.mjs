// The world: terrain, weather, light, water, maps and the interface, each a
// scene that runs its own checks and says when they all held (lib/scene.mjs
// runs one). A new one is a row: its title, the scene, and the line it prints
// when every check passed.
import { describe } from "node:test";
import { scene } from "./lib/scene.mjs";

// three at a time, as a file of its own each used to be
describe("world", { concurrency: 3 }, () => {
  scene("shared building construction keeps openings open, shapes shared and town scenery batchable", "fixtures/building-components.tscn", /BUILDING_COMPONENTS passed/, { timeout: 240_000 });
  scene("cinematic lighting presets, shadow fit, light shadows and sky moods", "fixtures/cinematic-lighting.tscn", /CINEMATIC LIGHTING passed/);
  scene("cloud shadows follow the setting, reach every surface's shader and drift downwind", "fixtures/cloud-shadows.tscn", /CLOUD SHADOWS passed/);
  scene("landforms agree across generation, combat, movement and map transfer", "fixtures/landform.tscn", /LANDFORM passed/);
  scene("light probes follow the setting, reach the right shaders, and lay structures into cubes", "fixtures/light-probes.tscn", /LIGHT PROBES passed/);
  scene("map labels reuse drawings while updating anchors, text, fonts and visibility", "fixtures/map-labels.tscn", /MAP_LABELS passed/);
  scene("minimap bakes yield, retain the previous image and catch up with destruction", "fixtures/minimap-bake.tscn", /MINIMAP_BAKE passed/);
  scene("large-map fighting markers keep distant cells separate and filter hidden or dead soldiers", "fixtures/minimap-fighting.tscn", /MINIMAP_FIGHTING passed=true/);
  scene("minimap staggers expensive layers and keeps camera feedback live", "fixtures/minimap-progressive.tscn", /MINIMAP_PROGRESSIVE passed/);
  scene("mountain clouds stay outside play and follow graphics settings", "fixtures/mountain-clouds.tscn", /MOUNTAIN CLOUDS passed/);
  scene("navigation cache preserves LRU eviction and terrain updates", "fixtures/navigation-lru.tscn", /NAV_LRU passed/);
  scene("photo mode holds a solo battle and a replay, never multiplayer, and puts everything back", "fixtures/photo-mode.tscn", /PHOTO_MODE passed/);
  scene("falling rain reaches every surface but what a roof covers, follows Effects, and lightning's thunder comes as late as it is far", "fixtures/rain-effects.tscn", /RAIN EFFECTS passed/);
  scene("v2.0.0 replay archives retain vehicle state without weakening the current protocol", "fixtures/replay-compatibility.tscn", /REPLAY_COMPATIBILITY passed/);
  scene("road updates paint only changed geometry and preserve road terrain", "fixtures/road-updates.tscn", /ROAD_UPDATES passed/);
  scene("contracted route search preserves costs through edits and danger changes", "fixtures/route-graph.tscn", /ROUTE_GRAPH passed/);
  scene("distant ocean covers scenery without overlapping playable water", "fixtures/scenery-water.tscn", /SCENERY_WATER passed/);
  scene("shadow-map coverage changes continuously across zoom boundaries", "fixtures/shadow-map-zoom.tscn", /SHADOW_MAP_ZOOM passed/, { timeout: 60_000 });
  scene("smoke throws its shadow downsun, keeps its depth, and reaches every sunlit shader and the fog", "fixtures/smoke-shadow.tscn", /SMOKE SHADOW passed/);
  scene("static structure batches preserve placement and restore originals on change", "fixtures/structure-batches.tscn", /STRUCTURE_BATCHES passed/);
  scene("time passes: the light is a pure function of battle time and mood, and stands still with the setting off", "fixtures/time-of-day.tscn", /TIME_OF_DAY passed/, { timeout: 180_000 });
  scene("notifications redraw on arrival, flashing, fading and removal, but retain steady text", "fixtures/toast-drawing.tscn", /TOAST_DRAWING passed/);
  scene("visibility working sets preserve smoke lifecycle and scan targeting", "fixtures/visibility-working-set.tscn", /VISIBILITY_WORKING_SET passed/);
  scene("atmospheric haze stays thin at every zoom and world symbols use transparent atlas cells", "res://scripts/test/visibility_test.tscn", /VISIBILITYTEST \d+ checks, 0 failures/);
  scene("a man standing in a wall's cell sets off on his own side of the wall", "fixtures/wall-cell-routes.tscn", /WALL_CELL_ROUTES passed/);
  scene("lit windows are recorded as they're built and light the street outside them", "fixtures/window-lights.tscn", /WINDOW LIGHTS passed/);
  scene("terrain material arrays preserve packed channels and mipmaps", "fixtures/terrain-materials.tscn", /TERRAIN_MATERIALS passed/);
  // GPU visibility and colour checks also run when this fixture is launched natively.
  scene("scenery lighting shader resolves the active map dimensions", "fixtures/scenery-lighting.tscn", /SCENERY_LIGHTING passed/);
  // Layout checks instantiate the real controls offline. Scale calculations use
  // physical window sizes even though no display is needed for these assertions.
  scene("large interface scale keeps menus and lobby actions reachable", "res://scripts/test/ui_layout_test.tscn", /UILAYOUT (\d+)\/\1 passed/, { engine: ["--fixed-fps", "60"], args: ["--ui-layout-test", "--matchmaker=http://127.0.0.1:1", "--no-stun"] });
});
