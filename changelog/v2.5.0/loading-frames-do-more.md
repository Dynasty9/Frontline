+++
title = "The end of the loading screen wastes less of each frame"
summary = "While the last of the scenery in view was being built, each frame of the loading screen did about half the work it could. It now does a full frame's worth, and the Rebel headquarters' sandbag walls are made while you're in the menu."
kind = "improved"
+++

- A loading frame splits its time between bringing the battlefield in and building the scenery in view. Once
  everything had arrived, the first half had nothing left to do, but the scenery still got only its own half.
  It now takes both: on the computer measured, the last step of the load took 17 frames where it took 24.
- The Rebels' headquarters is walled with runs of sandbags, some eighty bags joined into each. Making them
  was an eighth of a second of the first battle's loading screen; the menu now makes them in the background.
