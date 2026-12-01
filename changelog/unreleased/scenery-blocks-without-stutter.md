+++
title = "No more stutter as towns and woods come into view"
summary = "Houses, walls and trees are merged into blocks for drawing a few pieces a frame instead of a whole block at once, so panning to a town or a wood no longer freezes the picture for a fifth of a second."
kind = "improved"

[[videos]]
file = "handoff.webm"
poster = "handoff.jpg"
caption = "Matched native fixture: houses, walls and trees stay visible while PR 318 builds the batch. Labels show the observed handoff; software Compatibility capture, not an FPS or hardware result."
+++

- **What was slow:** to draw a town or a wood cheaply, the game merges each 64 m block of houses, walls and trees
  into a few meshes. It merged a whole block in one frame, reading every piece back from the graphics card first,
  and a block at a town's edge has fifty pieces and more: a frame of 100 to 300 ms each time. The console's `why`
  and `hitches` showed these as *scenery construction*.
- **Now:** a block is merged a few pieces a frame, and its meshes are made one a frame, so no frame spends more than a
  couple of milliseconds on it. Crossing into a new part of the map also no longer re-sorts every building in view.
- On the Low preset, panning across the town in an AI battle (seed 3), stutters went from 40 to 11 in the same stretch
  of play, the slowest 1% of frames from 43 to 24 ms, and none of the stutters left is the scenery's.

Supplemental visibility check: the neutral fixture keeps all 18 component models covered before, during and after the handoff. Sixteen models join the batch; two roofs remain individual. Main completes at capture frame 15, this head at frame 24. The scenery is deliberately unchanged. This software-rendered fixture does not reproduce or validate the battle performance measurements above.
