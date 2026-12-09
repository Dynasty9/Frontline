+++
title = "Buildings, vehicles and props draw faster"
summary = "Buildings, vehicles and props cost the graphics card less to draw. Only paving that a shell hole or trench cuts through still needs the extra work."
kind = "improved"
+++

The shared surface material (walls, roofs, vehicles, props, paving) could cut a hole in itself over a crater or a trench, though only the paving ever did. A material that can cut holes loses Godot's cheap depth-only draw for the depth pass and the shadow maps, so every wall and vehicle paid for the paving's holes.

- Paving now has a copy of the material that cuts; everything else uses one that never does.
- Nothing looks different: paving still opens over craters and trenches.
- Paving inside a building's merged town batch still batches, and still takes snow.
