+++
title = "Graphics picked for your computer"
summary = "The game no longer starts everyone on High. A first launch picks the preset your graphics chip and screen can carry, and your first battles check it against the real frame rate, stepping down until the battle runs smoothly."
kind = "new"

[[screenshots]]
file = "optimize.jpg"
caption = "A battle running slowly on settings you chose: the game offers to optimize them rather than changing them itself"

[[videos]]
file = "quality-detect.webm"
poster = "quality-detect.jpg"
caption = "Real Settings UI in an isolated Compatibility/llvmpipe fixture: Tab focuses Detect; Enter changes a manually selected Medium preset to Low and shows the next check as pending. No hardware performance or in-battle Optimize demonstration."
+++

- **A first guess from your hardware:** a separate graphics card starts on High; a chip built into the processor (an
  Apple M1 or M2, Intel or AMD graphics) on Medium, or on Low when it also has a high-resolution screen to fill, such
  as a Retina MacBook.
- **Checked in your first battles:** after a few seconds of play, the game times its frames. If drawing them can't
  keep up 45 frames a second, it lowers the preset one step and tells you, and checks again. A computer with plenty to
  spare is raised one step instead, up to High.
- **Only graphics it can help:** if it's the battle itself that's slow rather than the drawing, the graphics are left
  alone, and the battle says so.
- **Your choice wins:** picking a preset or changing a graphics setting yourself turns the check off. **Detect**,
  next to the presets in Settings, runs it again.
- **An Optimize button when a battle runs slowly:** if you chose your own settings (or the check has finished) and a
  battle's drawing drops under 30 frames a second, a card offers to **Optimize**. It lowers the graphics a step and
  keeps checking until the battle runs smoothly. **Not now** leaves them alone for the rest of the battle.
- If you already play on one of the presets, your next battles check it too, but they only ever lower it.

- Detect, Optimize and Not now can be reached with Tab and activated with Enter or Space, with a visible focus outline.
