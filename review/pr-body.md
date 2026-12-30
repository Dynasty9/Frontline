[![A burning tank blows up and leaves a column of black smoke](https://github.com/Dynasty9/Frontline/blob/b98c4c61e26bf27f245a8c151346d761ac245c30/changelog/unreleased/explosions-and-smoke/strikes-poster.jpg?raw=true)](https://github.com/Dynasty9/Frontline/blob/b98c4c61e26bf27f245a8c151346d761ac245c30/changelog/unreleased/explosions-and-smoke/strikes.webm?raw=true)

Click the picture for the 10 second clip.

## What changed

Stacked on #1404, so merge that one first.

- Everything that burns on High and above sends up one continuous column of smoke instead of a string of puffs. It boils off the flames, broadens, leans with the wind, and takes the sun on one side and the fire's glow at its foot.
- A fuel fireball lifts, darkens from the outside in and becomes smoke that drifts away. Each one is bent into a slightly different shape.
- A missile hit on a tank shows flash, sparks and fire. It used to leave a grey ball on the hull, because the tank already counted as a wreck when its burst was drawn.
- Fireballs over a wreck are no longer cut off square.
- The jet out of a burning turret has moving orange fire in it instead of plain white. Gun flashes and sparks hold up close to the camera.

Still drawn as separate puffs: smoke from engines on the move, burning grass and ground fires. Lower settings and the browser build keep the old smoke.

## How I tested it

- [x] Every script compiles, with no `SCRIPT ERROR` or `SHADER ERROR` in the MacBook films
- [x] Unit tests for smoke columns, fuel smoke, smoke shadows, smoke lists and 73 Easting pass, as do the typing check, the linter and the changelog check
- [x] Armament effects test: 2 pass, 7 that need a graphics card were skipped
- [ ] Multiplayer: not run; this only changes how things are drawn
- [ ] Frame cost against the old smoke: being measured on the MacBook, numbers to follow here

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (MacBook Pro, Cinematic), legible at embedded size
- [x] Changelog validation passes

The last code change takes finer steps through smoke right in front of the camera. The clip was filmed just before it.
