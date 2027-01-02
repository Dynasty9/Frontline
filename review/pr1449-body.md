_Before and after pictures, filmed at Cinematic on the MacBook Pro, will go here before this is marked ready._

## What changed

Two faults on the clocks of town towers and churches:

- The rim round a tower clock had only twelve straight sides, so from the street it looked like a nut. Wide rings now get 24 or 32 sides; small ones (handles, hoses) keep twelve and cost what they did. Trampolines and other rings wider than 1.2 m are rounder too.
- The hour and minute hands were placed independently, so clocks showed times no clock can. The hour hand now moves on between the hours as the minutes pass, and a church's two clocks show the same time.

## How I tested it

- [x] Every script compiles, and the typing check passes
- [x] New unit test `clock_faces`: the hands agree over 200 clocks, and the rims are within 1 cm of a true circle
- [x] The building components test passes
- [x] Looked at a tower clock side by side, before and after, in a small test scene
- [ ] Before and after filmed in the game

Multiplayer isn't touched: this is only how the models are built.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [ ] One before and after, rendered on a real GPU
- [x] Presentation inventory and changelog validation pass
