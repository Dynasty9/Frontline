+++
title = "Lowland ground costs less to draw"
summary = "Where grass covers every stone, the ground skips the rock textures it would hide, saving a little time every frame over lowland battles."
kind = "improved"
+++

- **The ground looks exactly the same.** On meadow and farmland where no rock can show through, no talus lies and no snow can settle, the ground shader now skips the eight texture reads (more on a slope) for the bare rock and scree it would mix away. Rocky hillsides, snow and the mountains draw as before.
- **0.3 to 0.7 ms less a frame** on the graphics card over the town in an AI battle at 1920x1080 on High, on an RTX 3090 (median 0.28 ms, fastest tenth 0.73 ms). Looking at the mountains it costs the same as before.
