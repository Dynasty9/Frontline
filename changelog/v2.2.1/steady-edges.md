+++
title = "A steadier picture when the camera moves"
summary = "Panning, zooming and gliding no longer judder, and on Ultra and Cinematic thin edges such as wires, fences, poles and roof lines stop crawling and flickering as the camera moves."
kind = "fixed"

[[videos]]
file = "before-after.webm"
poster = "before-after.jpg"
caption = "The same slow pan over the town on Ultra. Left, the old anti-aliasing: the wires, fences and kerbs crawl. Right, FSR 2 at full resolution: they hold still."
+++

- **The camera moves evenly.** It timed each frame in whole milliseconds, so at high frame rates every pan, zoom and
  glide stepped a little unevenly and the whole picture shimmered. The battle camera and the spectator camera now
  move by the engine's smoothed frame time.
- **Ultra and Cinematic anti-alias with AMD FSR 2 at full resolution** instead of 4x MSAA + SMAA. It smooths edges
  over several frames, so thin lines stop crawling in motion, and stays as sharp as before, even in a fast pan.
  If you play on Ultra or Cinematic you get it automatically; a custom setup keeps its own choice (Settings >
  Graphics: Upscaler AMD FSR 2 at 100% render scale, Anti-aliasing Off).
- In the browser, where FSR 2 isn't available, those presets use 4x MSAA instead.
