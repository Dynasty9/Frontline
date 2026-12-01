+++
title = "Shell bursts no longer fill the view with glowing haze"
summary = "A shell burst no longer hangs a huge glowing ball of haze over the field: by day it's a blink, at night a soft glow round the smoke it lights. Dust and smoke at night now read moonlit grey instead of black, headlight beams show more in dust and mist than in clear air, and tail lights glow softly."
kind = "fixed"

[[screenshots]]
file = "before-after.jpg"
caption = "Before and after, matched seed and camera: a shell burst at night and on an overcast day, 0.1 s after it went off; a battle at night (moonlit smoke, softer tail lights); and the browser version at night"

[[screenshots]]
file = "burst-over-time.jpg"
caption = "One burst, before and after, at night and by day, from the instant it goes off to 3 seconds later"

[[videos]]
file = "night-bursts.webm"
poster = "night-bursts-poster.jpg"
caption = "Before (top) and after (bottom): shells bursting at night while a machine gun fires across the field. Before, each burst washed the view in orange haze. Now the burst lights its own smoke and the air close round it, then fades."
+++

- **Shell bursts:** a burst's flash used to light the haze for 20 metres round it, so for a third of a second the
  field disappeared behind a glowing ball. That happened by day too. Now, by day, the flash is a blink the daylight
  swamps. At night it puts a soft glow in the air close round it, and the smoke over it is lit hot near the flash and
  dims towards the edges. Muzzle flashes are toned down the same way.
- **Smoke at night:** dust and smoke clouds were near black against the moonlit field. Now they read moonlit grey,
  a little darker than the ground round them, as they do by day.
- **Headlights:** beams show softly in clear night air and brightly through mist, dust and smoke.
- **Tail lights** throw a soft red glow on the ground behind a vehicle, not hard red patches.
