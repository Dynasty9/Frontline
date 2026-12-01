+++
title = "Battles load about fifteen seconds sooner"
summary = "Working out where soldiers and vehicles can go, at the end of laying the map out, now takes a second and a half instead of about sixteen."
kind = "improved"
+++

- After the map is laid out, the game works out every one of its million squares again for the routes men and
  vehicles take: how steep, how wet, what stands on it. It did that square by square, sixteen seconds of every
  battle's loading (in single-player, while the loading screen waits on the battle being set up). It now runs the same
  sums over the whole map in one pass: 1.5 seconds, with exactly the same routes.
