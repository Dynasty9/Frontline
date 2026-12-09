+++
title = "Squad and vehicle symbols drawn in fewer batches"
summary = "The map symbols over squads and vehicles, and the strength pips under them, are now drawn together in a few batches instead of one at a time, which trims the interface's draw calls a little on a big battle's tactical map."
kind = "improved"
+++

- Every symbol of a kind on screen goes to the graphics card in one batch, and every strength pip in another.
- They look exactly as before. On a 480-soldier tactical map the interface's draw calls fell from 707 to 674.
