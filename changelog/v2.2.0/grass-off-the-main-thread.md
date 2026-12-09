+++
title = "Smoother camera over grass and woods"
summary = "The grass, bushes and forest floor ahead of the camera are now laid out alongside the game instead of in the middle of a frame, so panning over the battlefield no longer drags the frame rate down."
kind = "improved"
+++

- **What was slow:** every 32 m patch of grass coming into view took about 12 ms of the frame to place, and a moving
  camera brought in two a frame. The console's `why` showed it as *grass*, 25 ms of every frame.
- **Now:** a background thread places them and the frame only adds the finished meshes. In the same AI battle with
  Dense vegetation (seed 3, a minute's play), grass went from 1.4 to 0.2 ms a frame on average, and the slowest
  5% of frames from 58 to 39 ms.
- The grass grows exactly where it did before: same clumps, same bushes, same stones.
