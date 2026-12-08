+++
title = "Less rendering work on open ground and water"
summary = "Level ground needs fewer texture samples, and rivers and ponds use a lighter mesh. Distant sea sections can be skipped when they are off screen."
kind = "improved"
+++

On the seeded naval map, the mesh for sunlight on the shallows fell from 4,008 triangles to 264 while covering exactly the same shoreline cells. In a separate software-rendered test with three quarters of the screen showing level terrain, median terrain material rendering time fell from 35.42 ms to 32.99 ms.
