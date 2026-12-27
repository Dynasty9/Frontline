| Before | After |
| --- | --- |
| ![Before: The streak beside a bright flash was a row of squares; now it is one smooth line.](https://raw.githubusercontent.com/Dynasty9/Frontline/349d6d3030b3ff56f9a80e452c5391943cd6cd8c/changelog/unreleased/smooth-night-streaks/before.jpg) | ![After: The streak beside a bright flash was a row of squares; now it is one smooth line.](https://raw.githubusercontent.com/Dynasty9/Frontline/349d6d3030b3ff56f9a80e452c5391943cd6cd8c/changelog/unreleased/smooth-night-streaks/after.jpg) |

*The streak beside a bright flash was a row of squares; now it is one smooth line.*

The level streak a bright flash throws across the lens at night is now one smooth line, not a row of square beads.

## What was wrong

The streak is drawn in three passes, each stepping four times as far as the last. The passes were evenly weighted and overlapped by turns, so brightness went up and down along the line.

## What changed

The first two passes in `streak.gdshaderinc` fade to nothing over exactly the next pass's step, so they join without a ripple. The number of samples and the total light are the same.

## Checked

- Worked out along the line for one light: brightness rose again 22 times on the way out before, never now. The total light is the same.
- The shader compiles, and the cinematic lighting and shader budget tests pass.
