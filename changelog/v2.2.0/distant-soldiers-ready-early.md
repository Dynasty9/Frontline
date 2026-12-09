+++
title = "No stutter when a new kind of soldier first comes into view"
summary = "The figures drawn for distant soldiers are now prepared for every kind of soldier while the battle loads, so the first mortarman, drone operator or tank crew to appear no longer costs a slow frame."
kind = "improved"
+++

- **What was slow:** soldiers far from the camera are drawn as simple shared figures, one set per kind of soldier and
  side. The first time a kind came into view, the game built a full model of it to take those figures from, then read
  its parts back from the graphics card: 20 to 40 ms in one frame, a visible hitch each time a new kind of unit was
  bought or rolled up.
- **Now:** every kind of soldier is built once while the battle loads (about a quarter of a second, hidden in the
  loading screen), and its parts keep their shapes as they're made, so nothing is read back from the graphics card. In
  a single-player battle on the Low preset, the worst such frame went from 36 ms to under 5 ms.
