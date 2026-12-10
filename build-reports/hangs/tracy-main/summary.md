# Long-freeze Tracy capture, origin/main 9fcd1102b (PR 606 + 607), 2026-12-10

Hosted `--relay` battle, 2560x1440, High, `--max-fps 0 --fixed-fps -1`, 2048 m map, seed 3, `--team=-1`
(the same camera as Run A), `--quit-after=330`, `--hitch-log`, with FL_DEBUG_SLOW_BUILD, DECOR and READBACK on.
Export made with the original Tracy template (`D:\tracy-godot\godot\bin\orig`). The game process (8086)
and the relay simulation (8087) were both captured: 6:24 / 6:20, 1.08 GB / 0.51 GB (the .tracy files stay in
`D:\tracy-godot\run\hangs-main`). It was not elevated, so there are zones only, no call-stack samples.
Tracy inflates GDScript time 1.5-3x, so compare runs rather than quoting these as real times.
The game exited with 0xC0000374 (heap corruption) at shutdown, after the battle had ended.

Capture time vs battle time: battle t = capture t - 21.4 s. The battle starts at about 52.6 s of capture time.

## In battle (capture t >= 52.6 s; 27,350 frames)

| | Tracy (main-thread Main::iteration) | hitch log summary (from battle t 31.2) |
|---|---|---|
| > 33 ms | 27 | 28 |
| > 50 ms | 11 | 7 |
| > 100 ms | 4 | 3 |
| > 250 ms | 2 | - |
| worst | 2060 ms at 53.4 s | 2076.9 ms at battle t 32.0 |

After capture t = 58 s (battle t of about 37 s, about 300 s of battle): p50 11.9, p95 12.9, p99 15.0 ms, max 62 ms;
15 frames over 33 ms, 4 over 50 ms, none over 100 ms.

Hitch-log summary line: `frames 27325, frames_over_ms {33: 28, 50: 7, 100: 3}, frame_worst 2076.87 ms at 32.0,
view_worst 268.32 ms at 33.7 (minimap drawing 238.18 ms), readbacks 2`.

### Frames over 250 ms in battle

1. **53.434 s, 2060.4 ms: the first frame that draws the battle.**
   - Main thread: process took 23.4 ms (ordinary work: decor _chunk_run decor.gd:203, structure_view.gd:657
     sliced builds, perf_overlay), then **RenderingServer::sync main.cpp:5076 for 2036.5 ms**.
   - Render thread: **viewport->draw_viewports rendering_server_default.cpp:108 > render viewports renderer_viewport.cpp:810 >
     render viewport renderer_viewport.cpp:864 for 2056.1 ms**, then rasterizer->end_frame 1.0 ms. This is CPU work
     inside rendering the viewport, not a GPU fence wait, and no zone below render viewport covers it.
     It is the same wait the PR 592 runs had (220 / 318 ms), now 2 s.
   - Other threads: grass jobs (grass.gd:420 _run_jobs > run grass.gd:1147 > place ground_clutter.gd:149 /
     woodland.gd:46, about 25 ms each), structure_view.gd:96 run (lod_surface mats.gd:1752,
     add_surface_from_arrays structure_view.gd:101), relay_door.gd:109 polling. No physics zones.
2. **55.610 s, 260.5 ms: the minimap bake.**
   - Main thread: **_draw hud_minimap.gd:444 > _draw_layer 448/451 > _draw_content 454/460 > _check_bake
     hud_minimap.gd:465 > hud_minimap.gd:417 for 237.8 ms**. Also decor bales building_farm.gd:537 (2.3 ms),
     grass _finish/_nodes_for/_mm grass.gd:1267-1352 (2.7 ms), and structure_view sliced build wait_to_finish
     sliced_build.gd:67 (5.2 ms).
   - Render thread: driver->fence_wait rendering_device.cpp:8218 for 86.9 ms after a 7 ms draw.
     The frame before it (115.5 ms) waited 78.7 ms in RenderingServer::sync while the render thread spent
     111 ms in driver->fence_wait: a GPU stall right after the first battle draw.

### The other in-battle frames over 50 ms (after 58 s)

- 58.559 s, 60.7 ms: **local_server.gd:526 _process > _write 562/633 > _write_to 634/637 > rename_absolute
  local_server.gd:642, 46.3 ms**: a file rename on the main thread. A sliced ruin build ran on worker threads
  (building_weathering.gd:760 ruin > ash 772/826 > part_with 868 > building_kit.gd:149/154 > mats.gd:2347/2318
  breathe > check sliced_build.gd:78 > wait sliced_build.gd:84).
- 69.246 s, 61.5 ms: decor _chunk_run decor.gd:203 > call decor.gd:212 > **_shadow_proxy mats.gd:1111 >
  shadow_proxy_node mats.gd:1119/1127 > add_surface_from_arrays mats.gd:1137, 32.9 ms**. The frame before
  it (43 ms): **_emit_group mats.gd:992 > add_surface_from_arrays mats.gd:1002, 35.7 ms**.
- 87.993 s, 54.5 ms: **_emit_group mats.gd:992 > add_surface_from_arrays mats.gd:1002, 45.2 ms**.
- 88.048 s, 62.0 ms: **_shadow_proxy mats.gd:1111 > shadow_proxy_node mats.gd:1127 > add_surface_from_arrays
  mats.gd:1137, 40.7 ms**.

Physics: no physics zones appear in any long frame. The physics step runs on the main thread and is under 0.2 ms.

## Loading frames over 250 ms (capture t < 52.6 s)

These are outside the battle, for the load-time thread:
- 4.930 s, 9856 ms: _on_game_start main.gd:842 > load_script main.gd:888 > load_threaded_get game_scripts.gd:37
  (4587 ms), then add_child main.gd:891 > world _ready world.gd:195 (4588 ms, of which terrain _init terrain.gd:61 took 1132 ms).
- 14.786 s, 328 ms: fx.gd:93 _prewarm (273 ms).
- 22.486 s, 499 ms: world.gd:2387 _process load tick (316 ms).
- 23.064 s, 3199 ms: _view_warm_up world.gd:2320 (2734 ms), plus many _rpc_join_ents world.gd:2266.
- 26.671 s, 1026 ms and 27.697 s, 293 ms: main thread _load_tick_steps world.gd:2423 (45 ms visible); workers run
  landform.gd:660/724 (about 200 ms each).
- 30.089 s, 282 ms: atmosphere.gd:1952 (143 ms). 30.963 s, 325 ms: trench_net.gd:111 (107 ms).
- 32.285 s, 404 ms: structure_view.gd:657 (343 ms).
- 34.708 s, 260 ms and 34.969 s, 282 ms: _load_tick_steps / terrain.gd:799 tick; workers build vehicle fittings
  (vm_core.gd:2646 grille > vehicle_fittings.gd:87-118 > vehicle_body.gd:268, 713 ms; _slats vehicle_fittings.gd:161/234, 427 ms).

## Files

- `hitch.jsonl`, `hitch_report.txt`: the run's --hitch-log and its summary (hitch_report.py).
- `game_stdout.log`: the game's output (SLOW BUILD / SLOW SCENERY / DECOR / READBACKS lines).
- `battle_frames.txt`: every in-battle frame over 50 ms, with the counts.
- `long_frames_all.txt`: every frame over 250 ms, with each thread's zones (>= 0.5 ms) nested.
- `long_frames_battle50.txt`: the same for frames over 50 ms after 58 s.
- `game_zones.csv`, `sim_zones.csv`: tracy-csvexport totals per zone (count, total, mean, max).
- `game_capture.txt`, `sim_capture.txt`: tracy-capture logs.
- `long_frames.py`: the analysis script (`python long_frames.py all.csv T0 LIM`, on an unwrapped `tracy-csvexport -u`).
