+++
title = "Reflections in the shade lose the sky; soldiers take the light where they stand"
summary = "Glossy hulls, glass and wet cobbles in alleys and under eaves no longer mirror a sky they can't see, and every soldier, not just the riflemen, takes the dim, tinted light of the room, alley or wood he's in instead of standing in open-sky light."
kind = "improved"
+++

- **Reflections know what's overhead, now for real:** hulls under the eaves, windows across an alley and wet
  cobbles between houses stop mirroring the open sky. (The light probes' first try at this was painted over by the
  battlefield's reflections; it now works through Godot's own specular occlusion.)
- **Every soldier sits in the scene:** machine gunners, officers, medics and the rest (not only the riflemen),
  and the distant men too, take the dim, tinted light of the room, alley or wood they stand in, and the sun is cut
  for them indoors as it is for the walls round them.
- **A new test scene,** `--scenario=alley`: two houses across a narrow alley with a car parked in it.

The matched motion capture and its source revisions are recorded in `probe-reflections-and-soldiers/alley-rain-pan-capture.json`.
The v2.0.2 comparison already includes rain shelter (#253): floors under roofs stay dry in both builds. This pass corrects specular probe occlusion and soldier lighting, not indoor floor wetness.
