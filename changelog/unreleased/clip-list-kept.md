+++
title = "Soldiers walking up to the camera cost less"
summary = "Building a soldier's full-detail model no longer lists the animation folders on disk each time: riflemen, medics and fighters build in about 12 ms instead of 16 as they come close to the camera."
kind = "improved"
+++

- **What was slow:** as a soldier comes close to the camera his full model is built, with the motion-captured
  animations he moves by. Each time, the game listed the nine animation folders on disk again to find the clips, though
  they never change while it runs: 3 to 4 ms of that frame, for every man.
- **Now:** the list is made once and kept. A rifleman, medic or fighter builds in about 12 ms instead of 16.
