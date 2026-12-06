+++
title = "Rooms behind the windows"
summary = "House and shop windows now show the room behind the glass: walls, floor and furniture, dim by day and lamp-lit by night, instead of flat dark panes."
kind = "improved"

[[comparisons]]
before = "close-day-before.jpg"
after = "close-day-after.jpg"
caption = "A cottage by day, from the road. Before, each pane was a flat dark sheet. Now each one shows a room: a picture on the back wall, a bookcase, the walls and floor, darker toward the back."

[[comparisons]]
before = "close-golden-before.jpg"
after = "close-golden-after.jpg"
caption = "The same windows at golden hour. The rooms take the warm evening light coming in."

[[comparisons]]
before = "close-night-before.jpg"
after = "close-night-after.jpg"
caption = "At night. The window with a lamp on was a flat yellow pane; now it shows the lit room, its walls and its picture. Rooms with no lamp stay dark."

[[comparisons]]
before = "street-night-before.jpg"
after = "street-night-after.jpg"
caption = "The whole cottage at night, seen from along the road."

[[screenshots]]
file = "command-camera.jpg"
caption = "From the command camera by day, at golden hour and at night (before on the left, after on the right): at this height the rooms are a hint of colour and depth in the glass."

[[videos]]
file = "window-motion.webm"
poster = "window-motion.jpg"
caption = "Matched house and shop parallax, daylight then darker lighting. Separate-ref neutral Compatibility / llvmpipe software fixture; stock glass is the plain pane at right. Not integrated runtime or hardware validation."
+++

- **Each window has its own room.** The wallpaper or paint, the furniture (a table, a dresser, a sofa or nothing)
  and a half-drawn curtain differ from window to window. A window always shows the same room, on every screen.
- **Rooms change with the light.** By day they take the light coming in through the window and get darker toward
  the back. At golden hour that light turns warm. At night only rooms with a lamp or a fire lit are bright, and a
  fire still flickers. A house that has been hit and gone dark shows dark rooms.
- **Glass still reads as glass.** Seen at a low angle down the street, a pane reflects the sky and the street
  instead of showing the room.
- Upstairs rooms look as deep as the house is, and shop windows show deeper rooms.
- No extra models are added: each pane draws its room itself, in the browser too.
