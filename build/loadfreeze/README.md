# Load freeze measurements (origin/main 6a8a038c7, 2026-12-09, reference PC, RTX 3090)

Exported game (release template + .pck from this commit), 2560x1440 High, seed 3, 2048 m map,
`--novsync --set=fps_cap:0`, hidden desktop, normal priority, FL_DEBUG_LOAD=1.

- `solo-tracy/`  Tracy build, solo `--local-server`. `load_frames.txt` = every main-thread frame >50 ms up to the
  curtain lift with its top 3 self-time call paths (top 12 for the 5 longest). Tracy inflates GDScript 1.5-3x.
- `join-tracy/`  Same, but a client `--join`ing a headless `--host` on the same PC (map already generated).
- `solo-plain/`  Plain 4.7.2 release template. run3 and run5 are clean; run2 has no load-frame log (see below);
  run1/run4 overlapped another thread's Tracy benches (foreign Frontline.exe running) - don't trust their ms.
- `join-plain/`  Plain client joining the headless host.
- `plain_summary.txt`  The plain runs' load frames and post-lift hitches in one place.
- `probe-load-frames.diff`  **Not on main.** `--hitch-log` skips every frame while the world is loading
  (`perf_probe.gd`: `w.building or not w.loaded or w.time < 1.0` returns early), so it can't see load hitches at all.
  This local patch (env FL_PROBE_LOAD) writes `{"load":true,"at":ms_since_start,"ms":...}` lines for those frames.
- `tools/`  The runner, the Tracy frame analyser and the join harness used.

## Results

| | solo plain (run3 / run5) | join plain | solo Tracy | join Tracy |
|---|---|---|---|---|
| client ready after load began (LOAD view line) | 28.0 / 33.4 s (run2 26.5) | 21.2 s | 47.2 s | 36.5 s |
| lift, from process start | ~36 / ~42 s | ~34 s | ~56 s | ~44 s |
| frames >50 ms before the lift | 105 / 126 | 45 | 111 | 63 |
| time in those frames | 27.3 / 32.6 s | 20.3 s | 31.2 s | 24.4 s |
| frames >1 s | 3 / 3 | 3 | 4 | 3 |

### Frames over 1 s (every run has the same three)

1. **8.9-10.2 s (plain), 10.4-10.9 s (Tracy): the frame that creates the world** (`net.gd:964 emit` ->
   `main.gd:842 _on_game_start`). Over Windows' 5 s "Not responding" threshold in every run. Inside (Tracy ms):
   - 4.8-5.4 s `main.gd:879 load_script` -> `game_scripts.gd:36 load_threaded_get` (blocking on the threaded script load)
   - 1.0 s `terrain.gd:61 _init` -> `_make_biome` -> `get_seamless_image` (terrain.gd:370)
   - 0.75 + 0.18 s `atmosphere.gd:818 _build_ground` -> `terrain_materials` -> `_material_step` (atmosphere.gd:763/773 get_image)
   - 0.63-0.73 + 0.15-0.22 s `atmosphere.gd:912 set_street_wet` -> `mats.gd:637/600 paving` (+ `get_mat` mats.gd:554)
   - 0.22 s `_ground_ring` -> `_scenery_patch` (atmosphere.gd:2867); 0.11 s `terrain_texture.gd:20 create_from_images`;
     0.1 s `grass.gd:70` -> `woodland.gd:9 setup`
2. **1.3-1.8 s (plain), 3.0-3.1 s (Tracy): the ground deformation bake** right after the map lands:
   `atmosphere.gd:2068 _update_deform` -> `bake_surface` (atmosphere.gd:2988) -> `landform.gd:614
   wait_for_group_task_completion` (1.6-1.7 s Tracy, main thread waiting on workers) + `landform.gd:542 bake_drainage`
   (0.85 s, on the main thread).
3. **2.0-2.5 s (plain), 2.6 s (Tracy): first soldier warm-up** `world.gd:2320 _view_warm_up` -> `soldier_model.gd:147 build`:
   `infantry_assets.gd:37 scene` loading Swat.fbx (0.41-0.44 s) and the rifle (0.25-0.27 s), `mixamo_clips.gd:43 install`
   (0.28 s, + `_retarget` 0.13 s, `duplicate` 0.07 s), plus vehicle distant LODs `mats.gd:1453 generate_lods` (0.11 s).
   7-8 shader compiles land in it too.

Next worst (0.4-0.75 s): `distant_forest.gd:177 atlas_texture -> fix_alpha_edges` (0.5 s frame), `trench_net.gd:116 rebuild`
(0.48 s), vehicle `vm_core.gd:303 _road_wheel -> get_mat` (0.4 s), scenery merge `mats.gd:1461 _flat -> _arrays ->
stored_normal` + `surface_get_arrays` read-backs (1.0 s Tracy frame), the `world.gd:2654 show_carved` / water_view
frame (0.52 s), and 0.25-0.6 s at the lift itself (90-128 pipeline compiles; `hud_minimap.gd:313 _bake_static`).

### The long tail: ~100 frames of 100-250 ms

From "entities" to "client ready" (~10-15 s) the load runs at 4-9 fps: one frame after another of 100-200 ms, mostly
`vp: scenery construction` / `models: all structures` (house_wall, car, roof), vehicle `_bake_groups -> generate_lods`
(mats.gd:1453), and `RenderingServer::sync`. These never trip "Not responding" but they're most of the load's time
(FL_DEBUG_LOAD: "frame wall while warming" 23.6 s Tracy).

### After the lift (not load, but it's the same freeze to a player)

Shader compiles shortly after the lift: 2.0 s (run2, t=3.8 s), **10.9 s** (run3, t=12.1 s, 14 compiles) + 3.1 s
(run3, t=23 s, "outside the game's scripts"), 0.46 s (run5). Intermittent, but a 10.9 s frame is the worst freeze measured.

### Other notes

- Startup before the first frame: 2.6-3.0 s (Tracy), mostly engine `start` (0.65-0.82 s) and `main.gd:281 _ready` (0.36 s).
- Server stage timings (solo-plain/run5/server.log): map generation ~14 s, of which hierarchical nav 2.4 s,
  mountain ridges 2.2 s, hedges/woods 2.2 s, mustering 2.2 s.
- Every run exits with 0xC0000374 (heap corruption at exit) after "Pages in use exist at exit" errors.
- `--hitch-log` (and the F3 probe) records nothing while loading: see probe-load-frames.diff.
