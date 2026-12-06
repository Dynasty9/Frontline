+++
title = "The town's street furniture is laid out sooner"
summary = "Joining a battle, the kerbs, pavements and road markings of the town are made from a few hundred shapes kept as they're first made, instead of each of a thousand being fetched back from the graphics card: about half a second off the loading screen in a town battle, with the same town."
kind = "improved"
+++

- **What was slow:** every kerb, pavement slab and painted road marking starts as a simple box cut into strips,
  and its shape was read back from the graphics card before being fitted to the ground: most of a millisecond
  each, for over a thousand of them in a town, in one go while the loading screen waited.
- **Now:** the boxes come in a few hundred sizes, and each size is fetched once and kept. The town is laid out
  exactly as before.
