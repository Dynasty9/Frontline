+++
title = "No stall when a player joins your battle"
summary = "When someone joined a battle you were hosting, your game stopped for a tenth of a second while it wrote up the battlefield to send them. Now the buildings, trees and walls are written up a few at a time over the frames before, so the hitch is less than half as long."
kind = "improved"
+++

- The joining player gets the battlefield as it stands when it's sent, exactly as before: anything changed meanwhile is written up again.
- On a 1 km battle the host's worst frame as a player joined went from 107 to 129 ms down to 40 to 50 ms.
- Battles you play on your own load just as before.
