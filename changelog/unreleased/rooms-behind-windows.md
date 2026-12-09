+++
title = "Rooms behind the windows"
summary = "House and shop windows now show the room behind the glass: walls, floor and furniture, dim by day and lamp-lit by night, instead of flat dark panes."
kind = "improved"

[[comparisons]]
before = "close-day-before.jpg"
after = "close-day-after.jpg"
caption = "A cottage by day, from the road. Before, each pane was a flat dark sheet. Now each one looks into a furnished room: a study's bookcase, a sitting room with its lamp and sofa, striped wallpaper behind the blind."

[[comparisons]]
before = "close-golden-before.jpg"
after = "close-golden-after.jpg"
caption = "The same windows at golden hour. The rooms take the warm evening light coming in."

[[comparisons]]
before = "close-night-before.jpg"
after = "close-night-after.jpg"
caption = "At night. The window with a lamp on was a flat yellow pane; now it shows the room as its lamp lights it. Rooms with no lamp stay dark."

[[comparisons]]
before = "street-night-before.jpg"
after = "street-night-after.jpg"
caption = "The whole cottage at night, seen from along the road."

[[screenshots]]
file = "command-camera.jpg"
caption = "From the command camera by day, at golden hour and at night (before on the left, after on the right): at this height the rooms are a hint of colour and depth in the glass."

[[screenshots]]
file = "painted-rooms.jpg"
caption = "The sixteen rooms the windows look into, by day (top) and by night with their lamps lit (bottom): parlours, kitchens, bedrooms, dining rooms, a study, a nursery, two rooms the war has been through and two shops. Each window also picks which way round its room is and a cast to its colours."

[[videos]]
file = "window-motion.webm"
poster = "window-motion.jpg"
caption = "Matched house and shop parallax, daylight then darker lighting. Separate-ref neutral Compatibility / llvmpipe software fixture; stock glass is the plain pane at right. Not integrated runtime or hardware validation."
+++

- **Each window looks into a furnished room.** Sitting rooms with a fireplace, kitchens, bedrooms, dining rooms,
  a study, a nursery, shops, and rooms the war has already been through. Each window picks its room, mirrors it or
  not, and gives it its own cast of colour, so neighbouring windows differ. A window always shows the same room, on
  every screen, and shop windows look into shops.
- **Rooms change with the light.** By day they take the light coming in through the window and get darker toward
  the back. At golden hour that light turns warm. At night only rooms with a lamp or a fire lit show, lit by their
  own lamps, and a fire still flickers. A house that has been hit and gone dark shows dark rooms.
- **Glass still reads as glass.** Seen at a low angle down the street, a pane reflects the sky and the street
  instead of showing the room.
- **Broken panes show the room too.** Where a pane has been blown in, you see the same room through the hole, with
  no glass over it, and the shards left in the frame show it as the glass does. Before, a broken pane showed a flat dark
  shape.
- Upstairs rooms look as deep as the house is, and shop windows show deeper rooms.
- No furniture models are added: each pane draws its room itself. In the browser the rooms are simpler: plain walls,
  floor and a piece of furniture.
