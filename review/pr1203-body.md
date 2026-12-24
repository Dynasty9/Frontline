| Before | After |
| --- | --- |
| ![Before: The same battle started zoomed in: black before, the battlefield now.](https://raw.githubusercontent.com/Dynasty9/Frontline/6fca74aa1f0a1d49def59803d46a83428515259f/changelog/unreleased/no-black-picture-close-up/before.jpg) | ![After: The same battle started zoomed in: black before, the battlefield now.](https://raw.githubusercontent.com/Dynasty9/Frontline/6fca74aa1f0a1d49def59803d46a83428515259f/changelog/unreleased/no-black-picture-close-up/after.jpg) |

*The same battle started zoomed in: black before, the battlefield now.*

## What changed

On Cinematic, a battle that started with the camera zoomed in close could stay black for as long as it lasted, with only the interface drawing.

- **What sets it off:** the Mountain reflections setting. Of 16 settings switched off one at a time, it is the only one that brought the picture back. It captures the terrain once for reflections, and that capture lights every surface on the map.
- **The fix:** the ground and road shaders worked out a triangle's facing by normalising a cross product, which gives a NaN when the triangle has no area. They now leave the normal alone in that case. The likely mechanism is that one such pixel landed in the reflection capture and spread through it. The NaN itself was not observed directly.

Normal ground and roads take the same path as before.

## How I tested it

Same battle, seed and camera at Cinematic on the MacBook Pro (M4 Pro). Brightness is of the 3D view, 0 to 255:

| Build | With the interface | Without it |
|---|---|---|
| main | 0.7 (black) | 0.2 (black) |
| This branch | 59.9 and 59.8 | 63.5 |

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the renders log no shader compile errors
- [ ] Ran headless scenarios / AI vs AI: not run by hand, as only two shaders change
- [ ] Multiplayer: not applicable, no replication change

Tested on one map, seed and camera position. The guard went into both shaders together, so which of the two mattered was not separated. No automated test: a headless run draws nothing, so it can't see this.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One before and after, rendered on a real GPU, legible at embedded size
- [x] Presentation inventory and changelog validation pass
