[![A hedge and dry grass burning at dusk, with ash lying where the fire has passed.](https://raw.githubusercontent.com/Dynasty9/Frontline/de4c8bd6eb8ab86ccf20ba16c6ec5072e750002e/changelog/unreleased/deeper-fire-and-burning-houses/fire.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/de4c8bd6eb8ab86ccf20ba16c6ec5072e750002e/changelog/unreleased/deeper-fire-and-burning-houses/fire.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/de4c8bd6eb8ab86ccf20ba16c6ec5072e750002e/changelog/unreleased/deeper-fire-and-burning-houses/fire.webm)**: A hedge and dry grass burning at dusk, with ash lying where the fire has passed.
## What changed

Small fires looked like flat pictures standing in the grass, and flames were too even. This is a second pass over every kind of fire.

- **Flames have depth.** Each flame is up to three upright slices of filmed fire, one behind the other, picked by its size on screen. Small ones flare up, last a moment and die away, and no two in a row are the same height.
- **Grass fires are one line of fire.** Low fire runs along the front and joins the taller licks.
- **Houses burn from inside.** The room behind a window is on fire, flames come over the sill, smoke rolls out under the head of the window, and soot blackens the wall. A burnt-out window stays black.
- **Smoke.** Its outline is rougher, and a hard level line that showed in thick smoke against a bright sky is gone. That line was in every smoke column.
- **Ash** is finer and darker.

| Before | After |
| --- | --- |
| ![Grass fire at dusk, before](https://raw.githubusercontent.com/Dynasty9/Frontline/1c3bb997970e74730978e904b00729b44c9e1e6b/review/fire7/before/dusk_grass_low.jpg) | ![Grass fire at dusk, after](https://raw.githubusercontent.com/Dynasty9/Frontline/1c3bb997970e74730978e904b00729b44c9e1e6b/review/fire7/after4/dusk_grass_low.jpg) |
| ![Burning window, before](https://raw.githubusercontent.com/Dynasty9/Frontline/1c3bb997970e74730978e904b00729b44c9e1e6b/review/fire7/before/window_front.jpg) | ![Burning window, after](https://raw.githubusercontent.com/Dynasty9/Frontline/1c3bb997970e74730978e904b00729b44c9e1e6b/review/fire7/after7/window_front.jpg) |

Low effects and the browser keep their old flames.

The first fire pass went out in v2.12.0, so this has a changelog entry of its own. It also corrects the record of the explosions clip in that release: its name had been used before, so the presentation check failed on main and on every open pull request.

## Cost

Measured on the M4 Pro at Cinematic, 1728 x 1080, close to the fires, three runs each: 34.5 ms of graphics time against 33.8 ms on main. Runs of the same build differ by 1.1 to 1.2 ms. Measured at d59e156; the one change since is a few instructions at the end of the smoke shader.

## How I tested it

- [x] Every script compiles (no `SCRIPT ERROR` on import or in the films)
- [x] All 971 unit and typing tests pass, with a new one for burnt-out windows
- [ ] Multiplayer: not run, because nothing here is replicated

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
