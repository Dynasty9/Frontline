+++
title = "Lighter shadows, scorch marks and distant ground on big maps"
summary = "Shadows of buildings and trees draw fewer triangles, scorched grass no longer re-sends the whole map's scorch marks to the graphics card after every blast, and far-off ground draws in larger pieces. 3 km battles run a little smoother."
kind = "improved"
+++

- **Shadows:** buildings, walls and trees cast their shadows from simpler shapes. That cuts about 1.7 to 2 million triangles a frame in a big battle, and the shadows look the same.
- **Scorch marks:** blackened grass round shell holes is now updated only in the area each blast touches. Before, a 3 km map sent all 19 MB of its scorch marks to the graphics card on every frame a shell landed.
- **Distant ground:** far-off terrain draws in blocks of sixteen pieces. Looking towards the horizon, that's about a tenth fewer draw calls.
- Measured on an RTX 3090 at 1080p, with 480 soldiers and 20 vehicles fighting on a 3 km map: 16.4 to 17.2 frames a second on average, and the slowest 5% of frames went from 134 ms to 119 ms. On 2 km maps the frame rate is unchanged.
