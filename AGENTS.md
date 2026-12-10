# AGENTS.md

Notes for AI coding agents (Claude Code, Codex, Copilot and the like) working on Frontline. Humans may find it useful too. For the player-facing overview see the [README](README.md); for how each system works see [docs/FEATURES.md](docs/FEATURES.md).

## The project in one paragraph

Frontline is a squad-level military RTS written entirely in **GDScript for Godot 4.7** (standard build, not .NET). Models and sounds are generated in code at runtime. Explosion clouds use baked CC0 fluid simulations (credits in `assets/vfx/LICENSE.md`, offline tools in `tools/vfx/`); ground materials use bundled CC0 photographs (credits in `assets/terrain/LICENSE.md`). Multiplayer is server-authoritative. The host simulates everything, including the AI, and clients only draw what they're sent.

## Where things are

```
project.godot, main.tscn       entry point (main.gd: menu <-> world, command-line test modes)
scripts/autoload/              singletons: defs.gd (all data tables), net.gd (ENet lobby), sfx.gd (synthesised sound), settings,
                               keys.gd (every key binding: ask it, never test a keycode in gameplay or UI code)
scripts/game/                  the game itself, one folder per part of it (a new script goes in the folder it belongs to;
                               never back in scripts/game/ itself):
  core/                        world.gd (entity registry, replication, commands: execute_cmd, spatial queries), entity, rules,
                               vision, battle stats, replays (battle_orders, order_feed, state_dump), leftovers
  combat/                      combat (server ballistics, sight lines, explosions), projectile, air and missile defence, nuke, paradrop
  soldiers/                    the soldier (soldier*.gd: simulation, behaviour tree soldier_brain.gd, procedural model), squads
                               (squad_brain.gd: drills, morale; tactics.gd), rigs, mocap, ragdolls, personality, veterancy
  vehicles/                    vehicles: driving, crews (vehicle_brain.gd), models (vehicle_models.gd + vm_*.gd), flight models
  structures/                  structure.gd and its views; building_*.gd shared building construction: BuildingKit, materials, walls,
                               roofs, openings, fittings, wire (docs/building-components.md); trenches, bridges, docks, vantage points
  ai/                          commander_ai.gd the AI commander; naval_ai.gd its navy; attack_plan.gd / ambush_plan.gd its plans;
                               delegation, behaviour trees (bt.gd), cover
  nav/                         nav.gd, hnav.gd, nav_raster.gd, foot_grid.gd: pathfinding grids (HPA*) and where a man can step
  map/                         mapgen.gd map generation and the --scenario test setups; towngen.gd the town; terrain.gd ground kinds
                               and cover map; water.gd the water (water_view.gd how it looks); woodland, grass, wildlife
  weather/                     atmosphere (sky, ground, rain, snow), time of day, clouds, fog, lightning, weather grid
  fx/                          effects: vfx.gd, fx.gd (GunFx), fires, flares, smoke, battle scars
  rendering/                   mats.gd (materials), res.gd (shared meshes), LOD, light probes, post effects, unit shading
  player/                      the player's hands on the battle: input, RTS camera, piloting, commander view, god mode, photo mode;
                               co_command.gd co-commanders (each player's view, cursor and plans, relayed to their side only)
  missions/                    missions.gd the missions (content); mission_director.gd runs them; Holdout, tutorial, adviser
  bots/                        the bot API and what a bot sees
scripts/ui/                    HUD, minimap, Field Manual, menus
scripts/test/                  test runs: their exit code (test_run.gd), the test port (test_port.gd), the camera and key tests
tests/                         the tests (Node, no dependencies): unit/ logic checked in one Godot (UnitTest), scenes-*.test.mjs
                               scenes that check themselves, the rest drive the game through its test port (lib/game.mjs)
scripts/autoload/online.gd     the matchmaker client: battle list, Find Match, hole punching, LAN beacons, optional account
scripts/autoload/links.gd      frontline:// links from the website: registering the scheme, handing a link to a running copy
scripts/autoload/updater.gd    the game's version, and updating itself to the latest release
scripts/autoload/errors.gd     error reports from release builds (and crashes, at the next launch) to the matchmaker
changelog/                     one entry per change, filed under its version at release; CHANGELOG.md is generated
matchmaker/                    the matchmaking service (Node, no runtime dependencies; deployed on Railway, accounts via Supabase)
matchmaker/supabase/migrations/   the accounts database's schema, one migration per change; database.yml applies new ones as they merge
web/                           the website (React + Vite + shadcn + React Router, on Railway): src/pages/ its pages (Home,
                               Play, the Field Manual read from the game's tables, live battles with Join links,
                               leaderboards, every player's page and battles, ranks, your profile, the changelog, the developers' /admin), on the
                               menu's topographic map (src/lib/topo-shader.ts, a port of topo_backdrop.gd); Storybook for
                               its components and pages (*.stories.tsx next to each)
export_presets.cfg, .github/workflows/release.yml   Windows, macOS, Linux and browser builds: a release is a button (Actions > Release)
                               that opens a release pull request, and merging that publishes it (publish.yml); no other merge releases
installer/                     the Windows installer (NSIS: windows.nsi) and the Mac disk image (macos-dmg.sh), made by every release
docs/                          FEATURES.md (design), DEVELOPMENT.md (code layout, test flags), UI.md (Signal: how the interface looks and moves)
design/                        logo and artwork used outside the game (not imported by Godot)
```

Data lives in tables: units, weapons, squads, buildings and upgrades in `scripts/autoload/defs.gd`, and most vehicles in `scripts/game/vehicles/vehicle_roster.gd`. Behaviour lives in the class that behaves.

## Checking your work

Run every command from the repository root. `godot` means your Godot 4.7.x executable; on Windows use the `_console.exe` build so output reaches the terminal.

**Launch the game for a test with `tools/launch.py`** (the `game-launch` skill) rather than calling `godot` yourself: it picks the cheapest setup for the kind of test and keeps out of the way of whoever is using the computer. `sim` is headless (logic, scenarios, missions, the test port); `shot` (Low graphics), `look` (High) and `web` (the browser's renderer) render on a hidden desktop that never appears or takes the focus; `live` is a normal window. All but `live` play no sound and run below normal CPU priority. Everything after `--` goes to the game, e.g. `python tools/launch.py sim -- --scenario=attack --seed=3 --stats=60 --quit-after=60`. The raw `godot` lines below are what `sim` runs.

1. **Everything compiles.** This prints nothing when all is well:
   ```
   godot --headless --path . --import 2>&1 | grep -E "SCRIPT ERROR|Parse Error"
   ```
2. **The game runs.** Run the scenarios near your change. A test run exits with code 1 if a script error happened anywhere in it (it prints `TESTRUN failed` and the errors are in the output as `SCRIPT ERROR`), 0 if it ran clean. `--fixed-fps 30` (an engine switch, before the `--`) steps the game exactly as it plays, one 1/30 s tick a frame, as fast as the computer goes; `--seed` makes the run repeat itself exactly. Runs on their own take no port, so any number can run at once:
   ```
   godot --headless --fixed-fps 30 --path . -- --scenario=attack --seed=3 --stats=60 --quit-after=60
   godot --headless --fixed-fps 30 --path . -- --aivai --seed=3 --stats=300 --quit-after=600
   ```
   A small scenario runs several times faster than real time; a full AI-vs-AI battle about at real time. `--timescale=N` gets through a battle faster, but coarser: every tick covers N/30 s instead of 1/30, so it isn't the game as played (fine for a look at the late game, not for judging behaviour). Scenarios include `attack`, `breach`, `trenches`, `tank`, `tactics`, `naval`, `sling`, `roster`, `gdrill` and `fire`; [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md) has the full list. Missions play themselves headless: `--mission=bridgehead --verbose --quit-on-win --timescale=4` prints the radio traffic and objectives as they happen, and ends with `Mission accomplished` or `Mission failed`. `--stats=N` prints a state summary every N seconds and, at the end, the behaviour counters (`world.stat("key")`). Those counters are the cheapest way to confirm a behaviour actually fired: add one, run, grep for it.
3. **Tests.** `tests/` drives the game through its test port (`--test-port`): load a scenario, mission or battle with a seed, give orders as a commander would, step time, ask what happened. Run them with `npm test` in `tests/` (set `GODOT` to your Godot executable), after building the native extension as CI does (`python tools/build_native.py`, then `--import`; Windows and Linux only): without it close fights can go another way and scenario counters fall short. When you add or fix a behaviour, add a test that shows it, of the cheapest kind that can ("The test port" in DEVELOPMENT.md): logic checked on its own classes is a unit test, a `test_*` method in `tests/unit/` (they run in two Godots, `unit.test.mjs` and `unit-slow.test.mjs`, each in about a minute; `FL_UNIT=file node --test unit.test.mjs` runs one file); a scene that needs a Godot of its own and checks itself is one row in a `tests/scenes-*.test.mjs` table; a test that gives orders follows [tests/attack.test.mjs](tests/attack.test.mjs): one game per file (`sharedGame`), loaded afresh for each test, on a small arena where the scenario allows (`sharedGame({ arena: 512 })`: a load in a few hundred milliseconds rather than seconds). `tests/determinism.test.mjs` catches gameplay that has escaped the seed. Every scenario has an expectation, a row in `tests/scenarios-*.test.mjs`: add one when you add a scenario, and update it when you change what one shows ("Scenario expectations" in DEVELOPMENT.md). `FL_TEST_LONG=1` also plays every mission to the end and expects it won (`tests/missions.test.mjs`, a few minutes; CI leaves it out).
4. **Multiplayer**, if you touched anything replicated: run a host and a client (see "Host / client" in DEVELOPMENT.md). The client prints `CLIENT entities=...` when it quits. If you touched matchmaking, run `npm test` in `matchmaker/` and the Find Match pair under "Matchmaker" in DEVELOPMENT.md. Bump `Net.NET_VERSION` when host and client stop understanding each other, so the matchmaker won't pair old and new builds.
5. **Visuals**: render off-screen and look at the image rather than guessing: `python tools/launch.py shot` (or `look` to judge quality, `web` for the browser build) `-- --scenario=... --screenshot=build/x.png --shot-at=8 --quit-after=9`. On macOS the launcher uses the Godot editor binary's `--embedded --debug --ignore-error-breaks`. Use `sim` (headless) for simulation-only tests. Open a visible window (`live`) only when the user wants to watch. Use `--screenshot=out.png --shot-at=SECONDS`, frame the shot with `--focus=X,Z --zoom=M --pitch=DEG --cam-yaw=RAD`, and add `--nohud` to hide the interface. `--manual=category,key,side` opens a Field Manual page.

CI (`.github/workflows/check.yml`) runs steps 1 to 3 on every push and pull request that can reach the game (changes only to `web/`, `matchmaker/`, docs, changelog entries, artwork or the installers skip it), as `node --test` on each file in `tests/`, split into four shards of about equal length by `tests/run.mjs` (`node run.mjs --shard=1/4` runs one locally; `tests/timings.json` holds the times it splits by), so CI runs exactly what `npm test` runs; `guards.yml` runs the quick Python checks on everything. A newer push to a pull request cancels its older runs. CI is short of runners, not minutes, so quick checks go as steps of one job rather than jobs of their own, and a workflow runs only for the paths that can break it. `web.yml` and `matchmaker.yml` check the website and the matchmaker when they change (`viewer.yml` builds the website's Docker image with the game in it whenever the game, the changelog or the website changes): lint (oxlint), formatting (Prettier), tests, and for the website types, the build and the Storybook stories. Before pushing a change there, run `npm run lint`, `npm run format:check` and `npm test` in that directory (`npm run format` fixes the formatting). `lint.yml` lints everything else on every push, in one job: the game's GDScript (gdlint, rules in `gdlintrc`, held to `.github/lint/gdlint-baseline.json`: a script may not gain findings, and a new one starts clean; `python3 .github/scripts/lint_gdscript.py --write` lowers the baseline after a cleanup), the native extension (`cargo fmt --check`, `cargo clippy --all-targets -- -D warnings` in `native/`), the Python (`ruff check .`, rules in `ruff.toml`) and the tests' and tools' JavaScript (oxlint with `.github/lint/oxlintrc.json`). The workflow's header has the exact commands to run before pushing. Merging a change never releases it. Releasing is one press and one merge: `.github/workflows/release.yml` (Actions > Release > Run workflow) builds everything merged since the last release, drafts it and opens its pull request, and merging that pull request publishes it (`publish.yml`). A daily scheduled run does both with `.github/scripts/daily_release.py run` when changelog entries are waiting, unless the website's footage is out of date. The Release workflow also test-exports pull requests that change the export setup.

## How the code is written

- **Tabs**, and explicit types wherever the type isn't obvious from the right-hand side. GDScript can't infer through untyped values (`var x := some_dict.get(k)` and `var y := untyped_call()` are parse errors), so write `var x: float = ...`. Every declaration gets a type, `for` loop variables and lambdas' returns included (`for s: Soldier in squad.members`, `func(a, b) -> bool:`); where a value really can be several things, say so with `: Variant`. `tests/typing.test.mjs` asks Godot's own checker and fails a script that has more untyped declarations than `tests/typing-baseline.json` allows; when you type some, lower the baseline (`TYPING_WRITE=1 node --test typing.test.mjs`). The same test holds every other Godot warning and error at zero, in `scripts/`, `tests/` and `tools/` alike (a shadowed member or built-in, an unused value, a bare number where an enum goes...), but for the few lines `tests/warnings-baseline.json` still allows: fix the line, or where the warning is wrong say so with `@warning_ignore("...")` above it. Integer division is the one warning switched off (`project.godot`): whole-number division is meant wherever it appears, and on worker threads the rule under Gotchas applies.
- **Comments explain why, in plain language**: what a real soldier, crew or commander does, and how the code models it. Match the voice and density of the code around you. Don't leave debug prints behind; gate optional diagnostics behind an environment variable (`if OS.has_environment("FL_DEBUG_X"):`).
- **The server is authoritative.** Gameplay runs only on the host (`world.srv`). Anything clients must see has to be replicated: per-tick state through each entity's `write_state` / `read_state`, one-off property changes through `world.push_props`, effects through `world.fx_event`, and static map data (roads, water) through RPCs from `world._client_ready`.
- **Determinism.** Use `world.rng` (or a generator seeded from it) for gameplay randomness, so a seed reproduces a map and a fight. `randf()`, `Array.shuffle()` and `pick_random()` draw on Godot's global generator, which no seed reaches, and gameplay must never hang on the wall clock (`Time.*`) or the frame rate. Map data is either replicated as entities or sent as a few shapes that every peer rasterizes identically (see `water.gd`).
- **Map size comes from `MapDims`** (`scripts/game/core/map_dims.gd`). Never hard-code the map's dimensions.
- **The interface follows Signal** ([docs/UI.md](docs/UI.md)): build it from `UiKit`'s tokens, fonts and parts (`UiSeg`, `UiSteps`, `UiMotion`), capitals for labels and names, mono for figures and codes, rules and corner ticks rather than boxes, and no colour literals where a token fits.
- **Long shaders live in shader files**, not GDScript strings: a `.gdshader` when it stands alone, a `.gdshaderinc` (under `scripts/shaders/`) when GDScript still puts it together from shared pieces or fills in `// MARKER` lines (see `Atmosphere.GROUND_SHADER`). Moving one out is a text move: dump the built string before and after and compare it byte for byte ([docs/REFACTORING.md](docs/REFACTORING.md)).
- **Performance matters.** Soldiers and vehicles are ticked in GDScript: avoid per-frame allocations in hot paths, use the spatial queries (`world.units_near`, `soldiers_near`, `structures_near`) rather than scanning every entity, and throttle expensive decisions with timers. Every model the game builds must have levels of detail: `tests/unit/model_lod.gd` builds every vehicle and building kind and fails one that draws its triangles without them, and `--lod-audit` shows what each script draws in a battle and how much of it has a level of detail ("Levels of detail" in DEVELOPMENT.md).

## Gotchas

- **The database changes only by new migrations** (`supabase migration new <name>` in `matchmaker/`, see its README's "The database"). Never edit or remove one that's on `main`: the live database has already run it. Keep each one compatible with the matchmaker that's running (add, don't take away), since Railway's deploy and the release's migration can land in either order. `npm test` in `matchmaker/` runs them all on PGlite; add a test for any new rule.
- **A new `class_name`** isn't visible to other scripts until the project is re-imported (`godot --headless --path . --import`). Other scripts referencing it will show bogus errors until then.
- **The launch compiles only what the title and menu need.** A script that names a class (as a type, a static call or a constant) compiles it, and all it names, when it loads. So the autoloads, `main.gd` and the menu's scripts never name a game class (`World`, `Soldier`, `Missions`, `StatsPanel`...): they load those by path through `GameScripts` (`scripts/game_scripts.gd`), which compiles the game on a worker while the title plays. Naming one there puts several seconds back in front of the title; a development run says so (`push_error`, which fails a test run).
- **Packed arrays are value types.** A `PackedFloat32Array` passed into a function is copied, so mutate member arrays in place instead.
- **Entities get freed.** Soldiers and vehicles can be despawned at any time. Check `is_instance_valid()` before touching a stored reference. `world.despawn` removes a soldier from his squad.
- **Release builds swallow GDScript's own runtime errors.** In an exported build a null dereference or an out-of-range index prints nothing: the call just returns null and play goes on. Only engine errors and `push_error` reach the players' error reports (`autoload/errors.gd`), so script bugs have to be caught in dev runs and CI.
- **Worker threads** (`WorkerThreadPool`) pay off when each task works on objects of its own: many threads calling into one shared object (all reading the same `AStarGrid2D`, say) ran slower than a single thread. Never resize an Array or add to a Dictionary from a worker (filling pre-sized slots is fine), and give each worker its own `RandomNumberGenerator`, since the global `randf()` isn't thread-safe. Put anything gameplay depends on back together in a fixed order, so a seed still gives the same result (see `HNav.build_all`). Code that two threads can run at the same time must keep to typed values and must not divide whole numbers with `/` or `%`. An operator on an untyped value or an object (`x == null`), and in exported builds every `int / int` and `int % int`, rewrites its own bytecode the first time it runs, and a second thread reaching that line at that moment can crash the game (godotengine/godot#124010; debug builds and CI only ever hit the first kind). Look values up or shift instead (`HNav._corner`, `>> 1`).
- **Ground and water shader colours are linear**, not sRGB. A colour that looks right in a picker comes out far too bright on the ground.
- **Standard terrain is elevated.** `Landform` stores immutable geology; `TerrainMap.dh` includes it plus deformation. Use `world.ground_y` for ground contact, `landform.height` for foundations and `ray_ground` for terrain obstruction. Scenario maps may still be flat. Never interpret absolute Y as height above ground.
- **The browser build draws with the Compatibility renderer** (WebGL 2), not Forward+. Per-object shader values go
  through `Mats.set_inst`, never `set_instance_shader_parameter`; a particle emitter goes into the scene through
  `Vfx.part` (it becomes CPU particles there) and is handled with `Vfx`'s helpers, not as a `GPUParticles3D`; and
  depth reads and blending have rules of their own: see "The browser build" in DEVELOPMENT.md. Check a visual change with `--rendering-method
  gl_compatibility` too. In a browser there are no threads, sockets or UDP (`OS.has_feature("web")`).
- **Water** has two ground kinds: `TerrainMap.WATER` (deep: impassable on foot) and `SHALLOW` (wadable). Boats path on their own grid (`Nav.find_boat_path`), and separate bodies of water are labelled (`Nav.water_body`).
- **Shader instance uniforms** come from a fixed buffer (`rendering/limits/global_shader_variables/buffer_size` in `project.godot`). If a bigger map spawns many more objects, raise it.
- **The host is busy for several seconds** generating the map, so ENet peers are given long timeouts (`net.gd`). Don't shorten them.
- **Ports**: scenarios, `--aivai` and missions run offline and take none (`--listen` opens `--port` as before). Each `--host` and `--join` pair needs its own `--port`; a running game holds the default one.
- **Test runs use the live matchmaker** unless given `--matchmaker=URL`, and only the menu's Host a Battle (unless Unlisted) and Find Match (or `--host --list`) list a battle there. Single-player and scenario games never do.
- **The matchmaker keeps everything in memory**, so it runs as a single instance; the game re-lists its battle if the service restarts.

## Commits and pull requests

- Keep each change coherent and tested (see above). Commit messages: a short summary line, then what changed and why.
- **Pull request titles say what changes, in plain words**, for someone who hasn't read the code. For a game change, say what a player sees or gets (the changelog entry's title is usually the right one); for tooling, CI or docs, say what a maintainer gets. One idea, under about 60 characters, starting with a verb or the thing that changed. No file, function, class or setting names, no branch, thread, PR or version-range jargon, and no colon chaining two ideas. "Fix CI" or "Fix main" alone says nothing: name what was broken. Good: "Save every battle as a replay you can watch back", "Stop the lint job failing at random". Bad: "Type the wheel loop in Structure._batter_view (fixes typing test on main)", "Tidy the changelog for v1.0.12: one clip or comparison per entry". Rename the pull request if its scope changes.
- **Every change to the game adds a changelog entry** for players: `changelog/unreleased/<what-changed>.md`, with its clip or before and after in `changelog/unreleased/<what-changed>/` ([changelog/README.md](changelog/README.md) shows the format). Title and summary are in a player's words: what they'll see or get, never what the code does. It waits there until the next release, which files it under that version's changelog on the website and GitHub. Never edit a version number, `CHANGELOG.md`, `web/src/changelog.json` or a `release.json`: the release writes those. CI fails a pull request that changes the game without an entry; label it `no changelog` if players needn't hear about it. Check it with `python .github/scripts/changelog.py check`.
- If you add a unit, behaviour or system, update the matching section of [docs/FEATURES.md](docs/FEATURES.md), and the README if players would notice it.
- **A change worth showing leads with one clip, or a before and after** ([changelog/README.md](changelog/README.md), "Pictures and clips"): one silent WebM for anything that moves or plays differently, a matched before and after (two at most) for a change to how one view looks, one picture only when there's neither. No galleries, contact sheets, model sheets, test-stage or debug footage, or text burned into the picture. CI fails an entry with more.
- **Render what players see on a real graphics card, never in the cloud or in software.** Clips and pictures for the changelog and the pull request are recorded on the reference PC (RTX 3090, Forward+, High) with `tools/launch.py look`, through Remote Control or by asking for it, and the presentation record says so in `rendered_on`; `tools/showcase/audit.py` fails a new entry whose media names llvmpipe, lavapipe, a cloud machine or (without a stated reason) the Compatibility renderer. Cloud renders are only for checking your own work. If you can't reach a GPU, ship the entry as text and say in the pull request that its clip is still to be recorded. Show the same clip or before and after in the pull request description: `python3 tools/showcase/pr_media.py <entry>` prints markdown pinned to the pushed commit; send the description as a file and check its pictures render (steps in [changelog/README.md](changelog/README.md#showing-it-in-the-pull-request)).

### Performance work

For a stutter, a slow frame or any speed-up, read [.agents/skills/tracy-profiling/SKILL.md](.agents/skills/tracy-profiling/SKILL.md): profile with the Tracy build of Godot to find what a spike is made of before changing anything, and prove a fix with a before and after captured the same way.

### Presenting changes

For changelog and PR presentation, read [.agents/skills/changelog-presentation/SKILL.md](.agents/skills/changelog-presentation/SKILL.md).
The changelog teaches a player what changed: one clear clip or a before and after, a title and summary in their
words, and the detail below for those who open it. Text is the right medium for fixes and speed-ups nobody can see.
