+++
title = "Fewer stutters while a town's street furniture appears"
summary = "Pavements, kerbs and road paint built during a battle no longer freeze the picture for tens of milliseconds: they're made without waiting on the graphics card, and each block's finishing touches are spread over several frames."
kind = "improved"
+++

- **No waiting on the graphics card.** Every new size of pavement, kerb or road marking used to ask the renderer
  for a box's shape and wait for the answer, which held up a frame by tens of milliseconds at a time. The game now
  makes those shapes itself, exactly the same.
- **Spread over frames.** A block's benches, bins, lamps and paving are joined into a few meshes, with a shadow
  stand-in, once they're all laid out. That joining now happens a mesh at a time, a little each frame, instead of
  all at once.
