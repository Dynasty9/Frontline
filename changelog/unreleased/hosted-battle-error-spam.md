+++
title = "No more warning spam and colour mix-ups in hosted battles"
summary = "Netting, hedges and wire fences merged with other scenery no longer make the engine log a warning for every such object, which slowed hosted battles. Their colours are now right too, and vehicles are built without waiting on the graphics card."
kind = "fixed"
+++

- Scenery that mixes camouflage netting, foliage or wire mesh with walls and posts no longer floods the log with
  warnings. Each warning was slow to write, and a big hosted battle was logging about 15 a second.
- Those objects now show the right colours. Before, one of the two materials drew with the other's colour.
- Vehicle models are built without stopping to read their round parts (bolts, lamps, rings) back from the graphics card, so fewer frames wait on it while vehicles come into view or are knocked out.
- Vehicles look for nearby traffic more cheaply, which takes a little off each simulation tick in battles with many vehicles.
