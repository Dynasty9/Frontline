| Before | After |
| --- | --- |
| ![Before: The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.](https://raw.githubusercontent.com/Dynasty9/Frontline/f86bff984998b5a2f85965f1b376530191615d59/changelog/unreleased/no-grass-through-bridges/bridge-before.jpg) | ![After: The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.](https://raw.githubusercontent.com/Dynasty9/Frontline/f86bff984998b5a2f85965f1b376530191615d59/changelog/unreleased/no-grass-through-bridges/bridge-after.jpg) |

*The last planks of the bridge were under the bank's grass, with reeds growing through the deck; now it's clear from bank to bank.*

| Before | After |
| --- | --- |
| ![Before: The farm's fence and one of its poles stood on the road; now both stand beside it.](https://raw.githubusercontent.com/Dynasty9/Frontline/f86bff984998b5a2f85965f1b376530191615d59/changelog/unreleased/no-grass-through-bridges/farm-before.jpg) | ![After: The farm's fence and one of its poles stood on the road; now both stand beside it.](https://raw.githubusercontent.com/Dynasty9/Frontline/f86bff984998b5a2f85965f1b376530191615d59/changelog/unreleased/no-grass-through-bridges/farm-after.jpg) |

*The farm's fence and one of its poles stood on the road; now both stand beside it.*

## What changed

**Bridges.** The decks of the timber, Bailey, pontoon, rope and foot bridges lay just under the level of the banks, so grass covered their last few metres. They now lie just above it. Reeds along a river's edge no longer grow up through a deck; they still stand beside it.

**Farms.** Farm fences and power poles keep off country roads that pass close by. On the four maps I checked, fence pieces standing on a road went from 10 to none.

**Burnt-out vehicles.** When the fuel spilt round a wreck burned out, its black smoke turned at once into thick pale balls lit orange by a fire that was no longer there. It now thins away. A burning hull still pours black smoke.

**The screen's edge.** As the camera moved, thin grass that had just come into view was left as near-black specks down that side. Those pixels are now softened for the few frames until the picture settles. In the outermost three columns, dark pixels went from 7.2% to 1.3% on a slow camera and from 6.3% to 1.5% on a fast pan.

## What is left

- On a fast pan the outer 50 to 100 pixels are slightly soft for a moment.
- The pontoon's ramp plate sticks out a little past the side beam at one corner.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no shader errors
- [x] New unit tests: decks lie over the banks, no reeds under a bridge, fences and poles keep off the road, burnt-out fuel smoke thins without a glow. The shader budget and typing tests pass
- [x] Every kind of bridge, a marsh farm, vehicles burning out at night, and a slow and a fast camera, all at Cinematic on the MacBook Pro (M4 Pro)
- [x] The softened edge adds no measurable GPU time (30.2 to 30.3 ms with and without)
- [ ] Multiplayer: not applicable, no replication change

These are stills, so how the screen's edge looks in motion still needs a look in play. The farm picture was made before the last small changes to reeds, smoke and the screen's edge.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Two before and after pairs from the same cameras, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
