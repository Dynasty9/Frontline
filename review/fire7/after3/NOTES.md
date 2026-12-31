# Grass fire back up, feet frayed

Filmed at cc467d1, Cinematic, on an M4 Pro, with no script or shader errors. `details.jpg` is three wide: before, after2 (340795d), after3 (cc467d1). Strips and orbits as in after2.

| View | Better | Still wrong next to real fire |
| --- | --- | --- |
| Grass front, day | Burning properly again, up to knee high, with tall and low licks. The orbit looks right from every side. | Clumps with bare gaps between them. In the eye-height still the licks stand upright like posts. |
| Grass front, dusk | Alight again. | Weaker than by day: small, separate patches, several with their brightest part off the ground, so they seem to hover. |
| Hedge end | Clear tongues over burning twigs. | The low middle part is a soft, flat orange patch. |
| Crates | One joined flame on the stack, no loose puff beside it. | A small patch of flame sits on the front of the small crate, joined to nothing. |
| Roof | Ridge flames have ragged feet in the later view. | From above, the ridge still cuts them in a straight line, as the roof hides what is behind it. The window smoke at the left end still starts in mid air with a rounded end. |
| Window, straight on | The straight cut foot, the line and the dotted patch are gone. Soot is darker. | The flame hangs half way down the glass, not joined to the fire low in the room. |
| Window, from the side | Flame and smoke leave the opening together. | One tongue hangs in the air to the left of the window. |
| Tank | Best so far: a row of tongues along the whole engine deck, from every side. | Nothing that stands out. |
| Pickup and truck | Flame rises from the cab and bed. | Very close to the truck the flames are blurred. |
| Trees | Reads as burning crowns. | A little soft up close. |

## The clip (take4.webm, take4.jpg)

Same path, light and cut as take3: 11 s, 1600 x 900, 60 frames a second, VP9, silent.

- **Popping:** none found. I measured the change between every two frames in a row, over the whole picture and in six parts of it. No step was more than 1.3 times its neighbours.
- **Flat cards:** none seen in the frames I looked at.
- **Hedge:** a joined line of flame with ragged tongues. A little softer and more orange than in take3.
- **Grass fire:** from this height it is a ring of small, separate flecks, dimmer than in take3. It is the weakest part.
- **Framing:** from about 15.5 s of battle time the hedge fire runs off the bottom edge, and smoke fills most of the picture.

## Graphics card time

cc467d1 against cc1088d, the main commit it sits on. Fire scenario by day, Cinematic, 1728 x 1080, both started at battle time 6.03 s, three rounds taking turns, one game running. Middle frame of each run, in ms.

| View | cc1088d | cc467d1 | Mean difference |
| --- | --- | --- | --- |
| Near | 34.62, 33.73, 34.66 | 34.90, 34.10, 34.01 | 0.0 |
| Far | 30.95, 31.01, 31.06 | 31.51, 31.32, 30.83 | +0.2 |

Both differences are smaller than the spread between runs of the same build.
