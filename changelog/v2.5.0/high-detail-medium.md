+++
title = "High graphics runs 3 ms a frame faster"
summary = "The High preset keeps models at full detail out to Medium distance instead of Far, which frees about 3 ms a frame for the same view."
kind = "improved"

[[comparisons]]
before = "before.jpg"
after = "after.jpg"
caption = "The same view on High with View distance / detail at Far (before) and Medium (after)"

[[screenshots]]
file = "detail.jpg"
caption = "The hills and the far side of the town at Medium: the ground keeps its fine detail"
+++

- **High now sets View distance / detail to Medium**, as Medium does. Ultra and Cinematic keep Far.
- **3 ms less a frame** on the graphics card (23.4 to 20.3 ms), over the town in an AI battle at 1920x1080 on an RTX 3090.
- Far models swap to their simpler shapes a little sooner, and the far range for wildlife is shorter. The ground's fine detail and the distant forests stay.
- Already playing on High? Your saved settings keep Far. Pick the High preset again, or set View distance / detail to Medium, to get the saving.
