+++
title = "Battles start sooner from the menu"
summary = "A single-player battle's simulation now starts while you're still in the menu, so pressing Start no longer waits for it to load the game's code: on a test machine that was about 12 seconds of every battle's loading screen."
kind = "improved"
+++

- **What was slow:** a battle against the AI runs its simulation in a second copy of the game, started when you press
  Start. Before that copy could lay out a map it had to compile all of the game's code, a fresh process every battle,
  even though the copy you're playing had already done it behind the title.
- **Now:** once the title has finished its own compile, the simulation for your next battle is started in the
  background and waits, compiled, for you to choose. Pressing Start hands it the battle, and it begins laying out the
  map at once. Back at the menu after a battle, the next one is readied the same way.
- It waits quietly, using no processor time, and closes itself if the game does.
