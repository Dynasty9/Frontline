# The sea's wind waves

`sea_waves.png` is Frontline's own: a patch of open sea simulated by
`tools/vfx/bake_sea_waves.py` (a wave spectrum summed with a Fourier
transform, after Tessendorf's "Simulating Ocean Water") and stored as 64
looping frames. No third-party data goes into it. Rebuild it with:

```sh
python tools/vfx/bake_sea_waves.py
```

Each texel holds the surface's slope downwind and across (R, G), the foam the
breaking crests leave (B) and the surface's height (A). It must stay lossless
and linear; the game cuts the sheet into a texture array and makes its mipmaps
itself (`WaterView._sea_waves`).
