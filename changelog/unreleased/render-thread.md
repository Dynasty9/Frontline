+++
title = "Smoother frames in big battles: drawing has a thread of its own"
summary = "The game now draws each frame on a separate thread, alongside the battle's scripts instead of after them. In a 480-man battle at 1440p, frames came about 40% faster on an RTX 3090 and i9-11900K."
kind = "improved"
+++

Until now every frame ran the game's scripts and then drew the scene, one after the other, on the same thread. Drawing took about 9 ms of a 30 ms frame in a large battle. It now runs on a thread of its own and overlaps the next frame's work. Some places that read values back from the renderer, and so made the game wait for it, now keep those values themselves. In paired runs on the same PC (480 soldiers and 20 vehicles, 2 km map, High preset, 2560x1440), the median frame fell from about 37 ms to 21 ms. The browser version keeps drawing as before.
