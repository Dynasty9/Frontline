[![Five shots with the slide racked after each, seven shells loaded by hand, and one more down the sights.](https://raw.githubusercontent.com/Dynasty9/Frontline/36884195afbf8d3bb74a82483c482c8a2997bae3/changelog/unreleased/pump-shotgun/shotgun.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/36884195afbf8d3bb74a82483c482c8a2997bae3/changelog/unreleased/pump-shotgun/shotgun.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/36884195afbf8d3bb74a82483c482c8a2997bae3/changelog/unreleased/pump-shotgun/shotgun.webm)**: Five shots with the slide racked after each, seven shells loaded by hand, and one more down the sights.

## What changed

Your soldier can take a pump shotgun from the barracks (**Shift+M**) in place of his rifle, on either side, and you work it by hand.

- **Racked after every shot.** The pump comes back, the empty shell is thrown out and the pump is slammed home. He can't fire till it is.
- **Loaded a shell at a time.** **R** rolls the gun over and his hand thumbs shells in one by one, each a little differently. Shot dry, the first goes straight into the open port and the slide is slammed on it. Firing stops the loading.
- **Buckshot or slugs.** Nine pellets that spread, or one heavy ball that carries to 80 m. A choke tightens the pellets.
- The host counts every shell and pellet, so what you see is what the other players get.

Others see a lighter version of the gun, with fewer triangles the further off they are. On an M4 Pro at Cinematic the view costs 26.65 ms of GPU time a frame with the shotgun and 26.59 ms with the M4 at the same spot.

In the clip the far house loses its roof as he aims. That fault is already in the game, and the fix for it is ready in a separate change to houses seen on foot.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] The full test suite passes with the later first-person rounds on top, with new tests for the pellets, the pump and loading shell by shell
- [x] Multiplayer: the host decides every shot and shell, and a client's hands follow what it says
- [x] Battles at Cinematic on the MacBook Pro with no script or shader errors

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] One clip, rendered on a real GPU (Apple M4 Pro, Forward+, Cinematic), legible at embedded size
- [x] Presentation inventory and changelog validation pass
