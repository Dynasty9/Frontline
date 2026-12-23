+++
title = "Smaller hitches as men fall and as soldiers come close to the camera"
summary = "Each man who falls near the camera now costs the frame about 40% less to set up as a body, and each soldier who comes into close view about 15% less, so firefights and squads walking up to the camera stutter less."
kind = "improved"
+++

- A falling man's joints are now made once instead of being rebuilt several times over: a death costs 0.9 ms instead of 1.6 ms on our test machine, and a frame where several men fall at once no longer climbs to 4.5 ms. Bodies fall exactly as before.
- A soldier brought into close view no longer builds kit and materials that were thrown away straight after, and the hidden character his animation is read from no longer carries its own meshes (which were also moved, unseen, every time he was posed). He looks exactly as before.
