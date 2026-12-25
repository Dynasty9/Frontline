| Before | After |
| --- | --- |
| ![Before: A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.](https://raw.githubusercontent.com/Dynasty9/Frontline/da1ccf495b9c27fc56ddd4081a470b2f152cf786/changelog/unreleased/even-convoy-dust-and-landed-parachutes/convoy-before.jpg) | ![After: A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.](https://raw.githubusercontent.com/Dynasty9/Frontline/da1ccf495b9c27fc56ddd4081a470b2f152cf786/changelog/unreleased/even-convoy-dust-and-landed-parachutes/convoy-after.jpg) |

*A convoy's dust broke up into glowing balls, with pale discs on the road; now it hangs as one bank.*

| Before | After |
| --- | --- |
| ![Before: A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.](https://raw.githubusercontent.com/Dynasty9/Frontline/da1ccf495b9c27fc56ddd4081a470b2f152cf786/changelog/unreleased/even-convoy-dust-and-landed-parachutes/canopy-before.jpg) | ![After: A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.](https://raw.githubusercontent.com/Dynasty9/Frontline/da1ccf495b9c27fc56ddd4081a470b2f152cf786/changelog/unreleased/even-convoy-dust-and-landed-parachutes/canopy-after.jpg) |

*A landed parachute lay across the street like a lid; now it lies in a smaller crumpled heap.*

## What changed

**Convoy dust.** The dust hanging along a road broke up into separate clumps, which glowed like a row of orange balls when the sun was low. It now hangs as one ragged bank. The small pale discs behind the tracks and wheels are wider and much fainter.

**Parachutes.** A landed canopy no longer lies round the jumper's feet like a flat lid: it drifts clear of them and lies in a crumpled heap. While you hang under it, its lines no longer cross your view as thick white bars that end in mid-air.

**Burning houses.** The hot air over a fire bent the whole house, walls included. It now bends only what is behind it, and by less.

**Spent cases and bullet marks.** Cases are smaller and brass coloured. Marks on a wall are chips of differing size and shape; they were the same white flower stamped over and over.

**Soldiers.** Men in blue no longer glow in evening light. The marker for hidden men no longer shines through a squadmate standing in front. It still shows a man hidden behind a wall.

**Vehicles.** A truck or a tank in plain view showed blue marks where its own front was hidden by its own back. It now knows its own body, and is still marked behind a house or under trees.

## What is left

- Close up, the landed canopy reads as a soft mound more than thin cloth, and its edge can cut into a kerb.
- The left wall's outer edge and the foot of the back wall of a burning house still have a slight wave.
- Two or three soft lumps remain at the thin, old end of the dust.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no script or shader errors
- [x] New unit tests: a landed canopy lies in folds, and a squadmate in front hides no one while a wall does, and a long vehicle counts all of itself as its own. The parachute, hidden-man marker, soldier batch, air layer, shader budget, lighting and typing tests pass
- [x] Convoy from two sides, church, burning house, steppe base, a parachute drop, a truck in plain view and a tank behind a house, all at Cinematic on the MacBook Pro (M4 Pro)
- [ ] Multiplayer: not played. The marker looks men up in the view's own list, so it should work the same for a player who joined
- [ ] Frame time: not measured

These are stills, so how the hot air shimmers in motion still needs a look in play.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Two before and after pairs from the same cameras, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
