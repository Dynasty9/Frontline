+++
title = "A new battlefield's routes are plotted faster"
summary = "Working out the routes across a new map, the longest single step of laying one out, takes about half a second less on Windows and Linux."
kind = "improved"
+++

- **Plotting the routes.** Before a battle starts, the game works out what it costs to cross every small patch
  of the map between each pair of ways in and out of it: a few hundred thousand short searches, and the longest
  step of laying out a battlefield. That searching now runs in the game's native code on Windows and Linux, and
  the step takes about a quarter less time (around 1.5 seconds rather than 2 on the four-core computer measured).
- You notice it when a battle can't be laid out ahead of time: one started straight after launch, or straight
  after changing its settings.
- The routes are the same ones, to the last decimal: units take the paths they took before.
