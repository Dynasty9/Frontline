---
name: website-footage
description: Regenerate the Frontline website's gameplay footage and its game-derived copy after the game changes. Records takes of the game off-screen with Godot's movie writer, cuts them into the hero loop, the feature clips, the reel with sound and the mission-card stills (web/public/media), and checks the site's numbers, missions, radio lines and vehicle names (web/src/lib/intel.ts) against the game. Use this whenever the game's look, units, vehicles, fire support, missions or radio traffic change and the website should catch up, or when asked to refresh, re-record, recut or add website footage, the hero video, trailer, reel, GIFs, clips, posters or mission images, or to check that the site still tells the truth about the game.
---

# Website footage

The footage guide, its scripts and its recipe (`shots.json`) live in one place, shared by every coding agent:
[.agents/skills/website-footage/](../../../.agents/skills/website-footage/SKILL.md). Read that SKILL.md and follow it; run its
scripts from `.agents/skills/website-footage/scripts/`. (This copy is only a pointer, so the two can't drift apart.)
