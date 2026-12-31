[![An M4 fired, reloaded and aimed in the new gloves.](https://raw.githubusercontent.com/Dynasty9/Frontline/d517ff3fbff722f5957b05ec6a97cf2f28346364/changelog/unreleased/hands-that-hold-the-rifle/hands.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/d517ff3fbff722f5957b05ec6a97cf2f28346364/changelog/unreleased/hands-that-hold-the-rifle/hands.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/d517ff3fbff722f5957b05ec6a97cf2f28346364/changelog/unreleased/hands-that-hold-the-rifle/hands.webm)**: An M4 fired, reloaded and aimed in the new gloves.

[![The AKM's bolt drawn back with a finger hooked round its handle.](https://raw.githubusercontent.com/Dynasty9/Frontline/2e8dbc9aa92b93fec384556198a527c313383b09/review/first-person/gloves/after/akm.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/2e8dbc9aa92b93fec384556198a527c313383b09/review/first-person/gloves/after/akm.webm)

**[Play the AKM's reload (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/2e8dbc9aa92b93fec384556198a527c313383b09/review/first-person/gloves/after/akm.webm)**: emptied, a new magazine, and the bolt drawn where you can see it.

| Before | After |
| --- | --- |
| ![The old hand holding a magazine](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/before/m4-reload-3-new-magazine.jpg) | ![The new hand closed round the magazine](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/after/m4-reload-3-new-magazine.jpg) |
| ![The old arm while aiming](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/before/m4-aimed.jpg) | ![Both new hands round the rifle while aiming](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/after/m4-aimed.jpg) |
| ![The old glove and sleeve at the hip](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/before/m4-hip.jpg) | ![The new glove and sleeve at the hip](https://raw.githubusercontent.com/Dynasty9/Frontline/195ddc039cd2a30965e3ac156decb51103c5d4d6/review/first-person/gloves/after/m4-hip.jpg) |

## What changed

The hands in the first-person view were the infantry character's, made to be seen across a field: smooth, blurred up close, and still. They're now modelled for this view alone.

- **Gloves for each side.** The Coalition has fabric and leather with rubber knuckle guards; the Rebels have worn brown leather. Seams, stitching and creases hold up a hand's breadth from the camera.
- **Fingers with joints.** The trigger finger lies along the rifle until you aim or fire, then pulls the trigger. In a reload the other hand opens, lets go of the handguard and closes on the magazine. Both foregrips from the barracks have their own hold.
- **The AKM's bolt.** After an empty magazine he rolls the rifle over, reaches round the outside, hooks a finger over the handle and draws the bolt where you can see it. Before, his hand passed through the rifle.
- **Sleeves with real folds.** They're printed in his own uniform's camouflage.
- **Vehicles.** The same hands hold the wheel, the tiller and the stick.

The new hands cost about 0.2 ms of GPU time a frame on the MacBook Pro at Cinematic (29.1 to 29.3 ms, on foot at the hip).

It follows on from #1402 and #1406, whose changes show here until those merge. The M4's clip was filmed just before the sleeves were made about 15% lighter; the AKM's shows them as they are now.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] Unit tests for the finger on the trigger, the hand opening to let go, the AKM's bolt, the sleeves' camouflage and the hands in the cabs
- [x] Played on the MacBook Pro at Cinematic: the M4 and AKM at the hip, aimed and reloaded, a Humvee's wheel and a helicopter's stick
- [x] The AKM's new bolt action gone through frame by frame at Cinematic: nothing passes through the rifle, and the finger stays round the handle until he lets go
- [ ] Multiplayer (host + client): not affected; only your own view of your hands changes

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic), legible at embedded size
- [x] Presentation inventory and changelog validation pass
