+++
title = "The ground is laid out in a fraction of the time"
summary = "On Windows and Linux, working out the slope of every metre of ground and its height at every half metre now runs in the game's native code: about half a second less on a standard map and two seconds on the largest, for the simulation and again for your own view of the battle, with exactly the same ground."
kind = "improved"
+++

- **What was slow:** before a battle starts, the game works out how steep every square metre of the map is (where men
  can climb and vehicles can drive) and the ground's height at every half metre (what you see and what bullets hit):
  a million slopes and four million heights on a standard map. The simulation does it, and then your own copy of the
  game does it again for the view, which had to do it on a single processor core.
- **Now:** on Windows and Linux both run in the game's native extension, shared over every core: 0.6 s became 0.06 s
  on a 1 km map and 2.1 s became 0.18 s on a 2 km map, more on your own copy. The sums are the same to the last bit,
  so a seed makes the same ground on every system; the Mac and browser builds keep the script's version.
