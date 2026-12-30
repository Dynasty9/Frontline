[![A 4x scope, suppressor, grip, laser and heavy plates chosen in the barracks, then out of the door and into the fight.](https://raw.githubusercontent.com/Dynasty9/Frontline/a110d93deb5e257f87f620ac20480fc00e08c23e/changelog/unreleased/kit-out-your-soldier-in-the-barracks/barracks.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/a110d93deb5e257f87f620ac20480fc00e08c23e/changelog/unreleased/kit-out-your-soldier-in-the-barracks/barracks.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/a110d93deb5e257f87f620ac20480fc00e08c23e/changelog/unreleased/kit-out-your-soldier-in-the-barracks/barracks.webm)**: A 4x scope, suppressor, grip, laser and heavy plates chosen in the barracks, then out of the door and into the fight.

## What changed

Your own soldier can now be kitted out before he goes into the battle. Press Shift+M, or select a Barracks and press **Your soldier**, and you're in a barracks with your rifle on the bench and your soldier beside it.

- **The rifle.** Each has five places to fit something: sight, muzzle, grip, magazine, and torch or laser. That makes 20 attachments between the M4 and the AKM, each modelled and painted to be seen from a hand's breadth away, and each sight can be aimed through.
- **The man.** Light rig, standard vest or heavy plates, and three ways to fill his pouches.
- **Every choice gives something up.** Bars show what you gain and lose. The host checks every kit, so it plays the same online. Your last kit is kept.
- **Two ways in.** Walk out of the door of a Barracks you've built, or parachute in over the cursor. In Trench Assault you still drop into your own trench.
- **On the field.** Suppressed shots have no flash and don't give you away at night. **L** works the torch. The laser puts a dot where a round will go.
- **Opening it doesn't freeze the first time.** The room is readied while the battle loads: with nothing saved on the Mac, the longest frame as it opened fell from 27 s to 0.05 s. That first load after an update takes about 22 s longer, and later ones 0.2 s. Leaving fades to black until the men outside are ready to be seen.

It follows on from #1402, whose changes show here until that one merges. The suppressed shots are made from the rifle sounds already in the game, and nobody has judged them by ear yet.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] Unit tests for the kit's rules, what each choice changes, and holding and aiming both rifles; a commander test that drops in with a kit and walks out of a Barracks
- [x] Played on the MacBook Pro at Cinematic: each attachment on both rifles, all three armours on both sides, the torch at night
- [ ] Multiplayer (host + client): the order and its checks run through the local server; two computers haven't been tried

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic), legible at embedded size
- [x] Presentation inventory and changelog validation pass
