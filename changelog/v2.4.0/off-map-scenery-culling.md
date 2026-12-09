+++
title = "Skip distant terrain outside the camera view"
summary = "The game draws the hills beyond the battlefield in patches, so looking into the map lets it skip off-screen terrain."
kind = "improved"
+++

In the attack scenario at 80 m zoom, the renderer reported about 811,000
primitives in the sampled frame, down from 970,000. The comparison used the
Low preset at 800 × 450 with the Compatibility renderer.
