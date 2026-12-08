+++
title = "The ground's shadows cost far less to draw"
summary = "Hills and craters still cast the same shadows, but drawing the ground into the sun's shadow map no longer works out its whole surface, grass, rock, mud and all, for every shadow texel: frames are 2 to 2.7 ms quicker on High."
kind = "improved"
+++

To cast a shadow, the ground only has to say where it lies and where trenches cut holes in it. Because of those holes, the graphics card ran the ground's full surface shader while drawing it into the sun's shadow map, for every texel of every cascade, and then threw the colours away. That was three quarters of the cost of the sun's shadows. Now the ground stops at the holes when it draws its shadow.

- AI-vs-AI battle seed 3 at 1080p on High, an RTX 3090, the battle held still: viewed from the usual command height, a frame took 13.3 ms before and 10.6 ms now. The sun's shadows went from 4.0 ms to 1.05 ms.
- Viewed low over the town: 17.3 ms before, 15.3 ms now. The shadows went from 4.0 ms to 2.2 ms.
- The picture is unchanged: frames captured with the full shadow-pass shader and with the shortened one, in the same running game, differ in no more pixels than two frames of the same setting.
