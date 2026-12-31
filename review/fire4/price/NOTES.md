Near view, 1728x1080, Cinematic, Apple M4 Pro. Old is 82a5d89, new is eb0689e with fire_cost.patch.
Every run starts measuring at battle time 6.03 s (same_start.patch in both builds) and lasts 10 s.
Median GPU ms:

| Round | Old | New | No flames | No ash | Neither |
| --- | --- | --- | --- | --- | --- |
| 1 | 32.47 | 32.69 | 32.52 | 32.58 | 32.12 |
| 2 | 32.63 | 32.72 | 32.03 | 32.57 | 32.08 |
| 3 | 31.60 | 33.20 | 32.29 | 32.67 | 32.76 |
| Mean | 32.23 | 32.87 | 32.28 | 32.61 | 32.32 |

Median frame ms:

| Round | Old | New | No flames | No ash | Neither |
| --- | --- | --- | --- | --- | --- |
| 1 | 36.48 | 36.46 | 37.23 | 37.28 | 36.77 |
| 2 | 36.77 | 37.43 | 36.75 | 37.26 | 36.76 |
| 3 | 35.73 | 37.80 | 36.62 | 37.19 | 37.62 |

unmatched/ holds a first set of 16 runs, not to be compared: --perf-at counts wall time
after loading, so they began measuring at different battle times.
