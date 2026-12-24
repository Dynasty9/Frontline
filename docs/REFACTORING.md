# Refactoring

Where the code is hardest to work in, and the order it is being untangled. Each
step is its own small pull request that changes no behaviour: the game draws and
plays exactly as before, and determinism holds.

## The plan (December 2026)

1. **Shaders out of GDScript strings.** About 12,700 lines of shader code sit in
   `"""` strings inside `.gd` files (mats.gd ~2,700, atmosphere.gd ~1,800,
   water_view.gd ~1,150, cinematic_fx.gd ~870, ssgi_fx.gd ~770,
   light_probes.gd ~620, then a long tail). In a string they get no
   highlighting, no shader-editor checks and no line numbers in errors, and they
   bloat the scripts around them. They move to `scripts/shaders/`, one file at a
   time, with the built shader text compared byte for byte before and after.
   Done: atmosphere.gd (ground, roads, scenery bake, backdrop, post; #466),
   water_view.gd (sea and river surface, wakes, splashes, slicks, caustics,
   shoreline; #471), wildlife.gd (#478), vfx.gd (#479). mats.gd (the shared surface
   shader, foliage, wire, netting, rain, thaw and melt pieces: 5,600 lines down to
   2,650; built text identical; #608). light_probes, volumetric_clouds, gun_fx,
   grass, trench_net, cloud_shadow (#609). cinematic_fx, ssgi_fx, contact
   shadows, the painted and physical skies, rain, waterside, wet lights and the
   menu backdrop (#614). What is left are short strings (under ~30 lines).
2. **Split the grab-bag scripts by the sections they already have** (started:
   the flares moved out of atmosphere.gd into flare_views.gd, #477; the animal
   meshes out of wildlife.gd into wildlife_models.gd, #478; the rain's
   streaks, splashes and sound out of atmosphere.gd into rainfall.gd).
   atmosphere.gd (sky, ground, rain, snow, flares, the clock, cinematic
   lighting, roads), wildlife.gd (each kind of animal), vfx.gd (explosions,
   pooled emitters, fire). Their `# --- section ---` headers are the seams.
3. **The big gameplay classes**, once the pull requests that touch them have
   landed: structure.gd (7,700 lines), vehicle.gd (5,400), soldier.gd (4,700),
   world.gd (3,400). Pull out cohesive helpers (for example a structure's
   damage, its bridges, its pick boxes) behind the same public methods.
4. **Small clean-ups along the way**: a dozen functions nothing calls, and
   copied helpers (`_ground_hit` in the UAV and helicopter HUDs, `_tri` in three
   vehicle model files, `_put` in three post effects) moved to one place.
   Done in #611: the dead functions are gone, the post effects share a
   `ComputeFx` base, and the copied helpers live in `PilotHud`, `Res`,
   `VehicleProfiles`, `VmCore`, `World` and `Defs`.

5. **Feature folders.** `scripts/game/` held 218 scripts side by side. They now
   sit in one folder per part of the game (`core`, `combat`, `soldiers`,
   `vehicles`, `structures`, `ai`, `nav`, `map`, `weather`, `fx`, `rendering`,
   `player`, `missions`, `bots`; AGENTS.md lists what each holds). A new script
   goes in the folder it belongs to, never loose in `scripts/game/`. Moves use
   `git mv` (history follows with `git log --follow`), and class names never
   change, so nothing that names a class has to.
6. **Named constants for the strings the game branches on.** Kinds that code
   compares against (a structure's kind, a squad's, a vehicle's, an order's
   goal) get one `const` each in a small class of constants, holding the same
   text. A `const` from another class is folded in when the script compiles,
   so `s.skind == StructureKind.FOB` runs exactly as fast as the literal (2
   million comparisons each, same time), works as a `match` pattern, and
   leaves replays, network messages and seeds byte for byte the same. Not
   enums: replays and messages store these as text. Not every dictionary key:
   only strings where a typo would silently change behaviour.

7. **Sub-folders where one folder grew too wide, and the last long
   functions outside the simulation** (December 23). The test scenarios left
   `MapGen` for `TestScenarios`, one function each (#1132).
   `scripts/game/vehicles/` split into `models/`, `air/` and `sea/` (#1134),
   and `scripts/ui/` into `kit/`, `hud/`, `menu/`, `stats/`, `console/` and
   `debug/` (#1136). The battle's key handler, the AI commander's main loop and
   its production were split into named steps (#1133), and wildlife's
   debugging aids left `Wildlife` for `WildlifeDebug`, made only when a
   switch asks for it.

## What is left (December 23)

- **The simulation's big classes**: soldier.gd (~4,800 lines), structure.gd
  (~3,950), world.gd (~2,750), projectile.gd (~1,770), rules.gd (~1,590).
  Their rarely-run behaviour moves to helper classes of static functions of
  the entity, whose state stays on it (`StructureBridges`: bridges, fords and
  demolition charges; `StructureProduction`: a building's training and
  research queue; `SoldierCrewPosts`: a man on an emplacement's gun or up a
  tower; `SoldierShelter`: a man garrisoning, boarding, in a tunnel, dugout or
  tent; `SoldierWounds`: a man hit, going down, dying, thrown or dazed, and
  lying wounded; `SoldierOrders`: a man given an order or let go of one;
  `StructureModelShare`: walls of one shape sharing one built model;
  `StructureRuin`: shell holes, a building smashed, destroyed or falling in;
  `StructureHulk`: a parked car's or a wreck's vehicle model;
  `VehicleHits`: rounds and blasts striking a vehicle, her smoke dischargers);
  their per-frame and per-tick code stays on them. A projectile's model
  building is `ProjectileModels`, the A-10's gun run and the gunship's orbit
  `SupportRuns`; its per-frame views stay on `Projectile`.
  `Prisoners` holds what `Rules` did with men who surrendered: captors,
  marching them off, rescue and the intel they give up; `SideSummary` builds
  each side's map summary (orders, supply, the enemies it knows of).
- **Sound synthesis** left the `Sfx` autoload for `scripts/audio/` (`Synth`,
  `SynthBattle`, `SynthUi`, `SynthWildlife`); `Sfx` keeps the players.
- **The player's input and the HUD**: `PlayerInput` keeps reading the mouse
  and keys and the selection itself; picking and selecting with the mouse is
  `PlayerPicking`, laying out lines and buildings to place `PlayerPlacing`, and
  the orders a click gives the selection `PlayerOrders`. The HUD's orders card
  is filled by `HudOrdersCard`; `Hud` still decides, every frame, whether the
  selection changed.
- **Per-frame code stays where it is.** Reading another object's member costs
  about twice reading one's own in GDScript, so a function that runs for every
  animal, man or vehicle every frame stays a method of its owner, split into
  named steps if it must be. That is why `Wildlife`'s animals are not split
  into a class per kind. What happens when one is shot or blown up (rare, not per
  frame) is `WildlifeKills`, and where each kind turns up
  `WildlifeSpawns`.
- **Long builder functions** in the model scripts (a vehicle's `_abrams`, a
  building's `dress`) read top to bottom as the model is put together; they are
  split only alongside work on the models themselves. A file holding several
  vehicles' builders is split into one file per vehicle, the parts several of
  them use staying behind: `VmCore` keeps the core roster's key table and
  shared parts, and `VmAbrams`, `VmT55`, `VmHilux`, `VmHumvee`, `VmBtr80`,
  `VmBradley`, `VmCoreHelis` and `VmM35` build one vehicle each. The
  helicopters (`VmHeli`), civilian vehicles (`VmCiv`), NATO and CSAT
  ground vehicles (`VmNato`, `VmCsat`), the independents' vehicles (`VmIndep`),
  boats (`VmBoat`) and planes (`VmPlane`) are split the same way.

## How a step is checked

- `godot --headless --path . --import` prints no script errors, and
  `godot --headless --path . --check-only --script res://<new script>` for each
  new script: the import can miss an error in a script only another one names.
- For a text move (shaders), a throwaway unit test writes the built strings to
  files on `main` and on the branch, and they must be identical.
- `npm test` for the files near the change (at least `unit.test.mjs` and the
  scenes that build what moved), and an off-screen `shot` when anything drawn
  is involved.
- Scripts that open pull requests are changing are left alone until those land.
