+++
title = "Panning the camera costs less"
summary = "Working out which parts of the map the camera can see, to stream the scenery in, now tests only the ground near the view instead of everything out to the horizon: a millisecond less of every frame the camera moves."
kind = "improved"
+++

- **What was slow:** every frame the camera moved, the game checked which 128-metre squares of the map were in view, to
  build and show the scenery there. It boxed in everything out to the far edge of the view, well over two thousand
  squares, and tested each one, though only a score or so can be seen at once: about 0.9 ms of every such frame.
- **Now:** each row of squares is narrowed to the stretch the view can reach before testing, and the same squares come
  out (checked against the old way over ten thousand frames). The check takes 0.07 ms.
