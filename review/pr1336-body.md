| Before | After |
| --- | --- |
| ![Before: Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.](https://raw.githubusercontent.com/Dynasty9/Frontline/264297f66c88af333f5b6a2732640eede6309ffb/changelog/unreleased/smooth-lens-glow/before.jpg) | ![After: Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.](https://raw.githubusercontent.com/Dynasty9/Frontline/264297f66c88af333f5b6a2732640eede6309ffb/changelog/unreleased/smooth-lens-glow/after.jpg) |

*Lens glow from a gun firing at night, both pictures brightened alike: it fell in upright stripes; now it is smooth.*

Lens glow from a fire or flash at night no longer shows stripes, and a bright hit no longer prints four square spots round itself.

## What was wrong

- The glow behind the lens ghosts was blurred with samples one and a half texels apart. Some texels counted whole and others by halves, so a small light left a comb, and the ghosts magnified it into stripes.
- The warm glow close round a bright point was four samples set too far apart to touch, so a spark got four separate spots.

## What changed

- The blur counts every texel once, by its own weight. It is as wide as before and takes 19 samples instead of 25.
- The close glow takes nine samples a texel apart, heaviest in the middle, instead of four. It is slightly narrower.

## Checked

- Two small lights drawn through the game's own lens pass, with the ghosts turned up far past normal: a plaid pattern and four spots before, smooth after.
- The cinematic lighting and typing tests pass. There is no new automated test, as the tests run without a graphics card.
- Filmed on the Mac: the night glow is smooth. The four spots showed in a hit before; no hit at the same moment was caught after, so there is no picture pair of those.
- Frame rate on the Mac is the same within what other jobs there make it swing: 38 before and 37 after by night, 26 to 28 in a battle for both.
