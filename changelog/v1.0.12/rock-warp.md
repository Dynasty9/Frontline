+++
title = "Cliff faces that don't repeat"
summary = "Cliff textures no longer repeat in obvious tiles."
kind = "improved"
+++

Three additional scalar noise reads per terrain fragment; material reads stay at eighteen. Warping is fixed in world space and shared by colour and normal coordinates.

Technique reference: [research source](https://developer.nvidia.com/gpugems/gpugems3/part-i-geometry/chapter-1-generating-complex-procedural-terrains-using-gpu).
