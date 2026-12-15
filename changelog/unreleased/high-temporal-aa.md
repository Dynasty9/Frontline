+++
title = "Grass and wires stop shimmering on High"
summary = "High now smooths edges over several frames, as Ultra does, so grass, reeds, power lines and fences hold still while the camera moves instead of crawling. It costs about 1.3 ms a frame at 1080p on an RTX 3090."
kind = "improved"

[[videos]]
file = "high-temporal-aa.webm"
poster = "high-temporal-aa.jpg"
caption = "A slow pan along a country road on High: first with the old antialiasing, where the grass and the power lines crawl, then the new, where they hold still."
+++

- **High:** antialiasing now comes from FSR 2 at full resolution, as on Ultra and Cinematic. Thin grass blades,
  reeds, wires and fence rails no longer flicker and crawl as you pan.
- **Cost:** about 1.3 ms more of the graphics card's time a frame at 1080p on an RTX 3090 (around 105 frames a
  second became 90 in a full battle).
- **Saved settings:** a setup saved on High moves to the new antialiasing. A custom setup keeps whatever it chose,
  and SMAA and MSAA are still in the list. The browser version keeps its own.
