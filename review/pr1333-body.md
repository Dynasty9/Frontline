The sky no longer shows flat grey, or a dark band along the horizon, after the game's window was minimized.

There are no pictures: the grey sky did not come back on the Mac, in eight pictures of one view before and eight after, as it depends on which frames the window skips.

## What was wrong

The volumetric clouds are drawn into a map of the whole sky, a strip a frame, and the sky reads the half of the map that was finished last. The strips were counted off every frame, even when nothing was drawn because the window was minimized. The skipped strips stayed black, and the sky showed them as grey through the haze.

## What changed

`CloudDome.step` waits until a frame has been drawn before it asks for the next strip.

## Checked

- Drawing one frame in eight, up to 112 of the 128 lines sampled in the sky's half stayed black for the first 420 frames. With this change none do. Drawing one frame in three, it was 88 of 128 at first, and none now.
- With every frame drawn nothing changes.
- New test `tests/unit/cloud_dome.gd`: it fails without the change.
- The cloud shadow, mountain cloud and typing tests pass.
