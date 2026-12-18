+++
title = "Your settings survive the game being closed mid-save"
summary = "Settings are now saved in a way that a crash, a forced quit or a power cut at the wrong moment can't wipe, and playing in a browser no longer sends a needless error report every time you sign in."
kind = "fixed"
+++

- The settings file is written whole beside the old one and then swapped in, so it's never left half-written. If a
  save was cut short, the next launch picks up the finished copy instead of starting over on defaults.
- In the browser, keeping your sign-in no longer trips an engine error (which the game reported home each time).
