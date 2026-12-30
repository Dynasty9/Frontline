[![A walk into a sprint, a jump, side-steps and aimed bursts, with nothing over the rifle.](https://raw.githubusercontent.com/Dynasty9/Frontline/ddace601aa770bf532d910fdaf2b0bdd28a7f10e/changelog/unreleased/a-clear-view-of-your-rifle/clear-view.jpg)](https://raw.githubusercontent.com/Dynasty9/Frontline/ddace601aa770bf532d910fdaf2b0bdd28a7f10e/changelog/unreleased/a-clear-view-of-your-rifle/clear-view.webm)

**[Play the clip (WebM)](https://raw.githubusercontent.com/Dynasty9/Frontline/ddace601aa770bf532d910fdaf2b0bdd28a7f10e/changelog/unreleased/a-clear-view-of-your-rifle/clear-view.webm)**: A walk into a sprint, a jump, side-steps and aimed bursts, with nothing over the rifle.

## What changed

On foot, the bottom of the screen is clear and the rifle feels like something you carry.

- **Nothing over the rifle.** The dark band is gone. Health and ammunition sit in soft corners, and the key hints leave after 15 seconds; F1 brings every control back.
- **Weight.** The rifle trails as you set off, carries on as you stop, floats in a jump and sinks as you land. Aimed, it stays steady.
- **A steady view.** The camera used to shudder between the host's updates. Measured frame by frame on the Mac, unevenness while walking went from 1.20 to 1.01 and in a jump from 1.28 to 1.01 (1.00 is perfectly even).

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [x] The gunplay and on-foot unit tests pass
- [x] Walking and sprinting are as even in an online battle as in a solo one; the jump was not measured online

## Presentation

- [x] One continuous take at Cinematic on the MacBook Pro (Apple M4 Pro, Forward+)
- [x] Presentation inventory and changelog validation pass
