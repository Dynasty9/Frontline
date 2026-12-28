+++
title = "Fewer hitches as towns come into view"
summary = "Panning over a town no longer jerks for a moment as its houses and walls are gathered up to draw together. The work is spread over the next few frames, and the town looks just as it did."
kind = "fixed"
+++

- **What it was.** Each block of a town is drawn as one piece once all of it is built. Readying, hanging and showing that
  piece could all fall in one frame, 14 to 16 ms on our test machine, and showed as a small hitch.
- **Now** each of those steps waits for a frame with time to spare, and the block is shown in a frame of its own.
