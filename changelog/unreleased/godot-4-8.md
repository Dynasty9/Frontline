+++
title = "Big battles run faster on the newer engine"
summary = "The game now runs on Godot 4.8. In a 480-soldier battle the simulation takes about 7% less time each step in a firefight and 6% less when the armies wait, with every fight playing out exactly as before."
kind = "improved"
+++

- **Firefights:** each simulation step took 35.3 ms and now takes 32.9 ms (480 soldiers and 20 vehicles fighting).
- **Waiting armies:** 17.1 ms a step before, 16.3 ms now.
- Battles and replays play out move for move as they did, and saved replays still play.
