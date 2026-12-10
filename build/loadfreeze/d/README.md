# PR 616 (first soldier's clips fitted a few per frame) vs main

- D: claude/load-soldier-warmup-frames 6961b3db (PR 616).
- M: origin/main ddaa133f (PR 612 merged), the control.

Each build was exported from a clean worktree with its own native lib. The setup matches `../abc`: release template,
1440p High, seed 3, 2048 m, solo `--local-server --prewarm=ready --curtain`, FL_DEBUG_LOAD=1,
`--hitch-log --hitch-ms=50` and the watcher. The SWAT infantry assets are on this PC, so the warm-up path ran.

Another thread's `--aivai` renders (Frontline-maps) overlapped M1, D2 and TD, so those runs are in `*-contended/`
and left out of the numbers. I repeated them in quiet gaps as M2, D3 and TD2, which were clean, as was D1.

## Results

| | M2 (main) | D1 | D3 | TD2 (D, Tracy) |
|---|---|---|---|---|
| first soldier | built in 439 ms | warmed in 5786 ms | warmed in 5274 ms | warmed in 7301 ms |
| client ready | 19.4 s | 24.1 s | 23.1 s | 36.5 s |
| last waited on | light probes 19.4 s (street furniture 17.9, scenery in view 15.2) | grass 24.1 s (street furniture 23.3) | grass 23.1 s (light probes 22.1) | grass 36.5 s (street furniture 32.4) |
| load frames >50 ms | 103, 15.9 s | 135, 19.5 s | 134, 19.3 s | 116, 16.7 s (Tracy count: 121, 18.0 s) |
| worst load frames | 971 ms (22%), 779 ms (20%) | 963 ms (22%), 448, 438 | 516, 433, 415 | 746, 515, 481 ms (none over 1 s) |
| frame at 20% loaded (main: the soldier's clips) | 779 ms | 372 ms | 348 ms | 450 ms |
| lift frame | 0.41 s, 125 compiles | 0.36 s, 125 | 0.23 s, 101 | 0.25 s, 56 |
| post-lift 30 s, worst | 0.09 s | 0.12 s | 0.12 s | 0.08 s |
| SCRIPT ERROR | 0 | 0 | 0 | 0 |

**Is `mixamo_clips` install/_retarget still in a big frame?** No. In TD2 every `mixamo_clips.gd` zone was counted
(`TD2/mixamo_zones.txt`):

- `prepare` (mixamo_clips.gd:51) runs in 57 frames, 633 ms in all, with the longest call 28.5 ms.
- `_retarget` (mixamo_clips.gd:128/220) has 139 calls, 400 ms in all, the longest 25.8 ms.
- `install` (mixamo_clips.gd:76) has one call of 2.4 ms. On main it was 0.29 s plus 0.31 s of `_retarget` in one frame.

Among the frames over 250 ms, `prepare -> _retarget` shows up only as 18.7 ms in the 279 ms frame at 27.68 s (netting
tents and fences). When the soldier is built (33.32 s, 317 ms), the frame holds `skinned_rifleman.gd:118 swat_material`
(34 ms) and `world.gd:2392 build` (24 ms), not clip fitting.

The cost: the first soldier now takes 5.3-5.8 s to warm, against 0.44 s built in one go. Client ready is about 4 s
later than main (23.1-24.1 s vs 19.4 s), and the last thing waited on is grass, not light probes. The D runs also had
more frames over 50 ms (134-135 vs 103), though most of them are short.

D1's 963 ms frame at 22% is the scenery-merge frame (`mats.gd _flat -> stored_normal`, `model_lod.gd distant_later`).
Main has it too (971 ms in M2), and in TD2 it's 746 ms at 28.17 s. It isn't the soldier.

TD2's other frames over 250 ms, in order:

- paving warm-up in the menu (`world.gd:293 warm_models` -> `mats.gd paving`, 313 ms)
- `fx.gd:65 vfx _make_materials`
- `_view_breath` -> `_scenery_patch` (208 ms)
- `_surface_ready` -> `_ground_rect_bounds`
- `show_carved` and the water tiles
- scenery merges
- `_wet_banks`
- `distant_forest fix_alpha_edges`
- `trench_net rebuild`
- `vm_core _road_wheel -> get_mat`
- the lift itself: `hud_minimap.gd:313 _bake_static` (243 ms, after the lift)

Every plain run of both builds (the release template) prints 28-43 engine errors,
`Condition "p_image.is_null() || p_image->is_empty()"` in `_texture_2d_update` (texture_storage.cpp:1617). They are
there on main and in the earlier abc runs (13-33 each) too, so they predate D. The Tracy build prints none.
