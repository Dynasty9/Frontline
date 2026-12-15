<!-- Title: what changes, in plain words a player (or, for tooling, a maintainer) follows. No code names or jargon (AGENTS.md, "Commits and pull requests"). -->

## What changed

<!-- What does this change, and why? -->

## How I tested it

- [ ] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`)
- [ ] Ran headless scenarios / AI vs AI with no `SCRIPT ERROR`
- [ ] Multiplayer (host + client), if it touches replication

## Presentation

<!-- What will a player notice? Lead with ONE piece of evidence (changelog/README.md, "Pictures and clips"):
a WebM clip for anything that moves or plays differently, or a matched before and after for a change to how
one view looks. Text for fixes and speed-ups nobody can see. Render it on the reference PC's GPU
(RTX 3090, Forward+, Cinematic: tools/launch.py film), never in the cloud or in software, and say so in rendered_on. -->

- [ ] Changelog overview is understandable without opening the details
- [ ] One clip or one before and after, rendered on a real GPU, legible at embedded size
- [ ] Presentation inventory and changelog validation pass
