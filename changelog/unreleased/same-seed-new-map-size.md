+++
title = "Same seed, different map size"
summary = "A battle on a new map size after one on the same seed could break the ground's grids and fill the game with errors. Each map size now gets its own."
kind = "fixed"
+++

- Playing a second battle with the same seed on a bigger or smaller map now lays its ground out afresh, instead of
  reusing the last map's mud and leaving the new map with grids of the wrong size.
