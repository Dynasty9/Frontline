+++
title = "Squads walk up to the camera without a hitch"
summary = "The game now builds at most one soldier's full-detail model a frame, so a squad coming close no longer doubles up the work in a single frame."
kind = "improved"
+++

- When soldiers come close enough to be drawn in full detail, each gets his own animated model, about 25 ms of work.
  Up to two were built in the same frame, so a squad walking up to the camera stuttered. Now it's one a frame; the next
  man keeps his simpler distant figure for a frame or two longer, which at the edge of the detail range doesn't show.
