# Fog of war, danger maps, supply roads and the AI commanders

What the rules (`core/rules.gd`) and the AI commanders (`ai/`) cost a tick, and
what has been tried. These are jobs that only some ticks do, so what matters is
the worst tick, not the mean.

## A step a tick (25 December 2026)

Each of these ran whole in one tick, and two of them could meet in the same one:

- **who sees whom**, every 0.4 s: 2.5 ms, near 4 with 900 men
- **the danger maps**, every second: 3 to 5 ms
- **a commander's look at its base**: finding a spot and putting the building
  down, 5 to 7.5 ms
- **the supply roads**, relaid whole when a town falls or a FOB goes up or is
  lost: 5 to 9 ms

Now each is a list of fixed steps, one a tick:

- who sees whom: 6 (where everyone is; each side looks for the first half of
  the units, then the rest; handing out)
- the danger maps: 8, only on ticks with no look in them
- the commander: 10, and its building works carry on over the ticks after
- the supply roads: a road or a stretch of clearing at a time; the roads wait
  for all of it, then change over at once

The steps go by tick number, never by the time they take, so a seed replays the
same battle on any computer. A tick that covers more time (`--timescale`) does
more of them (`Rules.steps_in`). A battle opens with a whole look and whole
roads.

Milliseconds in one tick, 4-core cloud machine, `--fixed-fps 30`, 2048 m map. A
battle was run two or three times and each tick given its lowest time, which
takes out the machine's own hiccups:

| | main: worst | ticks over 2 ms | this: worst | ticks over 2 ms |
| --- | --- | --- | --- | --- |
| 900 men, 40 vehicles, 32 s: rules and fog | 6.0 | 94 | 1.7 | 0 |
| AI battle, seed 3, 45 min: rules and fog | 5.5 | 108 | 2.2 | 6 |
| the same: commanders | 7.5 | 292 | 3.8 | 13 |
| AI battle, seed 7, 45 min: rules and fog | 2.6 | 74 | 3.9 | 15 |
| the same: commanders | 6.1 | 37 | 3.8 | 20 |

The battles are not the ones main fights: a man is noticed, and a commander
gives an order, a few ticks later. Seed 7 now fights on for longer with more men
in trenches (a tick costs 2.1 ms on average there against 1.45), so its two
columns are not like for like.

This evens the work out; it does not make less of it. With 900 men the rules and
fog average 0.39 ms a tick against 0.36: the units are noted and handed out as
separate passes.

`tools/perf_ab.py`, 480 men and 20 vehicles, 6 rounds: rules and fog 0.20 ms a
tick, then 0.26 to 0.27; the whole tick no different beyond the noise.

### What a player gets later

- what a side sees: up to a sixth of a second (five ticks) after the look began.
  Looks still start every 0.4 s
- a commander's orders: spread over a third of a second
- supply roads after a town changes hands: about a second. The town's own
  link to its FOB is settled at once

### Tried and dropped

- **Asking the lowest trench points first** when a look passes over trenches
  (`side_sight.rs`): the same battles, no faster (worst 4.40 ms, then 4.34).
  The time was the number of lines, so halving the units is what helped: ticks
  of over 2 ms went from some 450 to a handful in seed 7.
- **One step a side** for the look: enough for most battles, but 4.3 ms with 70
  eyes over occupied trenches.

### Still over 2 ms

One order or one search each, which can't be cut at this level:

- a FOB going up, 3.7 (the structure's own set-up)
- a bunker or a factory going up, 2 to 2.7
- the route a commander asks for to cross a river, 2.4 to 2.8
- an assault order, up to 3 (`AttackPlan` and the squads)
- a very long town road, up to 3.8, a few times a battle
