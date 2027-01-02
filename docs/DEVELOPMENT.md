# Developing Frontline

How the code is laid out, and the command-line modes used to test it. See also [CONTRIBUTING](../CONTRIBUTING.md).

## Content guard

The `No model names or unreviewed attribution` CI step (Guards workflow) rejects AI assistant,
provider and model branding and authorship/credit phrases in tracked text on
every pull request and push to main. Run it locally with
`python .github/scripts/check_model_names.py`; failures show the file and line.
The name list and explicit exemptions live in that script. Exemptions cover agent
instructions/configuration, the guard and its tests, and existing internal
scaling/capture provenance. Game code, website content, ordinary documentation
and release notes are checked. Binary media and untracked files are not scanned;
this does not inspect rendered images, audio, Git history or commit messages.

New prose credits fail even if they name a contributor: Git author records remain
the source of contribution attribution, rather than attempting to verify names in
prose. `.github/attribution-allowlist.json` preserves reviewed, exact lines for
asset licenses, build provenance and ordinary descriptions of game/code behavior.
An exception applies only to that line in that file; edited or additional credits
must be reviewed. Model-name checks still apply to those lines. Keep the phrase
patterns current as new wording is encountered; this is a text guard, not a
semantic authorship detector.

## Scaling and the optional native extension

Gameplay remains GDScript. A Rust GDExtension accelerates nearest-enemy candidate
selection using numeric snapshots and contracts degree-two navigation search states.
Individual visibility and combat stay in Godot. Native graph assembly runs on the
main thread. Costing a new map's clusters (what walking between each pair of a cluster's entrances
costs: a few hundred thousand small searches) is native too, `ClusterCosts` in `native/src/cluster_costs.rs`: Godot's
`AStarGrid2D` search written out, on threads of its own, giving the same costs to the bit as the scripts' own search
on the workers (`HNav._cost_by_script`, used where there's no extension; `FL_GD_COSTS=1` forces it), in half the time.
`tests/unit/cluster_costs.gd` holds the two together, as a cluster costed again in play is costed by the scripts.
Install Rust 1.94.0 (`rustup toolchain install 1.94.0 --profile minimal`), then run
`python tools/build_native.py` from the root. Re-import Godot afterward. A checkout
without the generated extension uses GDScript perception and Godot AStar3D routes. Release CI builds
and includes native Windows, Linux and macOS libraries. For a local Apple Silicon
build, use `python3 tools/build_native.py --target aarch64-apple-darwin`, then
`godot --headless --import`. Do not commit generated binaries.

Macs use Forward+ on Metal. The root viewport and the project sample count used
for pipeline preparation follow the same anti-aliasing setting.
For the visible Black Crossing deployment check, run from the project root:

```sh
FL_DEBUG_LOAD=1 godot --resolution 1600x900 -- --local-server --team=0 --seed=1076499724 --map-size=1024 --curtain --prewarm=10 --deploy-test=/tmp/frontline --stall-limit-ms=250 --load-stall-limit-ms=1000 --no-draw-compiles
```

Keep the window visible. The check measures wall-clock frame gaps, sends a move
order, uses the engineer command card to place a barracks, and checks construction
and the opening road. The two optional limits check command and loading gaps
separately. `--no-draw-compiles` rejects synchronous 3D pipeline misses. Screenshots are saved outside those phases. Use `--prewarm=ready`
to wait for the map before Deploy.

`--local-server` launches a private headless child using the current executable.
Desktop solo menu actions do this automatically; `--host` retains the public host
path. Local sessions bind loopback, require a random session token and protocol
version, and stop when the owner exits. Logs are under `user://local_servers/`.
The menu keeps the next battle's child started in standby (`--managed-server=PATH
--standby`: it compiles, then waits for `PATH.json`), so Start doesn't wait for a
compile; test runs don't, unless given `--prewarm` (with `--local-server`,
`--prewarm=S` starts the battle S seconds after the menu). A standby whose launcher
stops writing its heartbeat quits after a minute.

Once it has compiled, the standby lays out the battlefield the menu would start
(`LocalServer.hint`: the options `launch` would be given, written to `PATH.hint`), on a
seed of its own, and holds it built but for the sides' forces (`World.ahead`). A battle
started with those settings takes it over and musters its forces; any setting that
differs but who plays and how the AI commands (`LocalServer.AHEAD_FREE`) has the
battle laid out as before, and one that arrives part way through stops the laying out
at its next stage. The battle is the one its seed gives either way
(`tests/local-server.test.mjs`). A mission's ground is laid out the same way while its
briefing is open (the menu hints at it), and held without its forces or routes: the
mission's own forces and works go onto it, and the routes round them, once it's started.
A held battlefield is about a gigabyte of memory, so
the standby lets it go while a battle that isn't its own is on. `--prewarm=ready`
starts the battle as soon as the battlefield is laid out.

A battle's simulation isn't stopped when the battle is left: it lets its world go and
becomes the next battle's standby (`LocalServer.release`, `.recycle`), so only the first
battle of a session waits for a simulation to compile. It is the battle a fresh
simulation gives (`tests/local-server.test.mjs`, with `--rematch=S`: S seconds in, the
battle is left and started again). A process is kept for six battles, then replaced; a
battle left before it had loaded, a benchmark's, or one whose simulation has stopped
answering is stopped as before.

The player's own game uses the menu's time too (`GameScripts.warm_view`, a normal
launch or `--prewarm`): once the game's classes are compiled it has the files any
battle's view reads the first time (`World.view_assets`: the ground's material
photographs, the infantry's character and rifle, and the animation clips a soldier's
full model fits to his rig, `SoldierModel.clip_files`) read on the loader's threads, and
builds the opening convoys' truck models a piece a frame and then the shapes the trees
come in (`World.warm_models`, `Structure.warm_tree_shapes`; the shapes are kept from one
battle to the next), so a battle's loading screen waits for none of them.

Run a measured 500-unit case with:

```powershell
python tools/benchmark_scaling.py --godot "C:/path/to/Godot_console.exe" --rendered --local-server --map-size 3072 --duration 90 --output build/my-benchmark
```

Use `--exported` with an exported executable. Use a fresh output folder. The runner
saves frame/tick percentiles, process RSS samples, logs and a screenshot. `--mode`
selects `idle`, `march` or `combat`; `--zoom` changes the camera distance. Each
standalone case obtains a separate UDP port. A headless result is not an FPS result.
Use `--generated --commanders` to retain a full procedural landscape and strategic
AI, and `--units=480 --vehicles=20` for a mixed force. `--width=1920 --height=1080`
sets the render resolution; `--preset=high` is the runner's non-persistent default.
For direct runs use `--scenario=stress --units=500 --map-size=2048 --seed=3`,
`--perf-at=15 --perf-duration=10 --perf-json=ABSOLUTE_PATH`, and a unique `--port`.

Regression tests: `tests/unit/structure_index.gd`,
`tests/unit/perception_index.gd`, `tests/unit/navigation_budget.gd`, and
`tests/local_server_test.tscn`. The last launches a child and checks commands,
pause/resume, ownership after reconnect, and process cleanup.
`tests/unit/client_loading.gd` covers updates arriving before entity construction;
`tests/unit/map_placement.gd` compares indexed placement with exhaustive overlap checks.
`tests/unit/snapshot_index.gd` verifies bounded scenery refresh and initial-state privacy.
`tests/unit/snapshot_wire.gd` checks what the host sends of each kind of entity against what a player's copy reads.
`tests/unit/terrain_cover.gd` compares bounded cover changes with exhaustive recomputation.
`tests/unit/soldier_batch.gd` checks spatial batching and generated mesh LOD; run it rendered as well to verify GPU transform buffers.
`tests/unit/terrain_updates.gd` checks texture/collision seams and mesh boundaries;
`tests/unit/squad_assessment.gd` checks shared assessment expiry and immediate
new-contact handling. `tests/unit/update_sidecars.gd` checks executable/native
library update staging. Run the full local suite with `python tools/check_scaling.py
--godot C:/path/to/Godot_console.exe`.

## Settings and the performance overlay

**Esc > Settings** (or Settings in the main menu): quality presets (Low / Medium / High / Ultra / Cinematic, which is
Ultra with all of the cinematic lighting on top), Detect (the preset for this computer: see "Graphics picked for the
computer" in FEATURES.md, `scripts/ui/menu/graphics_tuner.gd`) and every option on its own, laid out like a PC game's
options screen. A test run never picks or changes the preset itself (its settings are the test's); `FL_TUNER=1` (or
`FL_TUNER=high`, to start from that preset) runs the check in one anyway, saving nothing (`FL_TUNER=offer` shows
the Optimize card as the battle starts, to look at it), and `FL_DEBUG_TUNER=1`
prints each verdict (`TUNER high: frame 41.0 ms, drawing 6.2, sim 3.1, gpu 35.4 -> -1 (medium)`):
- **Graphics:** shadow quality, adaptive shadows (cascades fitted to the view), shadows from fire and flares,
  texture filtering (anisotropic), view distance / detail (LOD), vegetation,
  effects quality, scorch marks and craters, ambient occlusion and its quality, screen-space indirect light,
  SDFGI global illumination, physical sky, screen-space reflections (wet ground), volumetric fog and smoke,
  anti-aliasing (FXAA / SMAA / MSAA / MSAA + SMAA / TAA; Low and Medium use FXAA and MSAA; High, Ultra and
  Cinematic use FSR 2 at full resolution, which stops grass, wires and thin edges crawling as the camera moves and stays as sharp as MSAA
  even in a fast pan, with MSAA 4x in its place on OpenGL - TAA smears the procedural surfaces in motion), upscaler
  (bilinear / AMD FSR 1 / AMD FSR 2), render scale, sharpening.
- **Lighting & Look:** time of day and weather (midday, golden hour, dawn, dusk, overcast, hazy, night with
  flares, rain and thunder; applies live), colour grading (natural, cinematic, vivid, warm film, cold steel,
  bleached war film, black & white), tonemapper (AgX / ACES / Filmic / Reinhard), brightness, contrast, bloom,
  film grain, tilt-shift depth of field; and the camera and lens: lens flare and glare, sun shafts, local exposure,
  eye adaptation, the film look, heat haze and motion blur (`cinematic_fx.gd`, compute passes on the HDR scene;
  Forward+ only).
- **Display:** window mode (windowed / borderless / exclusive fullscreen), window size (applied at launch; a
  size too big for the screen maximises the window instead; test runs keep the project's window or the size
  `--resolution` asks for), VSync, frame-rate cap, field of view, performance overlay, ping.
- **Interface:** interface scale (relative to the window: `Settings.ui_factor()` is what the window's 2D is
  drawn at), unit activity labels, speech bubbles, cover preview, edge scrolling, camera speed, camera shake.
- **Audio:** master, music, effects, ambience and interface volumes (each its own mixer bus, set up in
  `sfx.gd`), music in battle on or off, mute while the window is in the background.
- **Controls:** every key, by category, rebindable (`keys.gd` holds the actions and their defaults; the
  game asks it `Keys.action_for(event, ids)` for presses and `Keys.held(id)` for held keys, never a keycode).

Settings are saved to `user://settings.cfg`, key bindings to `user://keybinds.cfg` (test runs save neither).

**F3** cycles the performance overlay: off, FPS, compact (CPU / GPU / draw calls) and a full breakdown:
- a frame bar split into game logic, view scripts, render CPU and engine/idle time, with GPU time on a second bar
  and a CPU-bound / GPU-bound verdict
- min / max / 1% low FPS and a 240-frame frame-time graph
- the host simulation cost per tick by system (soldiers, structures, rules and fog, AI commanders...)
- this PC's per-frame script cost by system (soldier animation, effects, HUD, grass...)
- draw calls, objects, triangles, video memory, node count, entity counts, active effects, network traffic.

## Architecture

Paths below are relative to [scripts/](../scripts/). Start with `main.gd` for launch and
`game/core/world.gd` for a running battle. The boot splash is [assets/splash.png](../assets/splash.png),
the first frame of the title sequence (see [Off-screen screenshots](#off-screen-screenshots)).
See [export_presets.cfg](../export_presets.cfg) for the test scripts excluded from packaged builds.

| Script or folder | Responsibility |
| --- | --- |
| [`main.gd`](../scripts/main.gd) | Switches between the menu and the battlefield and handles command-line test modes |
| [`game_scripts.gd`](../scripts/game_scripts.gd) | Loads game classes on a worker while the title plays |
| [`autoload/defs.gd`](../scripts/autoload/defs.gd) | Data tables for units, weapons, squads, vehicles, buildings and upgrades |
| [`autoload/net.gd`](../scripts/autoload/net.gd) | ENet host/join, lobby, teams, start |
| [`autoload/online.gd`](../scripts/autoload/online.gd) | Match listings, Find Match, STUN, hole punching and account access |
| [`autoload/sfx.gd`](../scripts/autoload/sfx.gd) | Sound players, travel time, the mixer's buses; which sound each recipe makes |
| [`audio/`](../scripts/audio/) | How a sound with no recording in `assets/audio/sfx/` is synthesised: battle, interface and wildlife sounds |
| [`autoload/speech.gd`](../scripts/autoload/speech.gd) | The recorded voices: shouts, the radio, briefings (see [Voices](#voices)) |
| [`autoload/music.gd`](../scripts/autoload/music.gd) | Plays the soundtrack: the menu theme, quiet and combat pieces that follow the fighting, victory and defeat |
| [`test/test_run.gd`](../scripts/test/test_run.gd) | Sets exit code 1 on a script error or a failed check |
| [`test/test_port.gd`](../scripts/test/test_port.gd) | Accepts commands from tests over a local socket (see [The test port](#the-test-port)) |
| [`test/cam_test.gd`](../scripts/test/cam_test.gd), [`test/keys_test.gd`](../scripts/test/keys_test.gd) | The camera and key bindings driven end to end (--cam-test, --keys-test) |
| [`test/platform_test.gd`](../scripts/test/platform_test.gd) | Updates and links as each system handles them (--platform-test) |
| [`game/core/world.gd`](../scripts/game/core/world.gd) | Host simulation, client mirror, entity registry, commands and spatial queries |
| [`game/core/entity.gd`](../scripts/game/core/entity.gd) | Base class for entities, with spawn properties and packed snapshot state |
| [`game/core/map_dims.gd`](../scripts/game/core/map_dims.gd) | Map dimensions used throughout the simulation |
| [`game/core/rules.gd`](../scripts/game/core/rules.gd) | Supply network, trucks, cap, placement, capture, prisoners/intel, fog, victory |
| [`game/core/vision.gd`](../scripts/game/core/vision.gd) | Sight coverage from soldiers, vehicles, towers, drones and aircraft |
| [`game/core/battle_stats.gd`](../scripts/game/core/battle_stats.gd) | Kills, losses, supply and production by commander for the after-action report |
| [`game/core/replication.gd`](../scripts/game/core/replication.gd) | Spawns, despawns, property updates, effects and snapshots sent by the host |
| [`game/core/unit_orders.gd`](../scripts/game/core/unit_orders.gd) | Command authority and the squads and vehicles that receive each order |
| [`game/core/battle_orders.gd`](../scripts/game/core/battle_orders.gd) | Battle settings and player inputs recorded by tick for deterministic replays |
| [`game/ai/commander_ai.gd`](../scripts/game/ai/commander_ai.gd) | Computer opponents that build bases and issue orders through the player command interface |
| [`game/ai/bt.gd`](../scripts/game/ai/bt.gd) | A small behaviour tree (selector, sequence, condition, action, cooldown) |
| [`game/ai/naval_ai.gd`](../scripts/game/ai/naval_ai.gd) | Docks, gunboat patrols and amphibious raids |
| [`game/ai/ambush_plan.gd`](../scripts/game/ai/ambush_plan.gd) | Road ambush planning from rally point through withdrawal |
| [`game/ai/cover.gd`](../scripts/game/ai/cover.gd) | Fighting positions on everything solid, what each material stops, stances by height |
| [`game/ai/attack_plan.gd`](../scripts/game/ai/attack_plan.gd) | The deliberate attack (plan, support by fire, flank, assault, consolidate) |
| [`game/soldiers/soldier*.gd`](../scripts/game/soldiers/) | Soldier simulation and articulated models, including body geometry in `body_mesh.gd` |
| [`game/soldiers/soldier_brain.gd`](../scripts/game/soldiers/soldier_brain.gd) | Priorities for reflexes, clearing houses and fighting |
| [`game/soldiers/squad.gd`](../scripts/game/soldiers/squad.gd) | Shared knowledge, rescues, smoke, surrender, auto-engineering |
| [`game/soldiers/squad_brain.gd`](../scripts/game/soldiers/squad_brain.gd) | Behaviour tree for drills, morale, fire discipline and ammunition sharing |
| [`game/soldiers/tactics.gd`](../scripts/game/soldiers/tactics.gd) | Moving tactically (bounding overwatch, recon by fire), clearing houses, near ambush, stragglers, crews |
| [`game/soldiers/ragdoll.gd`](../scripts/game/soldiers/ragdoll.gd) | The jointed ragdoll |
| [`game/soldiers/weapon_models.gd`](../scripts/game/soldiers/weapon_models.gd) | Crew-served machine guns and their tripods (M240B, M2HB, PKM, DShKM) |
| [`game/vehicles/vehicle_brain.gd`](../scripts/game/vehicles/vehicle_brain.gd) | Crew decisions about smoke, reversing, armour orientation, infantry support and repairs |
| [`game/vehicles/air/flight_model.gd`](../scripts/game/vehicles/air/flight_model.gd) | Fixed-wing flight and autopilot for player-controlled and support aircraft |
| [`game/vehicles/models/vehicle_models.gd`](../scripts/game/vehicles/models/vehicle_models.gd) | Procedural models for vehicles, wrecks and menu previews, dispatched by family |
| [`game/vehicles/`](../scripts/game/vehicles/) | Vehicle families in `vm_*.gd`, including helicopters, planes, ships and support aircraft |
| [`game/vehicles/vehicle_roster.gd`](../scripts/game/vehicles/vehicle_roster.gd) | The Arma 3 roster (stats, behaviour, tiers, patterns) and the Field Manual's garage |
| [`game/combat/missile_defence.gd`](../scripts/game/combat/missile_defence.gd) | Active protection systems on tanks and gun trucks |
| [`game/combat/combat.gd`](../scripts/game/combat/combat.gd) | LOS, bullets (penetrating soft cover), suppression, explosions, choosing cover |
| [`game/structures/trench_net.gd`](../scripts/game/structures/trench_net.gd) | The dug trench network (mask, walls, spoil, duckboards) |
| [`game/structures/decor.gd`](../scripts/game/structures/decor.gd) | Street furniture built on each client (merged per chunk, wires, street lights) |
| [`game/structures/structure.gd`](../scripts/game/structures/structure.gd) | Buildings and static cover, collision, navigation obstacles and cover points |
| [`game/map/water.gd`](../scripts/game/map/water.gd) | River, pond and sea shapes rasterised into terrain types and heights |
| [`game/map/water_view.gd`](../scripts/game/map/water_view.gd) | Swell, surf, reflections, wakes, foam and oil on the water |
| [`game/map/terrain.gd`](../scripts/game/map/terrain.gd) | Ground types, cover map, craters, speed / hit / concealment modifiers |
| [`game/map/mapgen.gd`](../scripts/game/map/mapgen.gd) | Procedural battlefields |
| [`game/map/test_scenarios.gd`](../scripts/game/map/test_scenarios.gd) | The hand-built test scenarios (`--scenario=NAME`), one function each |
| [`game/map/towngen.gd`](../scripts/game/map/towngen.gd) | The town's street plan and lots, hamlet, farms, fields, power lines |
| [`game/map/grass.gd`](../scripts/game/map/grass.gd) | Instanced grass, bushes and stones |
| [`game/nav/nav.gd`](../scripts/game/nav/nav.gd) | Navigation grids for infantry and vehicles, including vaulting, slow ground and breakable obstacles |
| [`game/nav/hnav.gd`](../scripts/game/nav/hnav.gd) | Hierarchical A* (clusters, entrances, danger-weighted abstract graphs) |
| [`game/missions/mission_director.gd`](../scripts/game/missions/mission_director.gd) | Mission objectives, scripted events, co-op ownership and victory checks on the server |
| [`game/missions/*_mission.gd`](../scripts/game/missions/) | Setup, objectives, events and automated orders for each mission |
| [`game/missions/mission_list.gd`](../scripts/game/missions/mission_list.gd) | The missions' catalogue (names, sides, briefings), apart so the menu needn't compile the game |
| [`game/bots/bot_api.gd`](../scripts/game/bots/bot_api.gd) | Commands from external programs during a live battle |
| [`game/bots/bot_view.gd`](../scripts/game/bots/bot_view.gd) | The battle information and orders available to a bot |
| [`game/player/commander_body.gd`](../scripts/game/player/commander_body.gd) | Commander movement and rifle controls. See `commander_view.gd` for the camera, `pilot.gd` for leaving an aircraft and `game/combat/paradrop.gd` for the descent |
| [`game/player/gunplay.gd`](../scripts/game/player/gunplay.gd) | How the rifle handles in the player's hands: rate of fire, aim time, recoil, hip-fire spread and what a round hits |
| [`game/player/director.gd`](../scripts/game/player/director.gd) | Observer camera and time controls |
| [`game/player/co_command.gd`](../scripts/game/player/co_command.gd) | Team-only sharing of views, cursors, selections, pings, sketches and planned orders |
| [`game/rendering/bevel_mesh.gd`](../scripts/game/rendering/bevel_mesh.gd) | Chamfered boxes for models built from parts |
| [`game/rendering/mats.gd`](../scripts/game/rendering/mats.gd) | Procedural surface uber-shader, foliage, camouflage netting |
| [`game/rendering/mesh_arrays.gd`](../scripts/game/rendering/mesh_arrays.gd) | Source arrays retained for merging meshes without reading them back from the renderer |
| [`game/fx/fires.gd`](../scripts/game/fx/fires.gd) | Server simulation of ignition, downwind spread and burnout. The client draws fires in `vfx.gd` |
| [`game/fx/physics_fx.gd`](../scripts/game/fx/physics_fx.gd) | Client physics for trenches, ragdolls, debris and thrown props |
| [`game/fx/fx.gd`](../scripts/game/fx/fx.gd) | Dispatches effect events from the server to `vfx.gd` and `gunfx.gd` |
| [`game/fx/vfx.gd`](../scripts/game/fx/vfx.gd) | GPU particle explosions, smoke, flames, char, grass fires, decals, shockwaves and their shaders |
| [`game/fx/filmed_blasts.gd`](../scripts/game/fx/filmed_blasts.gd) | Explosions, hits on armour, ammunition jets and falling masonry's dust drawn from footage (`assets/blast_films`, cut by `tools/vfx/film_flipbooks.py`); `filmed_fire.gd` draws steady flames from it, each sheet its own piece of the film, fewer and wider the smaller they are on the screen. Low effects and the browser use `blast_flipbooks.gd` and particles instead. `FL_NO_FILMS=1` turns the footage off, to compare |
| [`game/fx/ash_fall.gd`](../scripts/game/fx/ash_fall.gd) | Ash coming down round big fires near the camera: one batch of flakes for the whole battle |
| [`game/fx/gunfx.gd`](../scripts/game/fx/gunfx.gd) | GPU rendering of tracers, muzzle flashes, impacts, sparks, grit and brass |
| [`game/fx/smoke_shadow.gd`](../scripts/game/fx/smoke_shadow.gd) | Smoke and dust shadows projected along the sunlight direction |
| [`game/weather/fog_view.gd`](../scripts/game/weather/fog_view.gd) | The fog of war drawn on the battlefield and the minimap (a sight map and a full-screen pass) |
| [`game/weather/atmosphere.gd`](../scripts/game/weather/atmosphere.gd) | Sky, sun, fog, ground shader, post effects, moods |
| [`game/weather/cloud_shadow.gd`](../scripts/game/weather/cloud_shadow.gd) | Moving cloud shadows shared across materials through global shader uniforms |
| [`ui/hud/hud_objectives.gd`](../scripts/ui/hud/hud_objectives.gd) | A mission's objectives panel, clock and banners |
| [`ui/field_manual.gd`](../scripts/ui/field_manual.gd) | Unit catalogue with stats and 3D previews |
| [`ui/menu/curtain.gd`](../scripts/ui/menu/curtain.gd) | The title and loading screens |
| [`ui/menu/mission_art.gd`](../scripts/ui/menu/mission_art.gd) | The pictures of the missions and countries (`assets/menu_art`), on the Missions panel and the loading screen. A new mission or country needs one, named after its key |
| [`ui/stats/stats_panel.gd`](../scripts/ui/stats/stats_panel.gd) | After-action report. `stats_page.gd` draws the selected summary, commanders, units or timeline tab |
| [`ui/hud/hud_coop.gd`](../scripts/ui/hud/hud_coop.gd) | Co-commanders on the battlefield and the Command Net in `hud_coop_roster.gd` |
| [`ui/console/console.gd`](../scripts/ui/console/console.gd) | Console input, history and completion. `console_cmds.gd` handles commands and `perf_graph.gd` draws frame times |
| [`ui/debug/perf_probe.gd`](../scripts/ui/debug/perf_probe.gd) | Measures every frame for the overlay and the console (and logs the stutters) |
| [`ui/hud/hud.gd`](../scripts/ui/hud/hud.gd), [`ui/menu/menu.gd`](../scripts/ui/menu/menu.gd) | Battle interface and menus. Use `ui_kit.gd` theme values at draw time so theme changes appear immediately. See also `settings_panel.gd` and `perf_overlay.gd` |
| [`ui/kit/ui_frame.gd`](../scripts/ui/kit/ui_frame.gd) | Panel backgrounds, borders, corner brackets and glow |
| [`ui/hud/hud_overlay.gd`](../scripts/ui/hud/hud_overlay.gd) | Everything drawn over the battlefield (labels, speech, symbols, orders, plans, intel) |
| [`ui/hud/hud_orbat.gd`](../scripts/ui/hud/hud_orbat.gd) | Order of battle and related HUD widgets in hud_layers.gd, hud_sel_info.gd, hud_minimap.gd, hud_top_info.gd and hud_toasts.gd |
| [`ui/kit/map_symbols.gd`](../scripts/ui/kit/map_symbols.gd) | NATO symbols and status icons |
| [`ui/menu/topo_backdrop.gd`](../scripts/ui/menu/topo_backdrop.gd) | Animated map behind the title, menu and loading screen. A shared clock and cursor keep it continuous across screens |
| [`ui/menu/topo_survey.gd`](../scripts/ui/menu/topo_survey.gd) | CPU sampling of the same map for contour and summit labels |

Networking is server-authoritative. Clients send command dictionaries (`World.send_cmd`). The host simulates at 30 Hz and
sends snapshots at 15 Hz in unreliable packets of roughly 1.1 KB, reliable
spawn/despawn/property events, and batched effect events. Clients interpolate. Team-only messages are only sent
to that team. Human command authority is team-based, not recruitment ownership: the host resolves the sender
from the RPC and filters every requested squad, vehicle and individual soldier against that sender's team.
Strategic AI commanders keep their allocation; an explicit human order hands an AI unit into the shared human
force through the existing replicated owner properties. `tests/allied-commands.test.mjs` checks selection,
AI handoff and rejected enemy/observer commands both locally and through an ENet host/client pair.

A snapshot holds only what changed. Every entity has a whole record of a fixed layout (its `write_state`), cut into
parts (`LAYOUTS` in `native/src/snapshot.rs`: change one and change the other). The host remembers what each side was
last told and sends the parts that differ, twice more in the next two snapshots in case a packet is lost, and every
record whole every 2 s (a building that has changed, every 4 s). Each part is its value, never a difference, so
whatever arrives is right. Places go out to 1/256 m. A man's record is written natively from his row
(`SoldierBody.wire_state`), so a field added to `Soldier.write_state` needs its copy there too;
`tests/unit/snapshot_wire.gd` compares the two, and plays a lossy line. The player's copy puts whole records together
again (`SnapshotReader`) for `read_state`. Recorded battles keep whole records (`Replication.build_snapshot`,
`World.take_whole_snapshot`).

Models are built in script from parts (boxes, cylinders, lofted hulls) and merged (`Mats.merge_static`) into a mesh
per material, each part's tint carried as vertex colour. A model merged whole puts its parts straight into the
merged meshes (`Mats.Bake`: trees, house and garden walls, floors, rubble, crates, the street furniture, and every
vehicle, whose builders' `_add` only notes a part down for its moving piece) without making them as nodes first; a
part a model goes on to use (a flag that changes colour, a door that swings) stays a node, out of the merge. A mesh
built in script keeps the arrays it was made from (`MeshArrays.keep_arrays`), so merging never reads one back from the
graphics card, which waits on it each time. Merged-away parts let go of their meshes at once (a part deleted with
its mesh had the renderer bring it up to date first: tens of thousands at once froze the first frame of a battle
for ten seconds and more).

## Automated test modes

`--perf-at=N` waits N wall-clock seconds after loading and then measures ten wall-clock
seconds at normal speed. For a repeatable comparison on a standalone host, add
`--perf-ticks=M` and use the sim profile (one tick per frame). This uses simulation
seconds for the warmup and counts M ticks in place of `--perf-duration`. Separate
server and client processes keep their wall-clock windows.

This measures 900 ticks after three simulated seconds, with a fixed seed and 500 soldiers.

```sh
python tools/launch.py sim -- --scenario=stress --units=500 --stress-mode=combat --seed=3 --team=-1 --perf-at=3 --perf-ticks=900
```

The report includes per-tick median, p95, p99 and maximum, mean system costs, and land-path query
counts, total time, maximum time and full-grid search count. Path time is nested inside
the calling system's time; do not add it to the total. Headless FPS is zero because no
frames are rendered. With nobody connected no snapshots are written, so they cost nothing in the report: add
`--perf-snapshots` to write one side's all the same (`snapshots` in `systems_total_ms`, and their number and mean
size under `snapshots`). The overlay's game-logic bar is time per rendered frame, which can
contain several simulation ticks; its system table is time per tick.

`--gpu-bench[=out.json]` prices graphics settings in a stationary scene on the graphics card. Windowed (it reads the renderer's
GPU time, which headless runs don't have), `--gpu-bench-at` seconds into the battle (8) it holds the battle still,
hides the interface, turns vsync and the frame cap off, and switches each setting that's on off and on again in
short blocks (off, on, off, on, ... off: `--gpu-bench-cycles` pairs, 10, of `--gpu-bench-frames` frames, 20, after a
settle of two fifths of that, at least 6, longer for global illumination, water and grass). Other work on the card only ever adds
time, so each block counts by the frame a fifth of the way up from its quickest, and each on block is set against
the average of the off blocks either side of it, which cancels load that rises or fades steadily. A setting's cost
is the median of those differences and its spread their middle half; render scale (100% against 50%) is the control
and the run says whether it stood clear of the noise. It prints a table (`GPUBENCH` lines), writes the report as
JSON, puts every setting back and never saves them. Start it on the settings to price (`--preset=cinematic` enables
them all) with `--gpu-bench-only=key,key` for a few. Parts of the picture with no setting of their own are priced the same way when named there (`PROBES` in `scripts/test/gpu_bench.gd`: `wet_lights`, the lights smeared down wet roads; `mesh_lod`, every mesh drawn whole). For example
`godot --path . --resolution 1920x1080 -- --offscreen --nohud --perf=0 --scenario=roster --seed=3 --mood=golden
--preset=cinematic --focus=-84,24 --zoom=34 --gpu-bench=costs.json --gpu-bench-at=10`. Other programs drawing on
the same card widen the spread (several game windows rendering at once made it several milliseconds); keep the
machine quiet for small settings.

This is not an advancing-battle benchmark. `Time passes` is explicitly **not measured**:
the held clock does not exercise periodic sky relighting, terrain-shadow rebakes or mountain
reflection recaptures. The JSON lists it in `unmeasured_settings` with its reason and
`requires: "advancing_battle_clock"`, never as a zero-cost setting. `scope: "stationary"`
and the starting/ending battle times record the measurement boundary. Use an advancing-clock
run (the existing `FL_DEBUG_TOD` diagnostics separate step/rebake frames from other frames)
for that work; this report does not establish its cost.

Run `godot --headless --path . res://scripts/test/unit_runner.tscn -- --only=structure_index` for building-index
lifecycle checks and a same-process FOB lookup comparison with 1,000 scenery objects.
See [the performance strategy](PERFORMANCE_STRATEGY.md) for where the time goes now and what to work on next.
See [simulation scaling](SIMULATION_SCALING.md) for the performance investigation and
the proposed route to larger maps and a separate simulation process.

Pass these after `--` on the command line. Every run given switches is a test run: it exits with code 1 if a
script error happened anywhere in it (or one of its own checks failed: `--cam-test`, `--keys-test`,
`--platform-test`) and prints
`TESTRUN failed`, 0 if it ran clean (`scripts/test/test_run.gd`).

Pass the engine switch `--fixed-fps 30` before the `--` to step the game exactly as it plays: every frame is then
one 1/30 s tick, however long it really takes, so a run goes as fast as the computer can and, with `--seed`,
replays the same battle every time. `--timescale=N` is coarser: each tick covers N/30 s.

Scenarios, AI-vs-AI battles and missions run offline: they take no port, so any number can run at once.

```
--aivai --seed=3 --quit-after=900 --stats=60          AI vs AI, prints a state summary + behaviour counters
--seed=N                                              the same map and the same fight every run (scenarios, --aivai,
                                                      missions; a scenario without one gets a random seed)
--listen [--port=N]                                   (scenarios, --aivai, missions) open the port as a host, for a
                                                      client to join
--test-port=N                                         (with --fixed-fps 30) take orders over a local socket: see
                                                      "The test port"; 0 takes any free port
--scenario=cover|lean|alley|grenade|tank|gunnery|mgfire|drone|tunnel|heli|defense|air|support|showroom|wrecks|trenches|poses|attack|solo
                                                      (attack: two squads and a gun team attack a walled yard;
                                                      solo: one squad against a stronger position;
                                                      gunnery: a tank and men frozen standing, kneeling and lying
                                                      at 25-120 m, for its guns laid by hand: --pilot=tank;
                                                      mgfire: a Humvee's .50, a minigun car and a technical
                                                      firing on frozen men, for gunfire footage)
--play --select-first --tactical --nohud              command a scenario's Coalition side / select a squad /
                                                      open the tactical map / hide the HUD (perf tests)
--focus-struct=kind[,n] [--select-struct]            camera on a structure of a kind (and select it: its info panel)
                                                      (trenches: a Rebel trench system vs tanks + IFVs;
                                                      poses: every stance frozen for inspection; add --static
                                                      to leave the attackers out)
--demo-support=a10|ac130|airstrike|artillery|barrage|mortars|smoke   launch support at the camera focus
--model-test=a10,ac130,ifv                            show vehicle models next to the camera focus
                                                      small hand-built setups (add --debug-cover for cover traces)
--bot-defense                                         lay a trench line, build + crew a mortar pit, call a fire mission
--host --players=2 / --join=127.0.0.1 --team=0        two-process multiplayer test (--bot-cmds issues real commands,
                                                      --ai-allies adds AI commanders to both sides)
--quit-on-win                                         stop and print the winner when the game ends
                                                      (with --stats, or at --quit-after: a REPORT line per commander
                                                      and side from the after-action record, battle_stats.gd)
--end-at=SECONDS                                      call the battle at that time, for the side ahead, and drop back
                                                      to normal speed so the end sequence plays in real time (report tests)
--stats-tab=summary|commanders|units|timeline|all     open the battle statistics a second before --shot-at (after the
                                                      end: that tab of the after-action report); "all" moves to the
                                                      next tab after each of --shots
--report-at=SECONDS                                   (client) ask the host for the statistics then; a headless client
                                                      prints a CLIENT report line for each it gets
--perf-at=480 [--perf-shot=path.png]                  fast-forward, then measure real FPS and server tick cost
--gpu-bench[=out.json] [--gpu-bench-at=8]             (windowed) what each graphics setting costs the GPU: each switched off
  [--gpu-bench-only=a,b --gpu-bench-frames=20          and on in turn on the held battle; a table and a JSON report
   --gpu-bench-cycles=10]                               (see "Automated test modes")
--focus-vehicle=tank --vehicle-view=Tracks             record from the selected vehicle’s named in-game camera mount
--screenshot=out.png --shot-at=30 --focus=X,Z --zoom=40 [--shots=N --shot-every=0.5]
--mood=golden --perf=3 --preset=ultra                 lighting, overlay level and graphics preset for screenshots
--photo-at=S [--photo=fov:30,blur:0.5,mood:dusk,...]   open photo mode S seconds in, with those values (any of its panel's,
  [--photo-wait=3 --photo-shot=out.png --photo-capture] plus pos:x:y:z, yaw:deg, pitch:deg, or aim:D:H: D metres back
  [--photo-quit]                                      from the view's focus and H up, looking at it); the battle holds, so
                                                      the wait is real seconds: then save the screen as it is (panel and
                                                      all), take a picture (user://screenshots), and quit
--fx-demo=1.4 --fx-every=3                            set off explosions near the camera (visual test, no damage)
  [--fx-kind=frag|he|fuel --fx-off=X,Z --fx-up=H]     of that kind, all on one spot X,Z from the camera's focus, H above the ground
--throw-demo=frag,smoke,rocket,atgm,mortar,arty       real grenades, rockets and shells across the camera's focus, in turn
  [--throw-every=2.5 --throw-fuse=3.4 --throw-t=3]    that often; a grenade's fuse, a shell's time of flight
--shot-demo[=rifle|mg|hmg|...] [--shot-demo-every=1.5] [--shot-demo-cannon]
                                                      rounds fired at earth, stone, sandbags, wood, leaves, steel and a man
                                                      in a row across the camera's focus (visual test, no damage); a slow
                                                      --shot-demo-every fires one volley at all of them; -cannon adds a tank
                                                      gun and a rocket launch
  [--shot-demo-range=90]                              fire from that far back (tracers' streaks in the night air)
--cursor=0.5,0.4 --order-mode=defend --select-all     fake the mouse position / order mode (cover preview shots)
  --drag-from=X,Z                                     with --cursor: an order held at X,Z, dragged to the cursor (facing preview)
--select-near=X,Z;X,Z --hover=squad|vehicle|enemy     select your squad or vehicle nearest each spot / rest the cursor on your
  [--hover-near=X,Z]                                  nearest squad (vehicle, or an enemy in sight) to the view's middle or that spot
--scenario=marks --static --play                      the stage for the selection and hover marks (UnitMarks): three rifle squads
                                                      (one behind a house), an MG team, an IFV and a tank, a Rebel cell in sight
  --place=trench [--place-from=X,Z]                   with --cursor: show the placement ghost (or a dragged line)
--scenario=... --play                                 command the Coalition side of a scenario instead of watching (--team=1: the rebels')
--delegate=KIND,X,Z[,FX,FZ] | KIND,here               hand all your units to the XO with an intent (at --delegate-at=S, 2 by default)
--card-page=intent                                    open that page of the command card (Delegate shots)
--aivai --play --ai-allies                           an AI commander fights beside you on your side
--focus-fob=0|1                                       keep the camera on that side's first FOB
--focus-town[=dx,dz] / --focus-decor=kind[,n]         camera on the town, or on a piece of street furniture
--focus-vehicle=kind[,n]                              camera on the nth vehicle of a kind (zero-based, first by default)
--focus-vehicle-at=SECONDS                            switch to that vehicle at this simulation time (default 1 second)
--pilot=kind[,n]                                      the player takes that vehicle's controls (needs --play; --pilot-at=SECONDS, default 1.5)
--pilot-view=Outside|Seat|Sight|Hatch                 the view from it
--pilot-hold=throttle:1,steer:0.3,aim:1.2,fire        hold its controls so: throttle, steer, strafe, lift (-1..1), aim (the sight's bearing
                                                      off the hull's, radians to the left), pitch, and fire, fire2, missile, smoke, brake, hover
--pilot-card                                          put the controls card (the help key's) up, in a vehicle or on foot
--pilot=KIND --pilot-road=N --pilot-track=at:2,throttle:0/at:4,throttle:1,aim:0.4,pitch:-0.2
                                                       (with --aivai --play) drive a new KIND along the map's Nth longest road,
                                                       the hands and the look moving from mark to mark (footage from the seat)
--drop=X,Z                                            the player's commander parachutes in over that spot (needs --play and a window: a headless
                                                      run drops him but has no view to put hands on him; --drop-after=SECONDS, default 1.5)
                                                      --pilot-view=Eyes|Shoulder and --pilot-hold work for him too: throttle, strafe, lift (1
                                                      sprints, -0.5 crouches, -1 goes prone), aim (the bearing he looks along, radians to the left
                                                      of up the map), pitch, fire, ads (rifle up to his eye), jump, melee, missile (reload), smoke (a grenade)
--pilot-mark=SECONDS                                  the player marks what he's looking at then, as the mark key does (on foot or in a vehicle)
--drop-board=SECONDS / --drop-leave=SECONDS           he climbs into the vehicle beside him then / the player hands back what he has then
--drop-climb=SECONDS                                  he climbs the tower at his feet then (Vantage), or comes down the one he is up
--blast-at=X,Z,SIZE,TIME                              a real explosion at that spot and time (physics tests);
--destroy-near=X,Z,KIND,TIME                          the structure of that kind nearest X,Z destroyed at that time (a single house_wall, say)
                                                      X,Z of "f,DX" is DX metres beside the camera's focus (or "v:KIND,DX"
                                                      beside the first vehicle of that kind)
--pitch=-14 --cam-yaw=-0.84                           fixed camera pitch (degrees) and heading (model close-ups)
--cam-path="0,3,36,9,-14,0.4;8,10,0,40,-22,0.2"      a smooth camera move for footage: keys of t,x,z,zoom,pitch,yaw (CameraPath)
--keys-test                                           the key bindings end to end: names and matching, clashes, rebound
                                                      keys reaching the game, a held key panning the camera, the console
                                                      keeping the keys typed into it, the Controls
                                                      page (rebind, move a key off another action, Undo, a modifier alone,
                                                      search, reset); prints KEYTEST ok / FAIL; needs a window
                                                      (e.g. --host --team=0 --keys-test --offscreen)
--bind=ACTION:KEY[,ACTION:KEY]                        rebind keys for this run only (ids in keys.gd, e.g. --bind=attack_move:K)
--console="why;graph" [--console-at=SECONDS]          open the console and type those lines (; between them) once the
                                                      battle has run that long (5 s unless set); screenshots of it
--hud-panel=settings --settings-tab=controls          the Controls page open (layout shots)
--cam-test                                            drive the camera through its controls (zoom to cursor, grab-pan,
                                                      turn and tilt, a Mac's trackpad, reset, saved views, follow,
                                                      turning minimap) and print CAMTEST ok / FAIL for each; needs a
                                                      window, not --headless
                                                      (e.g. --mission=bridgehead --play --cam-test --offscreen)
--platform-test                                       offline, on any system: finding this system's download in a
                                                      release, installing an update (one executable, and a Mac's app,
                                                      swapped whole), reading frontline:// links as each system hands
                                                      them over; prints PLATFORMTEST ok / FAIL; works --headless
--follow=TEAM[,N]                                     keep the camera on that side's Nth squad (tactics review)
--trace=path.csv                                      log every man twice a second (position, posture, phase) for plotting
--manual=CATEGORY[,ENTRY[,SIDE]]                      open the field manual on a page (in a battle)
--hud-panel=settings|help|menu|log|over [--settings-tab=T]   open one of the battle's panels (over: the end of
                                                      the battle, won; layout checks; add
                                                      --set=ui_scale:3 for the largest scale the window allows)
--pan=VX,VZ / --set=key:value,...                     drift the camera (shimmer tests) / override single settings
                                                      (--set=ui_theme:night for a theme: brass, night, thermal, arctic, dusk)
--scenario=guns                                       every machine-gun emplacement and trench bay, crewed, with targets
--scenario=works --static                             every defensive work both sides can build, finished, in two rows (model checks;
                                                      frame them with --focus/--zoom/--pitch, see the layout in mapgen.gd)
--scenario=cache                                      an ammo cache filling an empty-handed squad, then blown up (cache_draw,
                                                      cache_cook_off); a Rebel cell half under a camouflage net, half in the open
FL_DEBUG_WORKS=1 (env)                                with --scenario=cache: who's under the net and seen, who's filled up
--scenario=flares                                     a night attack on a line of walls: the commander puts star shells up
                                                      over it (ai_illum, flare_burst, seen_by_flare); played at night unless
                                                      --mood says otherwise (--mood works for any test run and test-port load)
FL_DEBUG_FLARES=1 (env)                               print each illumination flare as it bursts: where, when, how long
                                                      (with a window: where the ground 0-200 m from it is on screen, to measure)
FL_DEBUG_FLARE_AT=X,Z,T (env)                         a flare bursts over (X, Z) at battle time T (renders); FL_DEBUG_FLARES_HIDE=1
                                                      the same battle with no flare drawn (before/after pairs)
--scenario=roster                                     every vehicle both sides can field, facing off across the map
--scenario=modern_armour                              the US and Russian Armies' new tanks, carriers and armoured cars meet across open ground
--scenario=aps                                        a Slammer UP and an Angara shot at with rockets and missiles: singles are shot
                                                      down, a volley, the Angara's rear and roof and an empty tray get through,
                                                      and an ammo truck reloads the Slammer (aps_intercept, aps_leak_*)
--scenario=firemission                                fire missions aimed through the player's own controls: a mortar pit's linear
                                                      sheaf on a trench, a howitzer converged on a bunker, the 155s open over a field
                                                      (fm_splash, fm_complete; headless, the same missions as orders)
--scenario=cram                                       a Praetorian and a Kashtan under mortars, 155s, a rocket barrage and a rocket
                                                      truck's ripples (cram_intercept, cram_leak), then an ammo truck
--scenario=sling                                      a Mohawk carries a Humvee and a Taru a BTR on their slings
--scenario=fastrope                                   helicopters fast-rope their sections: a Ghost Hawk into a walled yard, an Orca
                                                      sent by the Rebel commander short of a hut, a Hummingbird shot down mid-rope
                                                      (fast_rope_start, fast_roped, fast_rope_fell, ai_fast_rope)
FL_DEBUG_ROPE=1 (env)                                 every 4 s of that scenario: where the helicopters are, their phase, who is aboard and on the ropes
                                                      (and on a client, each time a helicopter's ropes go out or come in)
--scenario=mounted                                    two halted IFVs drop only some of their men (Vehicle.dismount's n and squad)
--scenario=convoy                                     a column of four drives down a dirt road: its dust trail by day, headlights in the air at night
--scenario=naval                                      boats on the sea: an RHIB lands a squad under a patrol ship's guns, Rebel boats come out to fight
--scenario=fleet                                      warships: torpedo boats, cruisers and a battleship fight a torpedo action and shell a Rebel cell on the beach
--scenario=navy                                       the AI's navies alone: each side a dock, full FOBs and the sea branch researched
--scenario=bridges                                    every kind of bridge over one river: a squad crosses by a footbridge, a humvee and a tank go round by road bridges
--scenario=bridge_down                                a bridge bombed into the river (and the humvee on it), engineers mend it, a field bridge thrown across
--scenario=bridge_blow                                engineers lay charges on a bridge, pull back up the road and blow it
--scenario=bridge_seize                               engineers rush a bridge the enemy has rigged and cut the charges away
--scenario=stone_ford                                 a humvee wades a ford, engineers pave it with stone, and it drives back over far quicker
--scenario=bridge_ai                                  the AI commander rigs a bridge, fires it as a Rebel cell comes at it, then mends it
--scenario=bridge_cross                               the AI commander, its attack cut by a river with no bridge, throws a field bridge across
FL_DEBUG_BOAT=1 (env)                                 every 2 s, each boat under way: where, heading, speed, how far down its route; and each grounding
FL_DEBUG_PILOT=1 (env)                                every 2 s on a pilot's own computer: where its vehicle is, the ticks the host hasn't answered yet,
                                                      how often the host put it somewhere else and the furthest (0 on open ground)
                                                      (for a commander on foot: where he is, his height, his canopy, his hands; on the host, each drop asked for)
FL_DEBUG_SIGHT=east|west[,FIELD] (env)                 an armoured or anti-aircraft vehicle's instruments in that side's pattern whatever its own
                                                      side, through the sight's field 0, 1 or 2 (renders of both graticules from one scenario)
FL_DEBUG_PILOT_SIGHT=ring|reflex|station|telescope (env)  a car's Sight view shows that sight whatever she carries (to look at the
                                                      rebels' sights from a Coalition vehicle: --play is the Coalition unless --team=1)
--scenario=tactics                                    a rifle squad and an MG team sent 120 m up to hold a hamlet with the
                                                      enemy about: they bound there by teams and clear the houses
--scenario=breach                                     a fighter cell holed up in a house; two rifle squads and a gun team clear it
--scenario=church                                     the parish church held by a fighter cell; two squads clear it by its west door and south porch
--scenario=towers                                     a church tower, clock tower, water tower and radar mast; a squad sent up the clock tower sees a cell beyond the hedges
--scenario=hidden                                     men and a tank behind houses and in a wood, a Rebel cell in sight past a
                                                      third house, all holding fire: the stage for the hidden-unit shapes
--scenario=storeys                                    a house on two floors with a wing; a charge blows in a front wall
                                                      and the floor above comes down with its roof (storey_fell)
--scenario=gdrill                                     grenade drill: frags with all sorts of fuses land among a squad round its wounded
--scenario=town                                       a rifle squad takes a village's supply dump, its lorry runs the stock to
                                                      FOB Alpha, then a Rebel cell comes to take it back (town_captured,
                                                      town_truck_delivered in the counters; --debug-trucks lists each town)
--scenario=fire                                       a wood, a hedgerow, crates, cars, a watchtower and a house, some of it alight
                                                      from the start, a fighter cell dug in among it (fire spread, burns, fleeing)
--scenario=burn                                       fire and destruction on cue (dusk): a tank knocked out with its magazine whole
                                                      cooks off, a technical spills burning fuel, a burning roof throws brands at the
                                                      house downwind, a house wall comes down in its dust (wreck_cook_off, firebrand,
                                                      fuel_spill_fire, collapse_dust)
--scenario=shelling                                   a minute's barrage (220 shells and a napalm drop) on a meadow, to see the
                                                      ground it leaves: earth turned over, holes running together, soot (shell_landed)
--scenario=strikes                                    a tank hit again and again, shells bursting overhead, a hulk brewing up and a
                                                      house losing its walls, on cue, to look at (shot_impact, collapse_dust)
--scenario=smoke                                      every kind of smoke and dust side by side, on cue, to look at: a grenade's, a
                                                      mortar bomb's and a heavy shell's bursts, a burning roof, a house's end wall
                                                      coming down, a technical brewing up and a smoke grenade's screen
FL_DEBUG_FIRE=1 (env)                                 print who the fires burn, and (on a client) what it hears catching or going out
--scenario=nuke                                       a tactical nuclear strike on three Rebel cells: they run from the warning, the burst catches them, fallout lingers
--scenario=paradrop                                   a Blackfish drops an Airborne Section on a field (a Rebel cell comes for them); a Xi'an
                                                      is shot down over a Cheetah with its men aboard (para_jumped, para_landed, para_plane_down,
                                                      para_lost); FL_DEBUG_PARA=1 prints each hit on a transport and each landing
--scenario=airdef                                     air defence: a Rhea and two Igla teams under a Blackfoot and an AC-130, a Defender and an AA team under a Kajman and a Xi'an, an AA team alone under an Orca
FL_DEBUG_AA=1 (env)                                   every anti-aircraft missile launch, flare decoy and warhead hit as it happens
--scenario=recon                                      a manned watchtower, a recon pass over Rebel cells, a Rebel spotter plane and drone over the Coalition
FL_DEBUG_VISION=1 (env)                               every 2 s, what each side has eyes on (eyes, aircraft, recon photos, manned towers, enemies seen, intel)
--mission=bridgehead|beachhead|skyhook|ambush|kingpin  play a mission; on its own it plays itself (the autopilot: each mission's drive())
--mission=tutorial                                    First Command, on its own small map (tutorial_mission.gd). With --play alone it
                                                      waits at step one; the test port's "tut" order ({did: pan|turn|zoom|select})
                                                      reports what a player's screen would
FL_DEBUG_TUTORIAL_OFFER=1 (env)                       the menu offers the tutorial as on a first launch (renders: --menu-shot)
--mission=KEY --play [--autoplay]                     command the mission's force yourself (--autoplay: the autopilot still gives orders)
--mission=KEY --seed=N                                the mission on another map (checks it still places itself sensibly)
--host --mission=KEY --players=2                      a co-op mission lobby that starts when the second player joins
--coop-demo[=N]                                       N made-up co-commanders on your side (host only: each gets a real
                                                      squad), looking about near you, lining up trenches, fire missions and
                                                      assaults, pinging and sketching (co-commander interface shots)
  --coop-watch[=I]                                    watch the Ith one's view live
--bot-presence                                        (a client, headless) this game's presence is made up the same way and
                                                      really sent, with its pings and sketches; COOP {...} at --quit-after
                                                      shows what each game sent and took in
--cursor=X,Y --ping-wheel                             hold the ping wheel open by the faked cursor (screenshots)
FL_DEBUG_COOP=1 (env)                                 the co-commander layer's cost by part, in the performance overlay
FL_DEBUG_NET_WATCH=1 (env)                            print the line to the host once a second (ping, loss, the host's speed, gaps, silence)
FL_NET_HUSH=A,B (env)                                 (a client) take nothing from the host from A s into the battle until B, to see the not-responding notice
FL_DEBUG_MISSION=1 (env)                              print the map's features (bridges, villages, harbour) and the mission's setup
--model-sheet=KEYS|FAMILY --sheet-dir=DIR [--side=1] [--sheet-yaw=R]   turntable shots of models (nato, csat, usarmy, russia, indep, civ, heli, plane, boat, all)
--soldier-sheet=PATH [--sheet-team=0|1] [--sheet-view=front|back|rts] [--sheet-pose=idle|shoot|run|mix]
                                                      every kind of soldier lined up in daylight, saved as PATH
  [--sheet-unit=TYPE --sheet-seed=N | --sheet-seeds=N] [--sheet-stats]   one man turned four ways (or N men of
                                                      a type) close up; triangles, instances and build time per man
--manual=model,KEY,SIDE                               a bare model in the Field Manual
--curtain                                             show the title / loading screens in an automated run
--intro-at=SECONDS                                    (with --curtain) hold the title at that moment of its animation
--menu-clock=SECONDS                                  start the menu's map that far into its drift and colours
--menu-cursor=X,Y                                     hold the cursor there, the map leaning after it (fractions of the screen)
--menu-op=0|1|-1                                      open the New Operation panel on that side
--menu-missions[=KEY]                                 open the Missions panel (on that mission)
--startup-trace                                       print the first frames' timings
--test-fire[=ground]                                  every armed man, gunner and vehicle fires ahead (muzzle tests);
                                                      =ground puts the men's rounds into the ground 25 m out (impacts);
                                                      --test-fire-every=0.3 fires that often (default 0.09 s)
--dump-structs                                        list every built structure when --quit-after fires
FL_DEBUG_TOWNS=1 (env)                                print each town and village: name, dump and the ground that takes it
FL_DEBUG_NO_LOD=1 (env)                               merged meshes without their levels of detail (Mats.LOD_LADDER), to compare
FL_DEBUG_ECON=1 (env)                                 print every supply truck HQ sends (its road's length, its load) and every load delivered
FL_DEBUG_HPA=1 (env)                                  benchmark hierarchical vs flat paths at start-up
FL_DEBUG_EASTING=crest|dusk (env)                     73 Easting (`--mission=easting`) from just short of its crest, or from its last
                                                      film with the field burning, to look at either without playing up to it
FL_DEBUG_LOAD=1 (env)                                 print how long each stage of laying out a battle took (`LOAD <stage> <ms>`,
                                                      the loading screen's stages): where a slow load spends its time. In a
                                                      player's own game (`LOAD view:`), what each step of building the battle
                                                      it was sent cost, over how many frames, when it was all built, and
                                                      how long the ground's light took to bake
FL_DEBUG_DECOR=1 (env)                                print the street-furniture chunk and mesh counts
FL_DEBUG_MODELS=1 (env)                               print each parked car's and wreck's model as it's made (built, copied from
                                                      one with its look, or queued to build piecewise) and each frame's piece
FL_DEBUG_CINE=1 (env)                                 say once that the cinematic lighting passes run, and which (windowed);
                                                      every 5 s, how many heat sources the heat haze has in view
FL_DEBUG_CINE_VIEW=N (env)                            show one cinematic buffer instead of the scene: 1 sun shafts, 2 lens flare
                                                      and glare, 3 local exposure (red lifted, blue tamed), 4 the bright pass,
                                                      5 the heat haze (blue the hot air, red and green how far it bends),
                                                      6 the motion blur's per-pixel blur (px / 16), 7 its velocity check
                                                      (red: the engine's velocity less the camera's reprojection, ~0 on
                                                      still ground while the camera pans)
FL_DEBUG_WILDLIFE=1 (env)                             every 5 s: the wildlife's cost, how many of each are drawn, what took
                                                      fright at what, and where one of each is (the first time, the water too)
FL_WILDLIFE_FOLLOW=KIND (env)                         the camera keeps on one animal (birds, ducks, soarer, bat, rat, hare, fish,
                                                      dolphins, dead, heron, cranes, eagle, nest: a bald eagle sitting on its
                                                      nest), for a close look with --zoom / --pitch (windowed only)
FL_NEST_FLUSH=SECONDS (env)                           every bald eagle sitting on its nest is put up that long into the battle
                                                      (with FOLLOW=nest they sit tight till then, whatever comes near)
--menu-shot=menu.png --shot-at=6                      screenshot of the main menu (with --curtain --intro-at=0 at
                                                      1920x1080 it is the boot splash: save it as assets/splash.png
                                                      whenever the title or the map changes)
--sound-dump=DIR                                      every sound as a WAV in DIR, then quit
                                                      (works --headless)
FL_SYNTH_SOUNDS=1 (env)                               every effect synthesised instead of its recording (assets/audio/sfx),
                                                      to compare the two
--insignia-dump=web                                   every insignia as web/public/insignia/<id>.svg, and the catalog the
                                                      website reads as web/src/lib/insignia.json, then quit (--headless)
--insignia-sheet=PATH [--px=96] [--only=r01,u07]      the whole collection of insignia (or those) on one image, then quit
FL_DEBUG_MUSIC=1 (env)                                print the music's cue, battle heat, mood and piece every 5 s
```

To hear (or measure) the mix as a player does, record it: Godot's movie writer saves the game's audio with
the video, e.g. `godot --path . --write-movie out.avi --resolution 320x180 --quit-after 3600 -- --mission=bridgehead`
(an MJPEG AVI with PCM sound; it runs at a fixed 60 fps, and the music keeps time with it).

Example:
`godot --headless --fixed-fps 30 --path . -- --aivai --seed=3 --quit-after=600 --stats=120`

### The test port

`--test-port=N` lets a test drive the game from outside: it listens on 127.0.0.1 (only, and only when asked;
exported builds leave it out), one JSON object per line each way. Game time moves only when the test steps it,
so the game must run with `--fixed-fps 30`; between commands it holds still. `--test-port=0` takes any free port
and prints `TESTPORT listening 127.0.0.1:PORT`. The game quits when the test hangs up. A test-port game has no
main menu (nothing a test drives needs it, and leaving it out saves a second or so of every start).

The tests live in `tests/` (Node, no dependencies), and come in three kinds, from the cheapest up. Pick the
cheapest that can show what you're checking:

| kind | where | what it costs | for |
| --- | --- | --- | --- |
| unit test | `tests/unit/*.gd` | milliseconds: hundreds of them run in one Godot | logic on its own classes: a `World` with no map, an `HNav` on a small grid, a flight model, a builder |
| scene | a row in `tests/scenes-*.test.mjs` | a Godot of its own | what needs a loaded scenario, rendering, a server process or the real `main.gd` |
| test-port test | `tests/*.test.mjs` | a game per file, a load per test | orders given as a commander would, and what the battle does with them |

Run them all with `npm test` in `tests/`, with `GODOT` set to your Godot executable (`FL_TEST_VERBOSE=1` echoes
the games' output). On Windows or Linux, build the native extension first, as CI does (`python tools/build_native.py --checks`,
which also checks the library's every call to the engine, then `--import`): without it the game runs its GDScript fallbacks where it still has them, which keep the rules
but can tip a close fight the other way, so a scenario's counters can fall short of what CI saw. The first game each
file starts warns when it isn't loaded. CI runs everything in `tests/` and nothing else, split four ways by
`tests/run.mjs`: shards of about equal length, by how long each file took last time (`tests/timings.json`), each
starting its longest file first (`node run.mjs --shard=1/4` runs one quarter, `node run.mjs --plan=4` shows the split). A file
that runs past four times its usual time (or five minutes) is taken to have hung: it's stopped, games and all, and
its output so far printed under `TIMED OUT`, so the log names it; every two minutes a line says what's still running.
When a file grows by a lot, or new ones arrive (each counted as a middling one until then), refresh the times from CI's
own runs: `python3 .github/scripts/test_times.py` writes each file's median over the last passing runs on `main` (it needs
`gh`, signed in). The times decide how long CI takes: with stale ones, one shard runs long after the others are done.

Programs command sides of an ordinary battle through the game's bot API ([AI_BENCHMARK.md](AI_BENCHMARK.md)):
`--aivai --bot-api=0 --bot-sides=0,1` opens a local socket (`BOTAPI listening 127.0.0.1:PORT`) on a battle that
runs at its own pace, and the sides listed get no AI commander (`scripts/game/bots/bot_api.gd`, serving
`bot_view.gd`). The test port has the same view for tests that step time: `load {battle: true, bot_sides: [0, 1],
names}`, then `observe {team}` (that side's fogged view), `act {team, orders}` (its orders, checked, with a result
for each), `rules {team}`, `spot {team, kind, near}` and `score`. The runner and the MCP server are in
`tools/arena/`. `--record-orders=FILE` keeps such a battle as its set-up and every input, tick by tick (as every
battle a host records is kept: `BattleOrders`), and `--play-orders=FILE` plays it again exactly from them
(`scripts/game/core/order_feed.gd`; `--check-replay=FOLDER` compares it with a recording at every checkpoint;
`--watch=FILE` watches it as the menu's Replays does): "Replays from orders" in [REPLAYS.md](REPLAYS.md).
Anything new that reaches the battle from outside it (a player's input that isn't an order) must be logged where it
comes in (`World.log_input`) and given again in `OrderFeed._give`, or replays of battles that use it diverge.

#### Unit tests

A file in `tests/unit/` extends `UnitTest` (`scripts/test/unit_test.gd`), and each method named `test_*` is a test:

```gdscript
extends UnitTest

func test_despawn_leaves_the_index() -> void:
	var w := World.new()
	...
	check(not floor in w.structures_near(Vector3.ZERO, 20.0), "despawn removes it")
	eq(w.structures.size(), 0, "structures left")
	near(hit.position, Vector3(4, 0, 2), 0.01, "where the round struck")
	w.free()
```

`scripts/test/unit_runner.tscn` runs them many to a Godot, each on a fresh instance of its file added to the
tree, so a test may add children and await frames. A test fails on any error while it runs: a failed `check`, `eq` or
`near` (which name the test's own line, and carry on, so one run reports every check that failed), a failed `assert`,
a `push_error`, or a script error. After each test the runner frees what it left at the root, resets
`Engine.time_scale`, and puts back every global class's small static settings it changed (`MapDims`, `Nav.N`,
`HNav.C`...), so tests don't see each other. `tests/unit.test.mjs` reports each as a test of its own. It runs
half the files, and `tests/unit-half.test.mjs` the other half in a Godot beside it (`HALVES` in `tests/lib/unit.mjs` deals
them out by name). The slow few (`SLOW`: every vehicle's materials, every gun's crew...) run in a third,
`tests/unit-slow.test.mjs`; a file that grows slow joins them. All three run with the renderer on the main thread (`--render-thread safe`): headless, Godot's stand-in renderer keeps its
meshes in lists that two threads can't share, and with a render thread a test now and then lost a mesh or crashed.
That turns building in slices off, so the files that check it (`SLICED`) run in a fourth Godot with the render thread
on, `tests/unit-sliced.test.mjs`:

```
cd tests && node --test unit.test.mjs unit-half.test.mjs unit-slow.test.mjs unit-sliced.test.mjs   # all of them
FL_UNIT=hnav,landform node --test unit.test.mjs         # the files named (slow or not; SLICED: unit-sliced.test.mjs)
FL_UNIT_GREP=corridor node --test unit.test.mjs         # the tests whose names have that in them
godot --headless --path . res://scripts/test/unit_runner.tscn -- --only=landform --grep=crater   # (straight)
```

#### Scenes

A check that needs a Godot of its own but gives no orders (a scene that loads a scenario, renders, or runs a server
process, and checks itself) is a row in a table: `tests/scenes-vehicles.test.mjs`, `scenes-units`, `scenes-world` or
`scenes-engine`. A row is a title, the scene, and the line it prints when every check held; `tests/lib/scene.mjs` runs
it and fails it on a non-zero exit code, any `SCRIPT ERROR`, `SHADER ERROR`, `Parse Error` or `Assertion failed`, a
missing pass line, or a run that doesn't end by itself:

```js
scene("a tank stops its hull at a parapet", "fixtures/tracked-building-contact.tscn", /TRACKED_CONTACT passed/,
  { engine: ["--fixed-fps", "30", "--quit-after", "900"], args: ["--scenario=trenches", "--seed=3", "--static"] });
scene("a mission plays itself", "--", /^FINAL/m, { engine: ["--fixed-fps", "30"], args: ["--mission=skyhook"] });
```

`node --test --test-name-pattern="tracked" scenes-vehicles.test.mjs` runs one row.

#### Test-port tests

A test that gives orders drives a game through the test port:

```js
const game = sharedGame({ arena: 512 });  // one game for the file: started before its tests, closed (exit code 0) after

test("an assault on the yard is planned and carried", async () => {
  await game.load({ scenario: "attack", seed: 3, static: true });
  const { squads } = await game.query("squads", { team: 0 });
  await game.order(0, "assault", { squads: squads.map((s) => s.id), pos: v3(-2, -42) });
  await game.step(60);
  assert.ok((await game.stats()).counters.plan_assault >= 1);
});
```

What a test pays for before it plays a second: starting a game takes several seconds (the engine compiles every
script first), and every `load` builds a battle from nothing: a few seconds on the full map, most of it the
hierarchical nav (`HNav.build_all`), and 10-20 s for a whole battle or mission map. So a file starts one game
(`sharedGame()`) and loads it afresh for each of its tests; a seed replays the same in any game, so the tests still
don't depend on each other.

**Arenas.** A scenario is a set piece in the middle of the map, so it doesn't need the full 1024 m: `map_size: 256` or
`512` in a scenario's load (`--map-size=512` on the command line) lays it out on an arena that small, which loads in a
few hundred milliseconds. Only a scenario can be an arena (`MapDims.ARENAS`); a battle or mission always gets a full
map. `sharedGame({ arena: 512 })` (or `Game.start`'s) loads every scenario of the file on one unless the load says
`map_size: 1024`, and the scenario tables use one for every row but those marked `arena: false`. A fight that's close
can go another way on an arena (the ground under it differs): a test whose outcome changes loads the full map, with a
note why. `FL_NO_ARENA=1` loads full maps throughout, to see that a test holds on both.

A test that needs games of its own (one that ends in a script error, two that must agree) gets them from
`Game.startMany(n)`, which starts them together so their start-ups overlap. A check that fails throws before a test's
own `close()`, and a game left running would keep `node --test` waiting for ever, so `game.mjs` adds an `after` hook to
each file that closes whatever games its tests left running; a test can close one sooner with
`t.after(() => game.close())`. `node --test` runs the files side by side, and tests inside a
`describe(..., { concurrency: true })` run side by side too (determinism.test.mjs: the full-map battle, the longest
test, runs alongside everything else).

| command | fields | answers |
| --- | --- | --- |
| `hello` | | `version`, `net` (NET_VERSION), `tps`, `headless`, `native` (the native extension is loaded) |
| `load` | one of `scenario`, `mission`, `battle: true` (AI vs AI), `skirmish: true` (Play vs AI: you, with `play`, against the AI commander); `seed`, `play`, `ai_allies` (with `play`: an AI commander on your side too), `autoplay`, `static`, `verbose`, `map_size` (a scenario: 256 or 512 for an arena) | `t` (0), `seed`, and how many `soldiers`, `vehicles`, `structures`, `squads`; a fresh battle each time |
| `step` | `seconds`, or `ticks` | `t`, `ticks` run, `winner` (-1 while it goes on) |
| `order` | `team` (0 or 1: that side's AI, which owns a scenario's squads too) or `peer` (1: you, loaded with `play`); `t` and the order's fields as `World.execute_cmd` takes them, positions as `{"v3": [x, z]}` | `squads`, `vehicles`: how many of those listed the order reached |
| `query` | `what`: `world`, `squads`, `soldiers`, `vehicles`, `structures`, `decor`, `adviser` (Play vs AI's adviser: its suggestions, its word and how often it has said each); `team`, `kind`, `ids` | the list (positions as `[x, z]`; a vehicle's `yaw`, `speed` along its heading and `vel` over the ground too; a soldier's `yaw`, `height` over the ground, `mag`, `reserve` and `frags`, whether he's in the air under a parachute, `chute`, and `ctl`, the peer whose hands he's in); structures leave out trees and floors unless asked for by `kind`, and carry their `variant` and `size`; `world` also lists the `key_points` (the town, the villages, the woods: `kind` and `pos`); `decor` is the drawn scenery (lamps, zebras, lane lines, parking bays: `kind`, `pos`, `yaw`) |
| `ping` | `peer` (1: you), `kind` (`attack`, `defend`, `help`...), `pos` | a co-commander's ping as the host receives it (an AI ally answers some) |
| `hurt` | `entity` (a soldier's, a vehicle's or a structure's id), `amount` (everything it has, unless given) | damage done outright, for what no order arranges on cue: `hp` left |
| `stats` | | `counters` (every `world.stat`), `report` (the after-action summary) |
| `hash` | | `hash`: a fingerprint of the whole simulation; two runs from one seed agree on it tick for tick |
| `errors` | | `count` and the `recent` script errors |
| `console` | `line` | `out`: what typing that line into the console printed, a line a string (`game.console("why")`) |
| `quit` | | the game quits with its exit code |

Every reply has `ok` (with `error` when false) and `errors`, the script errors counted so far.

### Scenario expectations

Every scenario has an expectation: what it's there to show, which must still happen when it runs with its seed, so a
behaviour that quietly stops happening fails the tests. They're tables in `tests/scenarios-*.test.mjs` (infantry,
armour, air and sea, the ground and what's built on it); each file plays its rows one after another in one game, and
`tests/lib/expect.mjs` runs them. A row names the scenario, a seed, how long to run it and what must be true by then:

```js
{
  scenario: "breach",
  seed: 1,
  secs: 40,
  does: "two squads and a gun team breach the house and clear the fighter cell out of it",
  check: async (f) => {
    f.atLeast("room_entry", 1, "they went in room by room");
    const cell = await f.soldiers({ team: 1 });
    assert.equal(cell.filter(fighting).length, 0, "nobody in the house is still fighting");
  },
},
```

`f` holds the behaviour counters at the end (`f.n(key)`, `f.atLeast(key, n, why)`, `f.never(key, why)`, `f.sum(/re/)`)
and asks the test port's queries (`f.soldiers`, `f.vehicles`, `f.squads`, `f.structures`, with `{ team, kind, ids }`).
For what leaves no counter behind, `begin(f)` looks at the field before time moves and `during(f, t)` every `every`
seconds on the way. A script error during a row fails it; `load` adds load fields (`{ static: true }`). Each row
plays on a 512 m arena (see "Arenas" above); `arena: false` puts one on the full map, with a note why.

To add a scenario, or change what one does: run it with a few seeds (`--scenario=X --seed=N --stats=20`, or
`game.stats()` and queries from a scratch script) and look at what happens. Then write down what it's for, the behaviour
that must happen with room to spare rather than that run's numbers, on a seed where it does. Something that only
happens with some seeds is fine to test on one of those. Something broken gets its row (or a subtest, `t.test(...)`)
marked `todo: "why"`: it still runs, and starts passing once it's fixed, but doesn't fail the suite meanwhile.

`tests/missions.test.mjs` plays each mission to its end on its autopilot and expects it accomplished (`winner` is the
mission's side). Each is a few minutes of battle on the full map, so they only run with `FL_TEST_LONG=1` (CI leaves them
out): `cd tests && FL_TEST_LONG=1 node --test missions.test.mjs`. They play side by side, `FL_TEST_JOBS` at a time
(default half the cores).

### Host / client

Two processes on one machine. Start the host, then the client a few seconds later (the host spends several seconds laying out the 1 km map):

```
godot --headless --path . -- --host --team=0 --players=2 --ai-allies --stats=100 --quit-after=200 --port=7935
godot --headless --path . -- --join=127.0.0.1 --team=1 --quit-after=200 --port=7935
```

The client prints a `CLIENT entities=...` summary when it quits. Check both outputs for `SCRIPT ERROR`. A client's
`--quit-after` counts from when the host's world has reached it and been built (`World.loaded`): the host answers
only once it has laid out the map and, with a window, drawn its first frame, which takes a minute or more off-screen.
`waited=` in the summary is how long the client took to get there (-1: nothing came, and it gave up 5 minutes past
`--quit-after`). A client whose host quits first (the host's `--quit-after` counts from the battle's start, so it
usually does) prints the summary then, ending `host_left=1`, and quits. With `FL_DEBUG_NET=1` the host prints what it sent a joiner (`JOIN sent peer ... entities in N kB`)
and the client when its world was laid out, built and covered (`JOIN loaded ...`).

The host's lobby takes `--battle-name=NAME`, `--coop` (everyone on `--team`'s side), `--max-players=N` and
`--password=PW`; a joiner gives `--password=PW`, and `--ready` / `--say=TEXT` press Ready and chat once it's in the
lobby. With `--players=N`, `--press-start` has the host press Start as the lobby's button does: anyone not ready gets
the 25-second countdown (`tests/lobby-ready.test.mjs` checks it over ENet with a host and two players). With `--players=N` the host shows its lobby while it waits, so a windowed host can be screenshotted there. On
a busy machine a host can take ten seconds or more to start listening: start the clients once its port is bound
(`netstat -ano -p UDP`), or ENet gives up connecting first. `FL_DEBUG_NET=1` prints each side of the lobby handshake
(connecting, registering, a password asked for, turned away, the battle starting).

Rejoining: `--drop-at=S` makes a client leave the battle S seconds in (as Leave Battle does) and press Rejoin
`--rejoin-after` seconds later (default 5). Put the client alone on the other side to see the AI stand in and step
down. The host's `--stats` shows the force's owner change (`own=`) and the counters `rejoined`, `rejoin_returned`
(squads and vehicles handed back) and `rejoin_ai_stood_down`; the client's summary ends `team=... mine=N`, the men
and vehicles it commands. `--no-drop-in` closes the battle to newcomers (a returning player still gets in):

```
godot --headless --path . -- --host --team=0 --players=2 --verbose --stats=15 --quit-after=110 --port=7936
godot --headless --path . -- --join=127.0.0.1 --team=1 --drop-at=20 --rejoin-after=5 --quit-after=30 --port=7936
```

A crash and restart: test runs leave the player's `user://rejoin.cfg` alone, so give the client its own with
`--rejoin-file=PATH`, kill it mid-battle, then start another with `--rejoin --rejoin-file=PATH`. The host still holds
the dead link (ENet takes 45-90 s to notice) and lets it go when the new one registers.

Co-commanders: bot clients make up their presence, pings and sketches and really send them. Start the one on
the other side first, so its team request lands before the game starts:

```
godot --headless --path . -- --host --team=0 --players=4 --quit-after=60 --port=7975
godot --headless --path . -- --join=127.0.0.1 --team=1 --bot-presence --quit-after=55 --port=7975
godot --headless --path . -- --join=127.0.0.1 --team=0 --bot-presence --quit-after=55 --port=7975
godot --headless --path . -- --join=127.0.0.1 --team=0 --bot-presence --quit-after=55 --port=7975
```

Each client prints `COOP {"sent": ..., "taken": ..., "pings_in": ...}` when it quits: the two on team 0 take
each other's presence and pings, the one on team 1 takes nothing of theirs. To see it drawn, make one of the
team 0 clients a normal (windowed) game, or run `--coop-demo` on its own.

### Matchmaker

The matchmaker (`matchmaker/`, see its README) is a small Node service with its own tests, lint (oxlint) and
formatting (Prettier); `.github/workflows/matchmaker.yml` runs them whenever it changes:

```
cd matchmaker && npm test
cd matchmaker && npm install && npm run lint && npm run format:check
```

Without `npm install` the tests run as the service does, with no dependencies; the database's migrations
(`supabase/migrations/`) are then skipped, and after it they run on PGlite too. A change to the database is a new
migration (`supabase migration new <name>`, from `matchmaker/`); the README's "The database" has the rules, and how
the Database workflow applies new ones to the live project (as they merge, and before every release).

To try the game against it, run one locally (`AUTH_BACKEND=memory` adds throwaway accounts) and point both games at
it with `--matchmaker=URL`. The host lists its battle with `--list`; the second game presses Find Match:

```
cd matchmaker && AUTH_BACKEND=memory PORT=8787 npm start
godot --headless --path . -- --host --list --players=2 --quit-after=60 --port=7941 --matchmaker=http://127.0.0.1:8787
godot --headless --path . -- --find-match --team=1 --quit-after=60 --port=7942 --matchmaker=http://127.0.0.1:8787
```

Set `FL_DEBUG_ONLINE=1` to print what STUN saw, who the host punches towards, and how the joiner connects (`via lan`,
`punch` or `direct`). On one machine both games share a public address, so the joiner takes the LAN path; to
exercise the hole-punching path, give the joiner the matchmaker's LAN address instead of `127.0.0.1` (it then only
connects if your router loops traffic back in, "hairpinning", which many don't). `--no-stun` skips STUN for offline
runs, `--login=EMAIL:PASSWORD` (plus `--signup=CALLSIGN` to create the account) signs in first, `--account=PATH`
keeps that sign-in out of your real one, and `--menu-panel=browse|host|account|record|rename|settings|insignia` opens those panels (`rename`: the account page with its callsign rename open, `--rename-text=NAME` as if typed into it)
for screenshots (`--host-mode=coop|versus|mission` for the host setup, `--browse-pick=TEXT` to choose a battle in the
browser, `--open-battle` to open the newest battle on the service record). `--host --list` also beacons on the LAN
(UDP 7787), so a second copy's server browser lists it even with a dead `--matchmaker`. Test runs keep no service
record and earn no rank; `--record-battles` turns both on (with `--pending=PATH` for the battles waiting to go up, out of your real ones):

```
godot --headless --path . -- --scenario=attack --play --end-at=40 --quit-after=55 --record-battles --no-stun \
  --matchmaker=http://127.0.0.1:8787 --login=me@test.dev:password1 --signup=Me --account=/tmp/a.cfg --pending=/tmp/p.json
```
Without `--matchmaker` the game uses the live service on Railway.

Ranks: a battle a signed-in player fights in counts once it's under way (so not `--scenario` setups, nor watching,
nor a test run without `--record-battles`). With `--quit-on-win` the game waits for the matchmaker's answer and prints
`BATTLE {"gained": ...} rank=... xp=...`; `FL_DEBUG_ONLINE=1` also prints the battle clock starting and stopping. XP is
timed on the matchmaker's clock, so a battle has to run two real minutes to earn any (a `--timescale` run counts the
real time, not the game's):

```
godot --headless --path . -- --mission=bridgehead --play --autoplay --quit-on-win --record-battles --port=7943 --no-stun \
  --matchmaker=http://127.0.0.1:8787 --account=user://test_account.cfg --login=a@example.test:password1 --signup=Tester
```

After changing the insignia (`scripts/ui/kit/insignia.gd` for the catalog, `insignia_art.gd` for the drawing), run
`--insignia-dump=web` and commit what it writes: the website and the matchmaker's tests read it.

### Join links

A `frontline://` link can be passed after `--`, as a browser would: `godot --path . -- frontline://join/LOBBY_ID`
(or `frontline://find-match`). Test runs (anything with a `--switch`) don't listen for links handed on by a second
copy unless given `--links`, so to test the hand-off: start a listed host, then an idle game with `--links`, then a
third copy with only the link. The third prints `LINKS handed ...` (with `FL_DEBUG_ONLINE=1`) and quits; the idle
one joins. Only exported builds register the scheme with the OS (`Links._register`), so `--platform-test` checks
how a game tells whether the links still open it (`Links.windows_claimed`, `linux_claimed`). `FL_LINKS_PORT`
moves the socket off the one a game you're playing listens on: `tests/links.test.mjs` passes links between copies
on a port of its own.

Players sign in with GitHub on the website, which signs the game in. Email and password are for testing: from
source the game shows its own email and password form, and so does the website's dev server. `--web-sign-in`
makes a run from source go through the website (`--web-sign-in=URL` for a local one, its `VITE_MATCHMAKER_URL`
the same local matchmaker as the game's `--matchmaker`), and `--no-browser` prints the address instead of opening
it. A local matchmaker with `AUTH_BACKEND=memory` stands in for GitHub: its "Sign in with GitHub" comes straight
back, signed in as `GitHub Player`, so the whole round trip runs offline. The site then opens
`frontline://sign-in/STATE/TOKEN`; without an exported build to catch it, copy the link from the dialog's **Open
Frontline** button and pass it to a second copy as above (the waiting game needs `--links`). A link with any
state but the one the game made is refused.

### Website

`web/` is the website (React, Vite, Tailwind, shadcn/ui, React Router; see its README for its pages):
`npm install && npm run dev`, with `VITE_MATCHMAKER_URL` pointing at a local matchmaker if you like (with
`AUTH_BACKEND=memory` you can make throwaway accounts on the dev server to try the account pages). `npm run storybook`
shows every component and page on its own, in each of its states (loading, offline, nobody hosting, signed in...),
without the live matchmaker. `.github/workflows/web.yml` lints it, checks formatting and types, runs the unit tests, builds it, and
renders every story in headless Chromium as a test (its play function and an accessibility check).

### Builds, releases and updates

Merging a change never releases it. Releasing is one press and one merge: **Actions > Release > Run workflow** on
`main`, choosing `patch`, `minor` or `major` (and, if you like, a name; otherwise the release is named after its
headline change), then merge the pull request it opens. It ships everything merged since the last release: the version
is the newest `vX.Y.Z` tag plus that step (`.github/scripts/next-version.sh`), and the build stamps it into
`project.godot` (`application/config/version`); from source the game reads `0.0.0-dev`.

`export_presets.cfg` has a Windows and a Linux preset (one executable each, the game packed inside), a macOS one and a
Web one (see [The browser build](#the-browser-build)). The Mac build is `Frontline.app`, a folder: the program for
Apple silicon and Intel in one (`Contents/MacOS/Frontline`), the game beside it (`Contents/Resources/Frontline.pck`)
and an ad-hoc signature over both, which Godot writes from Linux and which is enough for Apple silicon to run it. It
isn't notarized (that needs a paid Apple developer account; Godot can sign and notarize from Linux through
`rcodesign`, given the certificate and an App Store Connect key), so macOS stops it the first time and the player
allows it under System Settings > Privacy & Security. Its Info.plist claims the `frontline://` scheme and explains
the local-network prompt (the LAN beacons), both through `application/additional_plist_content`. The run exports
all four from `main` as it stands and zips them, then makes the installers most players download instead (`installer/`):
`Frontline-windows-setup.exe`, a setup wizard NSIS builds on the Linux runner (`installer/windows.nsi`), which
installs for the player alone under `%LOCALAPPDATA%\Programs\Frontline` with no administrator rights, adds Start menu
and desktop shortcuts, the `frontline://` links and an entry in Settings > Apps that uninstalls it; and
`Frontline-macos.dmg`, a disk image with the app and a link to Applications to drag it onto, which a job on a macOS
runner makes with `hdiutil` (`installer/macos-dmg.sh`) and then mounts to check the app's signature. Both put the
game where it can update itself. Then
`.github/scripts/bake-release.sh` makes the release's own commit on a branch, `release/vX.Y.Z`: it files every entry
waiting in `changelog/unreleased/` under `changelog/vX.Y.Z/` (`changelog.py release`), regenerates `CHANGELOG.md` and
`web/src/changelog.json`, and writes `release.json` into `web/src/` and `matchmaker/` (`release_json.py`).
`.github/scripts/release.py` uploads the downloads as a draft release at that commit (`Frontline-windows.zip`,
`Frontline-macos.zip`, `Frontline-linux.zip`, `Frontline-web.zip`, the two installers, the changelog as its notes),
which nobody else can
see, and opens a pull request from the branch that says what the release is: its version, what it was built from, its
downloads and checksums, and the notes as they'll be published. Merge it: that runs Publish release (`.github/workflows/publish.yml`), which
checks the draft's downloads against the merged `release.json`, tags the release's commit and publishes it, then moves
the `production` branch to that commit. Railway deploys the website and the matchmaker (which is where the game hears
about updates) from `production` only, so merges to `main` reach them with the next release, never before. Running Release again
before merging rebuilds the release and updates its pull request (or replaces it, if the version changed). If Publish
release fails, the release has merged but isn't out: re-run it, or run it by hand on `main`. Opening the pull request
needs Settings > Actions > General > "Allow GitHub Actions to create and approve pull requests"; without it, the run
ends with a link to open it yourself. `python .github/scripts/changelog.py pending` lists what the next release would
ship. Pull requests that change the export setup test-export without releasing.

A release build updates itself (`scripts/autoload/updater.gd`): at start it asks the matchmaker (`GET /release`,
falling back to GitHub's API) for the latest release,
downloads the zip for its platform (`release.json`'s `assets`; the installers are under `installers`, which only the
website reads), checks it against the SHA-256 GitHub publishes, renames the running executable
aside and puts the new one in its place, then offers a restart (the old file is deleted on the next launch). On a Mac
it does the same with the whole app: the new `Frontline.app` is unpacked beside the old one, the folders are
swapped, and the restart goes through `open -n`. Where it can't (a folder it can't write to, or a Mac app run
straight from Downloads, which macOS runs from a read-only copy), the menu links to the website instead.
`--platform-test` checks the installing, both ways, on any system.

An update is a patch whenever it can be (`scripts/autoload/update_patch.gd`). Every release also publishes each
platform's zip cut into pieces, `Frontline-<platform>.manifest.json` and `Frontline-<platform>.pack`
(`tools/patch_pack.mjs`, run by the release workflow; `release.json` lists them under `patches`). The pieces are cut
where the content says (a rolling hash), so a game that grew in one place still shares everything else with the
release before. The updater reads the manifest of the release it is and of the one it wants, checks its own files
against the first (SHA-256), copies the pieces it has from disk and fetches the others out of the pack with ranged
requests, then puts them together into a zip like the release's own, checks every file against the new manifest, and
installs that as it would the download. From v2.5.0 to v2.6.0 that was 10 MB in 7 requests rather than 358 MB. Any
release with a manifest patches to any later one; nothing is built per pair of versions. It takes the whole zip
instead when the release it is has no manifest (those from before patches), its files aren't the released ones, the
patch would be nearly as big as the download, a request fails or a rebuilt file's checksum is wrong.
`FL_DEBUG_ONLINE=1` prints which it did and how much it fetched, `--update-whole` never patches, and
`node tools/patch_pack.mjs compare OLD_MANIFEST NEW_MANIFEST` says what an update between two releases fetches (the
Release run's summary shows it for the release before). `tests/update-patch.test.mjs` has the game go through whole
updates against a local stand-in for GitHub. To try an update from source without touching
Godot itself: `--game-version=0.0.1` pretends to be an old release, `--update-target=PATH` swaps a stand-in
file instead of the running executable, and `--update-api=URL` reads the release from elsewhere (a local JSON file
with a higher `tag_name`). `--menu-update=0.1.2,ready` shows the notice for screenshots (`available`, `downloading`,
`ready` or `failed`).

### The browser build

The Web preset exports the game to WebAssembly: `index.html` with the engine (`index.side.wasm`, about 36 MB, which
the small `index.wasm` loads), the battle's sums (`frontline_sim.wasm`) and the game (`index.pck`) beside it. It's the build without threads, so any static host serves it as it is, with no
cross-origin isolation headers. To try it, export it and serve the folder:

```
python tools/build_native.py --web
godot --headless --path . --export-release "Web" build/web/index.html
python -m http.server 8000 --directory build/web
```

then open `http://localhost:8000`. Exporting needs Godot's `web_dlink_nothreads_release.zip` template, and
the native extension built for the browser, as above: battles don't run without it. That needs Emscripten's `emcc`
and `rustup` (`tools/build_native.py` says which versions, and `Dockerfile.web` shows a whole build). Every release
attaches the export as `Frontline-web.zip`; the website on Railway is where it's to be played.

The website's copy is split so that its Field Manual can show one model without downloading the battlefield:
`.github/scripts/viewer_build.py` exports the game with its heavy texture folders as thumbnails and writes the real
textures, the characters and the recorded voices as packs beside it, which the page fetches when its address asks
(`?packs=`; all of them by default) and `InfantryAssets` mounts at startup. `FL_WEB_PACKS=DIR` mounts a folder of
those packs in a desktop run.
See "Battle viewer" in [web/README.md](../web/README.md).

What's different in a browser (`OS.has_feature("web")`):

- **No `RenderingDevice`.** Godot leaves it and its `RD*` classes out of the web engine, and a script that names a
  missing class doesn't compile, nor does any script that names *that* script. The compute passes and the ground cache
  need them, so the game reaches those by path, through `GpuPasses`. `tests/browser-scripts.test.mjs` fails a script
  that names one, and the Browser viewer check opens the built game in Chrome (`.github/scripts/browser_boot.mjs`).
- **Alone only.** A browser can't open a port or send the UDP that ENet and the hole punching need, so a solo battle
  runs on an `OfflineMultiplayerPeer` (still as its own host), and the menu's multiplayer entries become a link to the
  desktop downloads. Accounts and the service record work: they're plain HTTPS to the matchmaker, which allows any
  origin.
- **No updater and no `frontline://` links** (the page always serves the latest release).
- **No worker threads:** map generation blocks the page while it runs (about 20 s, as long as on the desktop).
- **Settings** a browser can't use (the screen-space effects, the upscalers, window size, VSync) are hidden.
- **Water quality starts at Medium** (High's extras cost little, but the browser is often a weaker machine); the
  water works the sun's glitter out per pixel itself, since the lighting there is per vertex.

It draws with the Compatibility renderer (OpenGL ES 3 / WebGL 2) instead of Forward+. Run the desktop build with
`--rendering-method gl_compatibility` (before the `--`) to see what the browser will. Code that draws has to keep
to what that renderer can do:

- **Per-object shader values** (`instance uniform`) share a buffer with room for 4096 there, far fewer than a town
  needs. Set them with `Mats.set_inst(node, &"param", value)`, never `set_instance_shader_parameter`, and compile a
  shader that declares them from `Mats.code(source)`: under Compatibility its instance uniforms become material
  uniforms, and a node given values gets a shared copy of its material carrying them. A later change to such a
  material goes through `Mats.set_shared`, so the copies follow it.
- **Depth reads:** OpenGL's clip-space depth runs -1..1, Vulkan's 0..1. Shaders that read `hint_depth_texture`
  define `NDC_Z` with `#if CURRENT_RENDERER == RENDERER_COMPATIBILITY` and rebuild positions with it.
- **No multiply blending:** Compatibility tonemaps each draw as it goes, so a `blend_mul` pass darkens everything
  (the fog of war lays black over instead there).
- **8 decals a mesh instance:** each instance (not each mesh resource) draws only the first 8 decals whose boxes
  overlap its own, near or far, and drops the rest. A decal on `Res.GROUND_DECAL_LAYER` joins `WebDecals.GROUP`, and
  a scorch or ember mark goes down only where `Vfx.room_for_ground_mark` finds room on every ground chunk (64 m at most) and
  road tile under it (roads are cut into those tiles in the browser). `FL_DEBUG_WEB_DECALS=1` prints every 5 s how
  many marks the renderer would drop; `FL_WEB_DECALS_OFF=1` lays every mark and draws roads whole, as before.
- **No particle trails, fog volumes or view-depth particle sorting** (the last reads every particle back from the
  GPU each frame, which stalls WebGL). `Vfx.gl` says which renderer is drawing.
- An unset `hint_default_black` texture reads alpha 1 there and 0 under Forward+: use `hint_default_transparent`
  where the alpha matters.
- **16 textures a shader**, the engine's own among them (the sky's radiance, two reflection probes, the light's
  shadow map): a scene shader that reads more than `ShaderBudget.BUDGET` (12) of its own, global ones included,
  fails to link and draws nothing, with only "texture image units count exceeds MAX_TEXTURE_IMAGE_UNITS(16)" in the
  log. Leave what a shader can do without there behind `#if CURRENT_RENDERER != RENDERER_COMPATIBILITY` (the
  ground, the roads and the surface shader do). `tests/unit/shader_budget.gd` counts the big shaders as the game
  builds them; `--sampler-audit` (with `--shot-at`) counts everything drawn in a rendered run and fails it if any is
  over.
- **A MultiMesh's vertex colours read black** there unless it has instance colours (`use_colors`): `COLOR` comes
  out multiplied by an instance colour that isn't there. Per-vertex data a shader needs goes in `UV2` instead
  (`wildlife.gd`); `INSTANCE_CUSTOM` arrives fine.

**Shader compiling is what the browser build is shaped around.** Browsers on Windows run WebGL through ANGLE on
Direct3D 11, whose compiler is slow on Godot's Compatibility shaders, and a browser compiles each one the first time
it's drawn, inside that frame. Untreated, a first battle froze the page for five minutes and Chrome killed it. So,
for the browser:

- **Lighting is per vertex** (`shading/overrides/force_vertex_shading.web` in `project.godot`): per-pixel lighting
  is what Direct3D's compiler chokes on (0.2 to 4 s a program instead of a tenth of that). From above, the battle
  looks nearly the same; the Field Manual's close-up gets extra fill and a painted floor sheen to make up for it.
  A shader's own `light()` never runs there: anything it does to the light has to be done in `fragment()` as well
  (the water works out its glitter; `CloudShadow` dims the albedo and hands the skylight back through AO, and
  Compatibility never lets AO reach direct light).
- **Particles are CPU particles** (`Vfx.part`): every GPU particle effect brings a simulation shader of its own,
  and those took up to 30 s each to compile. Effects are built as GPU particles as everywhere else and converted as
  they go into the scene; code that touches an emitter afterwards goes through `Vfx.set_emitting`, `set_ratio`,
  `restart_particles` and `pm_set` / `pm_get`, which work on either kind.
- **No light from effects** (explosion and muzzle flashes, fires): the first time a light falls on something, its
  shaders compile again with lights on.
- **The battle is built a stage at a time** (`World.build`, `MapGen.generate`): between stages `World._breathe`
  tells the loading screen and waits a frame, with the half-built world neither ticking nor drawn. Built in one go
  it held the page for about 30 s, long enough for Chrome to call it unresponsive; now no stage takes more than
  about 7 s. The battlefield then stays out of sight for a frame (`main.gd` `_reveal_next_frame`), so compiling its
  shaders (about 17 s the first time) is a wait of its own. The loading screen's field note says to choose Wait if
  the browser asks anyway. (A desktop host with a window builds a stage at a time too, its multiplayer polling
  paused meanwhile so a player who has loaded is sent the battlefield once it's all there: the loading bar moves,
  and Windows doesn't call the window Not Responding. Headless, and for a desktop `--scenario`, `_breathe` returns
  at once, so the build is one piece in one frame, as tests and dedicated hosts have it.)

With nothing cached, a first battle now starts after about a minute, then plays without long hitches; the browser
keeps the compiled shaders, so later battles wait only for the map. To see where the time goes, run the desktop
build with `--rendering-method gl_compatibility --rendering-driver opengl3_angle` (Godot's own ANGLE on Direct3D 11),
or time `WebGL2RenderingContext`'s `linkProgram` / `getProgramParameter` in the page. A battle holds about 1.5 GB of
the 2 GB the web build can have; the hierarchical pathfinding is the biggest single part (about 370 MB).

### Error reports

A release build reports its errors to the matchmaker (`scripts/autoload/errors.gd`, `matchmaker/src/errors.js`): a
custom `Logger` catches every error the engine reports, with the GDScript call stack that led to it, and sends each
distinct one (with a count) a few seconds later. A crash can't report itself, so the next launch reads the last
run's log (`user://logs/`, rotated at every start) and sends the crash from there: the signal, the GDScript calls it
died in, and the lines before it. The call stacks in a release build come from
`debug/settings/gdscript/always_track_call_stacks` in `project.godot` (a few nanoseconds a call). A release build
reports engine errors and `push_error()`; GDScript's own runtime errors (a null dereferenced, an index out of range)
are silent there, the call just returning null, so they only show in development runs and CI.

Only exported builds report (not `0.0.0-dev` ones). To try it from source, against a local matchmaker:

```
cd matchmaker && ERRORS_TOKEN=local PORT=8787 npm start
godot --headless --path . -- --scenario=attack --quit-after=20 --report-errors --matchmaker=http://127.0.0.1:8787 --test-error=1
godot --headless --path . -- --scenario=attack --report-errors --test-crash=1      # crashes; the next launch reports it
curl -H "Authorization: Bearer local" http://127.0.0.1:8787/errors
```

`--test-error=S` causes an engine error and a `push_error` S seconds after start; `--test-crash=S` crashes the game.
The matchmaker writes each new error to its log in full, then a line each time one passes another power of ten;
`GET /errors` (with `ERRORS_TOKEN` as the bearer token) is the tally since it started, most common first. On the live
service that's `railway logs --service matchmaker | grep -E "^(error|script|shader|crash) "`.

### Visibility regression checks

`scripts/test/visibility_test.tscn` checks every lighting mood across close and map-wide camera distances,
including a bound on atmospheric optical depth, and checks that transparent world symbols and solid map
symbols have distinct atlas cells. Run `godot --path . scripts/test/visibility_test.tscn` with a renderer
to also sample their actual fill opacity. The test is headless-compatible; its two pixel checks run only
with a display. Fog-of-war sight and server enemy filtering are deliberately unchanged.

### Launching for a test

`tools/launch.py` runs the game for a test with as little of the machine as that kind of test needs, and
without disturbing anyone using the computer. `python tools/launch.py PROFILE [options] -- GAME SWITCHES`:

| Profile | For | Runs |
| --- | --- | --- |
| `sim` | logic: AI, scenarios, missions, the test port, host/client | `--headless --fixed-fps 30` |
| `shot` | screenshots, interface layout, camera and key tests | hidden window, Low preset, 1280x720 |
| `look` | judging visuals | hidden window, High preset, 1600x900 |
| `web` | the browser build's look | hidden window, Compatibility renderer with per-vertex lighting (ANGLE on Windows) |
| `live` | watching it yourself | a normal window with sound |

Every profile but `live` plays no sound (`--audio-driver Dummy`; `--write-movie` still records the game's audio) and
runs below normal CPU priority for its whole run (a windowed Godot raises its own priority as it starts; the
launcher lowers it again). On Windows the hidden window lives on a desktop of its own that is never shown
(CreateDesktop): the graphics card draws it as usual, but nothing appears on screen or in the taskbar and it never
takes the focus or sees the keyboard and mouse. An off-screen `--position` can't do that (Godot pulls the window
back onto a screen and focuses it), nor can `--wid` (the window shows for a second before it's parented). Linux
uses `xvfb-run` when it's installed, macOS Godot's `--embedded` through
`tools/mac_hidden.py`, which stands in for the editor it expects; `--window minimized` is the older fallback, a
minimized, unfocusable window that `--offscreen` moves off the desktop.

`web` needs a project setting (`force_vertex_shading`) that has no command-line switch, so it runs from a shadow
of the checkout in the temp folder: its own `project.godot` and `override.cfg`, and links to everything else,
`.godot` included (nothing is copied or imported). Options: `--res`, `--preset`, `--max-fps` (60 by default on
hidden windows), `--scene`/`--script`, `--engine=ARG`, `--priority normal`, `--import`, `--timeout`, `--dry-run`.
Relative output paths after `--` are made absolute against the folder the launcher ran from. `npm test` in
`tests/` runs its games below normal priority too (`tests/lib/low-priority.mjs`; `FL_TEST_PRIORITY=normal` opts out).

### Off-screen screenshots

`--screenshot=FILE.png --shot-at=SECONDS` (with `--shots=N --shot-every=S` for a series) saves frames and quits. Frame the shot with `--focus=X,Z --zoom=M --pitch=DEG --cam-yaw=RAD`, and hide the interface with `--nohud`. `--manual=category,key,side` opens a Field Manual page. Photo mode's own
picture (supersampled, the panel left out) comes from `--photo-at=S --photo-capture --photo-quit`; it lands in the
real `user://screenshots/`, so move it out after.

The menu and the title are screenshot with `--menu-shot=FILE.png`. The boot splash is the title's first frame,
so remake it whenever the title or the map shader changes, so that the splash hands over to the title without a
jump: run at 1920x1080 with `--curtain --intro-at=0 --menu-shot=assets/splash.png` (a held frame has no grain,
which keeps the PNG small).


### Unit motion lab

`godot --path . tests/unit_motion_lab.tscn -- --no-stun` runs a fourteen-second
rifleman/tank animation and collision showcase without AI or networking. Add
`--headless` for its wall/floor physics regression, or `--screenshot=build/lab.png
--shot-at=6.25` for a rendered frame. See [UNIT_MOTION.md](UNIT_MOTION.md).

The supplied MCO FBX sample has a separate 26-second comparison scene. Follow
[tests/mocap/README.md](../tests/mocap/README.md) to extract the local assets, import,
run, and record it. Source assets remain ignored by Git.

The [skinned rifleman showcase](../tests/mocap/SKINNED.md) runs with
`tests/mocap/skinned_demo.tscn`. For battlefield integration use
`--scenario=motion --skinned-units --preset=ultra --set=ragdolls:true,dof:false`.
The motion scenario includes scheduled infantry and tank damage to make visual
regressions repeatable; other movement and fire use normal game simulation.

Scenario launches also honor --seed=N. For repeatable motion-demo comparisons, use --scenario=motion --seed=3 with --fixed-fps 60 before the argument separator. The seed fixes simulation initialization; it does not promise identical rendered particles or cross-platform physics.

### Voices

Every line the soldiers shout, squads answer, HQ sends and a briefing says is written in the scripts as text. If there
is a recording of it, `Speech` ([`speech.gd`](../scripts/autoload/speech.gd)) plays it as the text appears. It finds
the recording by the line's own words, so code that says something needs to know nothing about voices, and a line that
hasn't been recorded is just text. **Changing a line's wording silences it until it's recorded again.**

`assets/audio/voice/` holds one Ogg Vorbis file per voice and `voices.json`, which says where each line is in it. Each
army has four soldiers' voices. A man keeps the same one all battle for the usual calls; rarer lines are read by one or
two of the four, and he borrows the one that has it. The people who talk on the radio in missions have their own. Grid squares, bearings and ranges are recorded apart by each voice and put into the sentence as it's said
("Moving to Delta eight, out."). Lines with a man's name in them are text only.

To record lines that are new or have changed:

```
godot --headless --path . -s tools/voices/dump_lines.gd -- build/voices/tables.json    # the scripts' tables of lines
python tools/voices/lines.py build/voices          # who reads what: script.json, and requests_NNN.json for what isn't recorded yet
python tools/voices/speak.py build/voices          # the third Rebel's shouts and most of the radio, read on this computer (about 5 s a line; stop and start it freely)
#   ...everybody else's: send each request, and save its recording as build/voices/session_NNN.mp3
python tools/voices/cut.py build/voices --report   # finds each line, cuts it out, levels it, packs the voices
python tools/voices/lines.py build/voices --again  # requests for the lines the recording got wrong
```

`FL_DEBUG_VOICES=1` prints each line said near the camera or on the radio and the voice that says it, or `(none)`.

The files keep every line that's still in the scripts, so only the new ones need recording. `lines.py --all` asks for
the whole script again, for a new cast.

The third Rebel's shouts, and the lines of Overlord, Watchman, Mercer, Lancer 6 and the cell leader, are read by [`speak.py`](../tools/voices/speak.py), with Chatterbox (`pip install chatterbox-tts
faster-whisper librosa soundfile`, Python 3.11), in the manner of a short reference (`tools/voices/refs/`).
It was tried for all eight soldiers. For the other seven, a listening model (Qwen2.5-Omni) found the same lines less real and less
clear than the first recordings, and calm lines and whispers far worse, so listen to the two side by side before
giving it another voice. `cut.py` then sets how loud each line is by how it's said (a whisper is about 9 dB under a
shout; the radio has one level) and takes the long pauses out of shouts.

The requests are for ElevenLabs v4 dialogue through Higgsfield; the cast is at the top of
[`lines.py`](../tools/voices/lines.py). `cut.py` needs `torch`, `torchaudio`, `librosa`, `soundfile`, `faster-whisper`
and `ffmpeg`. It checks each cut against the words it should hold and leaves out those that don't fit, so a slip is never heard in the
game. A take of `speak.py`'s that holds several shouts is taken apart at its pauses, and any piece that Whisper hears as other
words, or that's cut in the middle of a sound, is left out (`--report` lists them): the game's present recording of it stays. The unit test `tests/unit/speech.gd` fails if the usual shouts, order replies or a mission's briefing lose their
voices.

## Recording and replay tests

Use `--record-replay=FOLDER` to save a test battle, and `--replay=FOLDER` to watch it. `--replay=URL` opens the recording API in the same observer. `--replay-test` checks forward and backward seeks against recorded state; `tests/replay.test.mjs` includes it in the game suite. See [REPLAYS.md](REPLAYS.md).

## Additional scaling diagnostics

`tests/unit/structure_view.gd` checks deferred scenery construction, camera-cell
changes, removal, cached-model activation, host collision retention, and construction finishing outside the visible region.
The rendered `tests/fixtures/terrain-materials.tscn` also compares tinted roofs before and after
batching in both renderers; packed tints retain the renderer's colour space and their full bright range.
The scaling runner includes this scene alongside the navigation and AI regressions.
Benchmark JSON includes loading-stage timings, route-cache hits and path queue
waiting time. `--require-target` requires `--rendered` and nonempty frame and simulation
tick measurements. It fails when either measurement is absent, any rendered frame exceeds
16.67 ms, or any simulation tick exceeds 33.33 ms. Headless runs leave render budgets
unmeasured (`null`) and cannot pass this acceptance gate. Ordinary runs without
`--require-target` retain diagnostic reports and budget results without treating an
unfinished optimization as a harness error.

### Profiling with Tracy

Godot compiled with `profiler=tracy` records every frame on every thread: the
engine's own work (physics, rendering server sync, drawing) and every GDScript
function by name. `.github/workflows/tracy.yml` builds one for Linux and
Windows (Godot and Tracy versions pinned at its top, cached), keeps each as
an artifact (`godot-tracy-linux`, `godot-tracy-windows`: the editor binary
plus `tracy-capture` and `tracy-csvexport`), and profiles a stress battle
nightly with the capture uploaded as `tracy-stress-capture`.

`tools/tracy_run.py` runs any command under it: it starts `tracy-capture`,
runs the command (`{godot}` becomes the Tracy build), and when the game closes
writes `capture.tracy` (open it in the Tracy app, `tracy-profiler`, from
Tracy's releases at the same version), `zones.tsv` and `summary.txt`: the
busiest zones, then the slowest frames each as a tree with the time not
covered by any zone inside it.

    python tools/tracy_run.py --tracy-dir PATH --out build/tracy/x -- \
        {godot} --headless --path . -- --scenario=stress --units=300 --stress-mode=combat --quit-after=40

The game's Tracy client listens on one port (8086, `--port`), so profile one
process at a time: a battle's local server process has a client of its own,
which isn't in the capture.

## Levels of detail

Every model the game builds is checked for levels of detail: `tests/unit/model_lod.gd` (a slow unit file) builds
every vehicle, parked car, wreck and building kind as a battle would and fails if more than 5% of a model's triangles
have none: no lighter versions of their own (`Mats.add_distance_lod`, the merged levels of `Mats.LOD_LADDER`, an
imported mesh's generated LODs), no visibility range, and not a distant stand-in. The kinds that don't manage that yet
(the player-built fortifications, which aren't merged into the scenery blocks) are listed in its `KNOWN` with the
share they have, which may only fall; take a kind off once it passes. A new model passes by being built from the
shared builders, which already give it levels.

The rifle in a soldier's hands gets its levels where it's split from its magazine (`RifleMagazine._levels`, held true
by `tests/unit/rifle_levels.gd`). Cutting a mesh up and adding the pieces as new surfaces drops the levels it was
imported with, so a new split must make its own.

The soldier himself gets his where his character is built (`SoldierLevels`, held true by `tests/unit/soldier_levels.gd`).
Both use `JoinedLods` (`scripts/game/rendering/joined_lods.gd`), for a mesh whose corners are split nearly everywhere:
the engine's simplifier then drops whole parts and says the result is so far off that it's never drawn. Before trusting
an imported mesh's levels, read how far off each says it is, not only that it has some: `--lod-audit` counts a mesh as
covered whichever of its levels are ever used.

`--lod-audit` (with `--shot-at`) prints, for each script that owns meshes in a rendered battle, its instances,
triangles and shadow triangles by kind of cover (`mesh`, `range`, `range+mesh`, `distant` or `none`), the frame's
scene and shadow objects, primitives and draws, and which scripts run every frame (`ModelLod`,
`scripts/game/rendering/model_lod.gd`). `FL_LOD_AUDIT_DETAIL=structure,decor` breaks those owners down by node name.

## Generated elevation

`Landform` produces immutable 4 m geology samples using seeded, domain-warped ridged simplex noise,
thermal material transfer and seeded hydraulic droplet erosion. Rain cuts gullies and deposits sediment downhill. Planned roads, rivers, towns and bases
reserve level corridors before the final erosion pass. This keeps existing bridge, supply and town layouts
connected. The river network is planned for gameplay before erosion, rather than derived from the erosion simulation.

Ground materials blend bundled CC0 aerial rock, fractured stone and moss photographs with triplanar normal
maps and connected snowfields. Cliff slabs use a larger scale than loose scree; steep faces shed snow.
Photographic samples are converted from sRGB in Compatibility before computing the shared linear mineral masks.
`Landform.bake_surface()` samples eight horizon bearings out to 128 m
on an 8 m grid, baking sky visibility and broad concavity. A third channel traces toward the sun out to
512 m, extending ridge shadows beyond the live shadow cascades. The bake rebuilds when the lighting
mood changes and never changes geology or simulation data. Moving-object shadows, weather and crater
normals remain live. Keep mipmaps enabled in their import settings. Credits and hashes
are in `assets/terrain/`. Outside the playable boundary a 16 m, non-interactive mountain backdrop blends
into the map edge; it is scenery only and does not enter navigation, replication or combat.

`TerrainMap.dh` stores total height on the existing 50 cm deformation grid. The rendering texture carries
surface height in R and immutable geology in G; crater shading subtracts the latter. Use `world.ground_y`
for a soldier or touchdown (including trench floors and bridge decks), `landform.height` for foundations,
and `ray_ground` for terrain occlusion. Do not treat world Y as altitude above ground.

Navigation blocks slopes over 0.85 rise/run for infantry, 0.48 for wheels and 0.65 for tracks. Remaining slopes increase
travel costs and reduce speed. Building and landing footprints sample their corners and edges for levelness.
Enemy visibility uses sampled terrain rays; the visual fog uses a cached pixel-resolution horizon sweep.

The host transmits elevation samples with the static map and recordings save them. Protocol 12 prevents
older builds from joining elevated maps. Empty samples preserve flat scenarios and older recordings.
`tests/unit/landform.gd` checks deterministic generation, malformed samples, sight, navigation, craters,
infantry grounding, truck slope limits, helicopter crossings/landings and serialization. Replay tests exercise
both flat scenarios and generated mountains. Run the full scenario suite and the long mission suite too.

### Alpine rendering options

`python tools/bake_alpine_assets.py` rebuilds the bundled material pack (Pillow and
NumPy). Downloads are checksum-verified against `assets/terrain/sources.json`.
Colour/height stores sRGB diffuse in RGB and linear displacement in alpha; surface
stores linear normal XY, ambient occlusion and roughness in RGBA. Keep lossless RGBA,
mipmaps enabled and alpha-border correction disabled. The shader reconstructs normal Z,
blends layers using displacement, and reuses the same 18 triplanar texture reads.

Rock-face materials include deterministic, periodic elongated slab joints. Their
normal derivatives use the 48-metre material scale, and all packed channels share
the same relief. This changes shading only, not collision or the terrain silhouette.
The baker checks finite unit normals and non-flat relief. Rock shading reuses the
existing seam, patch and shelter masks for interrupted tilted mineral beds, darker
weathering and uneven scree pockets; these add arithmetic but no texture reads. NVIDIA GPU Gems 3
[terrain texturing](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu)
describes the triplanar projection and layered detail used as the basis here.

The offline kit also bakes three 33-square heightfield forms: buttress, cirque and
saddle. Standard generation rotates and scales them before erosion and road grading;
collision, navigation and replication use the resulting terrain. These are analytic
heightfield forms, not scanned meshes or overhangs. Foothill conifer stands have a
fixed cap of 32 trees per stand and six stands per map; campaigns retain their layout.

This adapts the reusable rock forms and baked detail described in Wargaming's
[environment workflow](https://wargaming.com/en/news/creating_levels/) and the
[height-based material layering](https://worldofwarships.eu/en/news/general-news/graphics-update-review/)
notes. Existing sky visibility, sun occlusion and optional haze supply range separation.
It does not reproduce their proprietary renderer or hand-authored cliff meshes.

`alpine_haze` retains distant atmospheric depth on elevated maps (High/Ultra defaults),
fading the extra haze as the camera tilts down to preserve command-view readability;
Low/Medium keep the thinner command-camera haze. `terrain_reflections` is opt-in on all
presets. A single UPDATE_ONCE ReflectionProbe captures only terrain on layer 3 (mask 4),
with shadows disabled, after surface baking. A lighting mood change rebuilds the capture;
turning the setting off releases it. Water uses environment specular instead of its synthetic
sky reflection while enabled. It approximates distant mountains, not nearby shoreline parallax
or moving boats. Ground remains visible on layer 1 as well. No capture includes hidden troops.

Campaigns retain their previous geology recipe and woodland density to preserve authored routes and cover.
Standard battles add bedrock fractures and denser woods.

Terrain beyond 170 m uses a 4 m grid matching the immutable geology samples; nearby
terrain retains the fine deformation grid. Woodland bark and foliage can join the existing
64 m scenery batches, with destruction and fire restoring only the affected tree. A block's merged meshes
and shadow proxies are packed on a worker (`StructureView.BatchMeshes`) and attached on the main thread when done;
a block given up meanwhile has its worker seen out (`tests/unit/structure_batches.gd`).

The engine draws into each of the sun's shadow maps whatever stands in a loose box round its part of the view, so
scenery beside and behind the camera is drawn there though its shadow never shows. `SunReach`
(`scripts/game/rendering/sun_reach.gd`, under the player's camera) lists blocks that stay where they are, each with its
box. When a box swept along the light down to the lowest ground misses the view, its meshes move to a layer the sun
takes no shadow from; other lights and cameras still have them. Scenery blocks are found as they're shown and rip rap
lists its own squares. Anything else static that casts can be listed with `SunReach.watch`, with a box worked out by
the caller: `MultiMesh.get_aabb` asks the renderer, which waits on the render thread and, on the dummy renderer, comes
back empty. Moving things can't be listed: the box is taken once.


### Alpine surface variation

The ground shader combines broad warped mineral regions, smaller vegetation patches and
height-oriented weathering bands. Green soil follows baked concavity and slope aspect,
with only subtle noise variation. MapGen samples a 24 m neighbourhood for the corresponding
habitat preference: sheltered bowls favour growth, convex ribs favour exposed stone. Woodland
patches follow local contours rather than fixed world axes. Isolated standard-map trees
require elevated sheltered pockets; open valley ground retains grouped woodland and meadows. Tree root tolerances are separate
from building foundation tolerances; only successfully planted stands become woodland objectives.
Albedo and layer coverage vary independently of the
fine photographic relief, avoiding uniform rock and grass across the entire map.
Standard-map trees switch toward conifers above 18% of peak elevation and stop at an
habitat-dependent 43-57% tree line. `MapGen.alpine_dressing` selects scrub or stones from relative
height and slope; summits above 70% and cliff slopes above 1.1 receive neither.
A separate seeded generator caps scatter at 1,200 clumps per map and keeps them off
reserved roads, towns, water and structure footprints. Entries travel through existing
decor replication and replay. Each low piece is grounded separately and merged into
normal scenery chunks. These are passable cosmetic scrub/stones, not large cover boulders
or simulated burnable vegetation. Campaign scatter and tree selection remain unchanged.

### Terrain traversal

`Nav` keeps infantry, wheeled and tracked rasters and HPA graphs. The public vehicle flag defaults to
wheels; vehicle requests select tracks from `Vehicle.is_tracked()`. Both vehicle classes retain structure
clearance. `TerrainMap.vehicle_slopes` caches the maximum geology slope over a conservative eight-metre
envelope. Limits apply in every direction, including cross-slope turns; this is not an oriented vehicle
rollover simulation. Terrain weights continue to prefer roads and discourage mud, craters and slopes.

`NavRaster.build_regions()` labels connectivity during finalization. Opening cells merges labels immediately;
closing a passage may leave a false positive, which the current HPA graph resolves. It never causes a false
unreachable result. Rebuild work rotates between the three movement classes with a deterministic quota.
Existing solid structure nav parts supply no-go footprints for rock geometry; their visual and combat
geometry must still agree. No disconnected decorative collision layer is introduced.

`WaterMap.depth_at` compares the actual deformed bed to the water surface and exempts bridge decks.
Shallow-labelled cells deeper than 55 cm are blocked too, with corner samples for shoreline cells.
`Nav.can_step` sweeps movement at half-metre intervals, checks the endpoint and prevents diagonal corner
cutting: stepping into a diagonal neighbour, the side cell the line actually passes through must be clear (both,
through the corner point exactly). Route smoothing (`Nav._line_free`) uses the same rule from the unit's real
position, so every leg of a route is one `can_step` allows; `FL_DEBUG_HPA=1` checks that on random routes. Infantry use it for walking, diving, separation and other ground movement; vehicles use it for
movement and recovery. Living men cannot go prone while wading. Invalid water spawns/disembarks and men
stranded by a removed deck recover to safe ground rather than starting an underwater walking state.
`tests/unit/traversal.gd` covers class-specific routes, footprints, water depth, fords, decks, connectivity and
corners; `tests/fixtures/bridge-approach.tscn` drives vehicles round a bridge parapet's end onto the deck,
`tests/fixtures/vehicle-turnaround.tscn` sends wheeled vehicles to a spot behind them in a street and on a bridge
(turn plans), `tests/fixtures/vehicle-column.tscn` sends ten through a gap as a column, and `tests/path-wait.test.mjs`
checks a 400-man march doesn't leave men standing waiting for routes; `tests/fixtures/squad-leapfrog.tscn` marches a
squad past low walls and checks men veer to them and the squad still arrives together.
