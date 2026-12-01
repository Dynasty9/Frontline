+++
title = "No stutter when soldiers walk up to the camera"
summary = "The infantry character is loaded once and kept, instead of being read from disk again for every soldier who comes near the camera: drawing a man in full detail now takes a fiftieth of a second, not a third."
kind = "improved"
+++

- **What was slow:** each soldier who came close enough to be drawn in full detail loaded the infantry character (twice)
  and his rifle from disk again, because nothing kept them once loaded. That was about 0.3 s a man on a fast computer,
  and well over a second on a slower one: the long *soldiers* stutters the console's `hitches` showed while a squad
  moved past the camera.
- **Now:** they're loaded once and kept, so drawing another man in full takes about 25 ms. The very first load (a second
  and a half) happens behind the loading screen.
- Following a squad in a single-player battle on the Low preset (seed 3), the worst frame went from 484 to 79 ms.
