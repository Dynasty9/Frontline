[![An M4 fired from the hip and over its sight.](https://raw.githubusercontent.com/Dynasty9/Frontline/6c7d49a33f6e25c8b47d71e2e8b65c4445ee068c/changelog/unreleased/firing-the-rifle/firing.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/6c7d49a33f6e25c8b47d71e2e8b65c4445ee068c/changelog/unreleased/firing-the-rifle/firing.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/6c7d49a33f6e25c8b47d71e2e8b65c4445ee068c/changelog/unreleased/firing-the-rifle/firing.webm)**: An M4 fired from the hip and over its sight.

[![The AKM fired from the hip.](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/akm.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/akm.webm)

**[Play the AKM (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/akm.webm)**

| Before | After |
| --- | --- |
| ![The old flash, like a bonfire at the muzzle](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/before/m4-hip-flash-2.jpg) | ![The new flash](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/m4-hip-flash-2.jpg) |
| ![An empty case the size of a hand beside the sight](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/before/m4-aimed-case-2.jpg) | ![The case a streak of brass](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/m4-aimed-case-2.jpg) |
| ![The words lying across the sight's window](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/before/m4-enemy-down.jpg) | ![The words above the sight](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/m4-enemy-down.jpg) |

![The helicopter pilot's left hand on its lever](https://raw.githubusercontent.com/Dynasty9/Frontline/10afb979f8b5f52a46ae31d8dec15c103c4e9fa8/review/first-person/firing/after/helicopter-lever.jpg)

## What changed

Firing was the weakest part of the first-person view: the flash looked like a bonfire, empty cases hung in the view like gold bars, and the rifle hardly moved.

- **Flash.** Burning gas thrown out by the flash hider for two or three frames, a different one each round, broader on the AKM. Its brightness is capped so a burst doesn't make the whole view flicker.
- **Smoke.** A puff at each round that stays where it was in the world as you turn and walk, thinner when you aim.
- **Empty cases.** Thrown hard to the right, smeared along their way as a camera would see them, in a truer brass.
- **Kick.** About 1.7 times as much from the hip. Aimed fire, the climb and where rounds go are unchanged.
- **"Enemy down"** is above an open sight instead of across its window.
- **Helicopters.** The pilot's left hand holds a modelled lever, and his arm no longer goes through the door.

It follows on from #1402, #1406 and #1411, whose changes show here until those merge.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] Unit tests for the flash going out, cases and smoke left behind as he turns, and where the words go
- [x] Played on the MacBook Pro at Cinematic with both rifles, stepped through frame by frame: no trails, no hitch on the first shot
- [x] Flicker measured from the hip: a round changes the picture's average brightness by 2 to 6.5 levels out of 255
- [ ] Multiplayer (host + client): not affected; only your own view of your rifle changes

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic), legible at embedded size
- [x] Presentation inventory and changelog validation pass
