| Before | After |
| --- | --- |
| ![Before: Two columns meeting head-on jammed nose to nose; now they drive past each other.](https://raw.githubusercontent.com/Dynasty9/Frontline/d241bcd1b50aaf1145e4575aaee484ec64f687f2/changelog/unreleased/columns-pass-head-on/before.jpg) | ![After: Two columns meeting head-on jammed nose to nose; now they drive past each other.](https://raw.githubusercontent.com/Dynasty9/Frontline/d241bcd1b50aaf1145e4575aaee484ec64f687f2/changelog/unreleased/columns-pass-head-on/after.jpg) |

*Two columns meeting head-on jammed nose to nose; now they drive past each other.*

Two columns that meet head-on now drive past each other instead of stopping nose to nose.

## What was wrong

Vehicles stopped driving through each other in #1290. But a driver only drew aside for one coming the other way about 17 m off, when two of them closing at full speed were already nearly nose to nose. Both stopped, and the columns behind them ran up.

## What changed

A driver now draws aside for a vehicle coming head-on up to 24 m further off, if there is room beside it. Vehicles he follows, and those standing in his way, are treated as before.

## Checked

- Eight armour battles, 90 seconds each: those that got across took 29 s on average. It was 43 s on main and 30 s before #1290.
- Time spent standing still short of the goal fell from 1354 s to 577 s, all vehicles added up. It was 568 s before #1290.
- Hulls still stay apart: 6 s of slight overlap in four one-minute battles, at most 0.44 m.
- New test: two tanks driven at each other pass without touching or stopping. It fails without this change.
- The vehicle, armour battle, ford, pilot and typing tests pass.
- Filmed on the Mac: 38 seconds into the battle all 8 vehicles left had reached their goals. It was 2 of 9 before. Three vehicles further left still bunch up for a few seconds.
