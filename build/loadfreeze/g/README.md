# G: main cdb5c5d0 vs 211c5a1b, solo load as a player gets it

The setup is the same as `../e`: release template, 1440p High, seed 3, 2048 m, solo
`--local-server --prewarm=ready --curtain`, and the watcher on. All runs had nothing else running. M1 is the earlier
run of 211c5a1b (`../e/M1`), and M3 is a fresh run of 211c5a1b in the same hour as G1 and G2.

Between the two commits: #621 (river banks, roads and water over several frames), #616 (the first soldier's
animations), #610 (minimap, perf readout and model builds), #620 and #618 (effects and distant woods in the menu).
**So this compares five PRs at once, not #610 alone.**

| | M1 (211c5a1b) | M3 (211c5a1b) | G1 (cdb5c5d0) | G2 (cdb5c5d0) |
|---|---|---|---|---|
| client ready | 18.5 s | 19.5 s | **24.4 s** | **25.1 s** |
| frames from load start to ready (LOAD view line) | 262 | 262 | **457** | **504** |
| last waited on | light probes 18.4 s | light probes 19.5 s | grass 24.3 s (street furniture 21.4, in view 21.0) | grass 25.1 s (street furniture 22.1, in view 22.1) |
| load frames >50 ms | 101, 15.0 s | 104, 16.0 s | 141, 17.9 s | 141, 17.5 s |
| worst load frame | 747 ms (20%) | 930 ms (22%, the depot) | 543 ms (30%) | 419 ms (30%) |
| vp: scenery construction | 7614 ms x247 | 8251 ms x247 | 11195 ms x442 | 11605 ms x489 |
| models: all structures | 6902 ms x**1684** | 7420 ms x**2046** | 9437 ms x**3495** | 9593 ms x**3423** |
| lift frame | 150 ms | 172 ms | none over 50 ms | none over 50 ms |
| post-lift 30 s, worst | 116 ms | 74 ms | 86 ms | 72 ms |

Yes, it happens on the PC too. cdb5c5d0 takes 1.75-1.9x the frames (457-504 vs 262) and builds 1.7-2x the structure
models before the lift (3423-3495 vs 1684-2046). Client ready is 5-6 s later. The worst frames are lower (419-543 ms
vs 747-930 ms), and the lift and post-lift are cleaner. The extra frames are mostly short: 40 more frames over 50 ms,
only about 2 s more in total. The wait moved from light probes to grass, and the in-view scenery finishes later
(21-22 s vs 14-15 s).
