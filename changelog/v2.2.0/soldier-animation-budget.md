+++
title = "Big battles keep their frame rate on slower computers"
summary = "The game now gives the soldiers' animation a fixed share of each frame: men near the camera move every frame, and those further off take turns, so a crowded fight slows the animation of the middle distance a little instead of the whole picture."
kind = "improved"
+++

- **What was slow:** every soldier near enough to be drawn in full detail was animated each frame (or every second or
  third frame further off). On a slower computer, a fight with dozens of men in view spent most of the frame on them.
- **Now:** men within 25 m of the camera are animated every frame, as before. The rest share a fixed 3 ms of each
  frame, taking turns, and a man whose turn comes later catches his animation up. On a fast computer that rarely changes
  anything; on a slow one, men in the middle distance move a little less smoothly while the frame rate holds.
