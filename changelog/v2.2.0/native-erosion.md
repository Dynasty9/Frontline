+++
title = "Hills weather in a fraction of the time"
summary = "On Windows and Linux the rain that cuts gullies into the hills now runs in the game's native code: \"Weathering the mountain ridges\" is about two seconds shorter on a standard map and nearly ten on the largest, and the hills come out exactly the same."
kind = "improved"
+++

- **What was slow:** laying out a map sends hundreds of thousands of raindrops down the hills, each cutting soil from
  steep ground and dropping it where the slope eases. Every drop runs on the ground the last one left, so the work can't
  be shared out between processor cores, and in the game's script it took 2 seconds on a 1 km map and 10 on a 2 km map.
- **Now:** on Windows and Linux the same rain runs in the game's native extension, with the same drops and the same
  arithmetic to the last bit, in 0.1 and 0.4 seconds. The Mac and browser builds keep the script's rain, and a seed
  makes the same hills on all of them.
