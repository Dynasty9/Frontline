# Sliced decor (p2fdeq 1ffd827) vs the "on" run

Same battle and capture as the "on" run (`tracy-fixes`): hosted `--relay`, 2560x1440 High, `--fixed-fps -1`, 2048 m, seed 3, team -1,
Tracy release template `bin\orig`, game and relay simulation captured, hitch log, 150 s. This build is 1ffd827 as pushed; the
hand-applied async-decor diff from the "on" run is gone (it is upstream now).

Window: from the first battle frame for 128 s (same length as the "on" window). Tracy inflates GDScript time 1.5-3x.

## Frames (main thread, Tracy)

| | "on" (p2fdeq + async diff) | sliced (1ffd827) |
|---|---|---|
| frames in window | 10017 | 10958 |
| > 33 ms | 13 | **2** |
| > 50 ms | 3 | **1** |
| > 100 ms | 1 | 1 |
| > 250 ms | 1 | 1 |
| first battle frame | 369 ms | 525 ms |
| worst after the first 3 s | 56.8 ms | **33.2 ms** |
| frames > 30 ms after the first 3 s | 9 | **1** |

Hitch log (no Tracy overhead, battle t 27-177): 12866 frames, >33/50/100 = 2/1/1, all three the first battle frame
(537 ms at t 27.7); no frame over 33 ms after it. Mean 86.3 fps, worst view system 15.1 ms.

The two sliced frames over 30 ms:
- **525 ms, the first battle frame**: 519.6 ms in `RenderingServer::sync`, all of it the render thread's first
  `render viewport` (517 ms). Main-thread script that frame is 5 ms (decor slice 1.1 ms). It is the GPU/pipeline first draw,
  not decor; it was 369 ms in the "on" run (it moves run to run, so I would not read the difference as a regression without
  a second pair).
- **33.2 ms at battle t ~42.6**: `light_probes._lay` 22 ms (`structures_near` 3.9 ms). The "on" run has the same `_lay` frames
  (31-34 ms) at the same battle time (t ~42). No decor in it beyond a 2 ms `_build_some`.

## Decor on the main thread

"On" run: three main-thread frames over 30 ms were decor, all `_make` -> `_fence` (decor.gd:1005 / 1243):
- 38.1 ms at 43.8 s (`_fence` 27.5 ms)
- 31.1 ms at 65.8 s (`_fence` 26.0 ms)
- 46.5 ms at 67.0 s (`_fence` 41.5 ms)

Ten more main-thread `_fence` / `_make` pieces of 13-25 ms fell in frames just under 30 ms. During the battle,
5888 `_make` calls ran on the main thread (5.3 s in all).

Sliced run, during the battle: **1** `_make` on the main thread (0.2 ms). The other 5445 ran on workers (1532 of them
`_fence`; worker max 91 ms, 26.3 s in all, which includes the slices' waits). No main-thread frame over 30 ms contains any
decor `_make`, `_fence` or `building_fences` piece. Per frame, the main-thread side (`_build_some` -> `_chunk_run` -> `slice`,
`sliced_build.gd:66/73`) is 1-2 ms.

The 303 main-thread `_make` calls in the sliced run all ran before the battle (capture t 24.5-47.6 s, under the loading
screen). The worst is 59 ms at 26.7 s.

## Loading screen (last 17.6 s before the first battle frame)

| | "on" | sliced |
|---|---|---|
| frames | 519 | 729 |
| > 33 ms | 103 | 89 |
| > 100 ms | 51 | 34 |
| > 250 ms | 5 | 0 |
| worst | 1073 ms | 203 ms |

Still choppy (100-200 ms frames at 30-32 s and 44-46 s), but nothing over 250 ms.

## Errors

None new. There is no "not inside tree", no RID, thread, Vulkan or p_image error, and no SCRIPT ERROR. Stdout has only the
usual shutdown leaks (5 SceneForwardClusteredShaderRD shaders never freed, and PagedAllocator pages in use). The process
exited with 0xC0000005 at shutdown, after the capture. Earlier runs on main and p2fdeq exited at shutdown too (0xC0000374),
so this is not new to this build.

## Town screenshot (battle t 60, `--focus-town --zoom=70 --nohud`)

`town_slices.jpg` and `town_on.jpg`. The flags are the same, but this build frames a different, closer crossroads than the
"on" run did. Present in frame: street lamps, traffic lights, bollards, awnings (striped and plain), post boxes, a hydrant,
bins, a parking sign, crates and bags at the shop fronts, and parked cars, all lit and shadowed. No fences or overhead wires
are in this frame. The fence pieces were built, though: 1612 `_fence` calls in this run against 1809 in "on".

## Files

- `slices_cmp.txt`: `compare.sh` over the battle window.
- `slices_long30.txt` and `on_long30.txt`: every frame over 30 ms after the opening, with every thread's zones.
- `slices_hitch_report.txt`: the hitch-log summary and SLOW BUILD lines.
