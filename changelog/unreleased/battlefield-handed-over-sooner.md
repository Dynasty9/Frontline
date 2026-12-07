+++
title = "The battlefield reaches your game sooner"
summary = "In single player the map is prepared by a helper in the background, then handed to the game you see. That handover took seconds though the map was ready; it now starts earlier and goes as fast as the two can talk."
kind = "improved"
+++

- Your game used to finish building its sky, camera and interface before asking for the battlefield. It now
  asks first, so the map is on its way while those are built.
- The map comes across in a few hundred pieces, each lot sent when the last is acknowledged, and both ends
  only looked once a frame. While a battle loads they now keep answering each other straight away.
- On the computer measured the map arrived 2.2 seconds into the load where it took 4.1, and the loading screen
  was a second and a half shorter. Joining a multiplayer battle answers the host faster in the same way.
