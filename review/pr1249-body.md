| Before | After |
| --- | --- |
| ![Before: Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.](https://raw.githubusercontent.com/Dynasty9/Frontline/24a1b6e98c944a6640d4afb75936d18f781eb476/changelog/unreleased/camouflage-nets-hold-together/net-before.jpg) | ![After: Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.](https://raw.githubusercontent.com/Dynasty9/Frontline/24a1b6e98c944a6640d4afb75936d18f781eb476/changelog/unreleased/camouflage-nets-hold-together/net-after.jpg) |

*Pieces of the net hung loose below its edge on bare cords; now the whole edge is ragged and joined up.*

## What changed

The edge of a camouflage net was cut by a pattern that took no account of what was still joined on, so pieces of the net hung in the air beside it, each with its own shadow on the ground. The fraying now runs in from the edge, so nothing can be left hanging loose. The two sides of a corner match where they meet, and no leaf hangs by a thread.

The bare cords that showed below the leaves are gone as well. From further away they broke into rows of dots.

This covers the net over a base and the net over dug-in positions.

## What is left

- In the shade beside the near corner post there are still three small gaps where the tent wall shows through.
- A few small spots of light fall inside the net's shadow, where the sun comes through its slits.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no script or shader errors
- [x] The shader budget test passes
- [x] A base from two sides at Cinematic on the MacBook Pro (M4 Pro), and the net alone from four sides
- [ ] Multiplayer: not applicable, no replication change

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One before and after from the same camera, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
