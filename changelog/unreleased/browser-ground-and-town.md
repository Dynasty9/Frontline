+++
title = "The browser build draws the ground and the town again"
summary = "In the browser, and on computers that fall back to the compatibility renderer, the ground drew flat white and the town's buildings went missing. Both are back."
kind = "fixed"

[[screenshots]]
file = "after.jpg"
caption = "In the browser now: the town square, its houses and the mountains beyond"

[[screenshots]]
file = "before.jpg"
caption = "Before, the same view: white ground, and the houses missing"
+++

- The ground, roads, paving, buildings and vehicles asked the graphics card for more textures at once than a browser
  allows, so they weren't drawn at all. They now keep within the limit.
- To fit, the browser build does without a few fine details the desktop build keeps: the ground's small-scale relief,
  the grain in brick, plaster and asphalt, the worn patches on armour and the soft shade
  under men and vehicles. The desktop build looks as it did.
