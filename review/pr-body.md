[![A burning tank blows up and leaves a column of black smoke](https://github.com/Dynasty9/Frontline/blob/65c7e8bb141d4be45ad646a3f837db962204f5fa/changelog/unreleased/explosions-and-smoke/strikes-poster.jpg?raw=true)](https://github.com/Dynasty9/Frontline/blob/65c7e8bb141d4be45ad646a3f837db962204f5fa/changelog/unreleased/explosions-and-smoke/strikes.webm?raw=true)

Click the picture for the 10 second clip.

## What changed

Stacked on #1404, so merge that one first.

- Everything that burns on High and above sends up one continuous column of smoke instead of a string of puffs. It boils off the flames, broadens, leans with the wind, and takes the sun on one side and the fire's glow at its foot.
- A fuel fireball lifts, darkens from the outside in and becomes smoke that drifts away. Each one is bent into a slightly different shape.
- A missile hit on a tank shows flash, sparks and fire. It used to leave a grey ball on the hull, because the tank already counted as a wreck when its burst was drawn.
- Fireballs over a wreck are no longer cut off square.
- The jet out of a burning turret has moving orange fire in it instead of plain white. Gun flashes and sparks hold up close to the camera.

Still drawn as separate puffs: smoke from engines on the move, burning grass and ground fires. Lower settings and the browser build keep the old smoke.

## What it costs

| View | Old smoke | New smoke | Added |
| --- | --- | --- | --- |
| Whole battle in view | 33.9 ms | 34.8 ms | +0.9 ms |
| Close to the smoke | 30.4 ms | 32.8 ms | +2.3 ms |

Graphics time for a typical frame. The scene runs at about 27 to 30 frames a second with either smoke.

The first grass fire of a battle could freeze the picture for up to 1.7 seconds with the new smoke, because the loading screen had stopped preparing the effects it needs. It prepares them now. One pause of about 0.3 seconds was still seen in two runs, both the first battle after switching to a new build; every other run since the fix was clear.

## How I tested it

- [x] Every script compiles, with no `SCRIPT ERROR` or `SHADER ERROR` in the MacBook films
- [x] Unit tests for smoke columns, fuel smoke, smoke shadows, smoke lists and 73 Easting pass, as do the typing check, the linter and the changelog check
- [x] Armament effects test: 2 pass, 7 that need a graphics card were skipped
- [ ] Multiplayer: not run; this only changes how things are drawn
- [x] Frame cost measured on the MacBook (M4 Pro, 1728x1080, Cinematic), new smoke against old, three alternating rounds each
- [x] The pause when the first grass fire starts, with and without saved shaders (below)

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (MacBook Pro, Cinematic), legible at embedded size
- [x] Changelog validation passes
