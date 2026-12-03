+++
title = "Posts, pipes and wheels are made without asking the graphics card"
summary = "Every straight cylinder in a model (fence posts, pipes, barrels, wheels, gun barrels) used to be read back from the graphics card when its model was put together: now it's worked out from one kept cylinder of its kind, the same to the bit. About half a second off loading a town battle, and less stutter when new vehicles and buildings come into view."
kind = "improved"
+++

- **What was slow:** the game puts each model's pieces together into a few meshes, and for every cylinder of a new
  size it asked the graphics card for the cylinder's points back and waited for the answer, about half a millisecond
  each. A town battle has over a thousand sizes, and new vehicles bring more.
- **Now:** a straight cylinder's points are those of a cylinder of size one with the same number of sides, stretched
  to its radius and height, which comes out exactly as the graphics card would give it. That one is fetched once.
