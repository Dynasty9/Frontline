+++
title = "Soldiers keep moving smoothly after vaulting a wall in single-player"
summary = "In a single-player battle, a soldier walking on after vaulting a low wall no longer freezes in place on screen for as long as he keeps walking."
kind = "fixed"
+++

- In single-player the battle runs in a separate background process and your screen draws what it sends. That side
  has no map of the walls, and checking whether a man was still over one failed every frame. While he walked on after
  a vault his animation stopped updating, and on a development build every such frame also stalled for a moment.
