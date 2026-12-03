+++
title = "Posts, pipes and wheels are made without asking the graphics card"
summary = "Straight cylinders in models (posts, pipes, barrels, wheels) are now worked out from one kept cylinder of their kind instead of being read back from the graphics card one by one: about half a second off loading a town battle, and less stutter as new vehicles come into view."
kind = "improved"
+++

- **What was slow:** the game puts each model's pieces together into a few meshes, and for every cylinder of a new
  size it asked the graphics card for the cylinder's points back and waited for the answer, about half a millisecond
  each. A town battle has over a thousand sizes, and new vehicles bring more.
- **Now:** a straight cylinder's points are those of a cylinder of size one with the same number of sides, stretched
  to its radius and height, which comes out exactly as the graphics card would give it. That one is fetched once.
