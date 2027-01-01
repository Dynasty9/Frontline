# No smoke through the tiles; the level line is still there

Filmed at d59e156, Cinematic, on an M4 Pro, with no script or shader errors. Windows and roof only.

`details.jpg`: after5 (8abeea1) left, after6 (d59e156) right; window smoke from the side above, roof from above below. `smoke_line.jpg`: three moments of the window smoke from the side; top row as the game draws it, middle row with `--set=vol_fog:false`, bottom row with `--set=heat_haze:false`.

| View | Better | Still wrong |
| --- | --- | --- |
| Roof | The window in the left end wall sends out no smoke, and nothing comes through the tiles. | Nothing that stands out. |
| Window, from the side | Flames lean out of the opening under the smoke. | The red-brown foot of the smoke still ends in a level line. It is higher up than in after5, and varies from frame to frame in how plain it is. |
| Window, straight on | Room, flame and smoke read as one fire. | Nothing that stands out. |

The line shows with the fog off and with the heat haze off, at the same height, so neither is its cause.

## Graphics card time, near view

d59e156 against main (c75463b). Fire scenario by day, Cinematic, 1728 x 1080, both started at battle time 6.03 s, three rounds taking turns, one game running. Middle frame of each run, in ms.

| | main | d59e156 | Mean difference |
| --- | --- | --- | --- |
| Graphics card | 33.53, 33.34, 34.44 | 35.28, 34.17, 34.12 | +0.8 |
| Whole frame | 37.19, 36.98, 38.13 | 38.72, 37.85, 37.60 | +0.6 |

Runs of the same build differ by 1.1 to 1.2 ms on the graphics card, so this may be a small cost or none.
