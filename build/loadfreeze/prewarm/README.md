# Solo load with the menu's warm-up: `--prewarm=ready --curtain`

Same build as `../` (origin/main 6a8a038c7 with the FL_PROBE_LOAD probe patch for the plain runs), same flags, plus
`--prewarm=ready --curtain`. The menu shows first, compiles the game scripts and warms the view while the standby
simulation lays out the battlefield. The battle starts once that's done, with the loading screen on.
`--quit-after=35` (counted from the lift).

- `plain-p2`, `plain-p3`: clean (the watcher saw no other game running). `plain-p1-contended`: another thread's
  `budget/medium-gpu` bench ran during it.
- `tracy/load_frames.txt`: the Tracy capture's frames. Its header line "world created (the long frame)" just names
  the longest frame; here that frame is the deform bake at 27.88 s. World creation is the frame at 24.08 s.

## Results

| | plain p2 | plain p3 | Tracy |
|---|---|---|---|
| client ready after the battle began to load | 26.8 s | 21.7 s | 40.8 s |
| world created, from process start (menu + standby layout) | ~25.0 s | ~22.6 s | ~23 s |
| lift, from process start | ~49.8 s | ~42.3 s | ~64 s |
| menu frames >50 ms before the battle (no world yet) | 6, 1.7 s (worst 0.72 s, 3 compiles) | 5, 0.9 s (worst 0.37 s) | - |
| battle-load frames >50 ms before the lift | 135, 22.4 s | 102, 18.4 s | 112, 23.1 s |
| battle-load frames >1 s | 2.5, 1.5, 1.4 s | 2.5, 1.5, 1.5 s | 2.9, 3.1, 2.2 s |
| lift frame | 0.44 s (135 compiles) | 0.45 s (133 compiles) | |
| post-lift, first 30 s: frames >50 ms, worst | 8, **1.46 s** at t=11.2 ("outside the game's scripts"), 0.12 s | 10, 0.09 s | none >200 ms |

Compared with launching straight into the battle (`../`), prewarm takes the world-creation frame from 8.9-10.2 s to
about 2.5 s. The `load_threaded_get` wait on the game scripts and the terrain-material and paving builds are gone from
it. That frame is still over 1 s, and two more remain:

1. **World creation, 2.5 s plain / 2.9 s Tracy** (`main.gd:842 _on_game_start`). In Tracy:
   - 0.99 s in `terrain.gd:370 get_seamless_image` (`terrain.gd:61 _init` -> `_make_biome`)
   - 0.24 s in `atmosphere.gd:2867 _scenery_patch` (`_ground_ring`)
   - 0.17 s in `atmosphere.gd:818 _build_ground`
2. **Deform bake, 1.5 s plain / 3.1 s Tracy** (`atmosphere.gd:2068 _update_deform` -> `landform.gd:605 bake_surface`):
   - 1.7 s waiting in `landform.gd:614 wait_for_group_task_completion`
   - 0.83 s in `landform.gd:542 bake_drainage`
   - 0.16 s in `_ground_rect_bounds`
   - 0.12 s in `terrain.gd:153 _install_native`
3. **First soldier warm-up, 1.4-1.5 s plain / 2.2 s Tracy** (`world.gd:2320 _view_warm_up`):
   - 0.40 s for Swat.fbx and 0.24 s for the rifle (`infantry_assets.gd:37 scene`)
   - 0.29 s in `mixamo_clips.gd:43 install`, plus 0.13 s in `_retarget`
   - 7-19 compiles

Next is a 0.6 s Tracy frame of scenery merges: `model_lod.gd:38 distant_later` -> `mats.gd:1271 _distant_arrays`, and
`mats.gd:1461 _flat` -> `stored_normal`. After that come the same ~100 frames of 100-200 ms that make up most of the
load.

The post-lift shader-compile freezes seen without prewarm (2.0 s and 10.9 s) didn't show up in the two clean runs.
The worst was a single 1.46 s frame (p2, not compiles: "outside the game's scripts").
