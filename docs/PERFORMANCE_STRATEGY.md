# Performance strategy: slow scripts and slow loading

How we decide what to make faster, and how we prove it got faster. This
document sets the plan. [SIMULATION_SCALING.md](SIMULATION_SCALING.md) and
[SCALING_PROGRESS.md](SCALING_PROGRESS.md) hold the history of what has been tried.

## Where we are (7 December 2026)

Measured on a 4-core Linux cloud VM with Godot 4.7.2, the native extension built
and nothing else running. The VM is slower than the reference PC, so read these
numbers against each other. They are not FPS claims.

| What | Result |
| --- | --- |
| `--import`, every script compiled from cold | 29.7 s wall, 60 s CPU |
| Launch to `main._ready` (headless) | 1.18 s |
| `load(world.gd)`, the game's classes, after import | 0.71 s (compiled behind the title by `GameScripts`) |
| Full AI-vs-AI map layout, host (`FL_DEBUG_LOAD=1 --aivai --seed=3`) | about 6.2 s. Routes 1.63 s, mountain ridges 1.34 s, hedges/woods/trenches 1.29 s, farms 0.55 s, ground 0.45 s, town 0.37 s |
| 480 soldiers + 20 vehicles, 2 km, combat, headless, no detail timers | tick p50 36.7 ms, p95 62.8 ms, max 101.8 ms (budget 33.3 ms) |
| Same case, mean per tick by system | soldiers 28.5 ms, vehicles+projectiles 4.4, navigation rebuild 2.1, squads 2.0, spatial hash 1.6, rules + fog 1.4, everything else < 1 |
| Soldier breakdown (`--perf-details`, adds overhead) | `_fight_tick` 13.6 ms/tick, of which `_weapon_tick` 7.4; `_think` 10.8 ms/tick, of which `_scan` 5.9 (line-of-sight rays 4.9) |

Reproduce:

```bash
FL_DEBUG_LOAD=1 godot --headless --fixed-fps 30 --path . -- --aivai --seed=3 --stats=60 --quit-after=60
```

```bash
godot --headless --path . -- --scenario=stress --units=480 --vehicles=20 --stress-mode=combat --map-size=2048 --seed=3 --perf-at=10 --perf-duration=20 --quit-after=40
```

The stress map is flat. Add `--stress-generated --scenery=0` for the hills every
standard map has: sight, rounds and footing all cost more there.

Add `--perf-details` for the per-method soldier timers. Note that `--quit-after`
counts simulated seconds. A slow simulation takes longer than that in wall time.

### What this tells us

1. **A large battle's simulation is over budget, and soldiers are the cost.**
   Soldiers are about 78% of a tick. No other system exceeds 5 ms. Faster
   navigation or AI commanders will not fix the tick.
2. **Inside the soldier, perception and the weapon loop dominate.** Line-of-sight
   checks (`scan LOS`, `_has_los_now`) and `_weapon_tick` are the two largest
   measured leaves. The behaviour tree's dispatch was flattened earlier, and
   `_think` itself costs less than what it calls.
3. **Loading is now spread across many stages.** Earlier work removed the large
   stages: the map is laid out in the menu, the simulation is reused, and view
   assets are warmed. The host layout has no stage above 1.7 s left. Player-facing
   load time is now set by the client's view building and the first compile. It
   cannot be measured headless, so it needs a rendered measurement (see Track D).
4. **Compilation is not the loading problem.** The game's classes compile in
   under a second behind the title. Release builds ship compressed tokens
   (`script_export_mode=2`). Splitting or rewriting scripts to compile faster
   would cost a lot and gain almost nothing.

### GDScript or native code? (9 December 2026)

`tools/script_profile.py` runs Godot's script profiler from the command line,
with calls into the engine timed apart from each script's own work. On main
`ba1f794` (480 + 20 combat stress, headless, profiler on, so every figure is
inflated by about 40%):

| Per tick | ms |
| --- | --- |
| GDScript's own work, all functions | 21-25 |
| Calls into the engine from scripts (Jolt rays and shape queries, AStar, the Rust kernels) | 1.8 |
| Largest single function, `World.units_near` | 1.9-2.0 |
| `soldier.gd`, about 100 functions | 9.4-11 |

So the language is most of the simulation's cost, but no function is. The
largest gain from porting any one or two hot paths is 1.5 to 2 ms a tick. The
client's view scripts look the same (about 13 ms of own time a frame against
3.6 ms of engine calls on the cloud's dummy renderer, `soldier_view_batch.gd`
the largest at 2.9).

The same spatial query written in Rust is 10 to 20 times faster than in
GDScript (480 queries: 7.7 ms over soldier objects, 4.9 over packed arrays, 0.73
with one Rust call per query, 0.38 in one batched call), but only when the
callers take the results as a batch; the per-object prototype below lost.
Hence: no wholesale port. C# has no browser export in Godot 4.6, and C++ would
be a second toolchain beside Rust. Native code stays for batched numeric
kernels (one call a tick over packed arrays), and a data-oriented native
soldier core is worth its cost (about 15,000 lines) only if the target grows
well past 500 units.

```bash
python tools/script_profile.py --godot godot            # the stress battle's simulation
python tools/script_profile.py --report build/script_profile.json
```

## Principles

- **Measure first, every time.** A change is a speedup only if a paired run
  shows it: same build type, same seed, same machine, on and off back to back.
  Changes that SCALING_PROGRESS.md logs as "no demonstrated gain" are reverted.
  Keep that rule.
- **Cut work before speeding it up.** Doing a check less often, for fewer
  soldiers, or not at all beats doing the same check faster. Native code comes
  last. The nearby-unit Rust prototype was *slower* in the whole simulation
  because each call crossed the GDScript/native boundary per object.
- **Keep determinism and outcomes.** Every throttle draws on `world.rng` or
  fixed phases (`eid % N`). `tests/determinism.test.mjs` and the scenario
  expectations must pass unchanged. Relaxing an assertion is not a performance
  fix.
- **Optimise the p95 and the worst tick, not only the median.** Players feel
  hitches. Every report already records `worst_tick`, so read it.

## The tracks, in priority order

### A. Simulation level of detail for soldiers (largest expected gain)

Every living soldier currently runs `_alive` at 30 Hz. `_think` runs every 0.24 to
0.34 s and `_scan` every other think. Most soldiers in a 500-unit battle are not
in a firefight at any given moment, yet each pays per-tick costs: movement,
separation, ground settling, the weapon tick, and choosing an animation.

1. **Measure the quiet soldier first.** Done, with `--stress-mode=idle` (the
   flag is `--stress-mode`, not `--mode`; the first measurements above passed
   `--mode` and so were all combat). The sides hold their ground and nobody is
   hit, yet soldiers still cost 22.8 ms a tick against 28.5 in combat: **a quiet
   soldier costs about 80% of a fighting one.** Inside it, `_fight_tick` was
   12.6 ms (`_weapon_tick` 4.9 of it, with nothing to shoot), `_think` 3.9,
   `_update_flags` 1.3, ground settling 1.1. That is the work track A can cut.
2. **Tiered tick rate.** Three tiers:
   - *engaged*: has a visible target, is suppressed, or was shot at in the last
     few seconds. Full rate.
   - *alert*: enemy known within weapon range. Full movement, but think and scan
     at the current rate.
   - *quiet*: none of the above. Movement and settling still run at full rate
     so paths and animation stay smooth, but `_weapon_tick`, `_idle_tick`,
     `_choose_act` and separation run every 2nd or 3rd tick, phased by `eid`,
     with the accumulated `dt`.

   Promotion to a higher tier is immediate on any stimulus: a shot heard, a
   hit, a squad contact report, or an order. Demotion is slow.
3. **Gate the weapon tick.** `_weapon_tick` is 7.4 ms/tick, and it runs for men
   with no target, no cover-fire point and a full magazine. An early return
   for "nothing to shoot and nothing to reload" should be cheap to add. Check
   it with the behaviour counters.

Guard: the scenario expectations, `determinism.test.mjs`, and a new
unit test that a quiet soldier is promoted on the same tick he is shot at.

**Done (first step: the quiet tier).** `Soldier._is_quiet` / `_fight_dt`: a man
at a halt with no target, nothing seen, no fire in or out, no reload, not
mounted, and his squad not in combat runs `_fight_tick` every third tick
(`QUIET_EVERY`), phased by `eid`, on the time gathered meanwhile. Any stimulus
puts him back on every tick at once, with the time he'd gathered
(`tests/unit/quiet_soldiers.gd`). Movement, `_think` and `_scan` are untouched.
There is no separate *alert* tier yet: anyone the quiet test rejects runs at
full rate.

Paired runs against `main`, same seed, alternating:

| Case | Soldiers, ms/tick, main → change | Tick p50 | Tick p95 |
| --- | --- | --- | --- |
| idle, 3 pairs | 14.05 / 14.20 / 13.85 → 10.78 / 11.22 / 10.96 | 18.4–18.9 → 14.4–15.4 | 30.6–32.9 → 24.7–27.2 |
| combat, 1 pair | 24.90 → 24.32 | 33.80 → 32.59 | 59.57 → 58.83 |
| march, 7 pairs | new faster in 3, slower in 4; within run-to-run noise | | |

That is about 22% off a quiet soldier, and nothing off a fighting or moving one.

It changes the battle's dice (quiet men draw from `world.rng` on other ticks),
so seeded outcomes differ from `main`. One expectation flipped: `town` on seed
1 had the Rebel cell shot up short of the village. That seed was already on a
knife edge: `main` itself fails the same check in 2 of 8 runs with one to seven
extra dice rolls before contact, against 1 of 8 for this change. Seeds 2–6 pass
on both, so the row now uses seed 2. Every other unit, scenario and test-port
test passes unchanged.

**What a quiet man still costs.** After the quiet tier, in the idle stress
battle, soldiers run about 12–13 ms a tick. Switching parts of the tick off one
at a time (no `--perf-details`, whose per-call timers swamp the cheap
functions) gives:

| Switched off | Soldiers, ms/tick | So it costs |
| --- | --- | --- |
| nothing | 12.8–13.0 | |
| `_fight_tick` (already one tick in three) | 7.5 | about 5.4 |
| `_think` | 9.2 | about 3.7 |
| `_update_flags`, `_posture_sanity`, `_update_doing`, fatigue or the water checks, each | 11–13 | inside the noise |

Inside `_think`, `SoldierBrain.think` is about 2 ms of it and `_scan` about 1.2.
Within the brain, the most expensive steps are `sector` (the watch direction),
`_try_melee` (a spatial query for enemies within 1.9 m) and `hold`. A man in
open ground with no cover nearby runs a full `find_cover` search every 3.5–6 s
and finds nothing each time. None of these is large on its own: each is a few
microseconds a call.

The per-tick work outside `_fight_tick` (`_update_flags`, settling,
`_posture_sanity`) turned out too small to matter. Two exact fixes went nowhere,
both measured with `tools/perf_ab.py` over 6 rounds and both now removed:
building `soldiers_near`'s list in one pass, and filtering `_try_melee`'s query to
enemies. Soldiers went 12.25 → 12.49 ms, faster in 2 of 6 rounds, which is noise.

What's left for quiet men is in two places, and each is a gameplay choice:

- **Think less often when quiet.** Worth about 1.5–2 ms. The catch: a quiet man
  would notice an enemy coming into view up to about 0.3 s later.
- **Run quiet men's fight tick more rarely**, or skip it while nothing about
  them changes. Worth up to a few ms. The catch: facing and idle animation
  update in coarser steps.

Either one changes the seeded dice again, as the quiet tier did. The other
option left is an *alert* tier.

**Done (second step: the alert tier, 8 December 2026).** In a big fight nearly
every squad counts as in combat, so the quiet tier almost never applied there.
`Soldier._fight_every` now has a middle rate: a man at a halt with nothing in
his sights, nothing on his hands, no near miss in the last second and no enemy
within `ALERT_NEAR` (30 m) at his last look runs `_fight_tick` every
`ALERT_EVERY` (2) ticks, on the time gathered. A target, a near miss or covering
fire puts him back on every tick at once (`tests/unit/quiet_soldiers.gd`). The
30 m rule keeps house fighting at full rate. Paired results are under Track B,
measured together with the smoke change.

**Tried and not kept: a whole-man rest tier.** Running the whole `sim` of a man
at rest (out of contact for 30 s, nothing near) every sixth tick, while keeping
his `_think` on its usual schedule, cut idle soldiers from 10.8 to 6.0 ms/tick
(two pairs, -45%). It changed the tutorial's farm fight: the picket engaged
later and two men survived, so "skipping ahead does not leave it stuck" failed
on 4 of 4 seeds (main fails 1 of 4). At every third tick it still failed. Why a
resting man fights differently was not found; find that first before trying
again. On `main` an idle soldier already costs about 40% of a fighting one
(10.8 against 26–30 ms/tick), not the 80% measured before the quiet tier.

**Done (third step: quieter quiet men, 8 December 2026).** The tutorial failure
above was the mission's, not the rest tier's. In "skipping ahead", the player
sends every squad to the village. The squads go round the farm, one on each
side, and two of the picket survive behind them. The farm step completed only
when the picket was dead, so it waited forever. Whatever changes the dice of
that skirmish (a rest tier, or `main` on an unlucky seed) can leave two men
alive. The step now also completes once one of the player's squads is 30 m past
the farm, as the cover step already completes once he's past the wall.

With that fixed, a quiet man (`_fight_every() == QUIET_EVERY`) runs
`_fight_tick` every sixth tick (`QUIET_EVERY` 3 → 6). Played with 0–7 extra
dice on the first tick, the tutorial's skip-ahead run passes all 8 and the
autopilot wins all 8.

Paired against `main` (`tools/perf_ab.py`, idle, 6 rounds): soldiers 11.09 →
10.17 ms/tick (−8%), faster in 5 of 6 rounds; the whole tick moved within its
noise (14.77 → 15.02, faster in 3 of 6). An earlier measurement, against #459's
branch before it merged and with the thinking change below, gave 11.98 → 10.35
(−14%, 6 of 6), and combat unchanged (23.82 → 23.97, 2 of 4). The thinking
change saved nothing on its own, so most of that gap is the different base.

**Tried and not kept: thinking less often when quiet.** A quiet man waited 0.3 s
longer between thinks, and the wait was taken back off the moment he stopped
being quiet. That needs his quiet test every tick, which cost about what the
skipped thinks saved: 5 paired idle rounds, soldiers 10.99 → 11.12 ms/tick,
faster in 2 of 5. Together with the sixth-tick fight tick it also seemed to
cost men behind tall walls some leaning out. Over 24 dice-varied runs of the
`lean` scenario, it averaged 7.9 leans a run against 10.7 on the starting
point and 9.3 with the sixth-tick change alone. (The spread is wide, so this is
suggestive, not proven.) A cheaper way to take the slack back, such as a squad
or world event rather than a per-tick check, could make it pay.

### B. Perception: fewer and cheaper line-of-sight rays

`_scan` checks up to 7 candidates with rays, every other think, for every
soldier. The work is per *pair*, so it grows with density.

- **Share sight between squadmates.** Men within a couple of metres of each
  other, looking at the same enemy, can reuse one ray result for a short time.
  This is a squad-level cache keyed by (squad, target, coarse cell).
- **Cache rays by cell pair.** Cache line-of-sight results by (observer cell,
  target cell, eye-height band) for about 0.3 s. Invalidate the cache when the
  terrain or a structure changes (`terrain_updates` already notifies) or when
  smoke appears. Measure the hit rate before keeping it.
- **Smoke first (done, 8 December 2026).** Counting the sight checks of a
  480 + 20 combat run showed about 215 `can_see_from` calls a tick, and two
  thirds of the lines they tested were closed by smoke, not walls. The ray was
  cast first, and smoke tested only when it came back clear. `Combat.can_see_from`
  and `clear_line` now test smoke first and cast no ray through it; the answer
  is the same either way, so the battle is unchanged (the tutorial plays out
  identically). `smoke_blocks` itself is written out inline with a bounding-box
  reject, since it now runs about 430 times a tick. The fixture
  `perception-recheck` counted rays to prove smoke is never cached; it now counts
  smoke checks and looks in the cache.

  Paired with the alert tier (4 pairs, runs side by side on the 4-core VM, so
  every figure is higher than a run alone):

  | Case | main | change |
  | --- | --- | --- |
  | soldiers, ms/tick | 30.0 / 30.0 / 30.9 / 30.0 | 26.9 / 26.4 / 26.8 / 27.3 |
  | tick p50 | 39.8 / 40.3 / 41.4 / 39.9 | 36.2 / 34.1 / 37.0 / 38.5 |
  | tick p95 | 72.2 / 69.3 / 77.6 / 72.2 | 71.1 / 70.9 / 70.7 / 65.8 |
  | worst tick | 140 / 146 / 157 / 114 | 114 / 120 / 116 / 108 |

  The stress run is not repeatable even with `--fixed-fps 30` (two runs of
  `main` on one seed end with different kill counts), and `--perf-duration` is
  wall time, so compare several pairs, never one.
- **Batch the rays.** Build all of a tick's line-of-sight queries in one array
  and run them through one native call, rather than one ray per `can_see_from`.
  The nearby-unit prototype failed on per-object calls. A batched, numeric,
  one-call-per-tick interface is the shape that worked for `PerceptionSearch`.
  This is the one place in this plan where native code is expected to pay off.

### C. Hot-path hygiene in GDScript

Smaller, mechanical gains that compound across 500 soldiers × 30 Hz:

Microbenchmark on the same VM (a throwaway `SceneTree` script, 2 million iterations each):

| Operation | ns |
| --- | --- |
| `u in ["mg_gunner", "pkm"]` (literal) | 206–232 |
| `u in C` (a `const` array) | 57 |
| `float(d.range)` (Dictionary field) | 92–108 |
| a typed member `float` | 17–22 |
| `s == ""` vs `k == 0` | 16 vs 15 (no difference) |

- **Array literals in conditions are rebuilt every time they are evaluated.**
  There are 29 in `soldier.gd` and 17 in `vehicle.gd`. Hoist them into `const`
  arrays (4× cheaper). Where the test is on `utype`, which never changes, compute
  a flag once at spawn.
- **Weapon and unit stats are read from `Dictionary`s every tick** (`w.range`,
  `w.interval`, `w.get("mag", 30)`). Each read costs about 5× a typed member.
  Cache the fields used every tick in typed members, and refresh them when the
  weapon changes.
- **String compares such as `task == ""` are not a problem.** They measure the
  same as int compares, so leave them alone.
- **The `world.measure_details` wrappers** (`_think` → `_think_work` and so on)
  cost an extra call and a branch each, even with detail timing off. Measure
  that cost before removing any. Keep the wrappers on leaves that are still
  under investigation.

Each of these is a pure refactor and needs a paired measurement. Don't merge
one that shows no gain.

**Done (first pass).** The `in [..]` tests in `soldier.gd`, `soldier_brain.gd`,
`squad.gd` and `squad_brain.gd` are now named `const` sets. `Squad.pin_at` and
`acc_mult` (asked by every man every tick) and the fatigue drain index `const`
arrays. `WaterMap` reads the ground through a typed `TerrainMap` instead of an
untyped `world`, and `depth_at` / `too_deep` find the cell once rather than up to
four times; a man asks those three times a tick. Paired idle runs, alternating
with `main` on the same seed:

| Pair | Tick p50, main → change | Soldiers, ms/tick, main → change |
| --- | --- | --- |
| 1 | 23.20 → 20.68 | 19.21 → not recorded |
| 2 | 20.50 → 20.29 | 17.72 → 16.99 |
| 3 | 20.75 → 19.21 | 17.77 → 16.14 |

That is about a 5–8% cut in soldier cost. `attack`, `tactics`, `naval` and a
90-second AI battle end identically on both builds; the unit tests,
`determinism.test.mjs` and every scenario expectation pass.

Still to do in this track: `vehicle.gd`'s 17 literal sets, and the weapon
dictionary reads.

### D. Loading: measure the player's load, then cut the largest stage

- **Rendered client load.** Add a `LOAD view:` summary line to the benchmark
  report (`world.loading_ms` is already recorded) and run
  `tools/benchmark_scaling.py --rendered --local-server --generated` at 1, 2 and
  3 km. The client loading time (268 s → 151 s at 3 km in October) is the
  figure players feel. It has not been re-measured since the deferred-scenery
  work.
- **Host layout.** Routes (`HNav`, 1.6 s) and ridges (1.3 s) are the largest
  stages. Both are already hidden behind the menu when the standby simulation
  has the battlefield laid out ahead (`World.ahead`). The remaining wins are for
  missions and multiplayer hosts, which can't lay out ahead. Profile them only
  if those cases become the complaint.
- **First launch.** About 1.2 s to `main._ready`, with the class compile on a
  worker behind it. Leave it alone unless a release-build measurement
  disagrees.

### E. Rendering and HUD (separate budget)

This track is covered in SCALING_PROGRESS.md: HUD cost (65.8 → 43.2 FPS with the
HUD shown), draw calls from soldier batches, and overlay retention. Keep it
separate from the simulation work. Since solo play runs the simulation in its
own process, a slow tick no longer costs frames directly, but it still makes
units react late.

**Done (skeletons nobody poses, 19 December 2026).** Godot gives every
`Skeleton3D` a `PhysicalBoneSimulator3D`, and a skeleton with any such modifier
under it works its whole pose out again every frame, whether or not a bone
moved and whether or not it is shown. Each man with a model of his own has two
skeletons, so a battle had 80 to 600 doing that. The game uses no skeleton
modifiers (`SkinnedRagdoll` poses the bones itself), so
`MocapCharacter.still_unless_posed` sets their modifiers to manual, and a
skeleton is worked out only when it is posed. Set any new character's skeleton
the same way.

Both ways switched in alternating blocks of 20 frames of one battle (2-core
cloud VM, 480 + 20, map 2048, High, the dummy renderer, so main-thread time
only; means of the blocks' medians, ms a frame):

| Case | Flush | Whole frame |
| --- | --- | --- |
| combat, seed 1 | 12.60 -> 9.62, lower in 30 of 30 | 41.95 -> 37.81, 23 of 30 |
| combat, seed 3 | 11.35 -> 9.03, 28 of 32 | 39.38 -> 36.40, 19 of 32 |
| march, seed 2 | 6.91 -> 6.25, 39 of 54 | 22.56 -> 21.79, 35 of 54 |

Measured the same way on the way there:

- **No gain:** keeping the hidden model of a man drawn as a distant figure from
  following him about (`top_level` while hidden), in combat and on the march.
- **Still the largest part of the flush:** the interface, 4.9 ms a frame on the
  march and 7.2 in combat with all of it hidden. The order of battle is about
  0.6 of that. The battlefield overlay (`hud_overlay.gd`) wasn't hidden on its
  own, but its timers add up to more than any other part's.

**The dummy renderer makes calls into the renderer look dear (19 December 2026).**
The game draws on a thread of its own. Under `--rendering-driver dummy` that
thread is idle, so every call into it (a `MultiMesh`'s `set_instance_*`, say)
wakes it. With a renderer that is busy drawing, the calls only queue. The same
benchmark both ways, main-thread time to write N particles to six rings, three
calls a particle against one `multimesh_set_buffer` a ring (2-core cloud VM,
medians):

| Particles a frame | Dummy: calls / buffer | Forward+ on llvmpipe: calls / buffer |
| --- | --- | --- |
| 60 | 147 / 71 us | 39 / 57 us |
| 300 | 834 / 197 us | 127 / 195 us |
| 700 | 1965 / 424 us | 276 / 421 us |

So a saving in renderer calls measured on the dummy renderer is not one until a
real renderer shows it too: `GunFx.Ring.put` looked like 4 ms a frame in the
profiler, and sending each ring as one buffer would have been slower in play.

**Done (a soldier's lighter version for the middle distance, 19 December
2026).** Men are drawn in full out to 90 m, and most on screen stand at 35 to
90 (mean 37 past 45 m in a 480 + 20 combat battle, up to 79). Of the levels his
mesh was imported with, his kit's third was said to be 0.17 m off, having lost
whole parts, so from 25 m out he stayed at 11,574 triangles. `SoldierLevels`
thins it with the split corners joined (`JoinedLods`, as the rifle's), keeps
any part larger than the level is off by, and has the coarse levels say about
what they measure. Triangles for 24 men, the renderer's own counts (software
Vulkan, 2560x1440, 48 degrees, High; GPU time and FPS not measured):

| Distance | Picture | Shadows |
| --- | --- | --- |
| up to 40 m | the same | the same |
| 47 m | 278k -> 203k | 556k -> 405k |
| 55 m | 278k -> 140k | 556k -> 279k |
| 70 and 88 m | 237k -> 140k | 475k -> 279k |

Nothing changes at the finest mesh detail (1 pixel) at that size: there the new
level would come in past 90 m. Making it takes about 130 to 170 ms on the cloud
VM, once, while the battle loads.

**Tried the same day and not kept** (480 + 20, map 2048, High, dummy renderer,
blocks of 20 frames in one battle, each set against the mean of its neighbours):

- **Skipping the view of distant men at rest** (nothing new from the host, his
  turn and stride run out, the camera still or he still far off). About a third
  of the men qualify over a combat run, 90% at its start and 15% at its height,
  since men in a fight keep turning. The soldiers' view without posing went
  4.70 -> 4.76 ms, lower in 8 of 34: the test cost what it saved.
- **Asking where the pointer is once a frame, not five times** (on Linux each
  is a trip to the X server, about 0.2 ms here). Input and camera: 0.80 -> 0.60
  and 0.49 -> 0.37 ms in combat, 0.26 -> 0.24 on the march (39 of 74); no change
  in the whole frame.

**Done (sandbags judged by their size, 20 December 2026).** The renderer takes
a level of detail's error in the mesh's own metres and knows nothing of an
instance's scale, so a 1 m bag mesh laid at half that kept its detail too long.
`SandbagWalls` now sets `lod_bias` to the biggest bag's size, on the wall and on
its shadow's twin (`ShadowProxies.cast_copies_through_proxy`). A ring of 1,560
bags alone, software Vulkan, 2560x1440, High, on top of the twin: shadow
triangles -20% at 18 m, -13% at 45 and -45% at 60, the same at 30, 90 and 140;
in the picture -12% at 45 m and -20% at 60. Counts, not GPU time. The same
holds for any mesh drawn through a MultiMesh at another scale than its own.

**Done (distant men's shadows from a plainer level, 21 December 2026).** With
grass left out, soldiers cast most of the shadow triangles in a battle, and
the groups of distant men (`SoldierViewBatch`) cast at the level the view draws,
into each of the sun's shadow maps. Each group now casts through a shadows-only
twin of its MultiMesh, at half its `lod_bias` (`SHADOW_BIAS`). The distant men
of three recorded stress battles, drawn alone by software Vulkan, triangles
times the copies, the mean of the 4 or 5 moments of each; counts, not GPU time:

| Battle | Shadows, High | Shadows, finest detail |
| --- | --- | --- |
| combat, seed 1 | 2.37M -> 1.62M | 3.33M -> 2.37M |
| combat, seed 3 | 3.64M -> 2.63M | 5.04M -> 3.64M |
| march, seed 2 | 0.62M -> 0.31M | 0.85M -> 0.62M |

At a quarter, as hulls and houses cast (`SHADOW_LOD_BIAS`), it was 0.62M where
half was 1.69M and all of it 2.52M, but a man's long shadow under a low sun
was plainly thinner, so that was not kept.

**Done (woodland roots' shadows, 21 December 2026).** An estimate of whole
frames of an AI battle on High, grass and woodland floor included this time, had
the shadow maps at 9 to 16 million triangles against 1 to 4 in the picture. The
largest single mesh in a town and a wood was the scanned stump that lies,
squashed, at the foot of every tree: 2,200 triangles a copy, since the importer
calls its lighter versions 0.46 m off and more. Stumps now cast with the first
of those, which measures at most 6 cm off, and root flares with one that
`JoinedLods` makes with the scan's cracks joined (`Woodland._cast_lighter`). Stumps
and flares, summed over the shadow maps, with the shadow maps' whole:

| View | Stumps and flares | All shadows | Shadow draws |
| --- | --- | --- | --- |
| town, 45 m | 1.74M -> 0.50M | 13.9M -> 12.7M | 3,683 -> 3,798 |
| wood, 45 m | 1.69M -> 0.49M | 15.8M -> 14.6M | 4,053 -> 4,172 |
| town, 90 m | none cast | 14.0M, the same | 5,995 -> 5,998 |

Still there in the town at 45 m, in millions: merged scenery's proxies 4 to 5,
leaf cards 1.4, pine saplings 1.1, riprap 0.9, the ground 0.8.

Tried the same day and not kept:

- **Plain boxes for bevelled ones in shadow proxies** (12 triangles for 44, as a
  level 5 cm off): 4% fewer shadow triangles in the town, for a good deal of
  code in the merge.
- **The scan's own second version (441 triangles) for flares**: its outline is
  right, but it has holes in the top, and up to half of what shows of the
  shadow was gone under a low sun. Compare whole shadows, not outlines.
- **One lighter mesh for stumps and flares alike** (no more draws than before):
  close to, up to nine times as many pixels differed.
- **The fallen trunk's and mossy rocks' first versions for their shadows**: the
  edge moves by up to 10 cm for the trunk and 7 for a rock.

**Done (how fast a man's limbs move, worked out when he dies, 21 December
2026).** In an AI battle of about 50 men the "soldiers" row, posing the men near
the camera, is the largest part of the view's scripts: 3.3 to 3.5 ms of a 17 ms
frame, about 7 men posed a frame. After every pose `capture_motion` worked out
the speed and spin of 14 limbs, which only his ragdoll reads, once. The last two
poses are now kept as they stand and the sums made when they're asked for. Both
ways switched every 20 frames of one battle (2-core cloud VM, the stand-in
renderer, `--local-server --aivai`, each block against the mean of its
neighbours):

| Seed | One capture | "soldiers", ms a frame | Men posed a frame |
| --- | --- | --- | --- |
| 3 | 44 -> 9 us | -0.14 (SE 0.04), lower in 97 of 139 | +0.23 (SE 0.07) |
| 7 | 42 -> 9 us | -0.09 (SE 0.04), lower in 89 of 136 | +0.24 (SE 0.06) |

On this machine the frame's posing time (`POSE_BUDGET_US`) is always spent, so
part of what is saved goes on posing men more often, not on the frame.

**Looked at the same day and left:**

- **Judge a view script in `--aivai`, not only in the stress battle.** Distant
  soldiers are the largest row in the stress battle (4.5 to 5.9 ms) and 0.4 to
  0.5 ms in an AI battle; the order of battle is 0.9 to 1.8 against 0.3.
- **Writing a distant man's place as three `Vector4` rows** rather than twelve
  floats (now native: `SoldierDraw.place`): 0.65 -> 0.52 us a man, under 0.1 ms a frame.
  The loop round it is ten small costs, none over 0.8 ms in the stress battle.
- **The minimap's grid**, redrawn every fourth frame: 0.07 ms a frame.
- **Air layers**: eight steps, none over 0.5 ms a frame in the stress battle.

**Done (the ground's shadow from fewer triangles, 21 December 2026).** Near the
camera the ground is drawn on a 0.5 m grid (28,800 triangles a 61 m chunk), and
the sun drew all of it again into each of its shadow maps. Casting it all from a
2 m grid was tried in December and dropped: the coarse caster floated over the
shell holes. `GroundCasters` picks a grid for each 4 m block instead, the
coarsest that lies within 2 cm of the real surface, and keeps the grid the eye
sees where none does (a crater, a cutting, a crag). A chunk casts for itself
until its caster is made on a worker, and again from the moment it's dug.
Shadow triangles estimated from the scene on the stand-in renderer (2560x1440,
High), both ways on the same frame at five moments of each battle:

| Battle | The ground's | All shadows |
| --- | --- | --- |
| 480 + 20 combat, seed 3, flat map | 0.69-0.94M -> 0.05-0.31M | -5% to -38% |
| AI against AI, seed 3, generated hills | 0.63-1.10M -> 0.41-0.65M | -9% to -13% |

The main thread spends about 1.5 ms on it for each second of play (cloud VM),
2 ms at most at once; a chunk takes a worker about 10 ms.

**Looked at the same day and not kept: trees' bark.** Bark merged into blocks of
trees casts up to 1.5M shadow triangles a frame, nearly always in full: a block
is 30-60 m wide, so its nearest point is at the camera, and its first lighter
version comes in at 100 m. But the scanned trunks and boughs are thin open tubes,
and the first version of most is really 15 to 30 cm off in places. Joining their split
corners (`JoinedLods`) gives nothing better. The leaf cards cast about as many
again. Lighter bark needs to be modelled, not simplified.

**Done (the minimap's grid drawn only when the map moves, 23 December 2026).**
The minimap draws its marks in turns, one layer a frame, and the turn that
redrew the baked map also laid out the grid and its sixteen letters and
numbers: about 290 us every fourth frame, half of that turn, for lines that
move only when the map turns or changes size. The baked map and the grid are
now layers of their own under the marks (`show_behind_parent`), in the same
order as before; the grid is drawn again only when the map turns or is
resized. The minimap drawing's script time, both ways switched every 30 frames
of one battle from 10 s on (2-core cloud VM, `--aivai --preset=high`, the
stand-in renderer under xvfb at 2560x1440, us a frame, about 2,100 frames each
way):

| Seed | Every turn | Grid only when it moves |
| --- | --- | --- |
| 3 | 299 | 239 |
| 7 | 315 | 247 |
| 5 | 321 | 254 |
| 11 | 313 | 246 |

So about 0.065 ms a frame. Main-thread time only; GPU time and FPS weren't
measured. The minimap in a Compatibility (llvmpipe) screenshot of `attack`,
seed 3, is the same pixel for pixel as main's but for the camera's wedge, the
compass and the pulse over the fighting, which move between any two runs.

Looked at in the same battle (seed 3, us a frame): the air layers are 270,
spread over eight steps (the smoke's shadow 94, dust trails 75, the weather
grid 48, none larger); of the minimap's other turns, the units 72, the camera's
wedge and the compass (every frame) 57.

**The renderer's triangle counts leave out a MultiMesh's copies.** Measured in
Forward+ on Godot 4.8: `RENDER_INFO_PRIMITIVES` counts one instance for each
MultiMesh draw (a wall of 390 bags at 288 triangles counts as 288). Multiply by
the instances before comparing it with anything else in a frame.

## The loop for every performance change

1. Pick the largest measured item in the current breakdown.
2. Write down the expected saving and how you'll measure it.
3. Make the change behind nothing, or behind an `FL_*` environment switch while
   comparing.
4. Run the paired benchmark: `python tools/perf_ab.py --base origin/main`
   (`--mode idle|march|combat`, `--rounds N`). It runs the stress case on both
   builds in alternation and reports medians, spread, and how many rounds the
   change was faster in. A build compared against itself drifts by about
   ±0.5 ms in soldiers between rounds, so a saving under about 1 ms needs 6 or
   more rounds, and the change must win most of them. Add `--perf-details` to a
   single run (after `--`) only to find where the time goes: its timers cost
   more than the cheap functions they time.
5. Run the scenario expectations and `determinism.test.mjs`.
6. Keep the change only if it measurably helps. Log the result, including
   "no gain", in SCALING_PROGRESS.md.

## Targets

| Gate | Target | Now (this VM) |
| --- | --- | --- |
| 480 + 20 combat tick, p50 | ≤ 25 ms | 36.7 ms |
| 480 + 20 combat tick, p95 | ≤ 33 ms | 62.8 ms |
| Worst tick in a 20 s window | ≤ 60 ms | 101.8 ms |
| Host layout, full AI-vs-AI map | ≤ 5 s | about 6.2 s |
| Rendered client load, 3 km | to be measured (Track D) | last known 151 s |

Tracks A and C go first. They are pure GDScript, low risk, and aimed at the 28
ms of soldier cost. Track B follows once A shows how much of the perception
cost remains. Track D is a measurement task that should run in parallel.
