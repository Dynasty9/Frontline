+++
title = "The ground round roads and rivers is graded in a blink"
summary = "On Windows and Linux, easing the hills down to level ground along every road and river and round every pond and village now runs in the game's native code: over a second less laying out a standard map and two and a half on the largest, with exactly the same ground."
kind = "improved"
+++

- **What was slow:** before the hills are shaped, the ground along each road and river, and round ponds and
  villages, is marked to stay level, easing into the hills over a hundred metres or so. A road is marked as a chain of
  overlapping circles, a couple of thousand on a map, each over thousands of patches of ground: 1.3 seconds of laying
  out a standard map, 2.5 on the largest.
- **Now:** on Windows and Linux it runs in the game's native extension, with the same arithmetic to the last bit, so
  a seed makes the same ground on every system. The Mac and browser builds keep the script's version.
