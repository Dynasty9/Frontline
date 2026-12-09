+++
title = "Smoother big battles when the ground changes"
summary = "When shells, wrecks, fires and new walls change the ground, the route planner now catches up a little each tick instead of all at once, so it no longer causes stutters. Men waiting for a route get one sooner, and sight lines through smoke are cheaper to check."
kind = "improved"
+++

- **No more repair stutters:** when the ground changes, the route planner works out again how to cross each 16 m patch
  of the map that changed. It used to do a whole patch, and its four neighbours, in one go, with hundreds of small
  searches. In a 500-unit battle on a 2 km map, that could take 20 ms in a single tick. Now one native search does the
  work, and the repair is split into small steps spread over the following ticks. A patch that changes again partway
  through just carries on from where it is. The worst tick spent on repairs drops from about 20 ms to about 4 ms, and
  the average from about 1.2 ms to 0.8 ms. Routes still fit the ground exactly.
- **Shorter waits for a route:** when lots of men are ordered off at once, the planner now works out up to 16 routes a
  tick instead of 4. Time spent standing still waiting for a route is halved.
- **Smoke:** in a smoky fight most sight lines are blocked by the same smoke screen, so that cloud is now checked
  first. What each soldier can see is unchanged.
