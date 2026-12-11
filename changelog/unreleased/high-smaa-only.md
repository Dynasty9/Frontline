+++
title = "High drops MSAA for a faster frame"
summary = "The High preset now smooths edges with SMAA alone instead of 2x MSAA plus SMAA. That saves about 2 ms a frame at 1440p on an RTX 3090. Ultra and custom setups are unchanged."
kind = "improved"
+++

- **High:** antialiasing is now SMAA only. 2x MSAA under it cost about 2.1 ms a frame at 1440p on an RTX 3090
  for edges that SMAA alone keeps nearly as clean.
- **Saved settings:** a setup saved on High moves to the new antialiasing. A custom setup keeps whatever
  antialiasing it chose, and MSAA 2x + SMAA is still in the list.
