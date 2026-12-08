+++
title = "Close the helper after handing over a game link"
summary = "When Frontline is already running, the copy started by a website link now exits as soon as it passes the link to your game."
kind = "fixed"
+++

The helper skips menu setup and battlefield compilation, which could leave it running during shutdown.
