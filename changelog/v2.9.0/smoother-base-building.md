+++
title = "AI commanders' building work no longer catches the battle"
summary = "In a long battle, the game could catch for a moment each time an AI commander put up a building. It no longer does, and choosing a spot for a building far from your base is lighter too."
kind = "fixed"
+++

- Finding out whether a spot was near enough to a FOB meant looking through every tree and wall on the map, twice for
  each building the AI put down.
- The outline of a building in your own hand did the same every frame while it was out of reach of a FOB, or when the
  building was a new FOB.
- Now only the bases and towns are looked at. Where you can build, and what the AI builds, is the same as before.
