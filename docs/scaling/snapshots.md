# Snapshots: sending players only what changed

25 December 2026. How it works is in [DEVELOPMENT.md](../DEVELOPMENT.md) ("A snapshot holds only what changed").

## Before

The stress battle ("hills": 480 men, 20 vehicles, generated 2 km map, combat, seed 3, 10 to 30 s in), one snapshot for
one side, on a 4-core cloud machine:

| | cost | size |
|---|---|---|
| listing the entities | 0.61 ms | |
| writing 774 records | 2.74 ms | 22.6 KB |

At 15 a second that is about 340 KB/s for each player. Men were 16.6 KB of it and unchanged scenery, sent round every
3 s, 5.2 KB. Compared with the snapshot before, only about 258 of the 492 men had changed at all: 193 had turned, 76
had moved, 43 had a different suppression, and under 10 had anything else new. On the march 191 had moved.

## After

| | before | after |
|---|---|---|
| hills, combat: host, a snapshot | 3.35 ms | 0.75 ms |
| hills, combat: size | 22.6 KB | 3.2 KB |
| hills, march: host, a snapshot | 2.65 ms | 0.66 ms |
| hills, march: size | 15.3 KB | 3.6 KB |
| player's copy, reading one (observer, own process) | 3.3 ms | 1.6 ms |

The first four rows are timed inside the headless battle, the last through a real local server and client
(`tools/benchmark_scaling.py --local-server`, 20 s). `--perf-snapshots` now measures the host's side in any headless
benchmark.

What is left on the host is mostly the 60 to 70 vehicles, shots and buildings whose records are still written in script
(about 7 us each).

## Choices

- No acknowledgements. A change is repeated in the next two snapshots and everything is refreshed every 2 s, so one
  stream serves a whole side. Three lost packets in a row leave a man wrong for 2 s at most.
- A vehicle is always mentioned, if only by her number: her turret eases round one step with each word of her.
- Marked buildings (`net_dirty`) go at once and are refreshed by the native side from memory. Looking for changes
  nobody marked takes 3 s over buildings held or simulated and 20 s over the rest.
- Anyone new to a side (joining, or leaving god mode) makes that side start again with everything, which is about what
  one old snapshot cost, three times over.
- Replays and fingerprints still use whole records, so neither changed.
