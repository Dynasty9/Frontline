+++
title = "Your view of the battle starts loading seconds sooner"
summary = "In a battle against the AI, the battlefield is now handed to your copy of the game as soon as it's laid out, so your view is built while the simulation works out its routes and cover: about three seconds off the loading screen."
kind = "improved"
+++

- **What was slow:** a battle against the AI is simulated by a second copy of the game. Once it had laid out the map,
  it went on to work out the cover every wall gives and the routes across the map (four seconds or so) before it
  handed you the battlefield, though your view needs neither. Only then did your copy start building the ground,
  the town and the troops you see.
- **Now:** the battlefield is sent the moment it's laid out, and the simulation keeps the connection going while it
  finishes its own work, so the two happen side by side. The battle still waits for you to finish loading before
  anything moves, and it's the same battle as before: nothing is decided any differently.
