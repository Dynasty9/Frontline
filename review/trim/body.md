| Before | After |
| --- | --- |
| ![Before: The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors](https://raw.githubusercontent.com/Dynasty9/Frontline/5a671b593b36013cbc3241da8915ef94d40d6bc3/changelog/unreleased/worn-edges-on-buildings/bunker-door-before.jpg) | ![After: The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors](https://raw.githubusercontent.com/Dynasty9/Frontline/5a671b593b36013cbc3241da8915ef94d40d6bc3/changelog/unreleased/worn-edges-on-buildings/bunker-door-after.jpg) |

*The back of a Coalition bunker: a chipped, rain-marked roof slab and bolted steel doors*

| Before | After |
| --- | --- |
| ![Before: A brick house's window: a cracked, chipped lintel over it and a stained sill under it](https://raw.githubusercontent.com/Dynasty9/Frontline/5a671b593b36013cbc3241da8915ef94d40d6bc3/changelog/unreleased/worn-edges-on-buildings/house-window-before.jpg) | ![After: A brick house's window: a cracked, chipped lintel over it and a stained sill under it](https://raw.githubusercontent.com/Dynasty9/Frontline/5a671b593b36013cbc3241da8915ef94d40d6bc3/changelog/unreleased/worn-edges-on-buildings/house-window-after.jpg) |

*A brick house's window: a cracked, chipped lintel over it and a stained sill under it*

## What changed

Buildings get their first trim sheet: one picture of nine strips (chipped cast concrete, a rained-on top, bolted plate, a weld, steel angle, flat bar) that the building code lays along matching edges. The rounded edges, chips, bolts and rust are in the picture, so the parts under them are plain boxes, and everything it dresses is one surface however many strips show.

This is a trial on two buildings:

- **The Coalition's concrete bunker:** its roof slab's edge, the frames round its firing slits, its doorway, its steel doors (screwed-on frame, bolted straps, a weld), the hatch and the step irons. The side's camouflage goes over it.
- **Brick houses:** window sills, concrete lintels, the band under the eaves and doorsteps.

The sheet is drawn by `tools/bake_trim_sheet.py` over the game's own cast concrete, so there is nothing new to license. The Rebels' log bunker, plaster and stone houses, vehicles and soldiers are unchanged.

Up close, three things are still plain: the door rivets are flat rings, not raised heads; the slab's tie holes are flat dots; and house sills and steps lost a small bevel.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] Ran the `defense` scenario headless with no `SCRIPT ERROR`
- [x] Unit tests for buildings, batching, levels of detail, shader limits and materials pass, with a new one that checks the strips match the tool that draws them and that nothing is stretched
- [x] The typing test and the GDScript and Python lints pass
- [x] Compared each view before and after on an Apple M4 Pro, Forward+, Cinematic
- Not measured: frame rate. Nothing replicated changed, so multiplayer wasn't run.
