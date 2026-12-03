+++
title = "Woods are put together without fetching each tree again"
summary = "The scanned trees the woods are made of are now kept for the whole battle, instead of being loaded again, and read back from the graphics card, whenever a tree went up after the last one had been tidied away: about seven tenths of a second off loading a battle, and less stutter as woods come into view."
kind = "improved"
+++

- **What was slow:** each tree in a wood is put together from a few scanned meshes, its trunk, branches and
  leaves. Nothing kept hold of them between trees, so they were often tidied away and loaded again, and each time
  the game asked the graphics card for their shape back before it could join the tree into the wood: some 250
  times while loading a battle, eight tenths of a second.
- **Now:** they're kept for the battle, and each is fetched once.
