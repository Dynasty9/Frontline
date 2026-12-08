+++
title = "A second less on the loading screen"
summary = "A battle's loading screen was spending a second and more on work that could be done in bulk, on another processor core, or while you were still in the menu. It now is."
kind = "improved"
+++

On the computer measured, the same 1 km battle loaded four times each way took 11.3 to 12.1 seconds before and
9.7 to 11.1 after: about a second and a half less on average.

- The beds of the rivers and the sea were written into the ground's height map one point at a time, most of
  a million of them, while the rest of the load waited: nine tenths of a second. They're now written in one go.
- The town's streets and the stones along the river banks were each worked out in a single long frame, half
  a second and four tenths. Both are now worked out on another core while the ground is being shaped.
- Your copy of the game now answers the simulation every few milliseconds while it builds the battlefield's
  buildings and trees, rather than once a frame, so they arrive as fast as they can be built.
- The menu already prepares some of what every battle needs while you choose one. It now also puts together
  the ground's materials and the streets', and builds the model each kind of soldier is drawn from at a
  distance: six tenths of a second that used to come after you pressed Start.
