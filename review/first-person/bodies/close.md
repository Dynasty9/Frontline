[![Round the room, up at the beams, out of the front door and up to a tree.](https://raw.githubusercontent.com/Dynasty9/Frontline/787ab29fe1bf9fc6039e2274d8211a744761bf23/changelog/unreleased/houses-and-woods-up-close/close.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/787ab29fe1bf9fc6039e2274d8211a744761bf23/changelog/unreleased/houses-and-woods-up-close/close.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/787ab29fe1bf9fc6039e2274d8211a744761bf23/changelog/unreleased/houses-and-woods-up-close/close.webm)**: Round the room, up at the beams, out of the front door and up to a tree.

## What changed

Houses and woods now hold up when you stand in them in first person.

- **Roofs and ceilings stay on.** Walk in and there is a plastered, beamed ceiling over the room. From the commander's view roofs still lift off.
- **Rooms look lived in.** Inside walls are painted plaster without the moss and stains of the outside. Radiators, wooden furniture and books have real shape.
- **The light holds.** The room no longer shows patches, torn edges or bright strips, and going out of the door no longer whites out the picture.
- **Real leaves and bark.** The flat green shapes among the leaves are gone, leaves draw aside as you push through them, and trunks are round.
- **No blue outlines on foot.** Friends no longer shine blue through walls and trunks in first person.

**Frame time** (MacBook Pro, Cinematic, 1600x900): 21.9 ms in the room, against 21.4 ms before this change. On foot in the attack scene it is 26.1 ms, against 26.5 ms. The commander's view of a town is about 18.5 ms.

**Still to come in later pull requests:** walls, furniture and doors that stop you, windows that show the real room, and a rifle that stays readable in the shade just outside a door. At a steady walk you can still pass through the front door before it has swung open; that is why he pauses for it in the clip.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] The full test suite passes (1,283 tests), including new ones for the room light and the lens
- [x] Filmed on the MacBook Pro at Cinematic with no script or shader errors
- [ ] Multiplayer (host + client): not needed, this only changes what is drawn

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU, legible at embedded size
- [x] Presentation inventory and changelog validation pass
