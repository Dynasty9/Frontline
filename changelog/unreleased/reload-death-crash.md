+++
title = "A crash when a soldier died mid-reload"
summary = "A soldier killed with his magazine out no longer asks the renderer for the magazine's shape, a call that could crash the game since drawing moved to a thread of its own."
kind = "fixed"
+++

- The dropped magazine now knows its own size, worked out once when the rifle is first built.
