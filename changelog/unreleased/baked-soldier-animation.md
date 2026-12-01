+++
title = "Soldiers animate for a fraction of the cost"
summary = "The men near the camera are animated from tables of their motion-capture clips, worked out once, instead of running the animation system for every man every frame: the soldiers' share of a frame drops from about 21 ms to 4."
kind = "improved"
+++

- **What was slow:** every soldier near the camera ran his clips through the animation system each time he was
  posed, about 2 ms a man, and a battle poses a dozen men a frame. The console's `why` showed it as *soldiers*.
- **Now:** each clip is sampled once per uniform and kept, and a man's pose is read and mixed from those tables.
  On the Low preset, in an AI battle with the camera panning (seed 3), the soldiers went from 21 to 3.9 ms a frame,
  and the battle from 21 to 54 frames a second.
- Soldiers no longer each measure their clips when they first come close, which was a hitch every time a squad
  walked up to the camera.
- The animation is the same: the new mix follows the old one to within half a centimetre at every joint.
