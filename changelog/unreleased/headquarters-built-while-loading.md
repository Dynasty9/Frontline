+++
title = "No hitch when the camera first passes a headquarters"
summary = "Each side's headquarters, the church and the bases' buildings are now built while the battle loads, so panning to them for the first time no longer freezes the picture for a fifth of a second."
kind = "improved"
+++

- **What was slow:** scenery is built as the camera reaches it. Most pieces take a millisecond or two, but a side's
  headquarters (containers, a command post, a camouflage net, a gate) took 200 to 300 ms, and the church and a forward
  operating base 20 to 70 ms: a visible freeze the first time each came into view.
- **Now:** those few big buildings are built during loading, one a frame, and kept hidden until they come into view. In
  a single-player battle on the Low preset the worst frame went from 238 ms to 82 ms.
