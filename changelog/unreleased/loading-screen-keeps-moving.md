+++
title = "The loading screen keeps moving"
summary = "Parts of a battle's loading that used to freeze the loading screen for a second or more now happen in the background, so it keeps animating while the battlefield is prepared."
kind = "improved"
+++

- The light and shade across the mountains is worked out in the background now. It used to freeze the loading
  screen for about a second and a half in every battle, and the game for a moment when the weather was changed.
- The pattern of mud and grass across the battlefield is made in the background as the loading screen comes up,
  instead of freezing it for about a second.
- The soldiers' models, read in while the menu is up, are kept until the battle has loaded instead of being read
  from disk a second time partway through the loading screen.
- Joining a battle, the sky, the ground, the camera and the interface are set up a piece at a time, so the
  loading screen keeps moving instead of stopping for two seconds and more as the battle begins to load.
- The battle's smoke, fire and crater textures and the distant woods are prepared while the menu is up, instead of
  holding up the loading screen.
- The soldiers' animations are fitted to them a few at a time behind the loading screen, instead of in one go
  that froze it for almost half a second.
- The battlefield's old trenches are traced in the background as the battle loads, and so is every trench dug
  during the battle, which used to stop the game for a moment each time.
- The battle's graphics get ready behind the loading screen as the last of it loads, so the moment it lifts no
  longer stalls while they are prepared.
- The minimap is drawn behind the loading screen, so it is whole the moment the battle appears instead of being
  painted in over its first second.
- The last of the ground (the river banks, the roads and the water) is laid over three frames of the loading
  screen instead of one.
- The country round the battlefield is laid out a slice a frame as a battle loads, and the air over the rivers is
  worked out in a frame of its own.
- The big buildings (depots, churches, factories) are put up a slice at a time behind the loading screen, so a
  militia depot no longer freezes it for most of a second.
