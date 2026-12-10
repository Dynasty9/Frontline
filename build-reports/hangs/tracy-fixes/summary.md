# Tracy before/after: p2fdeq fixes and async decor meshes (2026-12-10)

- **before** = origin/main 9fcd1102b (PR 606 + 607), from the long-freeze capture (`../tracy-main/`).
- **on** = origin/claude/project-thread-p2fdeq 79676b106, plus the async decor-mesh diff applied uncommitted
  (Mats.MeshJob: decor's merged meshes made on a WorkerThreadPool task).
- **off** = the same build, run with `FL_ASYNC_MESH=0` (decor meshes on the main thread again; everything else the same).

All three runs are the same battle: hosted `--relay`, 2560x1440, High, `--max-fps 0 --fixed-fps -1`, 2048 m, seed 3,
`--team=-1`, FL_DEBUG_SLOW_BUILD/DECOR/READBACK on. Each was exported with the original Tracy template (bin\orig), with
both the game and relay processes captured and the hitch log on. on and off are `--quit-after=150`; before is 330 s,
cut to the same battle window. The runs weren't elevated, so there are zones only. Tracy inflates GDScript time 1.5-3x.

Window: from the end of loading (the hitch log's `from`) to battle t 150, mapped to capture time through the hitch log's
`at` (capture t = battle t + 22.15 s before, + 20.9 s on, + 21.45 s off).

## 1. Did it run cleanly?

- No new errors in either fix run, and nothing about meshes, RIDs, threads or Vulkan. Both runs have the same
  shutdown leak messages as before (`PagedAllocator ... GeometryInstance...`, `shaders ... never freed`), and all three
  exit with 0xC0000374 (heap corruption) at shutdown, after the battle: that happens on main too.
- The on run has 2 `_texture_2d_update: p_image is null` errors, both while loading (at startup and at load t 11).
  The same error appears in older runs of main (39 in Run A on 6a8a038c7), so it isn't from this diff.
- Town screenshots at battle t 60-68 (`town_on.png`, `town_off.png`, normal Godot build, `--focus-town --zoom=70`):
  both towns are complete, with street lamps, bollards, traffic lights, fences, awnings, benches, bins, market stalls
  and their shadows all drawn. Nothing is missing, black or unshaded. The two shots face different ways because the
  camera's yaw isn't fixed by the switches.

## 2./3. Numbers over the battle window

| | before (main 9fcd110) | on (async meshes) | off (FL_ASYNC_MESH=0) |
|---|---|---|---|
| window (s of battle) | 118.9 | 128.0 | 122.4 |
| frames | 9559 | 10017 | 8424 |
| > 33 ms | 20 | 13 | 15 |
| > 50 ms | 7 | 3 | 6 |
| > 100 ms | 3 | 1 | 3 |
| > 250 ms | 2 | 1 | 0 |
| first battle frame | 2060 ms | 369 ms | 122 / 150 / 126 ms (3 frames) |
| max after the opening (first 3 s) | 62.0 ms | 56.8 ms | 97.4 ms |
| p50 / p95 / p99 | 11.9 / 13.7 / 20.0 | 12.7 / 13.6 / 16.2 | 14.5 / 16.7 / 17.6 |
| hitch log: frames > 33/50/100 | 28 / 7 / 3 | 18 / 6 / 1 | 25 / 5 / 3 |
| hitch log: worst | 2076.9 ms | 381.3 ms | 153.0 ms |

The off run drew slower throughout (p50 14.5 vs 12.7 ms, 4533 RenderingServer::sync waits over 10 ms against 1299 in
on). That looks like a slower GPU stretch, not the decor change, so compare its spikes rather than its percentiles.

### The targets

| zone (main thread) | before | on | off |
|---|---|---|---|
| decor add_surface_from_arrays (mats _emit_group) over 10 ms | 10 (max 45.2 ms, mats.gd:1002) | **0** (max 2.3 ms on the main thread; the worker's `_build` mats.gd:1058 takes up to 54.5 ms, 48 over 10 ms) | 12 (max 34.4 ms, mats.gd:1132) |
| decor add_surface_from_arrays (mats _shadow_proxy) over 10 ms | 14 (max 40.7 ms, mats.gd:1137) | **0** (main max 2.3 ms, mats.gd:1267, 3 calls) | 15 (max 31.1 ms, mats.gd:1267) |
| _shadow_proxy / _emit_group, whole step | 52.0 / 49.0 ms max (25 / 14 over 10 ms) | 3.5 / 1.9 ms max | 41.3 / 37.1 ms max (29 / 13 over 10 ms) |
| DECOR slow step (> 8 ms) lines | - | 5 (`_job_step`, 8.4-10.2 ms) | 65 (29 _emit_group, 36 _shadow_proxy, up to 61.5 ms) |
| minimap `_check_bake` / `_bake_static` | **237.7 ms** once (hud_minimap.gd:313/439) | max 3.3 ms (hud_minimap.gd:363) | max 2.7 ms |
| local_server `rename_absolute` | **46.3 ms max on the main thread**, 19 over 10 ms | on a worker (max 24.7 ms); none on the main thread | on a worker (max 14.0 ms); none on the main thread |

So the decor part is what takes the 30-45 ms merged-mesh frames off the main thread (on vs off), and the p2fdeq
commits alone fix the minimap bake and the heartbeat rename (both gone from the main thread in on and off).

### What's left

- **on, first battle frame, 368.8 ms (capture 43.0 s):** the main thread waits in RenderingServer::sync for
  356 ms; the render thread is in render viewport renderer_viewport.cpp:864 for 329 ms. During it, a worker sits in
  a sliced structure build: scar structure.gd:1496 > building_weathering.gd:214 > plate 226 > building_kit.gd:172/173/
  123/136 > part mats.gd:2477 > breathe 2478/2448 > check mats.gd:2456 > **sliced_build.gd:87, 380 ms**. That's the
  same pattern as before's 2060 ms first frame, much shorter: the render thread and a sliced build still seem to wait
  on each other.
- **on, 46.5 s, 56.8 ms:** sync 47 ms while render viewport takes 55 ms; a worker is in spill structure.gd:1679 >
  building_weathering.gd:697/728 > part mats.gd:2477 > breathe mats.gd:2369/2448 (59 ms). The same interlock, smaller.
- **off, 63.2 s (97.4 ms), 63.9 s (92.8 ms), 64.1 s (50.1 ms):** one decor piece built on the main thread:
  decor _chunk_run decor.gd:203 > _make decor.gd:249/1005 > _fence decor.gd:1243/1399 > bay 1407 >
  building_fences.gd:84 > **_improvised building_fences.gd:122, 83-88 ms**. This is building the piece, not making its
  mesh, so it isn't touched by the diff and could happen in on too (on didn't build that fence in its window).
- off's 3 frames of 122-150 ms at the start of its window are the first battle frames.

## Files

- `summary.md`: this file.
- `on_cmp.txt`, `off_cmp.txt`, `before_cmp.txt`: frames and target zones per window (compare.sh).
- `on_long50.txt`, `off_long50.txt`, `on_long250.txt`: every frame over 50 / 250 ms with each thread's zones nested.
- `on_hitch_report.txt`, `off_hitch_report.txt`, `on_hitch.jsonl`, `off_hitch.jsonl`.
- `on_game_stdout.log`, `off_game_stdout.log`.
- `town_on.png`, `town_off.png`.
- `compare.sh`.
- The .tracy files (on 697 MB + 236 MB, off similar) stay in `D:\tracy-godot\run\hangs-fix\{on,off}`.
