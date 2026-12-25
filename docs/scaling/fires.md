# What fires cost the simulation

A 4-core cloud machine, headless, `--fixed-fps 30`: the stress battle of 480 men
and 20 vehicles (`--stress-mode=combat --seed=3`, 100 s, up to 16 fires alight at
once), each tick of `Fires` timed.

## 25 December 2026: each fire in its own turn

Every fire gave off its heat and sparks on the same tick, once a second, and a
fire that caught or went out told the routes of all its ground at once.

| | before | now |
| --- | --- | --- |
| worst fire tick | 4.3 ms | 0.9 ms |
| fire ticks over 1 ms, in 100 s | 47 | 0 |

- A fire has its own turn (`Fires._turn`), spread evenly over the second
  however many are lit. That alone left ticks of 3.9 ms.
- The rest was the routes: a cell too hot to stand in changes its weight on
  three grids and the graphs over them, some 15 µs each and eighty or so to a
  big fire. They hear of 32 cells a tick (`Fires._heat_up`), a big fire's within
  three ticks. Where a man mustn't stand (`hot_at`) is still marked at once.

A battle with a fire in it no longer plays out tick for tick as before, as the
dice fall in another order. How often things happen is the same. The `fire`
scenario for 70 s, 32 seeds before and after: hedges alight 179 and 183, trees 147
and 130, grass fires 160 and 162, burnt down 123 and 134, firebrands 806 and 732.
The men burnt (80 and 60) come a few at a time, so that figure moves most.
