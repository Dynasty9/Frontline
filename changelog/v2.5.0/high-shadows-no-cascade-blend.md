+++
title = "Medium and High shadows hand over without blending"
summary = "Below Ultra the sun's shadow cascades no longer fade into one another, which saves about 0.6 ms a frame."
kind = "improved"
+++

- **On Medium and High** the sun's shadows switch from one level of detail to the next at a line, instead of fading over a band where both were filtered. Ultra and Cinematic still blend.
- **0.6 ms less a frame** on the graphics card (23.78 to 23.18 ms), over the town in an AI battle at 1920x1080 on High, on an RTX 3090.
