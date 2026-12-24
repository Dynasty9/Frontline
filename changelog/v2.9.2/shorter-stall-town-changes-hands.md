+++
title = "Shorter stall when a town changes hands"
summary = "When a side took a town from the other, the game on the host stopped for 15 to 30 ms while both sides' supply roads were laid out again. Now only the captured town's road is laid at once, and the two sides' networks follow over the next two ticks, so the worst capture costs about a third as much."
kind = "improved"
+++

- The town's lorry still waits its six seconds before it sets out, so its road is always ready before it leaves.
- A stretch of road that was already cleared of trees and walls isn't searched again unless something has fallen onto it since.
- Roads look and run exactly as before.
