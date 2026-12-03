+++
title = "Barbed-wire fences no longer slow a battle's loading"
summary = "Each length of barbed wire is now made once and reused along the fences, instead of being made again for every strand: the street furniture is laid out in well under two thirds of the time."
kind = "improved"
+++

- Barbed wire is modelled as it's made, two twisted wires with a barb every few centimetres, and every strand of every
  fence was made from scratch: a security fence took about sixty milliseconds a bay. Each length and sag of strand is
  now made once and laid along every run that needs it, so a security fence takes about ten, and a battlefield's
  fences, lamps, benches and gardens are laid out in 3.7 seconds instead of 6. The wire looks the same.
