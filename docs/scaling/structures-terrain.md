# What the host keeps in memory: structures and terrain

Measured with `--memory-census` (scripts/test/memory_census.gd), which prints, by script variable, what a battle holds:

```
godot --headless --fixed-fps 30 --path . -- --aivai --seed=3 --map-size=2048 --perf-at=2 --perf-ticks=60 --quit-after=6 --memory-census
```

It counts containers and objects by estimate, so the figures below are the drop in the engine's static memory when
each was let go of in turn at the end of the same run (2 km AI battle, seed 3, 12,329 structures, 1,548 MB in all).

| What | MB |
| --- | --- |
| Routes (`nav/`): three rasters 113, `cell_objs` 89, the boat grid 70, HNav's copies of the ground 63, its dictionaries about 135, kinds and heat 17 | 487 |
| Structures' collision: 11,769 StaticBody3D 45, 17,285 CollisionShape3D 27 and their BoxShape3D 38 | 110 |
| Structures themselves (7.3 KB each: 4.1 KB of script variables, 1.2 KB of Node3D, the rest empty arrays and dictionaries), without what follows | 94 |
| Structures' parts and the cells they block | 25 |
| Terrain: heights 67, two slope maps 34, thirteen byte layers 55, the last biome kept for a reload 8 | 164 |

About 600 MB of the rest is there before any map. The game's compiled scripts take most of it with the editor's build of
Godot, and 138 MB were pictures that scripts preloaded, kept in full even without a renderer.

## Collision bodies without nodes

`StructureBody` makes each structure's body on the physics server, with boxes shared by size, and a line that strikes
it names the `Structure` itself.

| `--aivai --seed=3` | Before | After |
| --- | --- | --- |
| 2 km: static memory | 1,548 MB | 1,448 MB |
| 2 km: nodes | 41,595 | 12,541 |
| 3 km: static memory | 2,590 MB | 2,403 MB |
| 3 km: nodes | 78,846 | 24,227 |

Battles are the same to the tick: the test port's hashes every 15 s match main's on attack s3, breach s2, tank s1,
tactics s5, stress s3, collapse s1, trenches s1, bridges s1, and AI battles s3 (2 km) and s7 over four minutes.
What's left of the nodes is one per structure, half of them trees.

## Pictures only where there's a view

A `preload` holds its picture in every process that compiles the script, so a headless host held 40 photographs it never
drew. `Pictures.of` reads them when asked and a view takes them all as it's built, with the menu's loader threads
reading them ahead as they do the ground's. All 176 material presets come out the same as before.

| `--aivai --seed=3` | Bodies only | And pictures |
| --- | --- | --- |
| 2 km: static memory | 1,448 MB | 1,312 MB |
| 3 km: static memory | 2,403 MB | 2,267 MB |

## Looked at and left

- The terrain's thirteen byte layers (55 MB at 2 km) are mostly noughts, but every one is handed to native code and the
  routes by name. Packing the seven yes-or-no ones into bits would save about 25 MB and touch all of those.
- The heights (67 MB) and slopes are needed to the bit for battles to stay the same, so they can't be made coarser.
