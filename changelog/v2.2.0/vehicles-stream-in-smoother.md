+++
title = "Vehicles come into view with fewer slow frames"
summary = "When a vehicle model is built as it comes into view, its far-off version is now made from the triangles the game already has in hand instead of reading them back from the graphics card, which removes most of the slow frames that came with it."
kind = "improved"
+++

- **What was slow:** every vehicle model gets a simplified version for drawing it far away. It was made from the
  finished model's meshes, read back from the graphics card piece by piece, which held up the frame 5 to 30 ms each
  time, several times for one vehicle (hull, turret, wheels).
- **Now:** the model's pieces keep their triangles while it's being put together, its far-off version is made from
  those, and they're let go straight after. Vehicles look exactly as before.
- In a single-player battle on the Low preset, the frames this work held up past 4 ms went from 25 (262 ms in all, the
  worst 30 ms) to 5 (63 ms, the worst 18 ms).
