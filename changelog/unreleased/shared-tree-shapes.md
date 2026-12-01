+++
title = "Woods load faster and stream in smoothly"
summary = "Each kind of tree now comes in two dozen shapes, each tree turned and sized its own way, instead of every tree being built from scratch: battles load about fifteen seconds sooner and woods no longer slow the frame as you pan over them."
kind = "improved"
+++

- **What was slow:** every tree on the map (well over a thousand) was built from its scanned trunk and leaves on its
  own, about 15 ms a tree. A host spent around 16 seconds of the loading screen on trees. In a single-player battle,
  where your screen builds the scenery as the camera reaches it, every wood you panned over cost a slow frame per tree.
- **Now:** each kind of tree (broadleaf, conifer, orchard, alpine, and their burnt snags) comes in 24 shapes built once,
  and each tree takes one of them, turned about its trunk and up to a tenth bigger or smaller. A tree still looks the
  same wherever it is seen, and a felled tree is still the one that stood.
- In an AI battle (seed 3), map generation went from 72 to 56 seconds and the game used about 330 MB less memory. In a
  single-player battle on the Low preset, building scenery went from 5.4 to 3.7 ms a frame.
