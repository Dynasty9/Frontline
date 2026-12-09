+++
title = "Buildings and fences are put together faster"
summary = "A battle loads about five seconds sooner, and buildings and fences made while you play cost less."
kind = "improved"
+++

- Houses, walls, fences, sheds and vehicles are built of many parts that are merged into a few meshes to draw
  quickly. To merge a plain box part, the game read its shape back from the graphics card, half a millisecond with
  everything waiting, and there were ten thousand of them in a battlefield: about five seconds of loading, and a little
  of every model built as the camera reaches it in single-player. A plain box of any size is now worked out from one
  unit box instead, to exactly the same corners, faces and texture coordinates.
