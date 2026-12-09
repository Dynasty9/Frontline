+++
title = "Smoother frame rate on large maps"
summary = "The squad roster, unit symbols and minimap cost about half as much to draw, and late or ruined building pieces merge into fewer draw calls."
kind = "improved"
+++

In paired runs on a 2 km map with 500 units (RTX 3090, 1080p, High), the frame rate rose from 19.8 to about 25.8 FPS and median frame time fell from 45 ms to 35 ms. Draw calls fell from about 9,260 to about 7,200. On a 3 km map the frame rate rose from 20.8 to 22.7 FPS and the slowest 1% of frames fell from 120 ms to 81 ms.

The roster no longer scans every soldier for every squad, squad symbols and group pips are built without temporary arrays, and the minimap only rebakes when a building is added or removed instead of walking every structure every few seconds. Together these fell from about 3.9 ms to 2.2 ms per frame at 2 km. The minimap's view outline no longer traces four rays across the terrain every frame, which took its drawing from about 1.5 ms to 0.6 ms per frame. Wall and rubble pieces that arrive after their area has been merged now merge into a further block instead of drawing one by one. A wall holed in a fight used to stay out of its block for good, drawing fifteen to twenty parts on its own; once it has been left alone for 15 seconds it merges again, which in three further paired runs at 2 km (1080p) took draw calls from about 9,150 to 7,780 and the frame rate from 19.2 to 21.1 FPS.

The benchmark can now count draw calls by owner with `--draw-census`, and its report splits draw calls into scene, shadow and interface passes.

Merged scenery and vehicle crews no longer copy their materials by asking the graphics driver for every setting's default. With rendering on its own thread, those questions stalled the game about 1,100 times in a 2 km battle. Wrecks and parked cars, copied from a stocked vehicle model, are now copied without those questions too.
