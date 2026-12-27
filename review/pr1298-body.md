| Before | After |
| --- | --- |
| ![Before: The cold blue-white patch on the river is gone.](https://raw.githubusercontent.com/Dynasty9/Frontline/1ed34ec31dba849e7a5686618c49a4b5a0779edd/changelog/unreleased/warm-river-glints/before.jpg) | ![After: The cold blue-white patch on the river is gone.](https://raw.githubusercontent.com/Dynasty9/Frontline/1ed34ec31dba849e7a5686618c49a4b5a0779edd/changelog/unreleased/warm-river-glints/after.jpg) |

*The cold blue-white patch on the river is gone.*

Rivers no longer sparkle blue-white at dawn. Only the sun glitters on the water, in its own warm colour.

## What was wrong

A cool fill light shines from the side opposite the sun, standing in for the light of the whole sky. The water mirrored it like a second sun, so a low warm dawn had a patch of cold white glitter on the wrong side of the river.

## What changed

The water shader draws the glitter and the glow through wave crests for the sun only. Flares, lamps and other lights near the water still reflect as before.

## Checked

- Rendered the stone ford at dawn before and after: the water is the same away from the glitter, and the shader compiles.
- The water and shader budget tests pass.
