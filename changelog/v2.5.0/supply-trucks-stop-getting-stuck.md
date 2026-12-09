+++
title = "Trucks and vehicles stop getting stuck"
summary = "Supply trucks are smaller and drive round FOBs instead of through them. Every vehicle that gets hung up now backs off and finds another way, and a route the planner used to lose is found."
kind = "fixed"

[[screenshots]]
file = "supply-truck.jpg"
caption = "The new supply truck, in Coalition and Rebel colours"
+++

- **Smaller trucks:** the supply convoy now runs a seven-metre, canvas-covered M35 in each side's colours instead of
  the ten-metre HEMTT and the eight-metre Zamak, and it collides at the size it's drawn.
- **Round FOBs, not through them:** a truck bound for a FOB further up the chain used to drive straight through the
  FOBs on the way. It now drives round them.
- **No more wedged trucks:** a truck that gets nowhere for a few seconds backs off and finds its own way round to
  where its road was going. One that pulls up against its FOB or depot counts as there.
- **Blocked roads are reported:** when a wreck leaves no way through, you're told the road is blocked and where, so
  you can clear it.
- **Every vehicle keeps out of walls:** cars, trucks and APCs no longer drive partway into FOBs, depots, wrecks and
  other buildings when they turn near them. A vehicle that a blast pushes up against a building can drive away again.
- **No vehicle stays stuck:** one that keeps getting hung up in the same spot scrapes past what it's caught on. One
  that shunts back and forth without getting any closer (a three-point turn that never comes out) backs off and
  plans again. One that's told there's no way to where it's going keeps looking instead of giving the order up.
- **Routes that went missing:** some moves (often from a factory in a walled corner) got no route at all, though a
  way existed, so the vehicle never set off. Long moves across the map could be refused when a building had gone
  up on the way. The planner now finds them. This also helps soldiers.
