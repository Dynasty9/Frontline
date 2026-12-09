+++
title = "A steadier minimap"
summary = "The minimap redraws a little at a time, so the camera and cursor stay responsive."
kind = "improved"
+++

- Map details, combat markers, units and co-op markers take turns updating, reducing the work that lands on any one frame.
- The camera wedge and pointer update every frame. Rotating or resizing the minimap keeps all its layers aligned.
- Large-map building checks run in small slices, and soldiers share repeated smoothing calculations without changing their movement.
