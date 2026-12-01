+++
title = "Reinforcements of a new kind arrive without a run of slow frames"
summary = "The simplified figures the game draws for far-off soldiers are now made on spare processor cores, so the first mortar team or machine gunners to reach the battle no longer slow the next quarter of a second."
kind = "improved"
+++

- **What was slow:** men far from the camera are drawn as simple baked figures, fifteen poses for each kind of
  soldier on each side. The first time a new kind came into the battle (a mortar team, machine gunners, a drone
  operator), each of its poses took 10 to 25 ms to make, one a frame: fifteen slow frames in a row, and the console's
  `why` showed them as *distant soldiers*.
- **Now:** the poses are made on other processor cores, four at a time, and until his own are ready a far-off man is
  drawn in another kind's pose (he is a few pixels tall). In an AI battle on the Low preset (seed 3), a new kind of
  soldier now costs one frame of about 20 to 40 ms where he used to cost fifteen of 10 to 25 ms each.
