+++
title = "Hosted battles run as smoothly as solo ones"
summary = "When you host a battle (Host Multiplayer or Find Match), its simulation now runs in a background process of its own, as a single-player battle's does, instead of in the window you're playing in. In a big battle that is the difference between a few frames a second and a smooth picture."
kind = "improved"
headline = true
+++

- **Why:** the host's game used to run the whole battle and draw it as well, on one processor core. In a big battle, the
  battle's simulation alone took more than half of every second, and the host's frame rate fell to single figures.
- **Now:** the battle runs in the background, beside your game, as a solo battle always has. Your game keeps the port
  players join on and passes their traffic through, so routers, invites, passwords, the server browser and joining
  mid-battle all work as before.
- You still run the lobby: its settings, the password, removing players and starting the battle are all yours.
- Alone in a battle you host, you can pause it and change its speed, as in a solo battle.
