+++
title = "Dynamic resolution keeps a slow graphics card at its frame rate"
summary = "A new Dynamic resolution setting, on in the Low preset, draws the 3D scene at a lower render scale while the graphics card can't keep up, and back at full scale as it catches up."
kind = "new"
+++

- **Settings > Graphics > Dynamic resolution.** While the graphics card takes longer over a frame than 60 FPS (or your
  frame limit) allows, the scene is drawn at a lower render scale, down to 50%, and upscaled with your Upscaler setting;
  as the card catches up, the scale climbs back to your Render scale. The picture softens a little in the heaviest
  moments instead of the frame rate dropping, the way console games hold theirs.
- It goes by the graphics card's own time for each frame, so a busy battle that is waiting on the processor is never
  blurred for nothing. It's on in the Low preset and off in the others; `bench` holds it off while it measures.
