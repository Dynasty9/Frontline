+++
title = "Clouds with depth"
summary = "On Cinematic, and in photo mode, the flat painted clouds give way to real ones: cumulus with bright sunlit tops and grey bases, a silver lining against the sun, sheets, mackerel skies and cirrus above them, coloured by golden hour and dusk, and their shadows crossing the field beneath them."
kind = "new"

[[comparisons]]
before = "golden-before.jpg"
after = "golden-after.jpg"
caption = "Golden hour from the grass: the painted cloud layer, then cumulus lit gold on the sun's side."

[[comparisons]]
before = "dusk-before.jpg"
after = "dusk-after.jpg"
caption = "Dusk: the low sun lights the clouds orange, their shaded sides the violet of the cooling sky."

[[comparisons]]
before = "day-before.jpg"
after = "day-after.jpg"
caption = "Midday: fair-weather cumulus, grey underneath with the sun bright round their edges."

[[comparisons]]
before = "rain-before.jpg"
after = "rain-after.jpg"
caption = "Rain: a low, ragged deck of dark cloud in place of a flat grey sky."

[[screenshots]]
file = "command-view.jpg"
caption = "From the command camera tilted low, golden hour's cumulus fill the sky over the battle."
+++

- **Volumetric clouds** (Settings > Graphics > Volumetric clouds) are on in the Cinematic preset, and photo mode has
  a Clouds switch of its own on any preset.
- Every time of day has its own sky, following the day's weather: grey-based sheets at dawn, fair-weather cumulus
  heaping up through midday, flattening in the evening, pink and orange undersides at dusk, moonlit sheets at night,
  and a low, dark deck in rain, overcast and snow.
- One sky holds several kinds of cloud, arranged as real weather arranges them. Cumulus all share one flat base
  level and stand in rows along the wind, with the odd one towering over the rest; stratocumulus lies in sheets of
  rounded cells with open lanes round them. High above, fine streaks of cirrus lead the coming weather, with a
  mackerel field of altocumulus behind them on the upwind side of the sky and clear blue downwind. Behind the breaks
  in a rain deck is a grey sheet, not blue.
- The clouds drift with the wind, and the shade crossing the battlefield is cast by the clouds you see above it.
- With the clouds on, midday's sky is drawn rather than photographed, so the photograph's own clouds don't clash
  with them.
- They are drawn into a map of the whole sky a strip at a time, about once a second, and slide and drift between
  drawings, so they cost about half a millisecond a frame on a fast graphics card with the sky in view, under 0.1 while
  the camera looks down at the ground, at any screen size. The browser version keeps the painted clouds.
