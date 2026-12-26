# What vehicles cost the simulation

Measured on a 4-core cloud machine, headless, `--fixed-fps 30`, with
`--scenario=stress --units=160 --vehicles=65 --map-size=2048
--stress-generated --scenery=0 --seed=3 --perf-at=10 --perf-ticks=600`, one run
at a time, this build and main in turn. Newest first.

## 25 December 2026: ordinary driving in one native call

A driving vehicle spent most of its tick in `VehicleDriver.follow`: some 40 µs
of script for sums that hardly ever branch. `HullStep` (native/src/hull_step.rs)
now does the whole tick of a vehicle going forwards along its road, with nothing
in its way: how far down the road to steer for, giving way and keeping its
distance, how fast, the turn, and the ground it ends on being clear. Turning
about, reversing, touching a wall or another hull, a lane to keep, a pilot or a
crossing are still the scripts': the native call then changes nothing and
answers with nothing. The sums are those of the scripts to the bit
(`tests/unit/native_drive.gd` drives thousands of ticks both ways).

With it: who's near a driver is noted once a tick for all of them
(`VehicleTraffic`), a hull that hasn't moved since it was last found clear isn't
looked at again, and one standing still does no driving.

| mean ms a tick | main | now |
| --- | --- | --- |
| 65 vehicles fighting: vehicles | 3.21 | 2.35 |
| the same: whole tick, mean | 8.88 | 8.01 |
| the same: whole tick, p50 | 8.61 | 7.74 |
| the same: whole tick, p95 | 11.7 | 10.8 |
| the same: whole tick, worst | 17.8 | 16.7 |
| parked (tools/perf_ab.py, 6 rounds): vehicles | 0.89 | 0.73 |

Six rounds, faster in every one. Battles play out the same: the test port's
hashes match main's in attack, breach, tank, tactics, naval, sling, roster,
bridge_ai and the stress battle, fighting and marching.

What didn't pay: a first cut that handed back to the scripts whenever there was
anybody ahead saved half as much, as a third of the drivers in a column have
someone ahead.

What's left of the vehicles' 2.35 ms: their guns and lookouts, their shells in
flight, and the scripts around each tick (flags, supply, dust).
