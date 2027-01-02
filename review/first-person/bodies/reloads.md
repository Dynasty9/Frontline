[![The M4 and the AKM, reloaded empty and with rounds left, then looked over.](https://raw.githubusercontent.com/Dynasty9/Frontline/9436a8f66635147d3bb0cb6051a067c17c4e1bad/changelog/unreleased/slam-the-magazine-home/reloads.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/9436a8f66635147d3bb0cb6051a067c17c4e1bad/changelog/unreleased/slam-the-magazine-home/reloads.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/9436a8f66635147d3bb0cb6051a067c17c4e1bad/changelog/unreleased/slam-the-magazine-home/reloads.webm)**: The M4 and the AKM, reloaded empty and with rounds left, then looked over.

## What changed

Changing a magazine in first person now has weight, and every blow lands when you hear it.

- **With rounds left** you swap magazines and you're ready, about a fifth quicker than from empty.
- **From empty** you work for it. The M4's magazine drops free as you flick the rifle over, the new one goes in and you slap the bolt home. The AKM's is knocked out with the new magazine, and you haul the bolt back by its handle.
- **Look it over.** Press I to turn your weapon over in your hands and check the magazine's rounds. Doing anything else brings it straight back to your shoulder.
- Empty magazines are heard hitting the ground.

**Frame time** (MacBook Pro, Cinematic, 1600x900, on foot): 26.05 ms, against 26.46 ms on main the same day.

**Still to come in later pull requests:** the pistol, grenades, striking with the rifle butt, readying the weapon as you land, sprinting and ladders, marksman's rifles and stocks.

## How I tested it

- [x] The full test suite passes on top of today's main (1,307 tests: 1,299 passed, 8 skipped, none failed)
- [x] Filmed on the MacBook Pro at Cinematic with no script or shader errors
- [x] The host times the reload itself, so a client can't reload faster (`tests/unit/rifle_reload.gd`)

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU, legible at embedded size
- [x] Presentation inventory and changelog validation pass
