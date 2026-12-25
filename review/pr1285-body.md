| Before | After |
| --- | --- |
| ![Before: A far tracer was a row of dots; now it is one thin line.](https://raw.githubusercontent.com/Dynasty9/Frontline/8cf9fe6a48b1eacd888154ff25a1849881d183c4/changelog/unreleased/thin-lines-stay-whole/tracers-before.jpg) | ![After: A far tracer was a row of dots; now it is one thin line.](https://raw.githubusercontent.com/Dynasty9/Frontline/8cf9fe6a48b1eacd888154ff25a1849881d183c4/changelog/unreleased/thin-lines-stay-whole/tracers-after.jpg) |

*A far tracer was a row of dots; now it is one thin line.*

| Before | After |
| --- | --- |
| ![Before: Parachute lines were dashed with gaps; now they run whole down to the man.](https://raw.githubusercontent.com/Dynasty9/Frontline/8cf9fe6a48b1eacd888154ff25a1849881d183c4/changelog/unreleased/thin-lines-stay-whole/lines-before.jpg) | ![After: Parachute lines were dashed with gaps; now they run whole down to the man.](https://raw.githubusercontent.com/Dynasty9/Frontline/8cf9fe6a48b1eacd888154ff25a1849881d183c4/changelog/unreleased/thin-lines-stay-whole/lines-after.jpg) |

*Parachute lines were dashed with gaps; now they run whole down to the man.*

## What changed

Tracers, sparks, muzzle flashes, rain and snow were all meant to be drawn at least about a pixel wide, however far off. That never worked: the shaders work out how wide a pixel is from a number that is negative on Vulkan and Metal, so the least width came out below zero and was ignored. Anything thinner than a pixel then broke up into dots.

- **Tracers and sparks** use the number without its sign. The widths they had been given were never seen working and turned out far too heavy, so they are cut to about a third: a thin whole line, and short fine streaks.
- **Parachute and flare lines** are drawn with a new thin cord shader. It keeps a cord just over a pixel wide and makes it fainter to make up for it.
- **Rain, snow and muzzle flashes** get the same correction.

## What is left

- Close up, a tracer still has a small flat cap at its tip, about 10 pixels wide against 8 before.
- Sparks bunch into a small bright clump where they hit a vehicle.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no script or shader errors
- [x] New unit test: no shader takes the projection's height with its sign. The shader budget, paradrop and typing tests pass
- [x] Night gunfire from afar and close up, a parachute drop, rain and snow, before and after with the same cameras, all at Cinematic on the MacBook Pro (M4 Pro). Rain and snow look the same as before
- [x] The frame rate shown in the pictures is the same before and after (single readings on a shared Mac, not a benchmark)
- [ ] Multiplayer: not applicable, no replication change

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Before and after pairs from the same cameras, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
