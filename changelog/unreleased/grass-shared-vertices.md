+++
title = "Grass, reeds and bushes cost the graphics card less"
summary = "Each grass clump, reed bed and bush now shares the corners of its blades and leaves between their triangles, so the card places far fewer points for the same picture."
kind = "improved"
+++

The grass looks exactly as before.

- **A grass clump** is 150 points for the card to place instead of 270; a bush leaf 4 instead of 6. A battle draws hundreds of thousands of clumps, each in the depth pass as well as the colour pass, and the bushes again in every shadow cascade.
- **Measured:** 0.3 ms less a frame on the graphics card (15.71 to 15.38 ms), over the town in an AI battle (seed 3) at 1920x1080 on High, on an RTX 3090. That is the fastest tenth of 60 alternating blocks of each mesh in one running game, since other work on the card only ever slows a block.
