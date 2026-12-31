# What routes cost, and how long men wait for them

Measured on a 4-core cloud machine, headless, one run at a time, with
`--scenario=stress --stress-mode=combat --map-size=2048 --stress-generated
--scenery=0 --perf-at=0.1 --perf-ticks=600`. Newest first.

## 30 December 2026: repairs searched ahead

Fire, craters and fallen walls change the ground all through a battle, and each change has a few clusters' links costed
again (`Nav.update_hier`): 1.2 ms a tick with 160 men and 65 vehicles, a seventh of the tick. Over half of it was
the search for what crossing a cluster costs, which `ClusterCosts` now does on a thread of its own for the next
cluster in the queue and its neighbours. An answer is used only while none of the ground it read has changed, and
one that isn't back in time is searched for there and then, so a repair comes to the same costs on the same tick
on any machine. The loops that pick which pairs to search and link are native too.

Paired runs, the median, ms a tick: 1.22 to 0.91 with 160 men and 65 vehicles, 1.06 to 0.81 with 900 and 40, 0.32 to
0.28 with 480 and 20 (about 4, 1.5 and 1 % of the whole tick).

Handing the changed weights to the graphs in one call instead of one by one gained nothing that could be measured.
All nine of `tools/same_battle.py`'s battles are identical.

## 25 December 2026: routes searched for between ticks

Every order in a battle used to queue for a route, and a tick searched for only
as many as it could afford, so a side ordered off together set off in dribs and
drabs. Now a tick's last act hands the queue to `RoutePlanner`
(native/src/route_planner.rs), whose threads search while the host waits for
its next tick, and the next tick begins by taking the routes back
(`Nav.send_paths`, `Nav.take_paths`).

At real speed, orders to a whole side at the start of the battle:

| men, vehicles, seed | longest wait, ticks: main | now | worst tick's path work, ms: main | now |
| --- | --- | --- | --- | --- |
| 480, 20, 3 | 17 | 9 | 8.6 | 4.6 |
| 480, 20, 4 | 19 | 10 | 5.8 | 3.4 |
| 480, 20, 7 | 17 | 9 | 7.7 | 5.6 |
| 900, 40, 3 | 24 | 14 | 12.2 | 9.0 (7.9 in two more runs) |
| 900, 40, 4 | 27 | 15 | 10.9 | 6.1 |
| 900, 40, 7 | 24 | 14 | 12.7 | 5.8 |

(30 ticks a second; one run each unless it says so.) Path work over the whole
stretch went from 0.23 to 0.31 ms a tick to 0.07 to 0.18 at 480 men, and from
0.44 to 0.70 to 0.22 to 0.33 at 900.

`tools/perf_ab.py --mode combat`, 480 men, 6 rounds, alone on the machine: the
whole tick 12.09 to 11.63 ms, p50 11.98 to 11.50, less in every round. That's
more than the path work saved, so part of it is the battle playing out
differently.

More a tick waits less and costs more: with 64 sent a tick instead of 40, plus
orders searched for on the spot, the longest wait was 4 to 7 ticks and the worst
path work 7.5 ms at 480 men, 10.9 at 900. 40 (`SENT_PER_TICK`) was the balance.

How it stays the same battle on any computer:

- A route sent on one tick is handed over on the next, never "when it's ready".
  If a thread is behind, the tick finishes the searches itself.
- What the threads read can't change under them: the graphs are shared with
  them and copied before the next change (`RouteGraph.freeze`), and the planner
  has its own copy of the ground, told of each cell that changes. How many go
  out a tick is counted, never timed.
- With no threads (the browser) the same searches run when the routes are taken
  back, fewer a tick.
- `FL_GD_PATHS=1` in the environment goes back to the scripts' queue, to compare.

The routes are the scripts' to the point: of the 1,398 random ones with a way in
`tests/unit/route_planner.gd`, 1,396 match exactly. That took some care:

- **Squads need shared routes.** Men of a squad going to one block of ground go
  by the first man's route if they can walk to it. A first cut shared only long
  routes, and squads came apart on the march and at walls.
- **Equal routes are settled by the last bit of a sum.** Working out all the
  costs from a route's end in one sweep was several times faster than a search
  for each entrance, but added the same steps in another order, and picked the
  other one of two equal ways. The slower sums stayed.
- **An order given between ticks used to be answered on the next one.** Sent to
  the threads it would be a tick later, and that alone lost the bridge its
  charges in the `bridge_ai` scenario. A few orders (`SENT_AT_ONCE`) are
  searched for on the spot instead, unless a whole army is waiting.

### Notes for the next look

- `path_wait_max_ms` is wall time, loading included: the 3.5 s and 5.5 s it gives
  for 480 and 900 men are mostly the battle starting up. `path_wait_max_ticks`
  counts ticks.
- `--fixed-fps` runs ticks back to back, so the threads have no gap to work in
  and the tick waits for them. Measure path work at real speed.
- The worst tick left is the start of a 900-man battle, when ticks run late and
  there's no gap either. Of a search there, 60% is the costs from the route's
  two ends to the entrances round them.
- The `defense` scenario goes against the defenders in about one battle in 16,
  before and after (38 and 40 men lost over 16 seeds). Men setting off sooner
  made its old seed one of those, so its test plays another.
- The planner's copy of the ground takes 59 MB at 2 km. The graphs' own
  copies, 63 MB, went the same day (navigation-memory.md).

### From an earlier look at the AI battle (24 December 2026)

`--aivai --map-size=2048 --perf-at=5 --perf-details`, `--fixed-fps 30`, 2 cores:

- The worst ticks were a squad's first route across the map: 1.9 km, careful,
  11.8 ms of a 14.6 ms tick (seed 4). The search took 4.4 to 11.7 ms and
  visited 7,253 of 176,327 places, refining its legs 1.9 to 4.9 ms, smoothing
  0.4 to 1.0 ms. These now run between ticks.
- The estimate of what's left (0.85 a metre, where the way found costs about
  1.1) makes the search look well to either side. A tighter one would find other
  routes.
- The AI commanders' look for a river crossing (`Nav.way_length`) still runs in
  the tick: the vehicles' way across the map, there and back, 3.2 and 4.0 ms.
- A man sent again to the goal he's already walking to asks for a fresh route.
