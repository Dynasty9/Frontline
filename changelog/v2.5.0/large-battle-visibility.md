+++
title = "Faster sight checks in large battles"
summary = "Large battles spend less time finding contacts and updating the fog of war as troops move."
kind = "improved"
+++

In a seeded 600-soldier battle using the GDScript simulation, the median simulation tick fell from 26.4 to 21.8 ms and the 95th percentile fell from 38.5 to 32.4 ms. The final unit states and battle reports matched. In a separate 256-observer test, refreshing the terrain fog mask as troops moved took 32 ms at the median, down from 62 ms, with identical visibility on all twelve snapshots. Both tests measured CPU work in headless Godot 4.7.2.
