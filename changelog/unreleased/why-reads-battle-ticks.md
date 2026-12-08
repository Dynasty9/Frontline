+++
title = "The performance readout no longer blames a healthy simulation"
summary = "The console's why, top and render reports count the battle's 30 ticks a second, not the engine's faster physics steps, so they stop saying the simulation can't keep up when it can."
kind = "fixed"
+++

With the skinned soldier models, the engine's physics steps 120 times a second while the battle itself still ticks 30 times a second. The readout multiplied each battle tick's cost by 120, so a 9.6 ms tick was reported as 115% of real time and "5.2 ticks a frame". It now counts battle ticks: the same tick is about 29% of real time, and the advice points at what is actually slow.
