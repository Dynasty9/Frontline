+++
title = "Mist in the hollows, smoke that drifts, light under the water"
summary = "The air over the battlefield lies in layers now: ground mist in the low ground, a sunlit haze above, smoke plumes that drift off downwind, and weather that varies across the map. A net of sunlight plays over shallow beds and flickers on hulls and piers."
kind = "improved"

[[videos]]
file = "dawn-approach.webm"
poster = "dawn-approach.jpg"
caption = "Dawn approach, before and after the coastal mist correction: matching camera, seed, exposure and full High settings. Three seconds of actual Forward+ output with a static naval fixture and advancing camera and weather, at normal simulation speed; software Vulkan capture, not a performance measurement."
+++

- **Ground mist** lies level in the valley, the hollows and along the water, a pale sheet at dawn with the hills
  rising out of it, and rises off wet ground after rain, torn into wisps by the wind. A **haze** lies higher
  up; the sun lights it, so clouds throw shafts of shadow through it.
- **Smoke that hangs**: a barrage or a burning building leaves a plume, dense where it rose, drawn out downwind,
  lit on top and grey underneath, breaking up and thinning away. Over a burning house or wreck the billows nearest the
  flames glow a dull orange, darkening to grey as they climb, and each shell burst flashes the smoke hanging round it.
- **Low sun**: at dawn, golden hour and dusk the air throws the sun's light forward, so it glows close around a low
  sun while looking across or away from it stays clear, and the air in the shadow of houses, woods and ridges stays dark.
- **The weather varies across the map**: rain comes over in heavier and lighter bands, and shells and vehicles raise
  dust from dry ground.
- **Dust behind a column**: vehicles on a dirt road or bare earth leave a pale bank of dust along their route that
  drifts off downwind and settles over half a minute or so. A paved street gives little, and grass, mud, water and rain
  give none.
- **Lights in the night air**: after dark a damp haze lies low over the field, so street lamps glow with soft halos,
  vehicles driving near you show their headlight beams, and flares, muzzle flashes and shell bursts bloom in it.
- **Rain far off**: under rain, distant showers hang as soft grey veils from the clouds, slanted by the wind, and
  drift across the valley, instead of the distance just turning to haze.
- It all eases off as you zoom out, so it never hides the fighting you're watching. It's scenery only: it doesn't
  change who can see whom.
- **Caustics**: a fine, even net of thin, sun-tinted lines of light, brightest where they meet, slowly re-forms
  across the sand and mud in the shallows, crisp in the first metre or so and softening deeper down (from Medium water quality, finer from High).
  From High it's also thrown back up onto hulls, piers and banks just above the water.
- The browser version gets a lighter version of the mist and smoke through its distance fog, and the simpler caustics.

### Weather drift at cell boundaries

The weather texture now shifts in the same frame as its sampling offset when the
air crosses a grid cell. Previously the old texture could stay in place until the
next row sweep finished, briefly moving the fog or smoke back by a whole cell.
The change keeps the existing densities, cloud lighting and caustic strengths.

### Clearer coastal sightlines

Open water no longer receives the same extra pooling weight as an enclosed
terrain hollow. The weather grid already makes the shore humid; stacking both
weights had turned dawn mist into an opaque band over nearby boats. The terrain-hollow
weighting, cloud lighting, caustic strength and exposure stay unchanged.

The matched clip is a software-Vulkan capture at 30 fixed simulation frames per
second. It demonstrates the in-game view, not hardware speed. Source revisions,
camera settings and renderer setup are recorded in `layered-air-and-caustics/weather-boundary-capture.json`.

The matched motion capture and its source revisions are recorded in `layered-air-and-caustics/dawn-approach-capture.json`.
