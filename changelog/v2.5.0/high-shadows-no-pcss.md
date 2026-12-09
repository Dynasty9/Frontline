+++
title = "Cheaper soft shadows on Medium and High"
summary = "Below Ultra the sun's shadows no longer widen with distance from what casts them, which saves about 0.8 ms a frame."
kind = "improved"
+++

- **Shadows on Medium and High** keep the same soft edge all along, instead of sharpening at the foot of a wall or a soldier and spreading further out. Ultra and Cinematic still spread them.
- **0.8 ms less a frame** on the graphics card (23.00 to 22.19 ms), over the town in an AI battle at 1920x1080 on High, on an RTX 3090.
