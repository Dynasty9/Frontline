# E: PR 616 at 2c319744 (WARM_SLICE_US 8 ms -> 40 ms) vs main 211c5a1b

The setup is the same as `../d`: clean exports, release template, 1440p High, seed 3, 2048 m, solo
`--local-server --prewarm=ready --curtain`, the watcher on, and the SWAT assets present. E1, E2r3 and M1 had nothing
else running. Another Godot was running during E2 and E2r2 (`*-contended/`), so they're left out.

| | M1 (main 211c5a1b) | E1 | E2r3 | D (8 ms slices; `../d`) |
|---|---|---|---|---|
| first soldier | built in 450 ms | **warmed in 1169 ms** | **warmed in 1006 ms** | warmed in 5274-5786 ms |
| client ready | 18.5 s | 18.4 s | 24.4 s | 23.1-24.1 s |
| last waited on | light probes 18.4 s | grass 18.4 s (light probes 18.2) | grass 24.4 s (street furniture 22.9) | grass |
| load frames >50 ms | 101, 15.0 s | 101, 14.7 s | 129, 17.7 s | 134-135, 19.3-19.5 s |
| worst load frame | 747 ms (20%, the soldier's clips) | 566 ms (29%) | 544 ms (30%) | 516-963 ms |
| the ~20% frame | 747 ms | 387 ms | 351 ms (20%), 314 ms (22%) | 348-372 ms |
| lift frame | 0.15 s, 0 compiles | 0.34 s, 126 compiles | 0.22 s, 121 compiles | 0.23-0.36 s |
| post-lift 30 s, worst | 0.12 s | 0.07 s | 0.14 s | 0.12 s |

With 40 ms slices, the warm-up takes about 1.0-1.2 s instead of 5.3-5.8 s. E1 was ready as soon as main (18.4 vs 18.5 s)
with a better worst frame (566 vs 747 ms). E2r3 was slow throughout (24.4 s): its menu already had 13 frames over 50 ms,
and nothing else ran on the machine, so it's this PC's variance rather than the warm-up. One more E run would settle
that. The ~0.95 s depot frame at 22% didn't show up as a single frame over 600 ms in either E run.
