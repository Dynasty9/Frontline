Grass and fuel fires left a black star of spikes on the ground, and small ones were cut off along a clean line on the downwind side. The ground now burns in ragged, uneven patches.

Before and after pictures from the game at Cinematic are still to be taken.

## What was wrong

- The burn's outline was read from noise by direction alone, fine detail included, which draws that detail out into rays from the middle.
- The mesh it is painted on was 1.4 times the fire's size. With the wind behind it a small fire burns further than that, so the black ended at the mesh's own edge.

## What changed

- The outline takes only broad bulges by direction. Its bays and frayed edge now come from the place on the ground. This is one more texture read for each pixel of burnt ground.
- The mesh is sized from how far the burn can reach (`GroundFires.burn_reach`).

Only the look changes: where fires spread and whom they hurt is as before.

## Checked

- New test `tests/unit/burnt_ground_reach.gd`: the burn is gone before its mesh ends, for fires of 2.2 to 12 m, and the old size cuts small ones off.
- Drawn side by side, old and new, in a small test scene at four sizes: no spikes and no cut edge.
- Typing, changelog and naming checks pass. Frame rate has not been measured.
