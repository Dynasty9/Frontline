+++
title = "Smoother panning over towns in single-player"
summary = "In single-player, houses, walls and trees now keep the shapes they were built from, so merging them for drawing no longer waits on the graphics card for each one."
kind = "improved"
+++

- **What was slow:** to draw a town cheaply the game merges its houses, walls and trees into blocks, and to do that it
  read each one's shape back from the graphics card, a millisecond or more apiece with the frame waiting. In a
  single-player battle your screen builds the scenery as the camera reaches it, so panning over a town did that
  constantly.
- **Now:** scenery your screen builds keeps its shape from the start, which the merge used to end up holding anyway
  after reading it back. Following a squad through a single-player battle on the Low preset (seed 3), scenery took
  2.3 ms a frame instead of 3.3, the worst frame went from 123 to 60 ms, and memory use was unchanged.
