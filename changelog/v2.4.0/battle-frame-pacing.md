+++
title = "Smoother large battles, and a 60 FPS cap for new players"
summary = "The battle display takes less time to refresh in large battles. New installs start capped at 60 FPS; existing installs keep their setting."
kind = "improved"
+++

With 500 soldiers in 100 squads and one squad selected, the median time to refresh squad orders and the command card fell from 0.291 ms to 0.076 ms. The 99th percentile fell from 0.514 ms to 0.194 ms. These timings cover those two HUD operations in Godot 4.7.2 on Linux, across three headless runs of 1,800 updates each.

Starting soldiers in hosted battles now receive one animation update per frame. The GDScript contact search also skips distant map cells once they cannot contain a closer contact.
