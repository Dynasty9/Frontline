# F: PR 619 (claude/load-minimap-bake 870b9532, the minimap bake behind the loading screen) vs main 211c5a1b

The setup is the same as `../e`. F1 and the Tracy capture TF had nothing else running. Main control: `../e/M1`.

| | M1 (main) | F1 | TF (Tracy) |
|---|---|---|---|
| client ready | 18.5 s | 19.1 s | 34.7 s |
| lift frame | 150 ms, 0 compiles | **63 ms, 1 compile** (next 54 ms) | 64 ms, 0 compiles |
| worst frame in the 30 s after the lift | 116 ms (t=7.6) | 68 ms (t=15.5) | 67 ms (t=5.0); none over 200 ms |
| load frames >50 ms | 101, 15.0 s | 102, 15.7 s | Tracy: 122, 19.1 s, none over 1 s |
| worst load frame | 747 ms | 826 ms (20%, the soldier: F has no PR 616) | 906 ms (18%) |

**Does `hud_minimap` `_bake_static` still run after the lift? Yes, but in slices.** Every `_bake_static`,
`_make_ground` and `_make_base` call in TF is after the lift (64.03 s); there are none before it
(`TF/minimap_zones.txt`):

- `_bake_static` (hud_minimap.gd:343): 4 calls, 47 ms in all.
- `_make_base` (hud_minimap.gd:264): 12 calls, 315 ms in all, the longest 28 ms (Tracy).
- The first call lands in the frame right after the lift (64.08 s, 26 ms) and the rest within about 0.5 s.

So the old 243-348 ms single post-lift frame is gone. No post-lift frame is over 200 ms, and the plain run's worst is
68 ms. But the bake isn't behind the curtain in this run: it starts after the lift and runs as about 13 slices of
up to 28 ms (Tracy) in the next half second.
