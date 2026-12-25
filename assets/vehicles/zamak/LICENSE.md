# Zamak body

`body.res`, `body_color.jpg`, `body_normal.png` and `body_surface.jpg` are the
shell of the Zamak's cab, bonnet and wings; the `glass_*.res` are its panes.

- The design was drawn as a photograph of a bonneted 6x6 army truck's front with
  Seedream 5.5 through [Higgsfield](https://higgsfield.ai), laid over a render
  of the game's own model so the proportions match. It carries no maker's badge.
- That picture was turned into a textured mesh with Tripo H3.1 through
  Higgsfield.
- `tools/vehicles/photo_bodies/fit_body.py` fitted it to the game's axles, took
  it to 11,000 triangles, baked its textures onto new UVs and made its four
  lighter versions. `tools/vehicles/photo_bodies/pack_body.gd` packed them.

`body_surface.jpg` holds occlusion (red), roughness (green) and how far the
paint takes the vehicle's own colour (blue). The game lays the army's
camouflage over the paint.
