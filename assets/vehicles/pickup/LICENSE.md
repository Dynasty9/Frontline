# Pickup body

`body.res`, `body_color.jpg`, `body_normal.png` and `body_surface.jpg` are the
shell of the gun pickup and the anti-aircraft pickup.

- The design was drawn as a photograph of a worn 1990s double-cab pickup with
  Seedream 5.5 through [Higgsfield](https://higgsfield.ai), laid over a render
  of the game's own truck so the proportions match. It carries no maker's badge.
- That picture was turned into a textured mesh with Tripo H3.1 through
  Higgsfield.
- `tools/vehicles/photo_bodies/fit_body.py` fitted it to the truck's axles and bed,
  took it from 21,000 triangles to 14,000 and baked its textures onto new UVs.
  `tools/vehicles/photo_bodies/pack_body.gd` packed the mesh with its levels of detail.

`body_surface.jpg` holds occlusion (red), roughness (green) and how far the
paint takes the truck's own colour (blue).
