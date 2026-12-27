# What the routes' maps hold in memory

Measured with `--memory-census` as in [structures-terrain.md](structures-terrain.md): `--aivai --seed=3 --map-size=2048`,
2 s in. Newest first.

## 25 December 2026: one copy of the ground, and a number for what stands in a cell

| 2 km battle's host | before | now |
| --- | --- | --- |
| all static memory | 1,314 MB | 1,183 MB |
| `Nav.cell_objs`, what stands in each cell | 88 | 21 |
| the route graphs' own copies of the ground (`HNav._solid`, `_weight`) | 63 | 0 |

- A graph kept its own copy of its grid to tell which cells really changed. The grid notes that itself now
  (`NavRaster.changed`), and the graph reads the grid's arrays. (The census still lists `_solid` and `_weight` under
  `hnav.gd`: they're the grid's, found there first.)
- A cell with one thing in it holds a number, one with several a packed array of them, where each held a list of lists.
- Battles play out the same: 75 of 75 checksums over 150 s, seeds 3 and 7.

A trap met on the way: appending to `(value as PackedInt64Array)` appends to a copy, and the third thing in a cell was
lost. The count of entrances the log prints for each graph gave it away; now a test does.

Still there: the grids' regions 50 MB, the graphs' dictionaries by node (`node_cl` 37, `cl_mids` 32, `mids` 29,
`node_base` 29), and the boats' grid about 70 (engine memory, so not in the census). The first and last of the
dictionaries could be arrays, as ids run from 1. The boats' grid wants a search of its own that settles equal ways as
Godot's does.
