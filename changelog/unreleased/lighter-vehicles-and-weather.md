+++
title = "Vehicles and weather cost less in big battles"
summary = "Tanks and other vehicles spend less time picking targets and checking the way ahead. Vehicles off the screen stop animating parts nobody can see, and the drifting mist and smoke cost the same at any frame rate."
kind = "improved"
+++

- **Vehicle crews pick targets faster.** They check the likeliest targets first and only a handful at each look. A target that was hidden a moment ago gets checked again a second later.
- **Driving checks are cheaper.** Checking whether the road ahead is clear now skips the water lookup on dry ground.
- **Vehicles off the screen** (or hidden in the fog of war) stop moving their gun barrels, suspension, wheels and aerials until they come back into view. Their position, sound, dust and fire still update.
- **Mist, rain, dust and smoke** used to update every few frames, so a faster computer did more of that work. They now update on a fixed schedule.

In a 480-soldier, 20-vehicle battle, measured as paired runs against the previous build on the same seed:

| What | Before | After |
| --- | --- | --- |
| Vehicle simulation, per tick (3 pairs) | 3.8 ms | 2.7 ms |
| Whole simulation tick, 95th percentile (3 pairs) | 67 ms | 60 ms |
| Vehicle visuals, per frame (3 pairs, software-rendered) | 1.7 ms | 0.86 ms |
| Weather and smoke, per frame at 60 FPS | 0.50 ms | 0.15 ms |
| Weather and smoke, per frame at 144 FPS | 0.47 ms | 0.07 ms |
