+++
title = "The next battle doesn't start from scratch"
summary = "After a battle, the simulation that ran it is kept for your next one instead of being shut down and started again, so a second battle no longer waits about nine seconds for a new one to get ready."
kind = "improved"
+++

- **Battle after battle.** A single-player battle runs in a simulation of its own beside the game. Each battle
  used to start a new one, which spent about nine seconds getting ready before it could lay out a map: time you
  waited if you started another battle soon after leaving one. The simulation is now kept, and starts on your
  next battlefield as soon as you're back in the menu.
- **Sooner after launch, on bigger computers.** With eight or more processor threads, the first simulation is
  started alongside the title rather than after the menu has finished loading, so the first battlefield is ready
  several seconds earlier.
- The battles are the same: one fought in a kept simulation plays out exactly as in a new one.
