+++
title = "No more stutter when a vehicle is knocked out"
summary = "A destroyed vehicle's wreck is now built over several frames instead of one, and distant soldiers are handed to the renderer in one batch. In a 480-man battle, the slowest 1% of frames fell from about 170 ms to about 90 ms."
kind = "improved"
+++

Each time a vehicle was knocked out, the game built the model of her wreck in a single frame: 75-160 ms on an i9-11900K, a visible stutter every time a tank or BTR went up. The wreck is now built a few milliseconds at a time over the following frames, and the vehicle's own model stands in for it meanwhile, under the explosion and the smoke. Distant soldiers are also sent to the renderer in one call for each group of men rather than one call for each man, which saves about 0.7 ms every frame in a big battle and removes an occasional wait on the render thread. The benchmark report now lists the slowest frames of a run and what each one spent its time on.
