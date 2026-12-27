| Before | After |
| --- | --- |
| ![Before: Each flattened house was a neat ring of heaps; now its rubble lies scattered.](https://raw.githubusercontent.com/Dynasty9/Frontline/ac9a7403d81b13ecd6d5630b7b6cf34b338479ca/changelog/unreleased/strewn-nuclear-rubble/before.jpg) | ![After: Each flattened house was a neat ring of heaps; now its rubble lies scattered.](https://raw.githubusercontent.com/Dynasty9/Frontline/ac9a7403d81b13ecd6d5630b7b6cf34b338479ca/changelog/unreleased/strewn-nuclear-rubble/after.jpg) |

*Each flattened house was a neat ring of heaps; now its rubble lies scattered.*

Houses flattened by a nuclear strike now leave rubble strewn about, instead of a neat ring of identical heaps where each wall stood.

## What was wrong

Each length of a house's wall left its heap exactly where it had stood, square to the house. After a strike every house was the same rectangle of evenly spaced heaps.

## What changed

A nuclear burst carries the masonry off with it (`StructureRuin.leave_heap`). About a third of the wall lengths leave nothing. The rest come down up to a few metres downwind, in different sizes and turned every way. Walls brought down by shells, tanks or fire leave their heap where they stood, as before.

## Checked

- New test in `tests/nuke.test.mjs`: on main all 80 heaps lie square to their houses and it fails, here it passes.
- The other nuclear strike tests and the typing test pass.
