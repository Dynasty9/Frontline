+++
title = "Fewer stutters when new vehicles arrive"
summary = "Mid-battle, the game used to hitch now and then while it got the next vehicles ready. That work is now spread out, so the hitches are gone."
kind = "improved"
+++

- A battle keeps spare models of each vehicle ready, so a tank or truck appears without a pause. Building one was
  meant to take a couple of milliseconds a frame, but merging each part's meshes and gathering its distant mesh
  each ran in one go, 15 to 30 ms. Both now stop and carry on next frame when their time is up.
- Over every vehicle kind, frames that spent more than 8 ms on this went from 35 to 1, and the slowest went from
  about 28 ms to under 12 ms on our test machine. The models come out exactly as before.
- A vehicle's distant mesh is now finished off on a worker thread as well, instead of on the frame that shows it.
