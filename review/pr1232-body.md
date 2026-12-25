| Before | After |
| --- | --- |
| ![Before: The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.](https://raw.githubusercontent.com/Dynasty9/Frontline/be9184482834a5fa09d309dbb203ea68b05bc8d5/changelog/unreleased/shell-bursts-throw-soil/before.jpg) | ![After: The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.](https://raw.githubusercontent.com/Dynasty9/Frontline/be9184482834a5fa09d309dbb203ea68b05bc8d5/changelog/unreleased/shell-bursts-throw-soil/after.jpg) |

*The same barrage: hanging strands and smoke stuck on pale discs before, flying soil and smoke rising from brown dust now.*

## What changed

**Thrown earth.** The earth in a shell burst was drawn with a pattern stretched along each sheet, so it read as combed hair. The pattern is now laid out by the metre and the sheets carry lumps of soil, lit from above, that break apart as they fly.

**Smoke and dust.** The dark smoke of a shell stood on a pale, flat disc. Its foot now sinks into the dust it rose from, and climbs back to the crater once the dust has settled. Dust from grass and dry ground is browner and less bright. Mud, rubble, roads and snow keep their own colours.

## What is left

- The thickest part of a burst is still a rather flat brown, most of all at dusk.
- Some sheets of earth still end in a thin straight line.
- Dust at dusk leans to grey-green.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no shader errors
- [x] The shader budget and typing tests pass
- [x] The same barrage at Cinematic on the MacBook Pro (M4 Pro), by day and at dusk, and an AI battle in marsh at dawn
- [ ] Multiplayer: not applicable, no replication change

The renders were made with this change on top of a slightly older main. Effects don't replay exactly from run to run, so single puffs differ between the two pictures. Stills can't show flicker over time.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] A before and after pair of the same moment, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
