+++
title = "The far woods are planted while the battle loads, not in one long frame"
summary = "Working out where the tens of thousands of trees beyond the map stand held the loading screen still for most of a second. It now happens in the background while the rest of the battle comes in."
kind = "improved"
+++

- The woods on the hills beyond the map are tens of thousands of trees, and placing them means trying a million
  spots against the map's seed: most of a second (0.87 s on the computer measured) in a single frame, with the
  loading screen frozen.
- A battle that is loading now works that out on another processor core while the ground, the town and the
  troops come in, and the screen lifts once the woods are there. They are the same woods, tree for tree.
