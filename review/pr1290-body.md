| Before | After |
| --- | --- |
| ![Before: A carrier drove through the car and the carrier behind it; now each keeps clear of the next.](https://raw.githubusercontent.com/Dynasty9/Frontline/349d6d3030b3ff56f9a80e452c5391943cd6cd8c/changelog/unreleased/vehicles-keep-apart/before.jpg) | ![After: A carrier drove through the car and the carrier behind it; now each keeps clear of the next.](https://raw.githubusercontent.com/Dynasty9/Frontline/349d6d3030b3ff56f9a80e452c5391943cd6cd8c/changelog/unreleased/vehicles-keep-apart/after.jpg) |

*A carrier drove through the car and the carrier behind it; now each keeps clear of the next.*

Tanks and trucks no longer drive through each other. They keep their distance, stop against another hull, or slide along its side.

## What was wrong

- Nothing stopped one vehicle's hull entering another's. Buildings and walls did, other vehicles didn't.
- A driver too close behind another only eased off by a tenth, so two lanes that ran together drove on hull in hull.
- Wrecks thrown by a blast could come down inside a vehicle standing next to them.

## What changed

- `HullContact.settle` checks the move against other hulls (`VehicleTraffic.pressed`, native). The hull slides along the other's side, or stops. One already inside another can work its way out.
- A driver nearer than his gap drops back, the more the nearer (`traffic_limit` and its native twin `give_way`).
- A vehicle whose spot is taken by another pulls up beside it instead of pushing.
- A vehicle that has been held up by another for half a minute may still squeeze past, so nothing is stuck for good.
- A thrown wreck comes down short of a vehicle in its way.

## Checked

Time spent with one hull inside another, `modern_armour`, 60 s, seeds 3, 5, 7 and 9:

| | main | this branch |
| --- | --- | --- |
| hull in hull | 242 s | 8 s |
| deepest | 3.3 m | 0.6 m |

- Vehicles get stuck and back off more often in this head-on battle (9 to 17 times a run, against 0 to 3), because they no longer pass through each other.
- The ten-vehicle column arrives in 67 s, against 74 s.
- Two eight-minute AI battles deliver the same number of supply runs.
- 160 men and 65 vehicles fighting: 7.6 ms a tick on both builds.
- New tests in `tests/unit/hulls_apart.gd`. The vehicle, convoy, bridge, mission and typing tests pass.
