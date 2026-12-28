| Before | After |
| --- | --- |
| ![Before: A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.](https://raw.githubusercontent.com/Dynasty9/Frontline/d3a7bfbf5507e93dd91a0526a458f92cfa622548/changelog/unreleased/blue-smoke-in-fires/before.jpg) | ![After: A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.](https://raw.githubusercontent.com/Dynasty9/Frontline/d3a7bfbf5507e93dd91a0526a458f92cfa622548/changelog/unreleased/blue-smoke-in-fires/after.jpg) |

*A tank blowing up: the smoke in front of its flames turned bright blue; now it stays black.*

Black smoke in front of the flames of a vehicle blowing up could turn bright blue. It now stays black.

## What was wrong

The smoke of a round cooking off is given a density of 1.6 to make its thin parts darker. That took its thick parts past fully opaque, so blending took away more of the fire behind than was there. Red and green went below zero and only blue was left.

## What changed

The smoke shader (`flare_smoke`) never goes past fully opaque. The thin parts keep their extra density.

## Checked

- The same smoke drawn over a bright flame in a small test scene was blue before and is grey now.
- New test in `tests/unit/fuel_smoke.gd`: it fails without the change.
- The other effects shaders already keep their opacity at one or below.
- Filmed on the Mac: bright blue in 8 of 60 frames of a tank blowing up before, in none after.
