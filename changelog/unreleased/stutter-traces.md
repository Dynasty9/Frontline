+++
title = "Record what each stutter was made of"
summary = "The console's new trace command, or --trace-spikes, saves the seconds around any slow frame as a timeline you can open as a flame chart, with the battle's simulation beside the game."
kind = "added"
+++

- **trace on [MS]** in the console records every frame piece by piece: each view, each part of a battle tick, and
  the engine's physics, scripts, hand-over to the graphics card and drawing. Any frame over MS ms (33 unless you
  say) is saved with the two seconds before it and half a second after, as a file to open at ui.perfetto.dev: a
  zoomable timeline with what ran inside each frame stacked under it. **trace now** saves the last few seconds.
- A battle whose simulation runs in a process of its own (on your own, or hosting) records there too, and its
  half goes in the same file on the same clock, so a stutter in the picture lines up with what the battle was
  doing.
- Each saved stutter gets a line in the log naming where its time went, and `tools/trace_top.py` prints a trace's
  slowest frames as a tree in a terminal.
