+++
title = "The ground is laid out several times faster when a battle loads"
summary = "Working out the slopes and heights of the battlefield's ground while it loads now runs on all of the processor's cores in well under a second, where it took five to six."
kind = "improved"
+++

- When a battle loads, the game works out how steep every square metre of the map is, and how high the ground is
  every half metre, from the shape of its hills. It did this one point at a time, five to six seconds (and the same
  again on your screen's side of a single-player battle). It now shares the work out over the processor's cores and
  takes about half a second on a host (two seconds on a 2 km map, where it took twenty-four), with exactly the same
  ground.
