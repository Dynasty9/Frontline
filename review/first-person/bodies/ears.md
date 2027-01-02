[![On foot behind your own men: the grenade bursts and you hear it as you see it. Turn the sound on.](https://raw.githubusercontent.com/Dynasty9/Frontline/8145707434b105f80a21bd6267377bec3a616609/changelog/unreleased/hear-it-as-it-happens/ears.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/8145707434b105f80a21bd6267377bec3a616609/changelog/unreleased/hear-it-as-it-happens/ears.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/8145707434b105f80a21bd6267377bec3a616609/changelog/unreleased/hear-it-as-it-happens/ears.webm)**: On foot behind your own men: the grenade bursts and you hear it as you see it. Turn the sound on.

## What changed

On foot or in a vehicle's seat, a bang or a thud right beside you could reach your ears up to a second late. It now comes the moment it should.

- **What was wrong.** Sound takes its time over a distance, but the distance was measured from the ground the battle camera last looked at, not from you.
- **What's far off still comes late.** A shell well away still flashes first and booms after, as before.
- **Render time** is unchanged: nothing that is drawn was touched.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] The full test suite passes (1,277 tests), including one that checks both views listen from the player's eyes
- [x] Filmed on the MacBook Pro at Cinematic: a close burst's sound starts within one frame of its flash
- [ ] Multiplayer (host + client): not needed, this only changes when your own computer plays a sound

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip with sound, rendered on a real GPU, legible at embedded size
- [x] Presentation inventory and changelog validation pass
