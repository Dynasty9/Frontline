+++
title = "Faster fog-of-war rendering"
summary = "On elevated maps, refreshing fog on the battlefield and minimap takes less CPU time, especially when many units are holding position."
kind = "improved"
+++

In a headless Godot 4.7.2 benchmark with 64 stationary observers covering
13,781 visible cells, median CPU time to prepare a fog redraw fell from
7.32 ms to 0.04 ms over 82 refreshes. The renderer now draws those cells
with one texture and reuses it while the terrain and sight coverage stay the same.
