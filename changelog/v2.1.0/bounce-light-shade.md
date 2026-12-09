+++
title = "Bounce light: in the shade, behind smoke, round fires"
summary = "Bounce light now lifts what stands in shade, such as a tank's shaded side and the ground in its shadow, and leaves sunlit grass and decks as they were. It stays hidden behind smoke and dust, and goes round a room more than once."
kind = "improved"

[[videos]]
file = "golden-pan.webm"
poster = "golden-pan.jpg"
caption = "Golden hour, panning and zooming out over the town at 60 frames a second, bounce light on."
+++

- **Where it belongs:** sunlit grass, roads, roofs and hulls no longer take a yellowish lift. The light lands in the
  shade beside them, where bounce light really shows. Men and vehicles take only a faint fill from the ground round
  them, so camouflage keeps its colours, and the shadows on open ground keep their depth.
- **Behind smoke and dust:** a dust cloud in front of a hull or a wall hides its bounce light, as it hides the hull,
  instead of the light showing through.
- **Coloured walls tint their surroundings:** a red-brick house faintly reddens the shade at its foot, even from
  the command height.
- **Rooms lit through their doors:** with a house's roof lifted, sunlight on its floor lights the shaded floor and
  walls round it.
- **Light goes round more than once:** what one wall throws onto the floor is thrown on again, into the corners of
  a room, and settles in a second or two.
- **Fires and lamps throw it too:** a burning car lights the wall and ground beside it in its colour.
- **Steady at the frame's edges.** Wet roads and smooth surfaces in shade also pick up a faint sheen of the colours
  round them.

### Light on newly revealed surfaces

Moving the camera or a vehicle no longer lets multi-bounce feedback borrow the
previous frame's light from a different surface. Each interpolated history sample
must agree in depth and facing before it can light the next bounce. This leaves the
existing shade strength, sunlight restraint and exposure unchanged.

The device regression is `godot --path . --rendering-method forward_plus --script
tests/fixtures/ssgi-feedback.gd`. It checks a stable surface, newly revealed ground,
a different-facing neighbour and an interpolation footprint crossing their edges.

The matched clip is a software-Vulkan capture at 30 fixed simulation frames per
second. It demonstrates the in-game view, not hardware speed. Source revisions,
camera settings and renderer setup are recorded in `bounce-light-shade/surface-history-capture.json`.
