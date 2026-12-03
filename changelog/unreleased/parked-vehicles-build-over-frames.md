+++
title = "Tractors and vans by the roadside no longer hitch the camera"
summary = "Parked vehicles that each have a look of their own, like farm tractors and vans, are now built a piece at a time as they come into view, as parked cars already were, instead of all at once."
kind = "improved"
+++

- Parked cars that share a look are copied from one already built, or built over several frames if it's the first.
  Vehicles whose look is all their own (a tractor, a van) were built in a single frame instead, 40 to 95 ms, each time
  the camera came near one in a single-player battle. They now take the same few-milliseconds-a-frame route, and are
  never kept for copying, since no other vehicle looks like them.
