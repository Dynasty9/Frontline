# Load fixes, before and after: A (main) vs B (PR 612) vs C (draw early)

- A: origin/main 9fcd1102 (PRs 604, 605 and 607 merged), with the FL_PROBE_LOAD probe patch (`../probe-load-frames.diff`).
- B: claude/load-view-in-frames 7ed4f338 (PR 612). Its own `--hitch-log` writes the load frames.
- C: claude/load-draw-early 98c263fc (B, plus the battle drawn behind the loading screen once its entities are in).

Each build was exported from a clean worktree with its own native lib. Runs used the release template,
2560x1440 High, seed 3, 2048 m, solo `--local-server --prewarm=ready --curtain`, FL_DEBUG_LOAD=1,
`--hitch-log --hitch-ms=50` and `--quit-after=35`. The run order was A1 B1 C1 A2 B2 C2 C3 A3, then a Tracy capture of
B (TB) and of C (TC).

The process watcher saw another Godot running during C1, so C1 is left out (`C1-contended/`). Every other run had
nothing else running. A3 exited with 0xC0000005 (access violation) at the end, after the measurements. All the other
runs exited with the usual 0xC0000374.

`plain_summary.txt` has every run in full: frames over 250 ms with their load fraction, the lift frames, the post-lift
frames and the view pieces. `TB/load_frames.txt` and `TC/load_frames.txt` have every frame over 50 ms with its Tracy
call paths. Tracy inflates GDScript time 1.5-3x.

## Results (plain runs)

| | A1 / A2 / A3 | B1 / B2 | C2 / C3 |
|---|---|---|---|
| client ready (LOAD view line) | 20.3 / 31.2 / 20.2 s | 18.6 / 19.1 s | 19.9 / 21.0 s |
| load frames >50 ms | 100, 16.3 s / 160, 26.1 s / 99, 17.2 s | 101, 14.9 s / 112, 15.9 s | 110, 16.3 s / 117, 17.8 s |
| worst load frame | **1.55 / 2.12 / 1.52 s** (A2 also has 1.18 s) | 0.82 / 0.88 s | 0.83 / 0.87 s |
| load frames >1 s | 1 / 2 / 1 | 0 / 0 | 0 / 0 |
| load frames >250 ms | 10 / 11 / 9 | 9 / 9 | 10 / 11 |
| lift frame | 1.55 s, 130 compiles / 0.25 s, 103 / 0.47 s, 132 | 0.30 s, 130 / 0.39 s, 126 | **0.16 s, 0 / 0.16 s, 2** |
| where C's compiles went | - | - | 0.30-0.38 s frame, ~60 compiles, at 92% loaded (+0.25 s, 51 compiles, at 100% in C3) |
| post-lift 30 s: frames >50 ms, worst | 10, 0.40 s / 8, 0.08 s / 10, 0.07 s | 9, 0.09 s / 11, 0.09 s | 8, 0.06 s / 13, 0.15 s |
| menu frames >50 ms before the battle | 5, 0.9 s / 5, 1.0 s / **12, 6.0 s (1.7 and 1.3 s)** | 5, 1.5 s / 5, 1.0 s | 5, 1.0 s / 5, 0.9 s |

A2 was slow all the way through (31.2 s), even though the watcher saw nothing else running. Take A as 20 s and two
frames of about 1.5 s: one early in the load with no compiles, and the lift frame. In the earlier prewarm baseline
(`../prewarm`, old main), the early frame was world creation (2.5 s) and the deform bake (1.5 s).

**B** removes every load frame over 1 s and loads a bit faster (18.6-19.1 s). Its worst frame is 0.82-0.88 s at 20%
loaded. **C** loads about as fast as B (19.9-21.0 s) and takes the lift frame down from 0.3-0.4 s (126-130 compiles) to
0.16 s (0-2 compiles). The compiles move to a single 0.3-0.38 s frame at 92% loaded, which the loading screen covers.
Neither B nor C adds post-lift freezes: the worst frame in the first 30 s is 0.15 s.

### B and C: the frames over 250 ms (Tracy top paths, TB/TC; plain ms in brackets; Tracy and plain frames matched by order and load fraction, so the pairing is approximate)

| load | TB / TC ms | what (top self paths) |
|---|---|---|
| menu, 10 s in | 335 | `world.gd:293 warm_models` -> `warm_street` -> `mats.gd:656/600 paving` (0.29 s) |
| 0% | 399 / 400 [~360] | `fx.gd:65 _ready` -> `vfx.gd:68 _make_materials`, `vfx.gd:67 _make_textures` -> `get_seamless_image` (vfx.gd:175) |
| 0% | 431 / 735 [~260] | `world.gd:704 _view_breath` -> `atmosphere.gd:830 _build_ground` -> `_ground_ring` -> `atmosphere.gd:2890 _scenery_patch` (0.19 s) |
| 3% | 469 / 520 [~430] | `atmosphere.gd:3030 _surface_ready` -> `_ground_rect_bounds` (0.15 s); `terrain.gd:153 _install_native` (0.11 s); `landform.gd:491 prepare_crags` |
| 18-20% | 938 / 880 [**820-880**] | first soldier, `world.gd:2354 _view_warm_up`: `mixamo_clips.gd:43 install` -> `_retarget` (0.31 s), `duplicate` (0.10 s) |
| 20% | 597 / 500 | `world.gd:2688 show_carved` -> `water.gd:594`; `world.gd:2644 _roads_ahead` -> `wait_for_task_completion` |
| 23% | 756 / 783 [~500] | scenery merges: `mats.gd:1462 _flat` -> `_arrays` -> `stored_normal` (mats.gd:2131); `model_lod.gd:38 distant_later` -> `_distant_arrays` |
| 25% | 452 / 477 | `atmosphere.gd:3031 _wet_banks` (0.10-0.12 s), via `_update_deform` |
| 37% | 276 / 279 | `distant_forest.gd:177 atlas_texture` -> `fix_alpha_edges` (0.09 s) |
| 57% | 462 / 476 [~400-440] | `trench_net.gd:116 rebuild` -> `_build_meshes` / `_wall` (trench_net.gd:497) |
| 76-79% | 412 / 359 | `vm_core.gd:303 _road_wheel` -> `vehicle_models.gd:1010 get_mat` -> `mats.gd:554` (0.06 s) |
| C, 91% | 491 [300-380, ~60 compiles] | `vm_civ.gd:2193 _clear_cab` -> `vm_civ.gd:304 append_from` (0.25 s, the tractor), plus the early-draw compiles |
| C, 100% | 386 [~250-400] | `RenderingServer::sync` (0.37 s) |
| lift (C) | 348 | `hud_minimap.gd:313 _bake_static` -> `_make_base` (hud_minimap.gd:238), `landform.gd:473 smooth_height`, `atmosphere.gd:406 grass_amount_of` |

Totals before the lift in Tracy: TB 129 frames over 50 ms (19.5 s), none over 1 s. TC 119 frames (19.7 s), none
over 1 s. Neither capture has a frame over 200 ms in the 30 s after the lift.

### The view pieces B and C print (ms, B1 / B2 / C2)

sky 30/24/25, ground: material, ring 253/261/257, ground: chunks 85/85/83, ground: trenches 162/157/159,
ground: roads 51/49/50, light probes, clouds 35/35/36, grass 213/206/221, sky and ground 107/111/115,
unit marks, men's poses 26/26/27, director, fog, input 40/33/24, hud 25/26/27
(ground, camera, scenery view and unit shade are 0 ms).
