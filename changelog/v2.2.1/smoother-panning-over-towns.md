+++
title = "Smoother panning over a town"
summary = "When the camera moves over a town, working out which buildings to show next no longer stalls a frame: about two milliseconds of every frame spent on it while panning became under one, and the stalls it caused each time the view crossed into new ground went from up to a tenth of a second to a few hundredths."
kind = "improved"
+++

- **What was slow:** every time the view moved on by a block or so, the game worked out again which of the
  thousands of walls, roofs and trees in view to show, and put the ones still to be built in order, nearest first.
  It did all of them again each time, and sorted the waiting ones in a slow way: with a thousand waiting, as when the
  camera follows a squad across town, that was most of twenty milliseconds whenever the view crossed into new ground.
- **Now:** only the ground that came into view or left it is gone over, and the waiting buildings are put in order
  with the engine's own sort. The same buildings are shown and built in the same order; panning just costs less.
