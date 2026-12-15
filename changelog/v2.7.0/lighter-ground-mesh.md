+++
title = "The ground costs the graphics card less"
summary = "Ground far from the camera is now drawn on a coarser mesh, blending smoothly from fine to coarse so nothing pops. On an RTX 3090 at 1440p High, the far ground's fine mesh was costing about 3 ms of a 17 ms frame. Wheels and distant vehicles also cast cheaper shadows."
kind = "improved"
+++

- **Ground mesh:** the battlefield was drawn on a half-metre mesh out to 170 m. Far away, each of its triangles is
  a pixel or two tall, and the graphics card shades whole 2x2 blocks of pixels for every one. The ground now uses
  0.5, 1, 2 and 4 m meshes by distance, and the finer mesh's points slide onto the coarser one over a band, so
  the ground never jumps or cracks where one meets the next. Craters keep their full detail close up.
- **Shadows:** each wheel casts a simple drum's shadow instead of its full model, and distant vehicles cast a
  cheaper shadow of their far-off model.
