# Filmed blasts

Seven blasts the battle's explosions are drawn from: a heavy shell's crown of
earth (`shell`), another that burns at its heart (`heavy`), a narrower one (`spike`), a mortar bomb's low fan (`fan`), a
fuel fireball (`fuel`), a shell in water (`water`) and a burst seen from
straight above (`over`).

Original footage for Frontline, generated on 25 December 2026. It shows no
real event.

Each film is 64 frames on an 8 x 8 sheet: `_color` (its colour and how
thick the cloud is), `_shape` (red and green: which way the cloud faces; blue
and alpha: how it moves to the next frame) and `_bounds` (where each frame's
cloud lies). `tools/vfx/film_flipbooks.py` cuts them from the clips, with the
settings in `tools/vfx/films.json`. The browser build leaves them out
(`export_presets.cfg`) to spare the download.
