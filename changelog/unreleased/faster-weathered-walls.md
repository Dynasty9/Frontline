+++
title = "Houses build faster as the camera reaches them"
summary = "The stains and grime weathering every house wall are put together without working out each corner of each patch twice, so a house's upper floors and roof take a sixth less time to build as they stream in."
kind = "improved"
+++

- **What was slow:** every wall of a house carries patches of weathering (grime under the eaves, rain runs, soot), each a
  small grid of shaded corners. When the house was put together, every corner of every patch was worked out again in the
  form the graphics card stores it, six times over for the triangles that share it, and a house has dozens of patches.
- **Now:** each patch is shaded once a corner, already in that form, and handed over as it is. Merged parts that share
  a colour or a face (most of them) also skip the repeats. Houses look exactly as before.
- Building a house's upper floors and roof went from 12.5 to 10.4 ms on average (60 houses of a town, timed one after
  another).
