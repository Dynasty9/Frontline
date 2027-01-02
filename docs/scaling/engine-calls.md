# What calls between the library and the engine cost

The battle's sums are native (`native/`), and talk to the engine through godot-rust. A sampling profile of the
whole process (2 January 2027: Linux `perf` on a release build of Godot 4.8 with its function names kept, the 900-man hills battle of
[memory-pages.md](memory-pages.md)) is the first to show what the scripts' own profiler can't: the engine's and godot-rust's share.

| | share of the process's time |
| --- | --- |
| Running GDScript: the interpreter, copying and clearing its values | about 50 % |
| Our library | 21 % |
| of which godot-rust's checks on each call: is this the main thread, is that object still there | about 10 % |
| Memory handed out and taken back | 6 % |
| Numbering the world's children, for the engine's order of processing | 1.5 to 2.4 % |

## The checks are off in the game, on in the tests

`native/Cargo.toml` builds without them (`safeguards-release-disengaged`). The tests' library keeps them
(`tools/build_native.py --checks`, `.github/actions/godot`), where a slip is an error in the output. Without them
it may be a crash. What makes that safe here:

- an entity that leaves the battle is kept four minutes before it's freed (`World._graveyard`);
- what keeps a node from one tick to the next asks `is_instance_valid()` itself before using it. **New code must too;**
- the library's own threads are given plain figures, never engine objects.

Every test was played with the checks on and none of them struck. If the game crashes in the library, build it with `--checks` and play the
battle again from its recording: the sums are the same.

Paired runs against main, median of three (two for the last), mean tick, ms:

| Battle | main | this |
| --- | --- | --- |
| 900 men, 40 vehicles | 17.70 | 16.03 |
| 480 men, 20 vehicles | 8.10 | 7.35 |
| 160 men, 65 vehicles | 7.15 | 6.65 |

## Structures have a node of their own

The engine keeps a node's children numbered, and numbers them all again once one has joined or left and the
order of processing is asked for. With 13,250 structures, men and vehicles straight under the world, each shell fired and each wall down
had that done before the next frame: 0.3 ms a frame on average, in a few frames of over a millisecond. It falls
outside the tick, so the table above doesn't show it. The structures now hang from `World/Structures` (`World.house`), and
it's gone from the profile.

All nine of `tools/same_battle.py`'s battles are identical with both changes.
