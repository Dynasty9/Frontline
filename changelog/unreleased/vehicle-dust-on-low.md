+++
title = "Vehicles raise dust on every setting"
summary = "On Low and in the browser a vehicle driving over dry ground now leaves a plume of dust hanging along its route and drifting off downwind, where before it raised almost none."
kind = "fixed"

[[comparisons]]
before = "before.jpg"
after = "after.jpg"
caption = "A convoy on a dirt road on the Low setting: a trail of dust behind it drifting off across the field, where before there was none."

[[screenshots]]
file = "detail.jpg"
caption = "Seen from low down behind the column: a warm haze thrown up off the road, drifting off across the field"
+++

- **Dust you can see from afar:** with volumetric fog off (the Low setting and the browser) a vehicle's dust
  sat as small puffs pressed flat on the ground and barely showed. It now billows up behind the vehicle into one
  continuous haze that hangs along its route and drifts away downwind.
- **Dust that looks like dust:** a fine, warm haze with faint wisps in it, thickest near the ground and glowing
  when the sun is behind it, instead of the rolling billows of smoke. This holds on every setting.
- **As thick in the browser:** the browser's renderer drew the plume thinner, so there it is given more body
  and reads as clearly against the road.
- With volumetric fog on, the air still carries the dust as before, so the two never double up.
