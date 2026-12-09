+++
title = "Smoother big battles when the ground changes"
summary = "When shells, wrecks and new walls change the ground, route planning catches up in a fraction of the time, so the worst stutters in a big fight are gone. Sight lines through smoke are also cheaper to check."
kind = "improved"
+++

- **Route repairs:** when the ground changes, the route planner works out again how to cross each 16 m patch of the
  map that changed. It now does that in one native search per patch instead of hundreds of small ones. In a 500-unit
  battle on a 2 km map, that work drops from about 1.5 ms to 1.0 ms per battle tick. The worst tick it caused drops
  from 20 to 27 ms to 11 ms or less. Routes come out exactly as before.
- **Smoke:** in a smoky fight most sight lines are blocked by the same smoke screen, so that cloud is now checked
  first. What each soldier can see is unchanged.
