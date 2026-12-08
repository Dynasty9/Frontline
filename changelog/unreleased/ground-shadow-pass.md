+++
title = "Shadows cost a fraction of what they did"
summary = "The ground no longer works out its colour while drawing the sun's shadow map, about 4 ms less a frame on High: shadows went from 4.5 ms to 0.75 ms."
kind = "improved"
+++

- **Shadows look exactly the same.** The ground was colouring every pixel of itself again for each slice of the sun's shadow map, though a shadow map keeps only where the ground is. It now does only the trench cut there and skips the colour.
- **About 4 ms less a frame** on the graphics card over the town in an AI battle at 1920x1080 on High, on an RTX 3090: the whole cost of shadows fell from 4.5 ms to 0.75 ms. Medium, which draws the same four shadow slices, saves about as much.
