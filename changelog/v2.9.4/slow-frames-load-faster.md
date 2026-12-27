+++
title = "Battles load faster when the graphics card is busy"
summary = "Where frames are slow to draw behind the loading screen, more of the battle is now built in each one, so the load takes fewer of them."
kind = "improved"
+++

- The last part of the load, preparing the grass and the terrain lighting, no longer goes a sliver at a time.
- The loading screen still waits for the whole battle.
- On a computer that draws quickly, loading takes about as long as before.
- If some of the game's files are missing or out of date, starting a battle takes you back to the menu and says so,
  where the loading screen used to stay up for good.
