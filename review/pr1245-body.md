| Before | After |
| --- | --- |
| ![Before: The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground.](https://raw.githubusercontent.com/Dynasty9/Frontline/4084f2e27334678cfe042b40eece54fcd026437c/changelog/unreleased/base-masts-stand-on-the-ground/base-before.jpg) | ![After: The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground.](https://raw.githubusercontent.com/Dynasty9/Frontline/4084f2e27334678cfe042b40eece54fcd026437c/changelog/unreleased/base-masts-stand-on-the-ground/base-after.jpg) |

*The mast's wires ended at white blocks floating beside the base; now they run to pickets in the ground.*

| Before | After |
| --- | --- |
| ![Before: The weed left by the tide was a band of hard dots; now it lies in uneven clumps.](https://raw.githubusercontent.com/Dynasty9/Frontline/4084f2e27334678cfe042b40eece54fcd026437c/changelog/unreleased/base-masts-stand-on-the-ground/beach-before.jpg) | ![After: The weed left by the tide was a band of hard dots; now it lies in uneven clumps.](https://raw.githubusercontent.com/Dynasty9/Frontline/4084f2e27334678cfe042b40eece54fcd026437c/changelog/unreleased/base-masts-stand-on-the-ground/beach-after.jpg) |

*The weed left by the tide was a band of hard dots; now it lies in uneven clumps.*

## What changed

**Base masts.** The wires of a base's radio mast are fastened at roof height, but the roof is too small for all of them. Four of the six concrete anchor blocks hung in the air beside the base, bright white in the sun, and threw square black shadows on the ground. Wires that reach past the roof now run on down to pickets in the ground. The mast on the research post and the one on the depot stand on wide roofs and are unchanged.

**Beach weed.** The dark line the tide leaves was drawn in specks about a finger wide with hard edges, which showed as a dotted pattern from the command camera. It is now drawn in soft clumps a hand or two across.

## What is left

- The wires pass through the camouflage net, as the mast itself does. It hardly shows at play distance.
- Close up, the thinnest stretches of weed look a little like a stain.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no script or shader errors
- [x] New unit test: no anchor of a mast beside a small roof hangs in the air. The building, waterside, shader budget and typing tests pass
- [x] A base from two sides and in haze, and a beach near and far, all at Cinematic on the MacBook Pro (M4 Pro)
- [ ] Multiplayer: not applicable, no replication change

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Two before and after pairs from the same cameras, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
