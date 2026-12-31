[![A walk through the meadow, seen through your soldier's eyes.](https://raw.githubusercontent.com/Dynasty9/Frontline/8e5bfd4b9883cbe19e97ecaa82cf3262b6306d9e/changelog/unreleased/short-grass-at-your-feet/turf.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/8e5bfd4b9883cbe19e97ecaa82cf3262b6306d9e/changelog/unreleased/short-grass-at-your-feet/turf.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/8e5bfd4b9883cbe19e97ecaa82cf3262b6306d9e/changelog/unreleased/short-grass-at-your-feet/turf.webm)**: A walk through the meadow, seen through your soldier's eyes.

| Before | After |
| --- | --- |
| [![The meadow at a soldier's feet before: a smooth green carpet with a few broad blades.](https://raw.githubusercontent.com/Dynasty9/Frontline/107c7d816fb402b38d30ae33a559a0cad4283836/review/first-person/turf/clip/before.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/107c7d816fb402b38d30ae33a559a0cad4283836/review/first-person/turf/clip/before.jpg) | [![The same spot after: short grass, clover and dead stems.](https://raw.githubusercontent.com/Dynasty9/Frontline/107c7d816fb402b38d30ae33a559a0cad4283836/review/first-person/turf/clip/after.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/107c7d816fb402b38d30ae33a559a0cad4283836/review/first-person/turf/clip/after.jpg) |

## What changed

Seen from a soldier's own eyes, the ground between the tufts of tall grass was a smooth green carpet. Now short grass, patches of clover and last year's dead stems grow in it.

- It grows within 12 m of a camera near the ground (on foot or in a seat), with Grass on High. The commander's view grows none.
- It's placed from the same maps as the meadow: thick on lush ground, thin in shade and on dry crests, and none on roads, floors, water or in trenches. It burns, is buried and lies under snow like the tall grass.
- Further off its light tips fade into the ground's green, so there's no line where it stops.
- Tall grass right by the eye is drawn slimmer. It's modelled broader than life so that it shows from a commander's height.

It costs about 1.2 ms of GPU time a frame on foot (26.2 to 27.5 ms on an M4 Pro at Cinematic, 1728x1080, standing in the open meadow). The commander's view costs the same as before (22.1 ms).

The thinnest tips still sparkle a little as you walk.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] Battles at Cinematic on the MacBook Pro with no script or shader errors: a meadow, and an earlier version of the grass on a town street
- [x] New tests: it grows only round an eye near the ground, follows it, keeps off what's built, and regrows only where the ground changed
- [ ] Multiplayer: nothing replicated is touched

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic), legible at embedded size
- [x] Presentation inventory and changelog validation pass
