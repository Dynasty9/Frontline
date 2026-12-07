+++
title = "Your own game builds its battle sooner"
summary = "Once the battlefield reaches your game, the buildings in view go up in about half as many frames of the loading screen, and the ground's light and the far mountains are worked out on every core instead of one."
kind = "improved"
+++

- **Buildings go up several to a frame.** Behind the loading screen your game builds and joins up the buildings,
  walls and trees your opening view shows. It was taking a little of that work each frame and drawing a frame of
  the loading screen in between: a town in view took 164 frames, and now takes 91.
- **The ground's light on every core.** The light and shade baked into the ground (which hollows are dark, which
  slopes the sun reaches, where water runs) took about a second and a half on one core. Shared out over four it
  takes about one, and comes out the same picture.
- **Joined-up scenery is packed in the background.** Each block of buildings and trees is joined into a few
  large meshes so it draws quickly. Packing those for the graphics card (about five milliseconds apiece, several
  to a block) now happens on another core, behind the loading screen and in play alike, so a town scrolling
  into view takes that much less out of each frame.
- **The far mountains don't hold anything up.** The country beyond the map is worked out in the background while
  the rest of your view is put together.
- **The menu gets your view ready.** While you're in the menu, the game now reads the ground's textures and the
  soldiers' models it used to read behind the first battle's loading screen, and builds the trucks of the opening
  supply convoys. On the computer measured that was about three seconds of the first loading screen, and a
  second and a half of every one after.
- **Less waiting on a ready battlefield.** With everything built, the loading screen stayed up another second and
  more before it lifted. It now lifts after about half a second.
- The battlefields are the same: nothing here changes a map, only how soon you see it.
