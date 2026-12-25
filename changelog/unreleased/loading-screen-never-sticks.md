+++
title = "Battles load faster on slower graphics, and the loading screen has a limit"
summary = "Once a battle had arrived, the loading screen waited for the last of the scenery, soldiers and grass however long they took. It now waits 12 seconds at most, then shows the battle and finishes the rest as you play."
kind = "fixed"
+++

- Where the graphics card is slow to draw during loading, more of the battle is now built in each frame, so the load
  takes fewer of them.
- On a computer that keeps up, nothing changes: the battle still appears complete.
- On a slower one, a few things may still be filling in as the loading screen lifts.
- If some of the game's files are missing or out of date, starting a battle takes you back to the menu and says so,
  where the loading screen used to stay up for good.
