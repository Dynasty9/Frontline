+++
title = "Smaller hitches as men fall and as soldiers come close to the camera"
summary = "Each man who falls near the camera now costs the frame about 40% less to set up as a body. A soldier who comes into close view is made over several frames instead of all in one, so firefights and squads walking up to the camera stutter less."
kind = "improved"
+++

- A falling man's joints are now made once instead of being rebuilt several times over. A death costs 0.9 ms instead of 1.6 ms on our test machine, and its worst case drops from 4.5 ms to 1.6 ms. Bodies fall exactly as before.
- A soldier brought into close view is now made in six small steps, as many each frame as fit in a millisecond, and he stays as the distant figure until his own model is whole. In a 480-man battle on our test machine, the time a frame spends on this went from 4 ms (7.5 ms in one frame in ten) to 1.4 ms (2.2 ms in one frame in ten).
- The model no longer builds kit and materials that were thrown away straight after. The hidden character his animation is read from no longer carries its own meshes, which were also moved, unseen, every time he was posed. He looks exactly as before.
