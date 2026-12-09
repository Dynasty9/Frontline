+++
title = "Less stutter while the camera follows a squad"
summary = "The ground that bodies, wrecks and thrown debris land on is laid under the camera five times faster: a camera following a squad across the map no longer stalls a frame for several milliseconds each time it moves on."
kind = "improved"
+++

- **What was slow:** the ground under the camera is given a solid surface for the men who fall, the bits of wreck
  thrown about and the dirt a shell throws up to land on, in tiles of 32 metres, a few tiles ahead all round. Each
  tile took nearly three milliseconds to lay, and a camera following a squad brings a dozen at a time, up to two in a
  frame.
- **Now:** each tile takes about half a millisecond, with exactly the same heights.
