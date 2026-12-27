# Vehicle cabs

What the player sees from a vehicle's seat: six modelled fronts (`truck`, `car`,
`tank`, `attack` and `lift` helicopters, `boat`), what stands beside him
(`truck_door`, `car_door`, `tank_side`, `heli_side`) and the three controls he
holds (`wheel`, `bar`, `stick`). `VehicleInterior` puts them round him.

- Each was drawn as a photograph with Nano Banana 3 through
  [Higgsfield](https://higgsfield.ai), its instrument panels left blank for the
  game's own dials and without any maker's badge.
- Each picture was turned into a textured mesh with Tripo H3.1 through
  Higgsfield.
- `tools/vehicles/cockpits/bake_cockpit.gd` turned them to the game's axes and
  size as listed in `tools/vehicles/cockpits/cockpits.json`, and wrote
  `body.res`, `color.jpg`, `normal.jpg` and `surface.jpg` (occlusion red,
  roughness green, metal blue).
