+++
title = "Maps finish plotting their routes sooner"
summary = "Working out which ground is connected to which, for men, wheels and tracks, now takes a fraction of the time and runs for all three at once: the \"Plotting the routes\" step of loading is a second shorter on a standard map and five seconds shorter on the largest."
kind = "improved"
+++

- **What was slow:** after the map is laid out, the game marks every stretch of ground a soldier, a truck and a tank can
  reach from every other, a million squares each on a standard map and four million on the largest. It went square by
  square, building a small list of neighbours for each, one movement class after another.
- **Now:** the neighbours are checked in place and the three movement classes are worked out side by side on separate
  processor cores. The result is the same to the last square, so routes and every seed play out exactly as before.
- Plotting the routes went from 3.8 to 2.8 seconds on a 1 km map and from 12.3 to 7.3 seconds on a 2 km map.
