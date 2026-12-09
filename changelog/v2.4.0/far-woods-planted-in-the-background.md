+++
title = "No pause while the far woods are planted"
summary = "The loading screen no longer stalls for most of a second while it places the trees beyond the map."
kind = "improved"
+++

- The woods on the hills beyond the map are tens of thousands of trees, and placing them means trying a million
  spots against the map's seed: most of a second (0.87 s on the computer measured) in a single frame, with the
  loading screen frozen.
- A battle that is loading now works that out on another processor core while the ground, the town and the
  troops come in, and the screen lifts once the woods are there. They are the same woods, tree for tree.
