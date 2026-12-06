+++
title = "The browser build draws the ground and the town again"
summary = "In the browser, and on computers that fall back to the compatibility renderer, the ground drew flat white and the town's buildings went missing. Both are back."
kind = "fixed"

[[screenshots]]
file = "fire.jpg"
caption = "A town on fire in the browser build: the grass, the watchtower, the burning house and the car all drawn"

[[comparisons]]
before = "before.jpg"
after = "after.jpg"
caption = "The same view in the browser build: the town square's houses and the ground are drawn again."
+++

- The ground, roads, paving, buildings and vehicles asked the graphics card for more textures at once than a browser
  allows, so they weren't drawn at all. They now keep within the limit.
- To fit, the browser build does without a few fine details the desktop build keeps: the ground's small-scale relief,
  the grain in brick, plaster and asphalt, the worn patches on armour and the soft shade
  under men and vehicles. The desktop build looks as it did.
