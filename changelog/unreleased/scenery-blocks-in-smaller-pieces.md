+++
title = "Woods merge for drawing without hitches"
summary = "The merged meshes the game draws a block of woods or houses with are now made in pieces of a bounded size, so no single step of merging a wood takes more than a few milliseconds."
kind = "improved"
+++

- A block of trees was merged into one leaf mesh of some 300,000 corners, and its shadow into another, each made in a
  single step of 20 to 40 ms. Each is now split into meshes of at most 65,536 corners, made one a frame.
- In an AI battle on the Low preset (seed 3), panning across the town over the same stretch of play, the slowest step
  of merging scenery went from 40.5 to 7.1 ms, the slowest 1% of frames from 41 to 23 ms, and the worst frame from 115
  to 65 ms.
