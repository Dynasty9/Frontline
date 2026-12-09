+++
title = "Lighter woods, towns and shadows in the distance"
summary = "Distant trees, houses and scenery now switch to lighter versions of themselves, so looking out over a battlefield draws about a fifth fewer triangles, and its shadows as many fewer, with no visible change."
kind = "improved"
+++

- **Distant woods:** trees far off use lighter trunks and boughs, and thinner crowns of leaves, both in view and in
  the sun's shadows. Each lighter version comes in only once it's smaller than a pixel, so nothing pops or thins as
  you watch.
- **Towns and scenery:** sills, gutters, frames, posts and other fine parts of houses, walls, wrecks and roadside
  clutter drop out once they're thinner than half a pixel.
- **How much:** a low view across the town and woods (seed 3) drew 11.7 million triangles and 19.1 million in
  its shadows. It now draws 8.9 million and 15.4 million. Battles load just as fast as before.
