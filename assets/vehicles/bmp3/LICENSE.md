# BMP-3 hull

`body.res`, `body_color.jpg`, `body_normal.png` and `body_surface.jpg` are the
BMP-3's hull with its skirts, hatches and doors.

- The design was drawn as a photograph of a BMP-3 without its turret and tracks with Nano Banana 3 through
  [Higgsfield](https://higgsfield.ai), laid over a render of the game's own
  model so the proportions match. It carries no maker's badge.
- That picture was turned into a textured mesh with Tripo H3.1 through
  Higgsfield.
- `tools/vehicles/photo_bodies/fit_body.py` fitted it to the game's model, took
  it to 14,000 triangles, baked its textures onto new UVs and made its lighter
  versions. `tools/vehicles/photo_bodies/pack_body.gd` packed them.

`body_surface.jpg` holds occlusion (red), roughness (green) and how far the
paint takes the vehicle's own colour (blue).
