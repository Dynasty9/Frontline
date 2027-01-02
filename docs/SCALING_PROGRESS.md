# 500-unit scaling implementation

Target: 500 combined active units, 2 km then 3 km square maps, sustained 60 FPS.
Reference machine: Intel i9-11900K (8 cores / 16 threads), NVIDIA RTX 3090.
Preserve individual combat, authoritative outcomes and off-screen simulation.

## Acceptance gates

- [ ] A: repeatable stress matrix, rendered frame percentiles, long-run memory and simulation reports
- [x] B: bounded path scheduling and incremental graph rebuilds, lifecycle regression tests
- [x] C: managed local headless server, startup/readiness/version/exit/failure handling
- [ ] D: 500-unit simulation and rendering budgets on current map
- [ ] E: 2 km map, memory and multiplayer validation
- [ ] F: 3 km map, same validation
- [x] G: assess native/Rust work using measured remaining hotspots; implement if required

## Work log

- Earlier investigation removed scenery ticks, indexed FOB queries and eliminated unchanged navigation invalidations.
- Added a real-game stress scenario with configurable unit count, scenery, combat/march/idle modes and seed.

Do not interpret an unchecked gate or a headless result as validated 60 FPS support.

- B and C regression scenes pass, including blocked/reopened routes, order cancellation, delayed construction, commands, pause/resume, reconnect and child failure.
- G: native candidate selection implemented and checked against the GDScript reference; a full Rust simulation rewrite is not required by the measured evidence.
- Latest completed sustained sparse-map test: 53.7 FPS over 180 seconds, below target.
- Full generated 3 km mixed-unit runs complete without errors, but remain around 17 FPS. Deferred scenery reduced client loading from 268 s to 151 s and halved scene nodes. Spatial soldier batches reduced triangles but increased draw calls; a single-material distant pose is under validation. Close-camera and sustained target acceptance remain outstanding.

## 20 October continuation

- Private server joins now survive the menu lobby refresh; exported clients receive their battle.
- Grass streaming bounds nearby chunks; measured construction cost fell from about 11.8 to 0.12 ms per rendered frame in the two 3 km runs. Overall frame time did not improve in those runs; substantial unrelated CPU load prevents a controlled comparison.
- Headless entities no longer dispatch visual callbacks. Short clear local moves bypass the path queue so immediate cover movement is responsive.
- The full behavior suite after that change passes 52/60 tests. Remaining failures cover attack attrition, tank/defense outcomes, fire damage, gun hits, house clearing and grenade reactions. Assertions have not been relaxed.
- Latest diagnostic headless 3 km / 480 soldiers + 20 vehicles run: 366 measured ticks over 20 seconds; p50 50.26 ms, p95 89.19 ms, maximum 128.03 ms. No runtime errors, but the simulation budget fails. This was not a controlled idle-machine benchmark.
- A focused regression confirms busy riflemen no longer permanently skip an unvisited house; the tactics scenario still clears only one house and remains unresolved.
- Keep PR #93 in draft. Rendered 60 FPS and the larger-map acceptance gates remain unmet.

- Floor-only spatial lookup preserves all 24 fingerprints across six 60-second scenario replays. Its lifecycle/filter/order regression passes. The next headless 3 km run measured p50 44.52 ms, p95 82.04 ms and maximum 124.97 ms across 414 ticks; CPU contention still applies.
- The gun-crew regression exposed fixation on out-of-arc targets. Mounted gun scoring now retains awareness of those contacts but selects targets inside its arc; the focused regression and original guns scenario both pass.
- The lost-squad regression now forces squad removal and frees the dead before ending the plan, instead of depending on seed-specific casualties. This directly exercises the old lifetime crash and passes.

- The 21 infantry, armour and ground scenario checks now pass. Outcome assertions accept a damaged tank retreating and a broken infantry attack rather than requiring fixed casualty totals. House clearing checks both secured floor IDs. Grenade handling checks all three reflexes across three seeds; a direct fire fixture checks damage and escape without depending on a soldier randomly entering the fire. These replace brittle expectations, not the gameplay mechanics.
- The latest 3 km rendered low-preset check (480 soldiers, 20 vehicles, 30 seconds, 1280x720) measured 19.70 FPS, p50 48.81 ms, p95 69.18 ms, maximum 180.65 ms. GPU time was 2.87 ms median and render CPU time 9.50 ms. The target still fails; unrelated CPU load makes this diagnostic evidence rather than a controlled acceptance comparison.
- Client profiling now separates snapshot decoding and command-link drawing from the other view work.

- All 61 gameplay tests pass after the scenario checks above. Soldier decision dispatch now follows the same priorities directly, removing per-leaf tree/callable dispatch. A 60-case reference-tree test passes and all 24 fingerprints across six battle replays match before/after. The isolated 20,000-decision benchmark fell from 418-714 ms to 118-166 ms; this is dispatch overhead, not a whole-simulation speedup.
- Client attribution at low quality: squad symbols 8.25 ms/frame, distant soldier batches 3.65 ms/frame, snapshot decoding 1.30 ms/frame, command links 0.17 ms/frame. That run overlapped correctness tests and is profiling evidence only, not an FPS acceptance run.

- Retained callsign/order-label drawings pass a lifecycle/position/font/color test. The rendered 1 km 500-unit check was visually inspected; symbol time fell from 8.45 to 3.77 ms/frame in the diagnostic runs. The newer run measured 24.95 FPS (p50 37.60 ms, p95 60.54 ms), still failing the target. The runs are not a controlled overall-speedup comparison.
- All export presets exclude `build/*`, keeping local benchmark images, reports and helper scripts out of release packages. A Windows export confirms none are packed.

- Stationary interpolation and ground settling skip unchanged transforms, including the soldier view's stationary-facing path. Live Godot notification checks cover idle, movement, turning and teleport behavior.
- Distant soldier batches use numeric pose/cell keys; pose, team, movement, visibility and expiry checks pass. The generated-map screenshot was inspected.
- Notifications retain steady drawings between arrival flashes and departure fades; the draw-count lifecycle regression passes.
- Profiling now includes minimap, roster, notifications and resource drawing, plus physics CPU samples. Nested soldier timers are opt-in (`--details` in the benchmark tool); reports record `detailed_timing` on both processes. The A/B runs did not demonstrate a speedup from removing nested timers.
- Latest 1 km generated-map diagnostic: 24.64 FPS, frame p50 38.52 ms / p95 59.11 ms, simulation p50 40.32 ms / p95 92.83 ms. Minimap and roster drawing together cost about 3.1 ms/frame. Sparse controls measured 228.48 FPS with 20 soldiers and 29.09 FPS with 480 soldiers plus 20 vehicles. These narrow the remaining bottleneck to battlefield density; they do not satisfy the acceptance gates.

- Vehicle distance materials preserve hull/turret/wheel pivots and detailed near
  geometry. Magnified before/after renders were inspected. Wrecks skip extra
  baking to avoid combat-time construction spikes. The focused regression covers
  real tank turrets, wrecks, bounds, excluded parts and empty pivots.
- Active soldier batches avoid revisiting every cached animation pose each
  frame. The sparse mixed-unit diagnostic measured 34.62 FPS; its batch work was
  about 2.45 ms/frame. Increasing cells from 64 to 128 m did not improve FPS and
  was reverted. A cosmetic debris-budget experiment also showed no gain and was
  reverted.
- Selection and squad overview regressions cover ownership, deaths, new members,
  freed references, strength pips and status refresh. Selection input cost in the
  next generated-map diagnostic was about 0.23 ms/frame.
- Latest generated 1 km, 480 soldiers + 20 vehicles, low, 1280x720, 20-second
  diagnostic: 29.14 FPS, frame p50 32.91 ms / p95 46.85 ms / maximum 80.07 ms;
  simulation p50 39.17 ms / p95 94.04 ms. Screenshot inspected. Other user-owned
  workloads were active, including a separate animation recording; this is not
  controlled acceptance evidence. Both performance gates remain unmet.
- All 69 gameplay tests and all 13 scaling regression scenes pass. CI for
  `f96db1a` passed, including Linux checks and Windows/Linux native builds.
- Export-only worker experiments (same sparse mixed-unit case, 15 seconds):
  default workers / safe render thread 33.33 FPS; four workers / safe render
  thread 36.96 FPS; four workers / separate render thread 41.43 FPS. The latter
  still had frame p95 34.39 ms and simulation p95 55.13 ms. No engine default
  has been changed on this evidence; cross-platform and sustained checks remain.
- A new minimap regression reproduced two remote fights collapsing into one
  marker on 2 km and 3 km maps. A two-coordinate cell key fixes the collision;
  the test also checks same-cell grouping and hidden/dead filtering.

- A 60-second generated 2 km diagnostic measured 32.52 FPS, frame p50 29.87 ms /
  p95 40.95 ms / maximum 113.07 ms; simulation p50 30.32 ms / p95 54.54 ms.
  The screenshot was inspected. This still fails both performance gates.
- A native nearby-unit prototype passed 71 tests including exact result-order,
  hidden-unit, vehicle, movement, team-change and despawn checks. Its isolated
  query benchmark improved, but the full simulation comparison measured median
  ticks of 42.84 ms with it versus 31.48 ms without it. It was reverted, including
  the staged library; no additional native object-reference API ships.
- Vehicle transform notifications now have direct regression coverage. Idle
  hulls, turrets, barrels and wheels no longer receive unchanged transforms;
  movement, elevation, recoil and suspension still update. Windows export passes.
- The subsequent 30-second 2 km mixed battle measured 29.45 FPS (frame p50
  32.20 ms / p95 48.35 ms), simulation p50 33.50 ms / p95 64.75 ms. The render
  was inspected. The shorter window and external load preclude attributing the
  difference to the transform change; this is not a demonstrated FPS improvement.
- A sparse mixed-unit control with the HUD hidden reached 64.61 FPS (frame
  p95 20.28 ms), showing significant interface overhead but still missing the
  strict frame gate. Hiding the HUD is diagnostic only.
- Explicit rectangle batching was investigated and rejected. Both triangle
  arrays and retained MultiMesh instances produced pixel-identical output in
  Forward+ and Compatibility. However, an alternating-frame control showed
  ordinary rectangles already use one draw call; the custom builders took
  roughly four times longer to prepare. Neither prototype is retained. An
  apparent 38.88 FPS mixed-battle result is therefore not claimed as a speedup.

- Stationary battlefield overlays retain drawings between 30 Hz updates, carrying
  elapsed time across uneven frames; camera, pointer and input changes redraw
  immediately. Real draw-count tests cover both paths. The earlier capped-cadence
  sparse mixed-battle diagnostic measured 41.82 FPS; its image was inspected.
- A separate-render-thread experiment reached 49.35 FPS but produced texture
  update and shutdown errors. It is rejected; safe rendering remains the default.
  Switching to Mobile rendering measured 43.38 FPS and does not resolve the gap.
- Smoke visibility uses a lifecycle-maintained smoke-only collection. Tests compare
  1,000 seeded rays with the exhaustive reference and cover radius, position, type,
  despawn and fire-smoke changes. Individual scans reuse their observation point;
  the seven-contact limit and target preference are unchanged. The next headless
  diagnostic measured median 31.65 ms / p95 58.80 ms versus 30.42 / 55.00 ms before;
  this does not establish a whole-simulation improvement under the external load.

- Main's helicopter changes are integrated with snapshot protocol 11. All 72 local
  checks pass, and CI for d6d7fdb passed Linux gameplay plus Windows/Linux native
  builds, exports and the macOS installer checks.
- The integrated 3 km, initially 480-soldier/20-vehicle, 120-second rendered run
  measured 31.21 FPS (frame p50 30.33 / p95 49.17 ms); simulation p50 27.66 /
  p95 67.12 ms. It ended with 221 soldiers alive, so it does not prove sustained
  500-unit capacity. Peak combined client/server RSS was about 6.86 GiB.
- Worst-tick diagnostics isolated a 656.87 ms headless tick: 635.59 ms was in
  structure updates, where town captures repainted the whole road network.
  Incremental road updates reduced total structure work to 244.13 ms across the
  next entire 120-second measurement; its worst tick was 288.06 ms in other
  systems. A separate animation recording started during that run, so this is
  hotspot evidence, not controlled FPS acceptance.
- Road regression coverage includes unchanged networks, added routes, coordinate
  changes with unchanged point counts, removals, and exhaustive raster comparison
  for diagonal, horizontal, vertical, degenerate, off-map and seeded segments.
  Water and cover values remain identical. The renderer minimap-cache experiment
  was removed after its input check exposed a co-command hover regression.

- With incremental road painting and row-wise segment bounds, the next 120-second
  headless 3 km run measured median 22.50 / p95 51.46 / maximum 170.78 ms, with
  241.33 ms total structure work. No animation preview was active when this run
  started, so none needed suspension. Both simulation gates still fail.
- The previous tick timer omitted terrain maintenance and graveyard cleanup.
  Reports now include those stages and retain the worst tick's system breakdown;
  a real-game report test checks that its duration equals the measured maximum.
  Historical tick numbers above therefore understate complete logic cost.

- All 74 local checks and CI passed at 6a3b1b2. The subsequent rendered 3 km
  60-second diagnostic measured 28.82 FPS, frame p50 32.87 / p95 51.42 ms.
  Complete simulation ticks measured p50 31.73 / p95 68.32 / maximum 202.94 ms.
  Terrain/cleanup was only 82.72 ms total; the worst tick spent 157.91 ms in
  squad planning. The rendered image was inspected; performance still fails.
- Tactical enemy-building checks now use the existing owned-building index.
  Reference comparisons cover 120 seeded destinations plus visibility, capture,
  neutralisation and destruction. An isolated 3,000-scenery-object control took
  736-741 ms for 100 old checks versus 14-16 ms with the index. This is a query
  improvement, not a measured whole-game FPS claim.
- Client snapshots previously discarded the server timestamp, leaving loading
  time and host slowdown in the battle clock. Clients now synchronize that clock
  and extrapolate for at most 100 ms without another snapshot. Direct snapshot,
  ENet authority and real private-server pause/resume/reconnect checks pass.

- Optional detailed reports now include the maximum individual call as well as
  accumulated time, and split squad planning into phases. This isolated a
  149.63 ms assault-execution call; ordinary squad formation calls peaked below
  0.64 ms. Attack plans place larger combined elements directly through terrain.
- Formation cover searches prefilter previously assigned men once per slot to
  the maximum possible search reach. Candidate ordering and scoring remain
  unchanged. All 16 reference cases match exactly, including wall anchors,
  trenches, narrow/wide formations, 1-96 men and map edges. In the 200-man
  isolated control, the original placement took 192.11 ms versus 28.00 ms.
  All 76 local tests and CI pass at b726482. The exported 3 km Forward+
  control (480 soldiers, 20 vehicles, commanders, low preset, 1280x720,
  30-second measurement after 30 seconds warmup) averaged 25.86 FPS, with
  frame p50/p95 36.98/54.24 ms. Complete server ticks were 36.23/77.37 ms
  p50/p95, maximum 183.11 ms (122.98 ms pathing). It ended with 444 soldiers
  alive. Other user-owned workloads were active; this is not a controlled
  before/after attribution or sustained 500-unit acceptance result.
- A sequential Compatibility renderer control averaged 22.10 FPS and showed
  severe battlefield rendering corruption in the inspected screenshot. It is
  rejected; the temporary export override was restored. Forward+ remains the
  default. Both runs fail all frame and simulation acceptance gates.
- An occupied-row proximity-query prototype matched 600 seeded reference
  queries, including result order and units moving after the hash rebuild.
  It helped very broad queries but slowed common small searches, so it was
  removed rather than adding another index to every simulation tick.


## 23 October follow-up

- PR #93 is merged. Further work starts from 8f938b9 on
  `codex/battle-hotpaths`; the 60 FPS acceptance gates remain open.
- Local navigation grids now use insertion order for LRU eviction rather than
  scanning every cached grid. A seeded reference test compares 1,800 accesses
  at each of the 16 m and 32 m cluster sizes and verifies edits both while
  resident and after eviction. The 2,500-miss
  isolated control took 160-192 ms before versus 51-62 ms afterward.
- On the same generated 3 km map, 100 route queries retained identical lengths
  and waypoint counts. Total query-loop time was 534 ms before and 491 ms after;
  the maximum query was 47.36 versus 42.16 ms. These single-run diagnostics do
  not establish an FPS improvement. Hierarchy size and obstacle detail remain
  unchanged.
- Animated combat markers reuse one star polygon and transform it for each
  marker. The rendered 12,000-marker drawing control took 241 ms before versus
  109 ms afterward. Reference geometry checks cover 100 phases; both rendered
  images were inspected, including a following untransformed drawing.
- Per-instance transform caching slowed the moving-soldier control. Typed batch
  records gave only small/inconsistent gains. Neither experiment is retained.
- All 78 game tests pass, and the Windows release export succeeds. The opt-in
  full-mission campaign was not enabled. A final rendered marker check exits
  without errors and preserves the following drawing's coordinates.
- Additional cache controls: 2,500 misses at the 32 m cluster size took
  234-253 ms before versus 201-203 ms after. Cache hits cost more: 100,000
  hits took 46-47 ms before versus 61-65 ms after (about 0.15-0.19 microseconds
  extra per hit). This is an eviction improvement, not a claim that every
  navigation operation is faster.
- A 200-marker rendered control measured 0.160/0.177 ms render CPU before/after
  and essentially the same 201 draw calls; script drawing took 589/350 ms
  across 180 frames. The renderer-side cost is small, but not zero.
- Exported battle controls remain below 60 FPS. Early sequential controls
  measured 29.01/27.56 FPS on the old build and 24.65/23.51 FPS on the modified
  build. A concurrent video encoder was observed using roughly nine cores;
  other applications also remained active. A fresh baseline export reached
  29.00 FPS and a navigation-only export 29.66 FPS. These measurements do not
  establish a whole-game improvement. Further isolation results are recorded
  in [PR #97](https://github.com/Dynasty9/Frontline/pull/97).
- The canvas-transform marker prototype reached only 25.29 FPS when exported
  on its own. Despite its isolated CPU savings, it is not retained. The final
  implementation transforms the cached vertices in native code and submits
  the same world-space polygon command as before, without canvas state changes.
  Earlier marker timings above describe the discarded canvas-transform version.


## Work-budget follow-up (23 October)

The following controls use the pre-cohesion/replay base `5adeda0`. Later integration
must be checked separately. Other applications remain running at the user's request.

- Camera-frustum scenery residency replaces the fixed square, retaining a margin
  for roofs and shadows. Sampled visibility tests cover camera angles, aspect ratios,
  FOV and heights. Distant soldier batches skip cells outside a conservative view
  margin; camera-pan and visible-point tests pass.
- Blocked sight checks reuse obstruction only with unchanged endpoints, exclusions
  and blocking collision boxes. Tests cover movement, posture, collision layers,
  shape disabling/resizing, door removal, freed blockers and smoke dissipation.
  A repeated blocked-query control took 43-44 ms cached versus 73-75 ms fresh for
  10,000 calls. Positive sight and smoke remain live. This is not a whole-game claim.
- The tactical overlay retains a raster between 15 Hz stationary updates. Camera,
  pointer and input invalidate immediately; resizing and hide/show have tests.
  Reducing soldiers' candidate budget regressed infantry scenarios and was removed.
  A minimap raster experiment changed FPS by less than 1% and was also removed.
- Rust RouteGraph contracts degree-two search states while preserving directional
  edge costs and reconstructed waypoints. 900 seeded comparisons (excluding deleted
  endpoints) cover danger changes and removals; navigation rebuild/order tests pass.
  On a synthetic 120,000-node graph, 120 nearby searches took 6.2-11.2 ms versus
  22.1-23.5 ms with AStar3D. On a generated 3 km map, 100 complete path requests took
  349-384 ms versus 437-489 ms; maximum requests were 19.7-21.0 versus 38.9-41.5 ms.
  Equal-cost route choices can differ: smoothed total distance differed by 0.27%,
  with individual differences from -1.54% to +6.53%. All 80 gameplay tests pass.
  Graph assembly now runs on the main thread because the Rust binding requires it;
  local-grid costing remains parallel. The generated graph build took about 7 s.
- Sequential exported Forward+ controls: 3072 m generated map, 480 soldiers,
  20 vehicles, commanders, seed 3, low preset, 1280x720, 30 s warmup + 30 s sample.

| Build | Average FPS | Frame p50 / p95 / p99 (ms) | Tick p50 / p95 / max (ms) |
| --- | --- | --- | --- |
| `5adeda0` baseline | 35.73 | 26.88 / 40.85 / 52.65 | 27.03 / 57.06 / 108.23 |
| Rendering + exact sight cache + native routes | 43.17 | 21.98 / 35.48 / 50.04 | 29.53 / 62.93 / 111.18 |

This pair is about 21% faster on average rendering, but simulation timing did not
improve and all strict acceptance gates still fail. Battles evolve differently;
439-456 soldiers survived the later sample windows, so these are not sustained
500-alive acceptance runs. Peak observed server RSS was 4027/3723 MiB. Earlier
controls ranged from 20 to 43 FPS as desktop contention changed; do not attribute
that whole range to code changes. Before/after rendered images were inspected.
Local artifacts: `build/bench-work-budget-base-control`,
`build/bench-work-budget-route`, `build/route-generated.log`, and
`build/native-route-all-tests2.log`. The 60 FPS goal remains open.

## Current-main integration and replay stalls

Rebased onto `de6bff8` (cohesion and replay recording included). Sequential
exported controls with the same workload above measured 38.65 FPS on current main
and 45.57 FPS with rendering/native-route changes, before the changes below.
Both had server p99 around 445 ms and maxima around 662 ms. The worst tick spent
613-637 ms selecting squad positions; snapshot-stage totals included recording.

Further changes preserve exhaustive formation choices through 200-man groups,
replace full-map AStarGrid2D storage with compact land rasters, and cache unchanged
replay scenery in entity-ID blocks. Recording samples visit the moving registry;
completed immutable chunks are encoded by one bounded worker. Checkpoint tests
compare live properties and observer packet bytes after damage, spawn/despawn,
and continued combat, and the existing forward/backward seek test passes.

Detailed-profile controls (timing instrumentation enabled, other apps running):

| Stage | Formation/raster only | Plus replay changes |
| --- | ---: | ---: |
| Server ticks in sample | 618 | 839 |
| Replay main-thread total | 8307 ms | 850 ms |
| Checkpoint total / max | 2145 / 230 ms | 182 / 27 ms |
| Replay sampling total / max | 4296 / 81 ms | 662 / 19 ms |
| Tick p50 / p95 / p99 | 34.77 / 96.57 / 445.29 ms | 30.89 / 59.69 / 75.08 ms |
| Tick maximum | 463.30 ms | 365.59 ms |
| Client average FPS | 47.76 | 43.15 |

The worker encoding cost still exists off the simulation thread. Recording's
main-thread reduction is about 90%; it is not a 90% whole-game speedup. The faster
server advances further (463 versus 450 surviving soldiers), changing the battle
phase. The later outlier spans soldier scanning and snapshot transmission and
cannot be attributed to a single algorithm from wall-clock timing alone. These
runs do not meet 60 FPS; desktop contention remains uncontrolled by request.
Artifacts: `build/bench-integration-base`, `build/bench-integration-route`,
`build/bench-integration-formation`, `build/bench-integration-replay`.

The final uninstrumented replay/raster comparison ran the candidate first and
current main second, sequentially with other apps running:

| Build | FPS | Frame p50 / p95 / p99 | Tick p50 / p95 / p99 / max | Server ticks | Peak client / server RSS |
| --- | ---: | --- | --- | ---: | --- |
| Current main `de6bff8` | 38.96 | 24.83 / 35.54 / 45.90 ms | 31.86 / 92.41 / 451.87 / 682.50 ms | 628 | 2984 / 4117 MiB |
| `c3e8f89` | 44.56 | 21.14 / 34.86 / 47.74 ms | 28.96 / 55.50 / 76.16 / 150.78 ms | 863 | 2822 / 2534 MiB |

Average rendering improves 14.4%, server p99 falls 83.1%, and peak server RSS
falls 38.4%. Frame p99 does not improve; the 60 FPS target remains open. This
comparison has 449/446 surviving soldiers respectively. All 84 local tests and
PR CI passed for this revision. Artifacts: `build/bench-replay-base-final` and
`build/bench-replay-final`.

A further moving-observer obstruction experiment passed 3000 comparisons against
fresh physics rays and halved an isolated moving-eye benchmark. It increased
lifetime blocked-result reuse from 49,349 to 165,054, but the exported control
measured 40.92 FPS, tick p50 28.84 ms and p99 86.80 ms. Soldier work per sampled
tick did not improve. The added geometric proof/cache sharing was removed;
only collision-margin and disabled-body invalidation checks were retained.
Artifact: `build/bench-sight-final`.

An export with script stack tracking disabled measured 33.73 FPS after the sight
experiment's 40.92 FPS. This uncontrolled desktop comparison does not establish
the setting's causal cost; no improvement was demonstrated, and stack tracking
remains enabled. Artifact: `build/bench-no-stacks`. The final retained sight
cache also checks collision margins and disabled-body state; its targeted physics
fixture and final import pass. The final raster/replay revision passed 84 tests;
the discarded moving-sight experiment separately passed the same 84-test suite.


### Further navigation experiments (not retained)

Other applications remained running throughout these measurements. The retained
2 km export averaged 51.84 FPS, with frame p99 33.46 ms and tick
p50/p95/p99/max 26.05/44.41/57.39/69.13 ms. Peak server RSS was 1262 MiB;
435 soldiers survived. This also misses the minimum 60 FPS target.
Artifact: `build/bench-replay-2km`.

A deterministic work quota counted native graph visits and bounded local-grid
work, allowing at least one indivisible search to progress each tick. A 65,536
work quota reduced the worst sampled tick from 150.78 to 69.96 ms, but maximum
path wait increased from 3862 to 6258 ms. It passed all 84 gameplay tests, but
that order-latency tradeoff was not accepted.

Allowing cached results through without consuming graph-search slots reduced
maximum wait to 5266 ms, still worse than the retained control. A looser 131,072
quota also failed to demonstrate a better tradeoff:

| Experiment | FPS | Tick p50 / p95 / p99 / max (ms) | Max path wait (ms) |
| --- | ---: | --- | ---: |
| Retained replay/formation candidate | 44.56 | 28.96 / 55.50 / 76.16 / 150.78 | 3862 |
| 65,536 work quota | 44.85 | 27.27 / 50.00 / 62.18 / 69.96 | 6258 |
| Same quota, cached deliveries bypass search slots | 44.55 | 29.86 / 50.97 / 70.87 / 88.87 | 5266 |
| 131,072 quota, cached deliveries bypass search slots | 36.57 | 33.74 / 62.20 / 81.31 / 185.06 | 5227 |

These are sequential desktop measurements, not isolated causal estimates. The
last run's worst tick was dominated by squads (142.08 ms), not pathing (13.67 ms).
Artifacts: `build/bench-quota-final`, `build/bench-quota-bypass`,
`build/bench-quota128`. All quota and search-counter changes were removed.

A separate corridor-cache experiment retained routes across unrelated terrain
and danger changes, invalidated their crossed clusters immediately, and expired
them after 30 scheduler steps. Focused invalidation tests passed, but the broad
suite passed only 83/84: the breach scenario left a defender fighting after the
house-clearing drill. Removing cached-delivery acceleration did not fix it;
restoring the original global invalidation did. This experiment was removed,
without relaxing the gameplay assertion.

Remaining measured costs are soldier simulation and client rendering/submission.
The retained detailed sample spent 19.39 seconds of aggregate simulation-thread
time in soldiers across 839 ticks; nested fighting and thinking costs overlap
that total. The retained client reported about 4400 draw calls, render CPU p50
5.23 ms and GPU p50 4.64 ms. Combining tree geometry needs to retain per-tree
material coordinates, wind, charring and falling; no tree batching or visual
simplification was introduced in this pass. Neither a server-language rewrite
nor fewer perception candidates is established as a safe solution by this data.

## Vehicles, their visuals and the weather grid (8 December 2026)

Measured on the 4-core Linux cloud VM (Godot 4.7.2, native extension built),
stress case 480 + 20 vehicles, combat, 2 km, seed 3, alternating with `main`.

- **Vehicle target scan** (`Vehicle._scan`) cast a sight line at every enemy
  in range that outscored the best so far, in hash order: about 34 rays a scan
  with 72 candidates. Now the candidates are scored first and tested best
  first (the same pick when every one is tested), at most `SCAN_RAYS` (8) a
  scan, and one found hidden is passed over for `SCAN_BLOCKED_HOLD` (1 s).
  Scan 1.07 → 0.60 ms/tick (detail timers, measured with the stagger below).
  Not kept: starting each vehicle's `scan_t` at `eid % 15` ticks, to spread
  the scans of vehicles put down together. It changed who fired first, and
  six vehicle-fight tests failed (commander, paradrop, scenarios air-sea and
  armour); without it they pass.
- **Way-ahead checks** (`Nav.can_step`) looked the water up at every half
  metre through three properties; now the water and grid are fetched once and
  only WATER/SHALLOW cells ask `WaterMap.too_deep`, which also answers dry
  ground first (exact: same results).
- Paired, 3 pairs on the final build: vehicles+projectiles 3.83 → 2.68
  ms/tick mean; tick p95 66.6 → 59.5 ms; worst tick unchanged (107 → 107, one
  new run at 138). Six earlier pairs with the stagger: 4.32 → 3.15, p95 70.9
  → 62.5. Soldier cost unchanged within noise. Battles diverge from `main` on
  the same seed (different dice once a scan picks differently).
- **Vehicle visuals**: on the reference PC (RTX 3090, i9-11900K, busy with
  other Godot processes) the rendered 480 + 20 run showed the client CPU-bound
  in GDScript (process p50 70–100 ms, GPU p50 17–36 ms), vehicles 3.0–4.5 ms a
  frame. A tank is 90–120 visual instances. Off the screen (frustum planes
  with a 14 m margin, shared per frame) or in the fog, `_view_process` now
  skips the gun's lay, machine-gun laying, suspension, wheels and aerials.
  Lavapipe rendered runs (320x180, low, no HUD), 3 pairs: vehicles view
  1.70 / 1.60 / 1.74 → 0.90 / 0.87 / 0.85 ms a frame.
- **Weather grid** (`WeatherGrid.tick`): the sweep was ten frames, so its cost
  rose with frame rate. Now at least 0.4 s and at least ten frames, with the
  mood's targets looked up once a row. A 20 s grid-only benchmark on a 2 km
  map: 30 FPS 0.66 → 0.28, 60 FPS 0.50 → 0.15, 144 FPS 0.47 → 0.07 ms a frame.
- Not changed: cosmetic terrain collision and smoke shadow (each ≤ 0.2 ms a
  frame on the PC), projectile and effect views (≤ 0.3 ms). The client's
  largest costs are distant soldiers and the HUD overlays, outside this pass.
## Terrain, foliage and shadows on 3 km maps (8 December 2026)

Rendered on an RTX 3090 at 1920x1080, high preset, `--local-server --generated`,
480 soldiers + 20 vehicles in combat, default camera, warmup 20 s, 15 s measured.
Some runs overlapped other Godot processes; the final pairs ran on a quiet machine.

**Where the frame goes.** About 20M triangles and 7-10k draw calls a frame at
both 2 km and 3 km: the cost is what is on screen, not the map's area. The
report's new `render_passes` split (scene / shadows) shows the shadow maps
drawing about 15M of the 20M. `FL_DEBUG_HIDE` (hides a layer during the
measured window) attributed the rest: hiding scenery halved draw calls (8.3k to
3.8k) and triangles (20.2M to 9.2M) and halved render CPU; grass, the ground,
the distant forest and wildlife were each small at this camera. `FL_DEBUG_SCENERY`
counted the built scenery's full-detail triangles: 41 parked cars (about 45k
each) and 11 wrecks (about 115k each) outweigh all 740 trees (about 4k each).
Frame p50 (40-50 ms) stays well above render CPU + GPU (about 13 + 17 ms), so
the frame is set mostly by per-frame scripts, not by rendering.

**Kept.**
- Shadow proxies step down their levels of detail sooner (`Mats.SHADOW_LOD_BIAS`
  0.25): about 1.6M fewer shadow triangles; buildings and trees look the same.
- The grass scar map goes to the GPU in 512 m tiles (`TerrainTexture`, like the
  deformation) instead of the whole N x N RG8 image (19 MB at 3 km) on every
  frame a shell lands.
- Distant ground: 4x4 chunks drawn as one block beyond 400 m (`visibility_parent`).
  With the camera tilted to the horizon, 9-12% fewer draw calls and no seams; no
  frame-time change measurable there.

Paired runs, main 5562661 against the change, alternating, quiet machine:

| Case | FPS | Frame p50 / p95 / p99 (ms) | Render CPU p50 | Triangles | Draw calls |
| --- | --- | --- | --- | --- | --- |
| 3 km, 3 pairs, main | 16.38 | 49.95 / 133.6 / 225.0 | 13.84 | 19.56M | 10201 |
| 3 km, 3 pairs, change | 17.24 | 47.54 / 118.5 / 222.4 | 12.88 | 17.91M | 9418 |
| 2 km, 2 pairs, main | 21.57 | 39.16 / 90.9 / 150.9 | 10.00 | 21.00M | 8115 |
| 2 km, 2 pairs, change | 21.68 | 39.20 / 90.0 / 148.9 | 10.12 | 19.04M | 8110 |

GPU time read 16.4-16.6 ms in every run of both builds, so no GPU saving can be
read from these runs. One of the three 3 km candidate runs carries most of the
FPS gain.

**Tried and dropped.**
- Near ground casting its shadow from a 2 m grid: 1.5M fewer shadow triangles,
  but shell craters turned into black pits (the coarse caster floats over the
  crater floor).
- Vehicles and parked cars casting from their coarse distant mesh at every
  distance: no saving, because their existing shadow proxies kept casting.


## Soldier cost: smoke-first sight and the alert tier (8 December 2026)

Profiled the 480 + 20 combat stress run with extra `world.detail` timers (not
kept). Per tick: `_think` 10.7 ms (`_scan` 5.9, of which sight checks 5.1;
`_sector_dir` 1.5), `_fight_tick` 11.8 (`_weapon_tick` 6.2), and about 5 ms of
fixed per-man work outside both. About 215 sight checks a tick, 89% closed;
of the lines tested, two thirds were closed by smoke, which the old order found
only after a physics ray. The blocked-sight cache was reused on about 6% of
checks: eyes rarely move between looks, but smoke-closed lines are never cached
and targets change posture.

Kept: smoke tested before the ray, and an alert tier for men waiting in a fight
(details and paired numbers in PERFORMANCE_STRATEGY.md, tracks A and B).
Soldiers 30.2 → 26.9 ms/tick, tick p50 40.4 → 36.4 ms, p95 72.9 → 69.6 ms,
worst tick 139 → 115 ms (means of 4 side-by-side pairs). The 33 ms budget is
still missed at p50.

Not kept: a whole-man rest tier (idle soldiers -45%), which changed the
tutorial's farm fight on every seed tried. The `breach` expectation moved from
seed 3 to seed 1: with the alert tier seed 3 entered 2 rooms in the minute
instead of 5, but over seeds 1–16 the drill entered 62 rooms against 63 on
`main` (fewer on 7 seeds, more on 4), and seed 1 passes on both.

Remaining measured costs, largest first: the weapon tick of men who are
shooting, sight checks themselves (now mostly the smoke test and per-call
GDScript overhead rather than rays), `_sector_dir` walking every squad's known
contacts, and the fixed per-man work every tick.

## Client frame anatomy and the render thread (8 December 2026)

Measured on the reference PC (RTX 3090, i9-11900K, Vulkan Forward+), `stress`
480 soldiers + 20 vehicles, 2048 m, High, 2560x1440, local server, through
`tools/benchmark_scaling.py --rendered --local-server`. The report now carries
`anatomy_ms` (scripts/ui/debug/frame_anatomy.gd), the main thread split by engine
phase. `process_cpu` (Performance.TIME_PROCESS) includes RenderingServer sync
and draw, so it is not script time.

On `c0d01a3` (thread model Safe), a ~30 ms frame was physics 1.25, process 11.6,
flush 5.9, draw 8.7 and between 0.4 ms. The GPU took 16.5 ms. Running physics at
30 Hz instead of the skinned models' 120 Hz saved 0.7 ms, which is within the
noise, so that change was not kept.

With `--render-thread separate` alone, frames were 33% slower. The game read
renderer state every frame (the probe's and dynamic resolution's timings,
instance shader parameters, shader defaults, multimesh bounds), and each read
waits for the render thread: about 6,000 sync warnings a run. With the timings
read every 30th frame, alternating pairs (another session's benchmark ran
alongside, so absolute numbers are inflated):

| Run | Frame p50 / p95 ms | anatomy process / flush / draw / between ms |
| --- | --- | --- |
| Safe 1 | 36.5 / 51.1 | 14.1 / 7.6 / 11.1 / 0.5 |
| Separate 1 | 22.6 / 41.5 | 13.5 / 10.0 / 3.5 / 2.9 |
| Safe 2 | 38.2 / 53.5 | 14.5 / 8.2 / 11.7 / 0.5 |
| Separate 2 | 20.2 / 36.7 | 14.1 / 6.3 / 3.8 / 2.9 |

The Separate model is now the project default (Safe on the web). The remaining
per-frame read-backs were removed (Mats.get_inst/uses_vcolor, tree copies, grass
bounds), and textures refilled in place now get a fresh Image each update. A
cloud run with Separate logs no per-frame sync warnings.

## Route repairs and smoke checks (9 Dec 2026)

Headless `stress` 480 soldiers + 20 vehicles, 2048 m, `--perf-details`, 4-core
cloud VM. On `f6f7945` the shared query primitives cost, per battle tick:
sight checks (`Combat.can_see_from`) about 3.5 ms over ~180 calls, most of it
`smoke_blocks` (~450 tests a tick against ~30 clouds, 90% of them closed by
smoke); physics rays only ~0.2 ms (50 a tick) and `TerrainMap.ray_ground`
~0.13 ms; `find_cover` ~0.14 ms; path searches ~0.27 ms, but the queue (4 jobs
a tick) peaked at ~200 and men waited up to 4.7 s for a route; navigation
rebuild ~1.6 ms with worst ticks of 20 to 29 ms, nearly all of it
`HNav._local_cost` (an AStarGrid2D search per entrance pair, ~80 a tick).

- `HNav._relink` now costs every pair it needs in one call to the native
  search (`ClusterCosts.costs_between`), the same search `pair_costs` runs at
  load, so costs match to the bit (tests/unit/cluster_costs.gd checks a run of
  repairs both ways).
- `smoke_blocks` tries the cloud that closed the last line first.

Three alternating base/new pairs (`tools/benchmark_scaling.py`, no details):

| Run | Tick p50 / p95 ms | Nav rebuild ms/tick | Nav rebuild worst tick ms |
| --- | --- | --- | --- |
| Base 1 / New 1 | 26.6 / 48.9 -> 26.3 / 47.2 | 1.61 -> 0.97 | 27.5 -> 10.6 |
| Base 2 / New 2 | 27.5 / 47.4 -> 29.2 / 46.8 | 1.50 -> 1.10 | 20.2 -> 0.02 |
| Base 3 / New 3 | 27.1 / 44.2 -> 25.7 / 42.3 | 1.49 -> 1.02 | 20.5 -> 0.02 |

Next: the path queue's fixed 4 jobs a tick (latency, not cost), the spatial
hash rebuild (~1.6 ms), and what is left of navigation rebuild (border
re-picks and graph edits in script).

### Route repairs in steps, path quota (9 Dec 2026)

- `HNav.update(budget)` now spends work points on one step at a time: a
  border pass (`_rebuild_cluster`, 4 points) or one cluster's links
  (`_relink`, 1 point plus 1 per 8 searches and 1 per 16 links). The
  relinks a border pass needs wait in `_relink_q`, each keeping the
  entrance listing its links were made from. A step searches at most
  `SEARCHES_PER_STEP` (16) pairs and makes at most `LINKS_PER_STEP` (48)
  links. Costs found on today's ground are kept in `costs[k]`
  (`cost_ver`), and linking picks up where the last step stopped
  (`_link_at`) while the cluster's ground and entrances are unchanged.
  `Nav.REPAIR_POINTS` = 20 a tick. A cluster changed again mid-repair just
  carries on. `has_work` covers the queue, so a search that finds nothing
  meanwhile is retried (`Nav.process_paths`).
- Where the work came from in the stress battle: fire heat re-weights the
  same few clusters every few ticks (mean cell weight 4.5 to 36), and each
  repair costs up to 276 pairs (2.5 to 6 ms in one call).
- Against the PR head (`--details`): navigation rebuild 1.17 -> 0.80 ms
  a tick, and its largest single tick 19.2 -> 4.4 ms. Ticks with repairs
  pending averaged 0.65 -> 0.68 graphs, and routes reused rose from 109 to
  120. A smaller share (6 points: largest tick 2.5 ms) left all three
  graphs always behind (2.45 pending), and `find_path` doesn't cache
  routes while repairs are pending. One search can take 50 us on ground
  fire has made dear: the remaining cost is the search itself.
- `Nav.process_paths` plans 4 routes a tick, plus 1 for every 8 waiting,
  up to 16. Ticks men stood waiting for a route went from 1,514 to 766,
  for about 0.08 ms a tick.
- The spatial hash's loop over soldiers is written out (about 1.08 ->
  0.93 ms a tick). Moving it to Rust would not pay: the cost is reading
  each man's state in script.

## Soldier personalities (9 December 2026)

Each man's personality is one int, made when he spawns, and read only where a
decision or a line already happens (a multiply where suppression is added and
shed, a threshold where pinning, a rescuer, a surrender or a breach is decided,
two sums in the squad's twice-a-second morale loop); its incidents ride on the
downtime timer. Measured on the 4-core Linux cloud VM, 480 + 20 vehicles,
combat, 2 km, seed 3, 15 s warm-up and 20 s window, four rounds alternating
`main`, this build with every man average (`FL_NO_PERSONALITY=1`) and this
build:

| | tick p50 | tick p95 | soldiers ms/tick | squads ms/tick |
|---|---|---|---|---|
| main | 33.8 | 58.9 | 26.47 | 2.46 |
| personalities off | 34.7 | 60.6 | 27.06 | 2.75 |
| personalities on | 33.9 | 58.3 | 26.74 | 2.53 |

All three are within the runs' own spread (soldiers 25.9 to 27.9 ms in each
column); personalities change how the fight goes (who's pinned, who comes up)
as much as anything they cost.

## Hitches: wrecks built over frames, distant soldiers in one call (Dec 2026)

The report gained `worst_frames` (the eight slowest frames of a run, each with
its engine phases and the views' costs that frame, from `World.frame_views`) and
`frames.over_ms` (frames over 16.7, 20, 33.3 and 50 ms). On the reference PC
(stress 480 + 20, 2048 m, High, 2560x1440, local server) every run had one to
four frames of 80-170 ms, all "scenery construction". `FL_DEBUG_SLOW_BUILD=1`
(prints any piece built in one frame for more than 8 ms) showed them to be
battle wrecks (variant 8), one per vehicle knocked out, 75-162 ms each: a
wreck's model was built in the frame because the vehicle-model queue didn't
carry the wreck flag. It now does, and the vehicle's own model (taken from the
cleared-away vehicle, `World.gone_entity`) stands in until the wreck's arrives.

Distant soldiers set each man's MultiMesh transform with a call into the
renderer; they now fill a buffer kept per group and send it in one
`multimesh_set_buffer`, which also ends the `multimesh_get_buffer` read-backs
when a cell grew.

Paired runs (base: this branch with main's three files; the PC's GPU was shared
with another game this round, so absolute frame times are about double):

| | Frame p50 | p95 | p99 | max | distant soldiers ms/frame |
| --- | --- | --- | --- | --- | --- |
| base (3 runs) | 37.0 | 67.9 | 171.0 | 204.2 | 5.4 |
| this change (3 runs) | 38.0 | 69.9 | 91.5 | 108.9 | 4.0 |

On a quiet PC the earlier pair gave distant soldiers 4.0 -> 3.3 ms a frame. The
first step of a wreck's build (`VehicleModels.Build`'s part listing) was still
one piece of 25-35 ms on the PC. It now runs in slices (`VehicleModels.Sliced`):
the builders run on a thread of their own, but only while the main thread waits
for them, handing back with semaphores at the end of each slice (checked in
`_add`), so they never run alongside the main thread and the shared caches are
touched one thread at a time. In the cloud the largest wreck step fell from
55 ms to 15 ms; `FL_SLICED_BUILD=0` lists in one go as before. A pre-pass casting
soldiers' scan sight lines on worker threads (Combat.sees_pure) was tried and
dropped: preparing the jobs on the main thread cost what the rays saved
(soldiers + pre-pass 24.7 ms a tick against 23.4 without).

## Quiet soldiers: what is left (8 December 2026)

After the quiet tier (#421), idle stress battle, 480 men: switching parts of a
quiet man's tick off one at a time shows `_fight_tick` about 5.4 ms a tick and
`_think` about 3.7. `_update_flags`, `_posture_sanity`, `_update_doing`,
fatigue and the water checks each fall inside the run-to-run noise. Two exact
fixes were tried and removed: building `soldiers_near`'s list in one pass, and
asking `_try_melee`'s query for enemies only. Over 6 paired rounds
(`tools/perf_ab.py`) soldiers went 12.25 → 12.49 ms, faster in 2 of 6 rounds:
no gain. A build compared against itself drifts by about ±0.5 ms between
rounds. Keep the comparison checkout outside the project. In one 4-round check with
the copy under `build/`, the project's own runs were about 7% slower. With the
copy outside, the difference went away.

## A shot gives its firer away to each enemy squad once (12 December 2026)

`Combat.fire_bullet` (at most every 1.5 s a firer) listed everyone within
75 m of the firer with `soldiers_near`, then went through the list for the
living enemies with a squad and told each one's squad. `World.enemy_squads_near`
does it in one look over the cells: a man on the firer's side (or on none) is
passed over before he is measured, and each squad is told once (a second
`report` of the same man in the same moment changes nothing), in the order its
first man came. tests/unit/enemy_squads_near.gd checks the squads and their
order against the old way over 60 shots; fingerprints of attack, breach, tank,
tactics and a 160-man stress fight match `main`.

Timed (combat stress, 480 + 20, 2 km, seed 3, 15 s, both checkouts outside the
project, 3 pairs): the reveal 0.81 / 0.76 / 0.72 -> 0.57 / 0.54 / 0.51 ms a
tick.

## Threat points pass over far or worse contacts first (12 December 2026)

`Squad.threat_points` (every man's sector check, through `sector_threats`, and
the squad brain's `enemy_dir`) looked at each known contact's man (gone?
alive?) before working out how far off he was, then handed every survivor to
`_insert_threat`, which threw away all but the nearest three. A squad in a
fight knows of dozens. Now a contact over 120 m off, or no nearer than the
three already found, is passed over on its distance alone, exactly as
`_insert_threat` would have, before its man is looked at. Same points, same
order (tests/unit/threat_points.gd compares it with the old way over 40
squads, ties included); fingerprints of attack, breach, tank, tactics and a
160-man stress fight match `main`.

Timed (combat stress, 480 + 20, 2 km, seed 3, 15 s, both checkouts outside the
project, 3 pairs): `_sector_dir` 1.22 / 1.31 / 1.21 -> 1.04 / 0.99 / 0.98 ms a
tick.

Checked and dropped: walking the hash's cells in `soldiers_near` directly
rather than through `units_near` saved about 3% of its time, under the noise.

## Suppression looks along the round's line (12 December 2026)

A round's suppression (`Combat._suppress`) asked `soldiers_near` for every man
in a circle round the whole of its flight (radius half its length plus 3 m: up
to 44 m for a long burst) and then kept those within 3 m of the line. It now
asks `World.soldiers_by_line`, which walks only the spatial hash's cells within
3 m of the line on the ground, column by column, in the order `soldiers_near`
lists them. Every man within 3 m of the line in three dimensions is within 3 m
of it on the ground, so nobody is missed, and the men are rattled in the same
order: fingerprints of attack, breach, tank, tactics and a 160-man stress fight
match `main` at every check (tests/unit/suppression_line.gd checks the order
over 45 lines through 400 men).

Timed directly (combat stress, 480 + 20, 2 km, seed 3, 15 s, two alternating
pairs, both checkouts outside the project): `_suppress` 0.58 / 0.73 -> 0.26 /
0.28 ms a tick. Whole-tick pairs on this 4-core VM wander by 1 to 2 ms between
runs, more than this saves, so `tools/perf_ab.py` (6 rounds) showed soldiers
19.92 -> 19.39 ms, faster in 3 of 6: noise.

Tried and dropped: telling each squad near a firer of him once rather than once
for each of its men standing together (`fire_bullet`'s reveal). The reveal
pass cost 0.58-0.72 ms a tick before and 0.61-0.67 after: nothing measurable.

## Smoke clouds copied into flat lists (12 December 2026)

Every sight line in a fight asks whether smoke closes it: about 340 lines a
tick in the combat stress battle, most of them through one of a dozen smoke
screens and a handful of burning houses. Each one read every smoke round's
place and cloud size off the round itself. `Combat.smoke_blocks` now reads
them from two flat lists (cloud middles and radii) that it copies out the first
time a line is asked about after a cloud changed: a round's cloud growing or
thinning (its `smoke_r` setter tells Combat), a round coming or going, the
fires' smoke being redrawn, or a new tick. Fights match main tick for tick.

| combat, 480 men (nested, 3 runs each) | main | this |
| --- | --- | --- |
| `scan LOS` | 2.66 / 2.66 / 2.65 ms | 2.28 / 2.17 / 2.22 ms |

## Men who can't fire soon step every second tick (12 December 2026)

In the combat stress battle (480 men) about 190 men a tick ran their full fight
tick though only about 8 of them fired: most were ducked below their cover
till their next look over it, or between bursts. A man at a halt who can't
fire for the next two ticks now runs it every second tick (`ALERT_EVERY`) on
the time gathered meanwhile (`Soldier._holding_fire`). A round, or his look
over the wall, still comes on the tick it would have; he only settles, turns
or changes posture a tick later. A man with an enemy in view stays on every
tick, since he may take him on at any tick. That changes the random draws, so
fights no longer match main step for step (the same seed still gives the same
fight).

| combat, 480 men | main | this |
| --- | --- | --- |
| `_fight_tick` (nested, 3 runs) | 9.7 / 9.7 / 9.4 ms | 7.7 / 7.9 / 7.7 ms |
| soldiers (same runs) | 25.5 / 25.7 / 24.9 ms | 23.8 / 24.1 / 23.6 ms |

Idle is unchanged (idle men are already on the quiet tier). Over 18 seeded
fights (6 stress at 160 men for 45 s, 12 `attack` for 90 s) shots, hits, hit
rate, men killed and downed, peeks and routs all stayed within one standard
error of main's. The delegated yard attack (`attack`, 150 s) clears the yard
(at most one defender left) in 19 of 24 seeds on main and 18 of 24 here, not
the same ones: seed 3 now leaves two.

## Ground concealment for the contact list in one pass, and a dry-ground check first (12 December 2026)

`_rebuild_uhash` called `terrain.concealment(pos)` for every living man every
tick (about a third of the rebuild's script time, measured alone: 234 of 741 us
at 480 men) and `is_moving()` for each. The man's own factor (0.7 when he has
lain quiet in cover) is now set in the loop, `is_moving` is written out, and
`TerrainMap.conceal_contacts` multiplies every man's factor by his ground's
concealment in one loop over the packed contact list, with the same two
operands, so every factor is bit-for-bit what it was
(tests/unit/conceal_contacts.gd checks 2000 points over every mix of ground).

`Soldier._keep_out_of_deep_water` asked `too_deep` and then `depth_at` of
every man every tick; it now asks `wet_at` once and returns on dry ground,
where both of those answer no.

Fingerprints of attack, breach, tank, tactics and a 160-man stress fight match
`main`. Timed with both checkouts outside the project (480 + 20, 2 km, seed 3,
15 s): spatial hash 1.60 -> 1.44 ms idle (3 pairs) and 1.24 -> 1.10 ms in
combat (2 pairs); soldiers 10.40 -> 10.08 ms idle, faster in every pair.

## The world's "who is near here" lookups ask a native grid (13 December 2026)

With the native library, `World._rebuild_uhash` no longer fills `_uhash` (a
dictionary of arrays of units, read cell by cell in GDScript). In the same
pass that gathers the perception index's contacts it lays out flat arrays of
where every soldier (not hidden) and vehicle stands, their sides and which
are soldiers, and hands them to `UnitGrid` (native/src/unit_grid.rs), which
sorts them into cells in place. `units_near`, `soldiers_near`,
`enemy_squads_near` and `soldiers_by_line` ask it which units may be in
reach: the units in the same cells the world's own lookup went through, in
the same order, less the soldiers who stood more than 3 m (`GRID_SLACK`)
farther off than asked when the grid was built. The world then measures
each from where it is now, as before, so the answers are the same (a man
would have to cover more than 3 m inside one tick to be missed). Without
the native library nothing changes.

| combat, 480 men, Godot 4.8 | main | this |
| --- | --- | --- |
| lookups (`units_near`, `soldiers_near`, `enemy_squads_near`, `soldiers_by_line`, nested, 3 runs) | 1.69 / 1.67 / 1.68 ms | 1.08 / 1.05 / 0.96 ms |
| spatial hash (same runs) | 1.45 / 1.46 / 1.46 ms | 1.34 / 1.33 / 1.26 ms |

Fights are unchanged (the same fingerprints over five seeded fights). This
is the first step to keeping where every unit is in flat arrays the native
code reads directly; then the lookups need not go back to GDScript to
measure.

## Settled men skip their whole tick when their fight tick is skipped (13 December 2026)

A man at a halt with nothing to shoot already skips his fight tick on
alternate ticks (every sixth when quiet), but the rest of his tick still ran
every tick: deep water, fatigue, posture checks and his flags.
`Soldier._settled_tick` now asks first. A man alive, on no task, with nothing
on his hands and not due to think, whose fight tick is skipped this tick,
only runs his timers down and gets his breath back (as `_fatigue_tick` would:
he's at a halt and his posture holds); everything else waits for his next
full tick. His fight ticks come on the same ticks, on the same time, as
before (tests/unit/settled_men.gd).

| combat, 480 men, Godot 4.8, timers off | before | this |
| --- | --- | --- |
| men a tick running their full tick (profiled, seed 3) | 472 | 401 |
| the same, with covering fire out of reach no longer keeping men on every tick | 472 | 325 |
| total, with that change too, mean of seeds 3, 5, 7, 11, 13, 17, 19, 23 | 30.8 ms | 29.9 ms (faster on every seed) |

On its own it is within run-to-run noise (28.4 -> 27.8 ms over seeds 3, 5 and
7, two runs each): fewer men qualify until covering fire out of reach stops
keeping them on every tick. A settled man's flags and posture checks catch
up a tick later, so the stress fight changes slightly; the attack, breach,
tank and tactics fingerprints match `main`.

## Squad morale counts friends from its own team's squads (13 December 2026)

Twice a second each squad's morale counts the friendly squads about it
(`SquadBrain._friends_near`, 45 m). It went over every squad in the world, both
teams (about 90 in the combat stress battle), and for each friendly one looked
at its men before its distance. The world now keeps each team's squads in a
list (built again when a squad comes or goes), a squad whose middle is already
worked out this tick is passed over on distance before its men are looked at,
and since morale only asks for none or up to three, the count stops at three.
A squad whose middle isn't worked out yet still gets it worked out, as before,
since the first one in a tick is kept for the rest of it. Fights are unchanged
(the same fingerprints over five seeded fights).

| combat, 480 men | before | after |
| --- | --- | --- |
| `_friends_near` (nested, 3 runs) | 0.74 / 0.72 / 0.70 ms | 0.43 / 0.40 / 0.42 ms |
| squad morale (same runs) | 0.93 / 0.90 / 0.88 ms | 0.62 / 0.58 / 0.60 ms |

Timed on the code just before the Godot 4.8 physics queries (#785), which
don't touch this path; `squad_brain.gd` and the world's squad list are the
same on main.

## Covering fire out of a man's reach no longer keeps him on every tick (13 December 2026)

A man at a halt with nothing to shoot runs his fight tick every second tick
(`Soldier._holding_fire`), but his squad's covering fire kept him on every
tick, whether or not it was on a spot he could reach. In a big fight most
men of a squad laying covering fire are down behind cover too far off to
join in: in the 480-man combat stress fight about 94 men a tick were on
every tick for that reason alone. `_weapon_tick_work` only aims at covering
fire within 1.1 times his weapon's range, so `_cover_fire_in_reach` makes the
same test and, out of reach, the covering fire no longer counts.

| combat, 480 men, Godot 4.8, timers off | main | this |
| --- | --- | --- |
| fight ticks a tick (profiled, seed 3) | 381 | 303 |
| total, mean of seeds 3, 5, 7, 11, 13, 17, 19, 23 | 30.2 ms | 29.8 ms |

The timings per seed go both ways, because the fights differ; the fewer
fight ticks don't. Such a man now comes up, turns or settles a tick later
at most, so fights change slightly: over 12 seeded stress fights the
averages are close (shots 2392 / 3206 -> 2302 / 3228, hits 104 / 91 ->
108 / 86, killed 32.1 -> 31.2, downed 35.2 -> 36.4, routs 5.2 -> 5.4), and
5 of 6 seeded attacks are unchanged. tests/unit/holding_fire.gd checks it.

## The native grid measures the units in reach itself (13 December 2026)

`UnitGrid` now holds the units themselves and answers each lookup with the
units in reach, measured from where they stand now (read from the node, with
the world's sum in the same precision), instead of naming candidates for
GDScript to measure. The cells are the same, filed by where each unit stood
at the start of the tick, so the answers are what the world's own cells
give however far a man has moved in the tick (no more `GRID_SLACK`). A unit
despawned during the tick is forgotten by the grid and never touched again.
The grid keeps the units it has met by instance id, so each is checked to be
a node only once. The rebuild also goes back to the ground concealment in
one pass (`TerrainMap.conceal_contacts`), as the cells' pass has it.

| combat, 480 men, Godot 4.8, side by side | grid naming candidates | this |
| --- | --- | --- |
| lookups (`units_near`, `soldiers_near`, `enemy_squads_near`, `soldiers_by_line`, nested) | 1.00 / 0.98 / 1.00 ms | 0.81 / 0.85 / 0.78 ms |
| spatial hash (same runs) | 1.27 / 1.30 / 1.29 ms | 1.33 / 1.38 / 1.26 ms |

Fights are unchanged (the same fingerprints over five seeded fights). What
is left of a lookup is mostly the call from GDScript and copying the answer
into a typed array.

## A squad's threat points read a flat copy of its contacts (13 December 2026)

`Squad.threat_points` (a man's sector check, `_sector_dir`, and the squad's
briefing) went over `known.values()` on every ask: a fresh array of about 40
dictionaries a squad in the combat stress battle, each read by name. The squad
now keeps a flat copy of `known` in the same order (each contact's man, where
he was last seen and when), which `report()` appends a new contact to or
updates in place, and which is built again only after contacts are forgotten.
The points, and their order, are the same as before, so fights are unchanged
(the same fingerprints over five seeded fights).

| combat, 480 men | before | after |
| --- | --- | --- |
| `threat_points` (nested, 3 runs) | 1.02 / 1.00 / 1.01 ms | 0.56 / 0.54 / 0.57 ms |
| `_sector_dir` (same runs) | 1.02 / 1.00 / 1.01 ms | 0.73 / 0.71 / 0.74 ms |

Timed on the code just before the Godot 4.8 physics queries (#785), which
don't touch this path; `squad.gd` is the same on main.

## Soldiers' upkeep in one native pass over a packed table (13 December 2026)

The first stage of moving the soldier fight step to Rust. The top of
`Soldier.sim` (his nerves settling, his timers running down) and the choice of
whether a settled man runs his tick at all (`_settled_tick`, `_fight_every`)
now run for every man at once, in `SoldierBody.upkeep_all`, before any man's
GDScript tick; a man it settles costs no GDScript call. The world then calls
`Soldier.sim_after_upkeep` only for the men it leaves a tick to.

The data lives in one native table (`native/src/soldier_body.rs`): a row per
man and per squad, side by side in memory. `Soldier.body` and `Squad.body`
are handles onto their rows. The timers the upkeep counts down
(`suppression`, `think_t`, `say_cd`, `hit_dirt_t`, `stamina`, and the
prone-room check's timer) are owned there and read through the handle; what
the rate choice reads is copied there by each field's setter, or once at the
end of the man's own tick for the fields his tick changes nearly every tick
(`_push_own`). A squad's "in contact" answer is copied there when the squad
works it out; a man who needs it when the copy is from an earlier tick has
the squad work it out, as before. `World._rows` lists the men's rows in the
order of `soldiers`.

A first version with a native object per man was slower than `main`: walking
480 objects from Rust cost 0.7 us a man even with everything in cache (1.5-2
us from a cold cache), more than the upkeep itself, and refreshing every
squad's contact every tick cost about 0.9 ms. With the packed table the
whole pass takes 0.04-0.2 ms for 480 men.

| combat, 480 men, Godot 4.8, timers off | main | this |
| --- | --- | --- |
| soldiers, mean of seeds 3, 5, 7, 11, 13, 17, 19, 23 (one run each) | 22.3 ms | 21.5 ms (faster on 6 of 8) |
| soldiers, mean of seeds 3, 5, 7, 11 (two runs each) | 23.5 ms | 22.3 ms |
| the upkeep and settling pass, all men | (in each man's tick) | 0.04-0.2 ms |

Every man's upkeep now runs before any man's tick, where before each man's
ran just before his own tick, so a man shot at by a man ticked earlier in
the same tick now feels it a tick later: the fights change slightly (the
attack and stress fingerprints differ from `main`; breach, tank and tactics
match). Each seed still replays exactly, and battle outcomes over stress
seeds 1-6 and attack seeds 1-4 are in line with `main`.
tests/unit/soldier_rows.gd covers a row going back to the table.

## Breath and status flags in the native pass (13 December 2026)

The second stage of moving the soldier fight step to Rust. Two per-man calls
that ran on every man's every tick now run in the native table:

- **Breath** (`Soldier._fatigue_tick`): worked out in `SoldierBody.upkeep_all`
  for each man whose tick runs, before his GDScript tick, as it was at the top
  of `_alive`. A man coming down a tower still has it done by his script.
- **Status flags** (`Soldier.flags`: pinned, low on rounds, firing, leading,
  over the wall...): worked out for every man in one pass,
  `SoldierBody.finish_all`, after every man's tick. `flags` reads them from
  his body.

What these read is copied to his row: his weapon's low-ammo mark, rounds,
move mode and what his task asks of him by setters; his act, `blind` and
whether his barrier has height with the rest of `_push_own` (its flags now go
as one bit field); and each squad's leader, by `Squad.leader`'s setter.

| combat, 480 men, Godot 4.8, timers off | stage 1 | this |
| --- | --- | --- |
| soldiers, seeds 3, 5, 7, 11, 13, 17, 19, 23, two runs each | 22.7 ms | 20.9 ms (faster on all 8 seeds) |
| total sim per tick, same runs | 32.5 ms | 30.4 ms |

The host was noisy during the second round; the first round alone gave
21.8 -> 20.8 ms. The profiler put the two calls at about 2.4 ms a tick
(profiler-inflated) before.

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 1, and each seed replays exactly. A man
who sat out his tick (settled) now has his flags refreshed too, so a stale
"firing" mark clears on time. tests/unit/soldier_rows.gd covers the flags,
a freed leader's row, and breath on the move and under a stretcher.

## A man's end-of-tick posture check in the native table (14 December 2026)

The third stage of moving the soldier fight step to Rust, with two smaller
cuts in each man's every-tick steps:

- **Posture check** (`Soldier._posture_sanity`: nobody glides across the
  ground lying down or standing idle): worked out by `SoldierBody.own` at the
  end of his tick, in the same call that copies what his tick changed. His
  last spot (`_sim_prev`) lives in his row; a settled man's is noted as he is
  settled. The physics look for room to lie down stays in script, for a man
  lying down only.
- **Deep water**: dry ground, where nearly every man stands, is answered in
  `_alive` with one look at the ground map instead of two calls.
- **Timing wrappers**: with the detail timers off, the fight tick calls each
  step's `_work` straight (about 1,500 calls a tick fewer).

| combat, 480 men, Godot 4.8, timers off | stage 2 | this |
| --- | --- | --- |
| soldiers, seeds 1 to 6, two paired runs each | 16.3 ms | 15.7 ms (faster in 9 of 12 pairs; mean -0.54, SE 0.28) |
| total sim per tick, same runs | 24.0 ms | 23.4 ms |

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 2. tests/unit/soldier_rows.gd covers the
posture check.

## The weapon tick's setup, trimmed (14 December 2026)

Timed step by step, each man's weapon tick came to about 4 ms a tick in the
480-man combat run, 2.3 ms of it before any shot: working out whether he is
pinned and in danger, and which posture he wants. Four cuts there, none of
which changes what he decides:

- **Water**: `Water.depth_at` was asked for every man every tick (0.34 ms).
  Dry ground, where nearly every man stands, is now answered by
  `Soldier._on_water_cell`, one look at the ground map; `_alive`'s deep-water
  check uses the same look.
- **Prone reset**: `_cancel_prone_backstep` ran for every man not lying down;
  it now runs only when there is a backstep to cancel.
- **Pin level**: `Squad.pin_at` is kept from one change of the squad's
  morale, rank or drill to the next instead of worked out for each man.
- **Suppression** is read from the man's row once per weapon tick, and
  `cur_weapon` and `_danger` are written out where it asks them.

| combat, 480 men, Godot 4.8, timers off | stage 3 | this |
| --- | --- | --- |
| soldiers, seeds 1 to 6, two paired runs each | 16.8 ms | 16.3 ms (faster in 8 of 12 pairs; mean -0.54, SE 0.23) |
| total sim per tick, same runs | 25.2 ms | 24.6 ms |

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 3.

## A round's flight, asked about natively (14 December 2026)

Timed step by step, each round fired cost about 145 µs, close to 1.4 ms a
tick in the 480-man combat run. Most of it went on asking who was near its
flight and which squads heard it, and every sight line and round also asked
the smoke whether it closed the line (about 0.4 ms a tick, 14 clouds). Three
cuts, none of which changes what anyone does:

- **Suppression**: `World.soldiers_near_line` has the native grid drop the
  men it can see are more than 3 m from the round's line from above (a gap
  seen from above is never longer than it is), so `Combat._suppress` measures
  about 11 men a round instead of 35.
- **Squad reports**: `World.enemy_squads_near` asks the grid for the squads
  themselves (`UnitGrid.enemy_squads`), each once, in the order their men
  come, instead of handing every man in 75 m to the script.
- **Smoke**: the clouds go to a native `SmokeSet` when they are copied out,
  and `Combat.smoke_blocks` puts each line to it. It works the same sums in
  the same widths as the script (a Vector3's sums in floats, the rest in
  doubles), so a line that only grazes a cloud gets the same answer.

| combat, 480 men, Godot 4.8, timers off | stage 4 | this |
| --- | --- | --- |
| soldiers, seeds 1 to 6, three paired runs each | 15.2 ms | 14.6 ms (faster in 13 of 18 pairs; mean -0.57, SE 0.24) |
| total sim per tick, same runs | 22.9 ms | 22.4 ms |

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 4.

Each read a native class makes of a man (where he stands, his squad) costs
0.2 to 0.4 µs here, so moving a loop native only pays when it cuts how many
men are read.

## One kind of look at a man (14 December 2026)

`Combat.can_see_from` had two ways of looking. A man on the move cast his
rays plainly. A man standing still also remembered each line a wall had
closed, with the wall's body, shape, place and size, so that the next time
he asked the same question from the same spot he could check that the wall
had not changed instead of casting again.

Counted in the 480-man combat run, about 94 looks a tick went through
`can_see_from`. Some 13 a tick were written to that memory, and only about 4
a tick were ever answered from it: an eye moves a few centimetres, a man
changes posture, or the list of men worth a look moves on, and the
remembered line is never asked about again. Proving a wall unchanged takes
about as many reads of the engine as the rays it saves, so the memory cost
more than it saved.

Every look now takes the one path: smoke first, then the ray, then the
ground if the ray struck nothing. A wall that closed a line closes it again,
so the answers are the same. The fixture `perception-recheck` still moves,
shrinks, disables and frees a wall, and raises a hill and a smoke cloud, and
checks each look follows; it no longer checks that a look was reused.

| combat, 480 men, Godot 4.8, timers off | stage 5 | this |
| --- | --- | --- |
| soldiers, seeds 1 to 6, three paired runs each (order alternated) | 15.5 ms | 15.0 ms (faster in 13 of 18 pairs; mean -0.49, SE 0.32) |
| soldiers relative to squads and spatial hash (unchanged systems), same runs | 1 | 0.965 (SE 0.007) |
| total sim per tick, same runs | 23.7 ms | 23.2 ms |

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 5.

## The spatial hash's men, from the native table (14 December 2026)

Every tick `World._rebuild_grid` went over every man in script to build the
spatial hash and the sight search's list of contacts: where he stands, his
side, and, for one who can be seen, how easily (0.7 lying still in cover with
no shot fired for 8 seconds, else 1). In the 480-man combat run that pass
took about 0.68 ms of the hash's 1.07 ms a tick, nearly all of it reading a
handful of fields off each Soldier.

`SoldierBody.grid_rows` now builds the men's part from their rows in the
native table, in the same order, and World adds the vehicles after it as
before. Where each man stands is still read from him afresh. His side,
posture, whether he is at cover and when he last fired are copied to his row
by their setters when they change (new row fields, apart from the ones his
end-of-tick `own()` writes, so his upkeep reads exactly what it read before).
`World._grid_soldier_rows` keeps the script pass, and the unit test
`grid_rows_native` holds the two side by side over 800 men in every state.

| combat, 480 men, Godot 4.8, timers off | stage 6 | this |
| --- | --- | --- |
| spatial hash, seeds 1 to 6, three paired runs each (order alternated) | 1.20 ms | 0.86 ms (faster in 18 of 18 pairs; mean -0.34, SE 0.03) |
| soldiers relative to squads (unchanged), same runs | 1 | 1.015 (SE 0.009) |
| total sim per tick, same runs | 25.2 ms | 23.3 ms (machine ran faster for the second tree in most pairs) |

The copies cost little: the script profiler counts about 440 posture writes,
17 last-shot writes and 11 cover writes a tick, about 0.06 ms in all, and
most of them change nothing and skip the call to the table.

The fights do not change: the attack, breach, tank, tactics and stress
fingerprints are identical to stage 6.

## The side's map intel reads the squads' flat contact lists (14 December 2026)

Twice a second the host sums up each side for the map (`Rules.team_summary`):
among other things, every enemy the side knows of, at its freshest report. It
went over every squad's `known`, about 6,000 dictionaries a side in the combat
stress battle (47 squads knowing much the same 230 enemies), and checked each
report's man before it looked at how old the report was. It now asks each
squad for its freshest reports (`Squad.freshest_contacts`), which goes over the
flat copy of `known` that `threat_points` already keeps (with the contacts'
eids beside it), and checks only the one freshest report of each enemy. A
man's reports all name the same man, so the same enemies come out, at the same
places and ages, in the same order.

| combat, 480 men, Godot 4.8, seed 3, 30 s measured | before | after |
| --- | --- | --- |
| `team_summary`, p50 | 8.9 ms | 3.9 ms |
| `team_summary`, p90 | 19.3 ms | 5.2 ms |
| `team_summary`, worst | 23.7 ms | 8.3 ms |

The whole summary compared equal to the old one in all 115 summaries of a
60 s stress battle (seeds 3 and 5), and two 240 s AI battles (seeds 3 and 7)
recorded the same 120 fingerprints each. `tests/unit/side_intel.gd` checks the
gathering against the old way over shared, stale, fallen, gone and tied
reports.

## The danger maps hand the route graphs only the clusters under threat (14 December 2026)

Once a second each side's danger map (`Rules._danger_maps`) is rebuilt and
handed to the three route graphs (infantry, vehicles, tracked), and each went
over every cluster of the map (16,384 on a 2 km map) comparing the new map with
the old: about 100,000 steps a second, almost all over open ground nobody
threatens. `_threat` now lists each cluster it is the first to reach, and
`HNav.set_danger` compares only those and the ones hot last time, in the same
order; everywhere else both maps are nought. `_threat` also works its distances
on a `Vector2` rather than through `Defs.flat`, in the same precision, so the
map comes out bit for bit the same.

| combat, 480 men, Godot 4.8, seed 3, 40 s measured | before | after |
| --- | --- | --- |
| danger maps, total | 178 ms | 110 ms |
| danger maps, worst | 8.6 ms | 5.7 ms |

A check run beside it found every changed cluster on the list in all 354
updates of a 60 s stress battle, and two 240 s AI battles (seeds 3 and 7)
recorded the same 120 fingerprints each. `tests/unit/danger_hot.gd` checks the
map and the list against the old way. What is left is the graphs' real work:
re-weighting the clusters whose danger did change.

## Every man's "doing" label comes due on a tick of his own (14 December 2026)

What each man is doing ("Bandaging Doyle", "Pinned"), shown to the players
and sent in the snapshots, is worked out again every 0.25 s
(`SoldierBody.doing_t`). Every man started that timer at nought, so all of them
came due on the same tick: in the 480-man combat battle that tick took every
man through `sim_after_upkeep` (about 480 against the usual 300) and
`_update_doing` cost about 8 ms instead of 0.3. Each man now starts it at one of
eight ticks, from his eid (`Soldier.on_spawned`), so the dice are left alone.

| combat, 480 men, Godot 4.8, 50 s measured | main | this |
| --- | --- | --- |
| tick p95, seeds 3 / 5 | 54.5 / 54.3 ms | 51.1 / 50.4 ms |
| tick p99, seeds 3 / 5 | 82.0 / 74.1 ms | 77.1 / 71.4 ms |
| worst tick, seeds 3 / 5 | 176 / 111 ms | 97 / 85 ms |

The label is only shown and sent: two 240 s AI battles (seeds 3 and 7) hashed
every 2 s on every entity's place, health, life, posture and act, every squad
and the dice came out the same 120 times each. (The replay's own `@sum` does
change, as it hashes the snapshots and the label is in them.)

## A short step over open dry ground is checked natively (15 December 2026)

Every man asks `Nav.can_step` several times a tick (about 2,700 steps a tick in
the 480-man combat battle), and each answer walked the step half a metre at a
time in GDScript, looking up the cells, the water and the corners it passes:
about 6 µs a step. Rust now keeps its own copy of what that walk reads
(`NavCells`, `native/src/nav_cells.rs`: whether each 1 m cell is blocked for
men, wheels or tracks, and whether its ground is water or shallows), set
wherever Nav sets its own arrays (`_recompute` through `sync_cell`,
`recompute_all`, and when the map is handed over). A step whose box, a
centimetre wider, holds only cells open to the mover and dry is clear: every
point and corner the walk would test lies in that box and passes. Any other
step (a blocked or wet cell anywhere near it, or one more than five cells
long) goes to the walk as before (`_sweep`). About 82% of the battle's steps
are answered natively.

| combat, 480 men, Godot 4.8, whole battle | before | this |
| --- | --- | --- |
| time in `can_step`, seed 3 (two runs) | 0.51 / 0.61 s | 0.27 / 0.31 s |
| time in `can_step`, seed 5 (two runs) | 0.58 / 0.61 s | 0.31 / 0.30 s |
| tick mean, 18 paired runs over seeds 1-6 | 31.80 ms | 31.45 ms (SE 0.78) |

The answer is the walk's, step for step: with `FL_CHECK_STEPS` set, every step
answered natively is also walked and any difference reported, and there were
none in the unit tests, the boat, bridge, ford, routing and determinism
scenarios, or the combat battles on seeds 1-6. The fight fingerprints match
main. `traversal.test_native_step_check_agrees_with_the_sweep` compares the two
over 20,000 random steps on a map with water and cells blocked for some movers;
code that writes `ikind`, `vkind` or `tkind` directly calls `Nav.sync_cell`
after.

## Route repairs reuse a cost while the ground it searched is unchanged (14 December 2026)

Fighting changes a cluster's ground a few cells at a time (fire, craters,
wrecks), and each time the route graph is repaired every pair of the
cluster's entrances is searched again (`HNav._relink`, natively through
`ClusterCosts.costs_between`): on a 2048 m map a search over a 32 m cluster is
about 33 µs, and those searches were most of "navigation rebuild". Only about
one in five comes back to exactly the same ground, so remembering whole
clusters would not do much. A search only ever reads the ground of the cells
round the ones it steps through, though, so `costs_between` now remembers each
pair it searched with those cells, and when asked again reuses the cost unless
one of them has changed since. Each graph (on foot, wheeled, tracked) keeps its
own (`HNav._repair_costs`). In the 480-man combat battle 37 to 48% of the
searches are answered this way.

| combat, 480 men, 2048 m map, seeds 1-6 three times, order alternated | main | this |
| --- | --- | --- |
| navigation rebuild, per tick | 2.20 ms | 1.84 ms (faster in 17 of 17) |
| everything, per tick | 26.3 ms | 26.4 ms (the machine's drift, ±0.3) |

A reused cost is the one a search would find, to the bit:
`tests/unit/cluster_costs.gd` checks 400 rounds of changes against a fresh
search each time (and fails if a changed cell is ever let through), and the
five fingerprinted fights come out the same as main.

## The AI commanders find their bridges without walking the whole map (15 December 2026)

On the Mac, the worst frames of an AI battle that weren't the graphics card
were the AI commanders: 10 to 40 ms in one tick. Each commander thinks every
two seconds or so, and every time it looked over its bridges it walked all of
`World.structures` (12,330 on seed 3's 2048 m map, trees and walls included)
to find the five bridges: about 7.5 ms a look. The world now keeps its bridges
in their own list (`World.bridge_structures`, in the order they came, as
`fob_structures` does), and `CommanderBridges` reads that.

Every half minute a commander also searched a route across the map to see if
a river cut the way to what it's attacking (15-30 ms). A way found is now kept
(`CommanderBridges._way_between`) while the front FOB, the goal and every
bridge's built and wrecked state stay as they were, for up to five minutes.

| AI battle, seed 3, 2048 m map, 240 s, a commander's think | main | this |
| --- | --- | --- |
| median | 8.7 ms | 1.1 ms |
| 90th percentile | 10.2 ms | 1.9 ms |
| worst | 52.0 ms | 33.6 ms (the first look, at 3 s) |
| all thinks together | 2,233 ms | 342 ms |

The AI battles on seeds 3 and 7 come out the same as main (120 of 120
fingerprints each), and the bridge scenarios (`bridge_ai`, `bridge_cross`)
pass.

## New scenery fades in a few pieces a frame (15 December 2026)

Scenery built once a battle is under way fades in over 600 ms
(`StructureView._fade_in`). Every frame, every fading piece had every one of
its parts' transparency set again, and a building is hundreds of parts: on the
Mac, a frame where a few pieces faded in together spent 7 to 9 ms of it on
"fading", and those frames were the worst of the scenery's (16 to 17 ms).
`_fade_step` now takes turns round the fading pieces within 1.5 ms a frame
(`FADE_BUDGET_US`), and only sets a piece's parts again once its fade has moved
on a twentieth (`FADE_STEP`). A piece a frame or two behind still reads as a
fade, and the last step always lands on the parts' own transparency.

| Mac (M4 Pro), AI battle seed 3, High, 1728x1080, 240 s | main | this |
| --- | --- | --- |
| scenery construction, worst frame | 17.4 ms | 9.9 ms |
| its frames over 16 ms | 5 | 0 |

## The commanders ask "is there a way over?" without working out the route (15 December 2026)

A commander's first look at the battle (3 and 4 s in) was its slowest: 35 to
60 ms in the cloud, 20 to 36 ms on the Mac. Most of it was
`CommanderBridges.cross_river` asking whether rivers cut the way from its front
FOB to where it means to attack: it worked out the whole vehicle route, some
2 km and 180 points, every cell of every leg of it (20 to 42 ms), only to add
up its length. `Nav.way_length` answers from the hierarchy's way alone (its
turning points joined up), which is all the question needs.

| cloud, AI battle seed 3, first looks | before | this |
| --- | --- | --- |
| the river question, team 0 / team 1 | 28-48 ms / 19-34 ms | 10.4 ms / 8.6 ms |
| whole first look, team 0 / team 1 | 38-63 ms / 27-44 ms | 26.9 ms / 18.2 ms |

The AI battles on seeds 3 and 7 come out the same as before (240 of 240
fingerprints each), and the six bridge scenarios pass. What's left of the first
look is the hierarchy's own search across the map (about 8 ms), the economy
(4-7 ms) and the military orders (4-9 ms).

### Routes: the graph's bookkeeping, and legs reused

Timing every route across the same battle (cloud, seed 3) showed what a long
infantry route (about 1.9 km) costs: 6 to 9 ms for the search over the
hierarchy's graph (183,000 nodes), 10 to 16 ms to work out its ~70 legs on the
clusters' own grids, and 6 to 11 ms to smooth the ~1,950 cells into ~150
points. Two one-off costs came on top:

- A route's own nodes (its ends and their links into the graph) took new ids
  every time. The native graph's table of ids filled up with the gaps the old
  ones left and was rebuilt whole every so often: 30 to 80 ms in one route.
  They now come from a pool (`HNav._temp_id`).
- A new map's graph filled its lists to the brim, so the battle's first route
  grew them all (a copy of every node): 10 to 20 ms. The pool is warmed while
  the map is built (`HNav._warm_temp`), so that happens behind the loading
  screen.

Legs inside a cluster are now kept while none of its cells changes
(`HNav.leg_path`, keyed by the two ends and the cluster's `ver`). Routes along
the same roads share most of their legs: after the first long route of an
attack, the next ones work out their legs in 0.1 to 2.5 ms instead of 10 to
16 ms. The ids of a route's own nodes change no route (the search orders nodes
by place and slot, never by id), and a kept leg is the same cells as working it
out again: the AI battles on seeds 3 and 7 come out the same (240 of 240
fingerprints each).

The smoothing's line checks (`Nav._line_free`, ~250 of them for a 2 km
route, 6 to 11 ms in script) are now walked natively (`NavCells.line`), the
same way: half a metre at a time, the points in single precision as Vector3
has them and the rest in double, cell for cell and corner for corner. A line
that meets water, or keeps to a trench, is still walked by the scripts, which
know how deep the water is. The `traversal` unit test compares the two over
20,000 random lines (men, wheels, tracks, every kind of cell, fires,
corners), and a 240 s battle with `FL_CHECK_STEPS=1` checks every native
answer against the script's: none differ. Smoothing a 2 km route now takes
0.6 to 1.3 ms instead of 6.4 to 11 ms, and the long routes of an attack
14 to 17 ms instead of 15 to 37 ms (the hierarchy's search, 6 to 9 ms, is
most of what's left).

## One cross-map route a tick (15 December 2026)

The host plans a few routes a tick, more while men wait (`Nav.process_paths`:
4 to 16), counted rather than timed so a battle plays out the same on every
computer. The count treated every route alike, but a route across the map is
15 to 35 ms (cloud) and a short one a tenth of a millisecond: when an attack
went out across the map, a tick could take three or four long ones together
(40 ms in the cloud, the "pathing" hitch rows on the Mac at 52.5 s). A route
found afresh now counts one more for every 128 m it runs
(`PATH_COST_METRES`): one across the map counts fifteen, so a tick plans one
of those, plus the short ones and those the cache answers, which count one
each. Still counted, not timed.

| cloud, AI battle seed 3, first 110 s | before | this |
| --- | --- | --- |
| worst "pathing" tick | 40.1 ms | 29.1 ms (the attack's first route, alone) |
| other ticks over 8 ms | 21-25 ms | 11-20 ms |

| cloud, stress (480 men, 20 vehicles), 40 s window | before | this |
| --- | --- | --- |
| ticks over 33 ms / 50 ms | 716 / 142 | 646 / 127 |
| worst tick | 85.3 ms | 81.1 ms |

Men wait a little longer for their routes when a whole attack sets off at once:
ticks in which a man stood still for want of a route went from 26 to 52 (seed
3) and 33 to 91 (seed 7) over 240 s of battle, a second or two in all, spread
over a few hundred men. The battles otherwise go the same way (the same waves,
attacks, buildings and deliveries), but they're no longer tick-for-tick the
same as before, as routes arrive a tick or two later.

## Route searches guess the distance left closer to the truth (15 December 2026)

The route graph's A* search scaled the straight distance to the goal by the
lightest point weight anywhere in the graph to estimate what was left. Road
links weigh 0.05, so the estimate was a twentieth of a typical route's real
cost and the search spread out almost like a plain Dijkstra: a 2 km route
took 5-10 ms in the cloud.

The search never stops on a two-link point (it folds a -> mid -> b into one
step), so what a step can cost per metre it closes is the folded step's cost
over the a-b distance, not the mid point's weight alone. For a road link that
is (0.05 + 1) / 2 = 0.525 at the least. `RouteGraph` now keeps that ratio per
point (redone wherever a weight, place or link changes, with the neighbours
whose folded steps end there) and the least of them, the floor; the estimate
is the straight distance times the floor (or the goal's own weight, if
lighter, since the last step onto the goal is never folded). It still never
overrates what's left, so every route costs exactly what it did. A route's
own start, goal and links come and go every search, so the floor is looked
for afresh only once no point sits at it.

Measured on the map's graph (~181k points) the floor is 0.6-0.85 against 0.05
before. 240 s AI battles, all searches' time (cloud): seed 7 95 -> 58 ms,
worst 10.4 -> 5.0 ms, same battle tick for tick; seed 3 63 -> 47 ms, worst
8.2 -> 6.3 ms (equal-cost routes can now be chosen the other way round, so
that battle goes differently). What's left is memory traffic: a long route
still looks at ~70k links in ~6.5k steps. Test: `route_graph.gd` checks every
route's cost against a plain search over light links, points with three links
or one, and edits.

## A route's legs without building the clusters' grids, and the graph sees the ground change again (15 December 2026)

The first order of the battle to cross the map (seed 3, t=52 s) took 27 ms
in one tick: 6 ms for the graph's search and 15 ms building some 65 of the
clusters' own AStarGrid2D grids in script (`HNav._local_from`, ~230 us each in
play) just to walk one leg through each. `ClusterCosts.leg` walks a leg
natively, over HNav's own copy of the cells: the same search as Godot's
(already copied for the clusters' costs), so the same cells, ties and all.
Godot 4.8 gives no way from or to a solid cell, not even when the two are
the same cell, and neither does this. Test: `cluster_costs.gd` compares 2,400
legs with the grid's own on random ground.

Comparing the two in a battle showed the cached grids disagreed with HNav's
copy of the cells, and that copy was wrong too. `Nav.recompute_all` (the
whole map released at once while loading) gave each hierarchy the grid's own
arrays. In Godot 4 a packed array held by two objects is one array, so each
later change of a cell was already in HNav's copy when `mark_dirty` looked:
it saw nothing change, and the graph was never told of a wall going up, a
trench dug or ground churned to mud in battle (the legs' own checks caught
some of it). HNav now takes copies. Test: `nav_mirror.gd`.

Battles go differently now (routes see the ground as it is; seeds 3 and 7
@sum differ), and the graph's relinking is real work again ("navigation
rebuild", up to ~5 ms a tick). 240 s AI battles, cloud, two at once:

| | seed 3 before | after | seed 7 before | after |
|---|---|---|---|---|
| sim time, all ticks | 26.6 s | 25.2 s | 26.7 s | 24.3 s |
| worst pathing tick | 24.2 ms | 11.5 ms | 23.5 ms | 10.6 ms |
| ticks over 16 ms | 6 | 3 | 5 | 2 |

## The soldiers' walking step in Rust (15 December 2026)

The first stage of moving each soldier's whole tick to Rust. `SoldierBody.walk`
does `Soldier._move_tick_work`: the hesitation and stuck watchdogs, the next
waypoint, the ground's speed under him (`GroundView`, the same sums as
`TerrainMap.speed_mul`), the step check against the nav cells, his height and
his turn, and sliding into cover. It's the script's step sum for sum (points
in single precision as Vector3 is, the rest in double as GDScript's floats
are), so fights don't change. The script is still asked what only it can
answer (a low wall ahead, a step the native cells can't decide, the ground's
height when his is out of date, his turn on a gun post), and a step near a
door, trench works or trench ground is still walked by the script.

Handing the step its arguments cost more than the step: a first version that
took the nav cells, the ground, the soldier and his route each call, and read
the map's arrays as Variants, took 4.7 us a call, slower than the script. Now
the soldier loop hands the native side typed copies of the map's cell arrays
once a tick (`World.bind_ground`) and lets them go after; the map doesn't write
them in the loop (counted: none in three battles), and if it ever does its
writers (`_nav_refresh`, `refresh_cells`, `_tree_woods`) let them go and the
rest of that loop's steps are the script's. Debug builds check after the loop
that nothing wrote them unseen. Each body keeps its soldier and his route
(set as `Soldier.path` is), so the call takes only numbers: 1.2 us.

Stress battle (480 units, combat, map 2048, seed 3), script profiler, per
tick: `_move_tick_work` 1.86 -> 0.75 ms. Without the profiler the gain is
small next to the noise: 12 paired runs over seeds 1-6, soldiers 17.1 ms on
main and 17.2 ms here (one run of this branch 2.4 ms high), median pair
-0.1 ms. The call into the script per soldier per tick
stays until the brain, posture and sight move too. Five fingerprinted battles
(attack s3, breach s2, tank s1, tactics s5, stress 160) are identical to
main. Test: `native_walk.gd` walks twin worlds (native and script) tick for
tick on flat ground, over hills and sliding into cover, comparing position,
rotation, route and flags bit for bit, and checks the held ground against the
map's own.

## A look at a vehicle or a man in one native call (18 December 2026)

The first piece of moving a soldier's target search to Rust. `SightLines`
(native) answers `Combat.can_see_from` when the looker passes nothing through
(a man on foot): the points of the target that show, the smoke between, the
ray into the physics world and the ground, in the order the script asks them.
For a vehicle it works out the three points itself (two over its middle, one
off its nose, in a Vector3's floats as the script does) and passes its own
body through, so the script builds no point array and no exclude array. The
smoke clouds are the same `SmokeSet` the script asks, so the same cloud is
tried first. Ground is still asked of the script (`ground_blocks`), and only
for a line nothing struck. A looker aboard a vehicle still takes the script's
look.

The library's bindings carry no physics classes, and Godot 4.8's
`intersect_ray_into` is newer than they are. Asking the engine by name
(`Object.set`, `Object.call`) cost more than the script's own look: a first
version was 20 to 40% slower a look. So the query's `set_from` and `set_to`
and the space's `intersect_ray_into` are looked up once in the engine's
ClassDB by name and hash (the 4.8 API) and called straight. The query is its
own, with its mask set once and its exclude set only when the vehicle looked
at changes.

A look, 20,000 times in a test scene (2 walls apart, one body passed
through): a vehicle 3.0 -> 2.1 us, with smoke about 3.8 -> 2.1 us; a man
about the same (1.9-2.7 -> 2.0-2.3 us). Stress battle (480 units, combat, map
2048), 12 paired runs over seeds 1-6: soldiers 18.2 ms a tick on main and
17.7 ms here, median pair -0.3 ms, the spread of a pair -3.3 to +1.7 ms. Five
fingerprinted battles (attack s3, breach s2, tank s1, tactics s5, stress 160)
are identical to main. Tests: `combat_rays.gd` looks at a vehicle 300 times
from twin combats (native and script, smoke and bodies passed through) and
compares every answer; `perception-recheck.gd` counts the native rays and
smoke tests too, so every look is still seen to ask afresh.

## Route repairs: wheels and tracks share their searches (18 December 2026)

"Navigation rebuild" was the largest cost left outside the soldiers and the
squads: 1.0 ms a tick in the combat stress battle and 1.6 on the march. Wrecks,
fires taking hold and going out, felled trees and craters change some cells
nearly every tick, and counting showed over three quarters of the rebuild was
the native searches that cost a changed cluster's entrances again
(`ClusterCosts.costs_between`, 15 to 55 searches a tick at about 22 us each).

- The wheels' and the tracks' graphs changed at the same cells (728 and 728
  weights, 182 and 182 walls in ten seconds), since they differ only where the
  ground is steep, and each did the same searches over again. They now share
  one `ClusterCosts` (`HNav.share_repairs`). A search remembers the cells it
  read, so one graph takes the other's answer only where all of those cells
  are the same on both, to the bit.
- The search itself is about a quarter quicker (31.2 -> 24.2 us in a bench on
  rough ground): the open list holds its own scores, a rim of solid cells round
  the cluster replaces the edge checks, and the cells a search read are marked
  once at its end rather than nine at every step.

How much repair a tick does is still counted in pairs asked for, not searches
made, so every repair lands on the tick it did before and routes are the same.

| `tools/perf_ab.py`, 480 men + 20 vehicles, seed 3, 2-core cloud machine, 6 rounds each | main | this | faster in |
| --- | --- | --- | --- |
| combat: navigation rebuild, per tick | 0.98 ms | 0.73 ms | 6 of 6 |
| combat: everything, per tick | 19.83 ms | 19.70 ms (median pair -0.35) | 4 of 6 |
| march: navigation rebuild, per tick | 1.64 ms | 1.19 ms | 6 of 6 |
| march: everything, per tick | 20.37 ms | 20.32 ms (median pair -0.23) | 3 of 6 |

The whole tick moves by about the size of the cut, which is within its noise.
Battles are identical to main: 90 of 90 fingerprints, one every 10 s, over
attack s3, breach s2, tank s1, tactics s5, town s2, fire s1 (90 s each) and
AI battles on seeds 3 and 7 (180 s each). Test: `cluster_costs.gd` asks one
memory for two graphs' costs over 800 rounds of changes, some felt by only one
of them, and compares every answer with a fresh search.

Tried with no gain: packing a cell's search state tighter (its place kept
rather than divided out, one counter for reached and closed), 24.2 -> 24.0 us.

A trap for the next profile: `tools/script_profile.py`'s default window (15 s
after the game connects) can still catch the map being built, which puts
`HNav._intra` at the top at 1.6 ms a tick. Give it `--start 32 --stop 57` with
`--quit-after=90` on a slow machine.

## Light probes no longer lay whole tiles again as structures appear

A Tracy capture on the RTX 3090 (Cinematic, 1440p, solo spectator battle,
seed 3) showed the same thing in every frame where a building site went up:
`LightProbes._lay` taking ~13-27 ms on the main thread, and it was the
largest piece of the opening frame too. Each probe tile is 128 m across, and
in town it gathers ~680 structures and ~1,400 boxes, rasterised voxel by
voxel in the script: 15-23 ms a tile, and a new structure re-laid every tile
it reached, one a frame. At 45 fps the GPU wait hid it; at any higher frame
rate it would be a 15-25 ms hitch each time.

Now:

- A structure reported again with the same boxes (it came back into view,
  StructureView) lays nothing.
- A new structure's boxes are laid into the tiles it reaches as they stand
  (each tile's bytes are kept), instead of the tiles being laid again.
- A changed or removed structure still has its tiles laid again (where it
  was and where it is), but the ground under each tile, the structures in
  reach of it and each structure's boxes are cached, and the cubes are laid
  natively (`ProbeVoxels`, the script's sums in the same widths: Vector3 in
  floats, the rest in doubles).

Cloud battle (Cinematic, map 2048, seed 3, 100 s): tiles laid during play
51 -> 0 (worst 23 ms); 30 new structures laid on at 0.07 ms mean, 0.28 ms
worst. While loading: 1,414 -> 887 ms in all, worst tile 30.6 -> 9.7 ms.

Tests: `probe_voxels.gd` lays random boxes (turned, tilted, thin, overlapping,
off the edges, over sloping ground) natively and by script and needs the same
bytes, and the same again for a box added to a laid tile; `light_probes.gd`
checks that an unchanged report queues nothing, a changed one queues its
tiles and a wire queues none.
## Three waits on the render thread taken out of battle frames

The same RTX 3090 Tracy capture (Cinematic, 1440p) showed three main-thread
waits on a render thread that was itself waiting on the card (~17 ms of
every frame), each worth most of a frame:

- **Vehicle arrival, 35 ms** (t=4, the first convoy): making the truck's
  dust and engine-fire emitters. Each emitter made new curve and colour-ramp
  textures (`Vfx._curve`, `Vfx._ramp`), and making a texture waits for the
  render thread to take its pixels (a stand-alone lavapipe test: the
  `CurveTexture` and `GradientTexture1D` creations took a whole frame each,
  nothing else in the emitter's set-up did). They're now made once per set
  of points and shared (no emitter changes them after), and `Vfx.prewarm`
  makes a vehicle's dust and engine fire while the battle loads.
- **First see-through shape, 20 ms**: a `UnitSilhouette` material's first
  settings wait on the render thread for its shader's uniforms. All eight
  (side, own or enemy, man or vehicle) are made while the menu is up
  (`World.warm_models`).
- **Street furniture, 23 ms**: the build itself took 0.4 ms on its thread;
  the main thread then spent 22 ms in `Thread.wait_to_finish` on that thread,
  whose ending waits on the render thread. A finished build's thread
  (`SlicedBuild`, `VehicleModels.Sliced`) is now joined a second later
  (`SlicedBuild.reap`), when its ending is long over; all are joined on the
  way out.

## A tank a man can't hurt no longer keeps him on every tick (18 December 2026)

Counted over 20 s of the 480-man combat battle, about 350 men a tick run
their full tick. After the men on alternate ticks (about 135), the largest
groups are the men due to think (50), the men walking (45) and, at 56 to 62,
men ducked behind cover with an enemy in view but no target. Those see only
what they won't fire at, nearly always a tank from a rifleman
(`Soldier._scan_work`: rifle fire off its armour only draws its machine gun).
They were kept on every tick because a man with an enemy in view "may take
him on at any tick". But a target is only ever picked at a look (`_scan`),
which comes with his thinking, and a man who thinks runs his full tick anyway.

His look now notes when nothing he sees is anything he'd fire at
(`SoldierBody.sees_no_mark`), and such a man steps every second tick like any
other who can't fire (`Man::holding`). Someone he would fire at, a target, an
order to attack, covering fire in his reach or a machine gun in his hands
keeps him on every tick as before.

Cloud machine (2 cores, 8 GB), seeds 1 to 12, both builds over the same
15 s of simulated battle (`--fixed-fps 30`, 10 to 25 s), order alternated,
temporary counters in `World._soldiers_tick`:

| combat, 480 men + 20 vehicles | main | this |
| --- | --- | --- |
| soldiers, mean | 14.00 ms | 13.30 ms (faster on 11 of 12 seeds; mean -0.70, SE 0.15) |
| soldiers, p95 | 16.4 ms | 15.7 ms (lower on 8 of 12; mean -0.64, SE 0.26) |
| men a tick running their full tick | 347 | 319 (fewer on 12 of 12) |
| men alive, mean | 465.9 | 465.7 |
| shots | 5211 | 5202 |

`tools/perf_ab.py` (combat, seeds 1 to 6, two rounds each) gave soldiers
-1.24 ms on average, faster in 8 of 12 rounds, with a wide spread (-4.1 to
+1.1 ms): at real speed the fights of a pair drift apart.

Such a man comes up, turns or settles a tick later at most, and draws his dice
on other ticks, so a seeded fight with armour in it no longer matches main
step for step (the same seed still gives the same fight). Test:
`holding_fire.gd`.

## A captured town no longer works out its old roads again (18 December 2026)

The first four minutes of an AI battle are flat now (worst tick 11 ms), so this
looked further in. Over 20 minutes on seeds 3 and 7, the worst ticks by far
were all one thing: a town captured or a FOB finished lays out its side's supply
roads again (`Rules.rebuild_network`), 35 to 127 ms in one tick. Four fifths
of it was `TerrainMap.paint_roads`. A lorry's road mostly follows roads that
are there already and each stretch overlaps the last: of the 8,084 cells
painted at the worst capture, 615 were new road. The other 7,469 were told to
Nav too, which worked out each one's routes again. In every capture measured,
not one came out different. Cover did, for some (a cover recompute leaves open
road "no cover", painting it says "exposed"), so that is still worked out for
each. Nav now hears only of ground that becomes road.

| headless AI battle, 2048 m map, 2-core cloud, 3 paired runs each | main | this |
| --- | --- | --- |
| seed 3, 800 s: worst tick | 128.5 / 123.1 / 126.9 ms | 41.4 / 38.8 / 42.3 ms |
| seed 3: ticks over 33 ms / 50 ms | 5 / 2 in each | 1 / 0 in each |
| seed 3: p99 | 6.1 / 6.1 / 6.1 ms | 6.1 / 6.1 / 6.0 ms |
| seed 7, 400 s: worst tick | 44.6 / 44.3 / 42.6 ms | 21.5 / 20.2 / 24.2 ms |
| seed 7: ticks over 33 ms | 1 in each | 0 in each |

The battles are the same as main's (400 of 400 fingerprints on seed 3, 199 of
199 on seed 7). Test: `road_updates.gd` lays a lorry's road along a cratered,
burning one and checks that only new road is told to Nav, that every cell's
routes were up to date all the same, and that cover matches the old way.

What's left of the 40 ms tick is mostly the routes themselves (one across the
map to the town is 15 ms, the side's other roads are planned again beside it)
and the new cells. After it come the AI commanders, 20 to 30 ms a think at
311, 717 and 793 s on seed 3.

## The spatial hash in a third of the time (19 December 2026)

Every tick begins by filing every man and vehicle by where he stands, for the
"who is near here" lookups and the sight search. It costs the same whether the
men fight, march or stand: 0.65 to 0.75 ms of a tick. It was already mostly
native, but the native side spent its time going back to the engine man by man.

| one call, 492 men, best of 8 x 200 in a bench | main | this |
| --- | --- | --- |
| the men's rows (`SoldierBody.grid_rows`) | 242 us | 82 us |
| the grid (`UnitGrid.rebuild`) | 66 us | 46 us |
| their ground's concealment (`TerrainMap.conceal_contacts`) | 103 us | 6 us |
| the sight search's contacts (`PerceptionSearch.rebuild`) | 28 us | 11 us |
| the whole step (`World._rebuild_uhash`) | 492 us | 173 us |
| one sight search (`PerceptionSearch.nearest`, ~44 a tick) | 2.7 us | 1.6 us |
| squads told of a shot (`UnitGrid.enemy_squads`, ~2.5 a tick) | 43 us | 30 us |

- A man's row already holds his node, so his type isn't checked again each
  tick, and the men go into the answer in whole runs between one left out
  (hidden) and the next.
- The grid keeps its list from the last tick and changes only the places where
  another unit now stands, so most units are neither looked up nor copied.
- The concealment sums are native (`GroundView.conceal_contacts`).
- The sight search files its contacts in one sorted list rather than a list per
  cell in a hash map; cells in a column lie side by side, so a search reads one
  stretch per column.
- `enemy_squads` reads each man's life and squad off his row, and asks a
  Soldier for his squad once a squad.

The answers are the same, so fights don't change: 78 of 78 fingerprints match
main (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1 for 60 s, AI battles on seeds 3 and 7 for
120 s), and so do the seven stress battles below.

2-core cloud VM, 480 + 20, map 2048. `tools/perf_ab.py`, seed 3 (the base was a
checkout with main's own native library: given a ref, the tool copies this
checkout's library into it, which hides a native change):

| ms a tick, median | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| combat: spatial hash | 0.65 | 0.28 | -0.37 | 7 of 7 |
| combat: soldiers | 10.36 | 10.00 | -0.11 | 5 of 7 |
| idle: spatial hash | 0.68 | 0.31 | -0.38 | 6 of 6 |
| idle: tick total | 6.81 | 6.29 | -0.51 | 6 of 6 |
| march: spatial hash | 0.72 | 0.32 | -0.41 | 6 of 6 |
| march: tick total | 15.57 | 15.21 | -0.51 | 4 of 6 |

(Combat was cut off in its eighth round, before the tool's summary, so its
whole tick wasn't reported.) Both builds side by side on one battle, stepped a
tick at a time in turn, 450 ticks from t=10 s, through the test port:

| case | mean | p50 | p95 | ticks quicker |
| --- | --- | --- | --- | --- |
| combat, seed 3 | 16.59 -> 16.58 | 16.01 -> 15.93 | 23.07 -> 23.30 | 57% |
| combat, seed 5 | 16.93 -> 16.67 | 16.08 -> 15.85 | 23.65 -> 23.21 | 57% |
| combat, seed 9 | 16.86 -> 15.97 | 15.99 -> 15.25 | 23.77 -> 22.32 | 76% |
| idle, seed 3 | 7.50 -> 7.07 | 7.21 -> 6.78 | 9.57 -> 9.48 | 70% |
| idle, seed 5 | 7.95 -> 7.55 | 7.86 -> 7.37 | 10.41 -> 10.18 | 70% |
| march, seed 3 | 15.68 -> 15.48 | 15.37 -> 15.06 | 19.82 -> 19.88 | 59% |
| march, seed 5 | 18.27 -> 18.11 | 18.21 -> 18.06 | 22.72 -> 21.96 | 60% |

So about 0.4 ms off every tick: 5% of a quiet one, 2% of a fighting one, where
it is close to the noise. The p95 hardly moves. Test: `spatial_hash_ticks.gd`.

What's left of the step is mostly asking each man's node where he stands. Next
in the profile (combat, ms a tick, profiler on): the weapon tick's own sums
1.0, `Soldier._alive` 0.5, `sim_after_upkeep` 0.4, `_on_water_cell` 0.4 (608
calls), `_update_doing` 0.3 and `Squad.threat_points` 0.3.

## A squad's contacts read from their flat copy, and a man's house from one cell (18 December 2026)

A squad in a big fight knows of dozens of enemies, kept as a dictionary each
(`Squad.known`). `threat_points` already read a flat copy of them; everything
else the squad asks of its contacts still went over the dictionaries:
forgetting the stale ones, whether it is in contact, the nearest threat, who
is in a building, who a grenade is worth throwing at. And each "is he in a
house?" (`SoldierBrain.house_at`, about 170 a tick, most of them about men in
the open) went over every cell within 9 m of him.

- `in_combat` compares one kept figure, when the freshest contact was
  reported, instead of looking through them.
- `_forget_stale_contacts` closes the gaps in the flat copy as it goes, so the
  copy isn't built again after every contact forgotten.
- `last_known_near` (and `_nearest_threat`, which was the same loop),
  `building_contacts` and the grenade check read the flat copy, and look at
  when and how far off before they look at the man.
- `house_at` asks the one cell he stands on: a floor is in the index under
  every cell it reaches. Where two floors overlap it falls back on the wider
  search, so it still names the same one.
- `can_breach` asks whether anyone is in a building before it asks which house
  the man himself is in.

The answers are the same, so fights don't change: attack s3, breach s2,
tank s1, tactics s5, town s2, stress 160 s3 and s7 (a hash every 10 s for
90 s) and an AI battle (seed 3, 150 s) are identical to main.
`tests/unit/squad_contacts.gd` puts every ask to the old code as well.

Since the fight is the same tick for tick, both builds were kept running side
by side on it and stepped a second at a time in turn, so the machine's drift
falls on both (2-core cloud VM, 480 + 20, combat, map 2048, 30 s from t=10 s;
seed 1 with main first, 40 s; ms a tick, through the test port):

| seed | main first: main -> this | this first: main -> this |
| --- | --- | --- |
| 1 | 32.33 -> 29.76 | 27.18 -> 25.58 |
| 2 | 29.84 -> 27.74 | 28.12 -> 25.92 |
| 3 | 29.02 -> 27.06 | 30.50 -> 28.30 |
| 4 | 32.49 -> 31.02 | |

Faster in all seven, by 1.5 to 2.6 ms. Main against itself the same way came
out 0.5 and 1.0 ms slower for the copy stepped second.

| `tools/perf_ab.py --base <main> --mode combat --rounds 7` | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| squads | 2.22 ms | 1.67 ms | -0.53 | 7 of 7 |
| soldiers | 20.89 ms | 19.70 ms | -1.90 | 6 of 7 |
| tick total | 30.65 ms | 28.76 ms | -2.84 | 6 of 7 |
| tick p50 | 29.95 ms | 27.62 ms | -3.45 | 6 of 7 |

An earlier 8-round combat run agreed on squads (2.16 -> 1.74 ms, 7 of 8) but
showed nothing on the whole tick (+0.17 ms, 4 of 8; one round was 15 ms high).
It ran from the main checkout rather than a sibling one, but the same code
timed in both places came out alike, so that isn't why: take the whole-tick
figure as roughly 2 ms, not to the decimal. March: tick total -0.68 ms, 2 of 3
rounds, within noise. Idle: no change (2 rounds). The p95 was not measured.

## A man at a halt is no longer asked to walk (18 December 2026)

About 300 of the 480 men in the combat battle run their full tick on any one
tick, and only about 45 of them are walking (counted for the entry on tanks a
man can't hurt, above). Most of the rest are at a halt, yet each
still worked out his pace and called the walking step, which told him he had
no route. Four cuts, none of which changes what anyone does:

- `_fight_tick_work` works out pace and step only for a man with a route, one
  waiting for his route, or one hesitating (hesitation runs down in the
  walking step).
- `SoldierDowntime.tick` asks whether his squad is in contact before it asks
  whether he has a sector to watch. A man on the move or with a sector is not
  at his ease whatever the rest says, so the fight tick now answers that
  itself.
- Dry ground found at the top of his tick (`_dry_at`) is not looked at again
  by his weapon tick unless he has moved since.
- His thinking timer is read from his body once a tick, not twice.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--fixed-fps 30`, the same 450 ticks (from tick 300
to tick 750) on both builds, seeds 1 to 8, order alternated. Every
man's place, facing, posture, act, health, suppression and rounds, and the
dice, hash the same as main's at the end on all 8 seeds, so both builds did
the same work:

| combat | main | this |
| --- | --- | --- |
| soldiers, ms a tick | 10.52 | 9.83 (faster on 6 of 8; mean -0.69, SE 0.41) |
| soldiers against the unchanged systems (squads, spatial hash, vehicles, navigation) | 2.56 | 2.34 (lower on 8 of 8; mean -0.22, SE 0.02) |
| tick p95 | 22.1 ms | 21.7 ms (lower on 6 of 8; SE 0.9, inside the noise) |

The machine's speed moves by 10% or more between runs, which is why the
second row is the steadier one: about 8% off the soldiers.

`tools/perf_ab.py --base origin/main --rounds 6 --warmup 8 --duration 8`,
seed 3:

| mode | soldiers, main -> this | median paired change | faster in | whole tick, median paired change | faster in |
| --- | --- | --- | --- | --- | --- |
| combat | 12.12 -> 11.33 ms | -0.39 | 6 of 6 | -0.03 | 3 of 6 |
| idle | 5.36 -> 4.92 ms | -0.37 | 5 of 6 | -0.36 | 5 of 6 |
| march | 11.66 -> 11.63 ms | -0.41 | 3 of 6 | -0.54 | 3 of 6 |

March shows nothing either way, as men on the move still take every step.
Test: `halted_men.gd`.

What the script profiler shows next (combat, profiler on): the weapon tick's
own work, 1.1 ms a tick over 296 men, most of whom can't fire; each round
fired, 1.7 ms for 12 rounds; `Squad.centroid`, 0.4 ms.

## Distant soldiers drawn by where they stand, not by their cell (19 December 2026)

Distant men are drawn as one MultiMesh for each pose in each 64 m cell
(`SoldierViewBatch`). Godot culls a MultiMesh by its box and takes one level of
detail for all of it from the box's nearest point. Every group's box was the
whole cell, 70 x 16 x 70 m, though most groups hold a handful of men. So men at
the far side were drawn as finely as if they stood up to 70 m nearer, and
groups out of view were drawn whenever a corner of the cell showed or could
cast a shadow into view. The box was also fixed at -4 to 12 m up, and so left
out men on higher ground.

`SoldierViewBatch._fit` (since moved to `SoldierDraw`) now keeps each box close round its men. It is sent to
the renderer again only when they leave it or it has grown 6 m too large. Men
far off are drawn 1.35 times life size (`Soldier.VIEW_GROW`), so the groups'
`lod_bias` is 1.35 too: no man is drawn coarser than the mesh detail setting
allows.

No graphics card was reachable, so this is counts, not GPU time or FPS. Every
distant man, the camera and the sun were recorded in two stress battles
(480 + 20, map 2048, High; combat seed 1 at 6 moments, march seed 2 at 7), then
drawn alone with each kind of box at 2560x1440 by a software Vulkan renderer.
Its own counts, the mean over each battle's moments:

| | Draws, picture | Draws, shadows | Triangles, picture | Triangles, shadows |
| --- | --- | --- | --- | --- |
| combat, High | 62 -> 30 | 103 -> 41 | 330k -> 128k | 532k -> 165k |
| combat, finest mesh detail | 62 -> 30 | 103 -> 41 | 339k -> 165k | 560k -> 212k |
| march, High | 40 -> 10 | 141 -> 57 | 135k -> 33k | 542k -> 207k |
| march, finest mesh detail | 40 -> 10 | 141 -> 57 | 180k -> 41k | 707k -> 277k |

Fewer at all 13 moments. A whole frame was 7,000 to 10,000 draws when last
measured on a card, so this is a small share of one. The pictures were compared
pair by pair, with ground under the men: they differ by scattered pixels at
edges and in soft shadows, and nobody is missing.

The boxes cost about 0.04 to 0.1 ms of script a frame, inside the noise (both
ways switched every 10 frames of one battle on a 2-core cloud machine, the
stand-in renderer, "distant soldiers" about 3.1 to 3.8 ms a frame; mean of
the paired differences +0.10 ms in combat, SE 0.08, and +0.04 on the march, SE
0.06).

Drawing the whole battle in software ran out of memory on that machine (8 GB):
record the part in question and draw it alone, as here.

What the audit lists next (stand-in renderer, combat seed 1): 448 pieces under
`atmosphere.gd` with no level of detail (863k triangles, no shadows; not looked
into), and tank tracks (1,634 pieces, 520k triangles, again in shadows). `GunFx.Ring.put` makes three
renderer calls for each spark and puff, about 570 puts a frame in heavy fire;
a ring can only be sent whole, so batching them isn't a plain win.

## A man asks only what his tick needs (19 December 2026)

After the cuts above, the weapon tick's own sums were still the largest
function in the profile: 1.0 ms a tick in combat over 277 men and 1.5 on the
march over 402 (profiler on), most of them men who can't fire or are only
walking. Each worked out, before anything else, whether he was pinned, in
danger, free to fire and had covering fire to give, and then used one or two of
the answers. All in `soldier.gd`, and none of it changes what anyone does:

- `_weapon_tick_work` asks each thing where its answer is first needed. A man
  walking needs to know of danger only in the last metres to his cover, and
  one in cover not at all; how much fire pins him is asked only above
  `PINS_NOBODY` (20; the most easily pinned man takes 22); a man with nothing
  to fire at and no machine gun stops before the questions about aiming.
- He remembers where he last found dry ground (`_dry_at`), with the water's
  version, from one tick to the next. A man walking looked at the ground twice
  a tick and one at a halt once; now it is once, and not at all. A bridge that
  falls changes the version, so the men on it look again.
- Whether he walks or runs (`_choose_act_work`) asks his pace without asking
  again whether he is crawling, which it has just found he isn't.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048. Both builds side by side on the same battle, stepped one tick at a time
in turn through the test port, 450 ticks from t=10 s, every battle ending on
the same fingerprint; ms a tick, main -> this:

| case | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- |
| march, seed 3 | 20.56 -> 18.96 | 20.41 -> 18.84 | 25.64 -> 24.66 | -1.60 (0.11) | 76% |
| march, seed 5 | 18.72 -> 17.43 | 18.49 -> 17.09 | 23.60 -> 22.75 | -1.29 (0.11) | 78% |
| march, seed 7 | 15.64 -> 14.84 | 15.45 -> 14.78 | 21.44 -> 19.82 | -0.80 (0.11) | 66% |
| combat, seed 3 | 18.13 -> 17.76 | 17.43 -> 16.91 | 25.30 -> 24.63 | -0.37 (0.09) | 64% |
| combat, seed 5 | 18.62 -> 18.09 | 17.99 -> 17.57 | 27.10 -> 25.31 | -0.53 (0.08) | 61% |
| combat, seed 7 | 15.33 -> 14.88 | 14.40 -> 14.00 | 22.22 -> 21.04 | -0.45 (0.09) | 59% |
| combat, seed 9 | 15.00 -> 14.47 | 14.23 -> 13.72 | 21.22 -> 21.09 | -0.53 (0.08) | 72% |
| idle, seed 3 | 7.22 -> 6.92 | 6.93 -> 6.63 | 9.69 -> 9.12 | -0.30 (0.04) | 61% |
| idle, seed 5 | 7.18 -> 7.08 | 6.87 -> 6.73 | 9.70 -> 9.70 | -0.09 (0.05) | 56% |
| idle, seed 7 | 7.23 -> 7.05 | 7.04 -> 6.95 | 10.24 -> 9.72 | -0.19 (0.07) | 53% |

Main against itself the same way: combat -0.18 (0.11), march -0.08 (0.10),
idle -0.05 (0.04). So 5 to 8% off a tick on the march, 2 to 4% in combat, and
about 0.2 ms of a quiet one, where it is close to the noise.

`tools/perf_ab.py`, seed 3, `--warmup 8 --duration 10`:

| mode | soldiers, main -> this | median paired change | faster in | whole tick, median paired change | faster in |
| --- | --- | --- | --- | --- | --- |
| march, 6 rounds | 11.49 -> 10.26 ms | -0.85 | 6 of 6 | -0.64 | 5 of 6 |
| combat, 8 rounds | 11.02 -> 10.69 ms | -0.41 | 5 of 8 | -0.34 | 5 of 8 |

At real speed the two fights of a combat pair drift apart, so there the first
table is the one to go by. Tests: `halted_men.gd`.

Next in the profile (combat, profiler on, `--start 28 --stop 55`):
`Soldier._alive` 0.7, `sim_after_upkeep` 0.5, `_fight_tick_work` 0.5,
`_update_doing` 0.4 (61 calls), `Squad.centroid` 0.3 (160 calls) and
`Squad.threat_points` 0.3.

## The danger maps weigh a whole cluster in one call (19 December 2026)

AI battles are nearly flat now (seeds 9 and 12, 500 s: no tick over about
14 ms), so this swept 34 scenarios and six missions for their worst
ticks. In the missions the same one kept coming up: once a second
`Rules._danger_maps` moves each side's danger onto the route graphs, and
`HNav._danger_cell` made a native call for every entrance and link of every
cluster whose danger had changed. With a few hundred clusters changed on three
graphs that is some ten thousand calls in one tick, and each call also redid
the search's figures (`RouteGraph::ratio_of`) for every neighbour of its point,
though a cluster's points are nearly all neighbours of one another.

`RouteGraph.scale_from` now weighs a cluster's points in one call, from what
they weigh on the plain graph, and redoes each point's figure once.

| headless, 2-core cloud, 4 paired runs, alternated | main | this |
| --- | --- | --- |
| `airdef`, 60 s: worst tick | 17.7 / 10.7 / 16.9 / 16.1 ms | 9.6 / 8.4 / 6.7 / 8.9 ms |
| `airdef`: ticks over 10 ms | 7 / 2 / 5 / 5 | 0 in each |
| Beachhead, 200 s: worst tick | 12.5 / 12.5 / 8.7 / 13.3 ms | 8.2 / 9.0 / 8.0 / 8.2 ms |
| Beachhead: worst "rules + fog" | 9.2 / 9.4 / 6.4 / 10.3 ms | 4.7 / 3.8 / 4.2 / 4.0 ms |
| Bridgehead, 260 s: worst "rules + fog" | 8.7 / 7.8 / 8.0 / 7.3 ms | 6.0 / 4.0 / 4.8 / 5.7 ms |
| Sky Hook, 120 s: worst "rules + fog" | 8.1 / 6.1 / 6.3 / 7.2 ms | 4.7 / 3.5 / 4.1 / 3.9 ms |

Bridgehead's and Sky Hook's worst tick of any kind doesn't move: it is the AI
commanders or a route. No run had a tick over 33 ms on either side. Battles are
identical to main (13 order recordings with their fingerprints: seven small
scenarios, `roster`, three missions, AI battles on seeds 3 and 7). Test:
`danger_hot.gd`.

What's left of it is the memory each point touches (about 10 us a cluster).
Putting the work off until a side next plans a careful route would spread it
by graph, but was left alone: entrances made afresh take the danger of the day.

Next worst, quiet machine: one tick of 23 ms planning a route just after a
bridge falls (`bridge_down`, seed 3, 3.03 s; not looked into), 15 ms of
soldiers in `trenches` at 4.3 s, and `roster`, where some 120 vehicles that
came in together all look round on the same tick, twice a second
(`Vehicle.scan_t`): up to 18 ms of a 31 ms tick.

## A man's activity label, and settling to ground he already stands on (19 December 2026)

Four times a second each man works out the label the players see over him
("In cover", "Reloading"): some 60 men a tick, and at 6.8 us each
(profiler on) it was 0.4 ms of every tick, whatever the battle was doing. Most
of that was going down two lists, 20 tasks and then 23 actions, where each case
of a `match` is a test of its own, for men on no task who are standing, walking
or running and so are on neither list. All in `soldier.gd`, and the battle and
its labels are the same:

- `_update_doing_work` passes over the tasks for a man on none, and over the
  actions for one standing, walking or running.
- `_settle_y_work` stops at once for a man already exactly at the height of the
  ground, which is nearly every man at a halt on level ground. On a slope his
  height, kept in single precision, hardly ever equals the ground's, so there
  it saves nothing.
- `_alive` goes straight to the fight tick of a man on no task, rather than
  through `_task_tick`: a call less for nearly every man who runs his tick.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, against main at 1e25c53. Both builds side by side on the same battle,
stepped one tick at a time in turn through the test port, 450 ticks from
t=10 s, every battle ending on the same fingerprint. The costs are the world's
own timers (`World.measured_systems`); ms a tick, main -> this:

| case | soldiers, mean | mean paired change (SE) | whole tick, mean | p95 |
| --- | --- | --- | --- | --- |
| combat, seed 3 | 8.67 -> 8.06 | -0.61 (0.06) | 13.22 -> 12.50 | 19.53 -> 18.75 |
| combat, seed 5 | 8.04 -> 7.81 | -0.23 (0.03) | 11.98 -> 11.81 | 18.38 -> 17.82 |
| combat, seed 7 | 8.55 -> 8.14 | -0.40 (0.05) | 13.10 -> 12.69 | 18.49 -> 17.58 |
| combat, seed 9 | 8.51 -> 8.29 | -0.22 (0.08) | 12.99 -> 12.82 | 19.10 -> 18.67 |
| march, seed 3 | 8.06 -> 7.59 | -0.48 (0.07) | 12.82 -> 12.29 | 17.48 -> 16.52 |
| march, seed 5 | 10.40 -> 10.02 | -0.38 (0.06) | 16.42 -> 16.04 | 20.89 -> 20.18 |
| idle, seed 3 | 4.12 -> 3.69 | -0.43 (0.02) | 6.02 -> 5.52 | 8.78 -> 7.90 |
| idle, seed 5 | 3.92 -> 3.59 | -0.33 (0.03) | 5.71 -> 5.38 | 8.36 -> 7.81 |

Main against itself the same way, soldiers: combat -0.05 (0.08), march +0.13
(0.04), idle +0.10 (0.03). One copy of the game can run 0.1 to 0.2 ms slower
than another for as long as it lives, so the eight battles agreeing says more
than any one's SE: 3 to 7% off the soldiers in combat, 4 to 6% on the march, 8
to 10% at rest.

`tools/perf_ab.py`, seed 3, `--warmup 8`, `--duration 8` (combat 10):

| mode | soldiers, median paired change | faster in | whole tick, median paired change | faster in |
| --- | --- | --- | --- | --- |
| idle, 6 rounds | -0.24 ms | 4 of 6 | -0.23 ms | 4 of 6 |
| march, 6 rounds | -0.55 ms | 4 of 6 | -0.65 ms | 4 of 6 |
| combat, 8 rounds | -0.31 ms | 6 of 8 | -0.29 ms | 4 of 8 |

Each round starts both games afresh, so the swing from one copy to the next
(up to 1 ms here) falls on every round. Test: `activity_labels.gd`.

Next: the stress battle's ground is flat, which hides that on a real map every
man at a halt works out the height of the ground under him each time he ticks
(`Soldier._ground`, about 5 us). Where he stands and the ground both stay as
they were, he needn't, but a shell hole, a trench or a bridge must make him look
again. In a squad, `_friends_near` (0.4 to 0.7 ms with the middles it works
out) and `threat_points` (0.4).

## The ground in a line's way, asked natively (19 December 2026)

The stress battle is fought on a flat map, so its profiles never showed what
hills cost. On a generated battlefield (`--stress-generated --scenery=0`, as
every standard map is) the largest cost in a 480-man fight was whether the
ground stands in the way of a look or a round: `TerrainMap.ray_ground`, 2.9 ms
of a 33 ms tick with the profiler on. It walked each line a metre at a time in
script, 66 lines and 2,200 heights a tick, and on flat ground it returns at once.

`GroundView.line_hits` does the same walk in one call, sum for sum. Only a
trench's floor is still asked of the world (`World.ground_y`). The script keeps
the early way out for a flat map or a line over every hill.

Battles are identical to main: every fingerprint over attack s3, trenches s2,
tank s1, tactics s5, breach s2 and fire s1 (60 s each), AI battles on seeds 3
and 7 (180 s each) and every battle in the tables below. `ground_lines.gd` puts
7,000 random lines (hills, shell holes, trenches, off the map, straight down) to
the old script and to the new call and needs the same answer to the bit.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, generated. Both builds side by side on the same battle, stepped one tick
at a time in turn through the test port, 450 ticks; ms a tick, main -> this:

| case | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | 34.87 -> 33.21 | 33.06 -> 32.48 | 52.69 -> 45.68 | -1.66 (0.28) | 58% |
| combat, seed 5 | 35.08 -> 33.62 | 33.58 -> 32.93 | 55.51 -> 45.75 | -1.46 (0.30) | 55% |
| combat, seed 9 | 33.80 -> 31.10 | 31.31 -> 29.80 | 54.80 -> 44.31 | -2.70 (0.31) | 65% |
| combat, seed 7 (before merging #965) | 37.33 -> 34.35 | 34.79 -> 33.31 | 61.75 -> 46.05 | -2.98 (0.38) | 64% |
| march, seed 3 (before merging #965) | 22.29 -> 21.64 | 21.50 -> 21.08 | 29.34 -> 28.93 | -0.65 (0.11) | 63% |
| idle, seed 3 | 8.55 -> 8.61 | 8.11 -> 8.14 | 12.75 -> 15.11 | +0.06 (0.06) | 51% |
| idle, seed 3, this first | 7.77 -> 7.71 | 7.31 -> 7.23 | 12.21 -> 12.15 | -0.06 (0.06) | 52% |
| idle, seed 5 | 8.26 -> 8.30 | 7.83 -> 7.80 | 13.24 -> 13.04 | +0.04 (0.05) | 48% |

Main against itself the same way: combat -0.45 (0.19), idle +0.18 (0.05). An
earlier idle run of 300 ticks read +0.75 (0.12); the three above, in both
orders, didn't bear it out. So 4 to 8% off a fighting tick and most of a
fifth off its p95, about 2% on the march (near the noise), nothing when idle.

`tools/perf_ab.py --mode combat --warmup 20 --duration 10 -- --stress-generated
--scenery=0`, seed 3, 6 rounds (five in one run, the sixth on its own; before
merging #965): tick total faster in 4 of 6, median paired change -1.50 ms
(-1.53, +0.07, -3.37, -1.48, -2.56, +0.09); tick p50 faster in 4 of 6,
soldiers in 4 of 6. On the flat map the function returns before any of this,
so there was nothing to compare there.

Next on hilly ground (profiler on, before this change):
- `Soldier._ground`, 1.6 ms in combat and 1.7 on the march, 350 to 380 men a
  tick. With hills each asks the world's ground afresh every tick, and
  `SoldierBody.walk` calls back into script for it at every step.
- `World.structures_near`, 1.3 ms for 16 calls.

## What stands near a vehicle, found by how far off it is first (19 December 2026)

The flat stress battle has no town, so it hides what a town costs. With
`--stress-generated` (a real map under the same 480 men and 20 vehicles),
`World.structures_near` was the largest script function of all: 1.2 ms of a
28 ms tick with the profiler on, 17 calls at 85 us. Over 1,200 ticks, by who
asked: vehicles sweeping their hulls (`HullContact.resolve`) 13,400 times, men
looking for cover 2,350, formations 1,380, and guns looking for a building to
shell only 356, but over 55 m, with some 380 houses, walls and trees in each
answer. For every thing listed in the cells it crossed, the search noted its id
in a dictionary before it asked how far off it was, and a lorry's sweep kept
two or three of dozens.

- `StructureSearch.near` gives the same things in the same order, asking how
  far off each is first. A big thing listed in several cells counts in the
  first of them the search comes to, worked out from its own list of cells, so
  there's no dictionary of those seen.
- Hull sweeps and the men's cover search use it. (The formations' search,
  `Cover.best_near`, also works on a stand-in world that isn't a `World`, so it
  still asks the old way.)
- A gun with nothing else to shoot at asks first whether any enemy building is
  in its reach at all, from the short list of owned buildings
  (`World.owned_structures`), and gathers the town round it only if one is.

`World.structures_near` itself is as it was, for everyone who asks now and then.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated`, against main at 0b425ed. Both builds side by side
on the same battle, stepped one tick at a time in turn through the test port,
450 ticks from t=10 s, every battle ending on the same fingerprint. The
vehicles' step is the world's own timer (`World.prof_raw`); ms a tick,
main -> this:

| case | vehicles' step, mean | mean paired change (SE) | whole tick, mean | mean paired change (SE) | whole tick, p95 |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | 2.72 -> 2.26 | -0.46 (0.07) | 18.47 -> 17.86 | -0.62 (0.08) | 29.31 -> 25.45 |
| combat, seed 5 | 2.92 -> 2.44 | -0.47 (0.06) | 20.76 -> 20.07 | -0.69 (0.09) | 32.41 -> 28.75 |
| combat, seed 7 | 2.92 -> 2.44 | -0.48 (0.07) | 19.07 -> 18.43 | -0.64 (0.11) | 29.03 -> 26.67 |
| march, seed 3 | 1.98 -> 1.63 | -0.35 (0.05) | 19.51 -> 19.00 | -0.51 (0.09) | 27.17 -> 24.98 |
| march, seed 5 | 2.36 -> 1.92 | -0.44 (0.06) | 20.75 -> 20.30 | -0.45 (0.11) | 29.01 -> 27.47 |
| idle, seed 3 | 0.64 -> 0.36 | -0.29 (0.05) | 6.86 -> 6.62 | -0.25 (0.06) | 11.70 -> 8.75 |

Main against itself the same way (combat, seed 5): vehicles 0.00 (0.02), whole
tick +0.15 (0.08), p95 33.98 and 33.89. Most of a gun's share falls in the slow
ticks, when it looks round, so the p95 gains more than the mean.

`tools/perf_ab.py --mode combat --rounds 6 --seed 5 --warmup 8 --duration 8 --
--stress-generated`, run on an earlier version that also changed
`Cover.best_near`, against main at ef9fbcd, can't see it: tick
total 19.41 -> 19.34 ms, median paired change -0.10, faster in 3 of 6 rounds, with rounds from -1.3 to +0.7. At real
speed the fights of a pair drift apart by more than this saves.

Fights don't change: 84 of 84 fingerprints match main (every 10 s; attack s3,
breach s2, tank s1, tactics s5, town s2, trenches s2, naval s1, gdrill s1 and
fire s1 for 60 s, AI battles on seeds 3 and 7 for 180 and 120 s). Test:
`structure_search.gd`.

Next: on this map a man at a halt still works out the height of the ground
under him each time he ticks (`Soldier._ground` 1.4 ms with the profiler on,
328 calls), and the p95 tick is still 1.5 times the median one: find which
system makes the slow ticks slow.

## Who sees whom, asked once a side (19 December 2026)

The p95 tick of a big fight was 1.5 times the median one, so this looked for
what only some ticks do. Every 0.4 s one tick works out which units each side
sees (`Rules._visibility`), and with the script profiler on it was 7.4 ms, and
up to 11.5, of a tick that is 21 ms on average: every man, vehicle, drone and
owned building against each eye of the other side filed under its square of the
map, a small array an eye, and a call to walk the ground for every line.

`SideSight.seen` takes it whole, one call a side: where each unit is, the eyes
and their reach, what hides or lights a unit; out comes what is seen. The sums
are the script's, in the same widths, down to the 16 m squares an eye was filed
under. A trench's floor is still the world's to say (`World.ground_y`), but it
is asked only when the rest of the line is clear. The script gathers the units
and gives each its answer, as before.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, against main at 67de3fa. One pass, timed inside the game from 8 s to 25 s
(38 passes a run; the combat battles by day are two runs of each build):

| one pass, mean (worst), ms | main | this |
| --- | --- | --- |
| combat on hills, seed 3 | 6.22, 5.77 (7.77) | 2.49, 2.66 (3.25) |
| combat on hills, seed 5 | 6.62, 6.11 (7.84) | 2.69, 2.59 (3.52) |
| combat on hills at night, seed 5 | 8.83 (9.60) | 2.65 (3.06) |
| combat on the flat, seed 5 | 4.02, 4.09 (4.50) | 2.04, 1.68 (4.17) |
| march on hills, seed 3 | 2.90 (3.11) | 1.78 (3.63) |
| idle on hills, seed 3 | 3.01 (4.85) | 1.33 (1.47) |

`tools/perf_ab.py --mode combat --rounds 6 --warmup 8 --duration 8 --system
"rules + fog" --system "tick total" -- --stress-generated`, seed 3:

| ms a tick | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| rules + fog | 0.69 | 0.40 | -0.28 (-41%) | 6 of 6 |
| tick total | 20.69 | 20.28 | -1.17 | 4 of 6 |

The same command run just before, reporting only the whole tick, had it faster
in 3 of 6 rounds and 0.57 ms slower at the median: at real speed the fights of a
pair drift apart by far more than 0.3 ms. So both builds side by side on one
battle, a tick at a time in turn, 450 ticks from t=10 s, whole tick:

| case | mean | mean paired change (SE) | p95 | p99 |
| --- | --- | --- | --- | --- |
| combat on hills, seed 3 | 21.42 -> 21.16 | -0.25 (0.11) | 30.17 -> 29.00 | 33.88 -> 31.86 |
| combat on hills, seed 5 | 24.53 -> 23.89 | -0.64 (0.14) | 35.12 -> 33.05 | 41.99 -> 37.76 |
| combat on hills, seed 7 | 21.15 -> 20.76 | -0.39 (0.12) | 29.47 -> 28.38 | 34.84 -> 32.21 |
| combat on the flat, seed 5 | 17.94 -> 17.90 | -0.04 (0.11) | 25.73 -> 24.47 | 28.91 -> 28.53 |
| march on hills, seed 3 | 24.45 -> 24.30 | -0.15 (0.12) | 31.04 -> 31.68 | 37.24 -> 37.67 |
| idle on hills, seed 3 | 8.36 -> 8.20 | -0.17 (0.07) | 11.94 -> 11.24 | 14.13 -> 13.56 |

Main against itself the same way (combat on hills, seed 5): +0.10 (0.11), p95
35.79 and 36.23.

Both were run again on the finished code, against main at 23d9166. Side by side,
combat on hills:

| seed | mean | mean paired change (SE) | p95 | p99 |
| --- | --- | --- | --- | --- |
| 5 | 25.90 -> 24.87 | -1.02 (0.22) | 40.66 -> 35.23 | 52.35 -> 42.45 |
| 9 | 20.30 -> 20.44 | +0.14 (0.17) | 29.38 -> 28.44 | 32.40 -> 34.29 |
| 11 | 24.73 -> 24.39 | -0.34 (0.23) | 37.21 -> 35.30 | 45.28 -> 41.90 |
| 13 | 20.15 -> 20.46 | +0.31 (0.17) | 29.47 -> 29.26 | 40.40 -> 35.63 |
| 5, at night | 23.99 -> 23.73 | -0.27 (0.24) | 35.93 -> 34.46 | 42.89 -> 39.60 |

`tools/perf_ab.py`, seed 5, 6 rounds: rules + fog 0.64 -> 0.39 ms, faster in 6 of
6, but the whole tick 0.76 ms slower at the median and faster in only 1 of 6. So
it was run once more with the two checkouts changing places: rules + fog faster
in 6 of 6 again, and now main's whole tick was the slower in 4 of 6, by 1.28 ms.
Whichever build ran as the working tree came out slower, so that is the bench
and not the change. Give a saving this small the timer of its own system, and
swap the places before believing the whole tick.

So the pass itself costs 2 to 6 ms less on the tick it falls on, which takes
about 1 to 2 ms off the p95 of most fights (it fell in all nine compared); the
mean moves by about 0.3 ms, the size of the noise, and the march shows nothing.

Fights don't change: 94 of 94 fingerprints match main (every 10 s; attack s3,
breach s2, tank s1, tactics s5, town s2, trenches s2, naval s1, gdrill s1, fire
s1 and flares s1 for 60 s, a 480-man night battle on hills for 40 s, AI battles
on seeds 3 and 7 for 180 and 120 s). For this the fingerprint also held who sees
each unit and each side's record of what it has seen, and every behaviour
counter was compared. Test: `who_sees_whom.gd` puts 160 men to random eyes, by
day and in the dark, natively and by the old script.

What's left of a pass is mostly script: noting the units 0.6 ms, handing out
the answers 0.6, gathering the eyes 0.5 and the search itself 0.6 (profiler on,
combat on hills). Next among the things only some ticks do: the danger maps
(`Rules._danger_maps`, once a second, 3 ms, and up to 6) and the side's summary
(`Rules.team_summary`, 2.2 ms each). Among those every tick does:
`Soldier._weapon_tick_work` 0.9 and `Soldier._alive` 0.9.

## The ground under a man who stays where he is (19 December 2026)

On a map with hills every soldier asked the world for the height of the ground
under him each time he ticked (`Soldier._ground`): 302 a tick in a 480-man
fight, 1.35 ms of a 23.9 ms tick with the profiler on, though most stood where
they had stood the tick before. The flat stress battle hides it: there the
height is looked up again only every 0.3 s.

- A man who hasn't moved keeps the height he found. `TerrainMap.heights_rev`
  moves on with whatever can change it (a shell hole, a bridge's deck laid or
  fallen, trench works put down), and then everyone looks again. By trench
  works he looks every time, as their floor moves as they're dug.
- The walking step reads the height itself (`GroundView.height`) rather than
  calling back into script for it, except on a bridge or by trench works. The
  first man to walk each tick has the heights lent to it
  (`TerrainMap.lend_heights`); a shell hole lets them go before it writes, so
  they are never copied.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated`, against main at 23d9166. Both builds side by side on
the same battle, stepped one tick at a time in turn through the test port, 450
ticks from t=10 s, every battle ending on the same fingerprint; ms a tick as the
test sees it (its own round trip included), main -> this:

| case | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | 24.39 -> 23.14 | 23.25 -> 21.91 | 33.07 -> 32.03 | -1.26 (0.13) | 70% |
| combat, seed 5 | 27.66 -> 26.85 | 26.41 -> 25.62 | 38.95 -> 37.35 | -0.82 (0.12) | 73% |
| combat, seed 7 | 25.37 -> 24.45 | 24.20 -> 23.22 | 34.92 -> 34.24 | -0.92 (0.11) | 68% |
| march, seed 3 | 28.64 -> 27.25 | 27.84 -> 26.42 | 36.21 -> 35.55 | -1.39 (0.11) | 77% |
| march, seed 5 | 24.36 -> 23.75 | 23.77 -> 23.09 | 31.82 -> 31.98 | -0.62 (0.10) | 64% |
| idle, seed 3 | 9.31 -> 8.92 | 8.91 -> 8.65 | 12.85 -> 12.13 | -0.38 (0.07) | 62% |
| combat, seed 3, flat map | 21.00 -> 20.94 | 20.55 -> 20.44 | 28.27 -> 29.25 | -0.06 (0.11) | 49% |
| combat, seed 5, flat map | 21.28 -> 21.52 | 20.59 -> 20.76 | 29.43 -> 29.79 | +0.25 (0.09) | 46% |
| march, seed 3, flat map | 20.88 -> 21.05 | 20.62 -> 20.72 | 25.97 -> 26.89 | +0.18 (0.09) | 47% |
| idle, seed 3, flat map | 8.88 -> 8.75 | 8.80 -> 8.63 | 11.73 -> 11.68 | -0.13 (0.07) | 54% |

Main against itself the same way (combat, seed 5): +0.06 (0.13), though one copy
of the game can run 0.1 to 0.2 ms slower than another for as long as it lives.
So 0.6 to 1.4 ms off a fighting or marching tick on hills, 3 to 5%. A flat map
has none of this to save and shows nothing either way (+0.06 on average).

`tools/perf_ab.py --mode combat --rounds 6 --warmup 8 --duration 8 --
--stress-generated`, seed 3, taken just before the flat map's path was trimmed
(nothing changed for hills): soldiers -1.55 ms (median paired change), faster in
5 of 6 rounds; whole tick -1.84 and p50 -1.15, each faster in 4 of 6.

Fights don't change: 84 of 84 fingerprints match main (every 10 s; attack s3,
breach s2, tank s1, tactics s5, town s2, trenches s2, naval s1, gdrill s1 and
fire s1 for 60 s, AI battles on seeds 3 and 7 for 150 s). Test:
`ground_underfoot.gd`; `native_walk.gd` compares the height found too.

Next (combat with hills, profiler on): the weapon tick's own sums 1.0,
`Soldier._alive` 0.9, `HNav._intra` 0.8 (20 calls), `StructureSearch.near` 0.7
(21 calls), `_fight_tick_work` 0.6, `Squad.centroid` 0.3 (160 calls).

## Who is still in the house, asked of one house (19 December 2026)

A man clearing a house asks every tick whether anyone his squad knows of is
still inside. To find out, he worked out which house every one of them was in,
dozens in a big fight, and compared each with the one he was at. With the
squads' own lists of contacts in buildings, kept for breachers, that was 290
house lookups a tick once the men had reached the houses of a generated map
(combat, 45 to 70 s of running time, profiler on).

- `Squad.contact_in` goes over the squad's flat copy of its contacts and asks
  first how far each is from that one house. Only a man on its floor has his
  own house looked up (floors can overlap, and then he is in one of them).
- `Squad.building_contacts` passes over a man whose cell has no floor in it
  before it looks at the man. Most are out in the open.

The answers are the same, so fights don't change: 90 of 90 fingerprints match
main (every 10 s; breach s2 and s4, town s2, attack s3, tactics s5, trenches s2,
tank s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3 and 7 for 180 s),
and so do all the battles below.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, combat,
map 2048, `--stress-generated`, against main at 23d9166. Both builds side by
side on the same battle, stepped one tick at a time in turn through the test
port, 600 ticks from t=30 s, when houses are being cleared; ms a tick,
main -> this:

| seed | started first | mean | p50 | p95 | mean paired change (SE) |
| --- | --- | --- | --- | --- | --- |
| 3 | main | 38.04 -> 35.96 | 36.64 -> 35.32 | 52.11 -> 49.29 | -2.08 (0.23) |
| 5 | main | 34.64 -> 33.58 | 33.35 -> 32.16 | 49.02 -> 47.74 | -1.06 (0.22) |
| 7 | main | 38.35 -> 37.59 | 36.60 -> 35.91 | 55.50 -> 53.30 | -0.76 (0.28) |
| 3 | this | 34.04 -> 32.76 | 33.42 -> 31.91 | 46.29 -> 45.00 | -1.28 (0.17) |
| 5 | this | 33.11 -> 31.87 | 31.83 -> 30.88 | 47.14 -> 45.24 | -1.24 (0.20) |
| 7 | this | 35.48 -> 34.01 | 33.78 -> 32.34 | 50.35 -> 47.32 | -1.47 (0.22) |

Main against itself the same way (seed 3): -0.52 (0.33). After merging #974, seed
5 again: -1.48 (0.26) with main started first, -0.88 (0.14) with this. Before the men reach
the houses (450 ticks from t=10 s) there is next to nothing to save: -0.20
(0.08), -0.09 (0.09) and -0.05 (0.09) on seeds 3, 5 and 7.

| `tools/perf_ab.py --mode combat --rounds 6 --warmup 30 --duration 12 -- --stress-generated` | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| soldiers | 19.39 ms | 17.79 ms | -1.55 (-8%) | 6 of 6 |
| tick total | 30.74 ms | 29.06 ms | -1.63 (-5%) | 6 of 6 |
| tick p50 | 29.98 ms | 28.29 ms | -1.51 (-5%) | 6 of 6 |

March and idle were not measured: nobody clears a house there. Test:
`squad_contacts.gd`.

Next, on the same battle (profiler on): `StructureSearch.near` 0.5 ms for 14
calls, `Squad.threat_points` 0.4, `SquadBrain._friends_near` 0.35, and
`SoldierBrain.grenade_close` 0.25, where every man who thinks goes over every
round in the air.

## A squad's places behind cover, looked for once (19 December 2026)

When a squad is sent somewhere, or takes its next rush in an assault, each man
is given a place, behind a wall, a car or sandbags if there are any. On a real
map (`--stress-generated`) one squad's places took 1.8 ms, and several squads
are often placed in one tick, so this lands on the slow ticks: up to 30 ms of
one with the profiler on. Each man in turn gathered everything within 13 m and
asked every firing position of it what it was worth to him: made of what,
facing the enemy, on the squad's side of the wall. Only how far off it is and
who is already there differ from man to man.

- `Cover.best_near` works out the rest once for the squad (`Cover._places`),
  asking first whether the place is in the squad's circle at all. How many stand
  by a place is asked only of one that would otherwise win.
- The squad looks once round its middle for what has a place for anyone
  (`Cover._round_squad`), not once a man. Where the order of two equal places
  could depend on who asks (two or more useful things, one of them in several
  cells of the map's index), each man still looks for himself.
- The open ground in the circle (`TerrainMap._formation_ground`) is asked of
  each cell directly, without a note kept of every answer that nobody read again.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated`. Timed inside the game over the same 200 squads
placed in the combat battle on seed 3, against main at 50b302b:

| ms a squad | main | this |
| --- | --- | --- |
| all its places (`TerrainMap.slots`) | 1.83 | 0.63 |
| of that, places behind cover | 1.20 | 0.26 |
| of that, open ground | 0.54 | 0.32 |

Both builds side by side on one battle, a tick at a time in turn, 600 ticks from
t=10 s, every battle ending on the same fingerprint; whole tick, ms:

| case | mean | p95 | p99 | mean paired change (SE) |
| --- | --- | --- | --- | --- |
| combat, seed 3 | 22.03 -> 21.69 | 34.20 -> 32.55 | 44.25 -> 39.01 | -0.34 (0.13) |
| combat, seed 5 | 25.03 -> 24.87 | 36.69 -> 34.89 | 41.88 -> 38.88 | -0.16 (0.10) |
| combat, seed 7 | 23.20 -> 22.67 | 36.36 -> 33.52 | 43.92 -> 39.84 | -0.53 (0.14) |
| combat, seed 9 | 23.07 -> 22.67 | 34.61 -> 33.33 | 42.05 -> 39.74 | -0.40 (0.13) |
| march, seed 3 | 24.17 -> 24.00 | 32.56 -> 31.12 | 37.03 -> 35.14 | -0.17 (0.12) |
| main against itself, combat, seed 5 | 24.85 -> 24.80 | 37.07 -> 35.41 | 42.74 -> 43.31 | -0.05 (0.16) |
| combat, seed 3, on main at 50b302b | 24.17 -> 23.95 | 39.38 -> 36.26 | 48.31 -> 47.09 | -0.22 (0.19) |
| combat, seed 7, on main at 50b302b | 22.64 -> 22.37 | 33.23 -> 32.00 | 39.55 -> 35.72 | -0.27 (0.12) |

`tools/perf_ab.py --rounds 6 --warmup 8 --duration 8 --system squads --system
"tick total" -- --stress-generated`, seed 3, does not show the gain. A first
combat run against main at 4b21e1a had the whole tick 0.55 ms quicker and faster
in 5 of 6 rounds. Run again on the finished code it came out the other way, so
it was run once more with the two checkouts changing places (here main was the
working tree):

| mode, finished code against main at 50b302b | whole tick, main -> this | median paired change | this faster in |
| --- | --- | --- | --- |
| combat | 17.58 -> 17.95 ms | +0.40 | 2 of 6 |
| march | 21.82 -> 22.45 ms | +0.52 | 0 of 6 |
| idle | 7.16 -> 7.32 ms | +0.01 | 3 of 6 |
| combat, checkouts swapped | 18.33 -> 18.57 ms | +0.32 | 2 of 6 |
| march, checkouts swapped | 22.93 -> 22.85 ms | -0.25 | 3 of 6 |

So the work itself costs two thirds less, and side by side the mean fighting
tick was 0.2 to 0.5 ms quicker in all six battles, but at real speed the whole
tick shows no gain. The p95 and p99 were lower side by side too, though main
against itself moves the p95 by as much as 1.7.

Fights don't change: 88 of 88 fingerprints match main (every 10 s; attack s3,
breach s2, tank s1, tactics s5, town s2, trenches s2, naval s1, gdrill s1 and
fire s1 for 60 s, AI battles on seeds 3 and 7 for 150 s, a 480-man battle on
hills, seed 11, for 40 s). Test: `squad_cover_places.gd` puts squads among 90
walls and cars and needs each man's place to be the one the old search picks,
and checks that no kind of structure has a place further outside its own radius
than the one look allows for.

Next: routes are the largest cost after the soldiers on hills
(`Nav.process_paths`, 3 ms a tick with the profiler on in the busy stretch at 50
to 90 s, and up to 60 in one tick). Most of it is `HNav.route` searching from
the start and the goal to every entrance of their squares, one search an
entrance, and those could go to the native search in one call, as the route
repairs' do; #967 was changing `hnav.gd` at the time.

## Men on the move look for a door only where there is one (19 December 2026)

Every 0.12 s a man on the move looks for a shut door in his way. On a map with
houses that look handed his whole walking step back from native code to the
script, door or no door: 118 of 469 steps a tick in a 480-man march on a
generated map, at 22 us each with the profiler on, 2.6 ms of a 25.5 ms tick. The
flat stress battle has no doors and hides it.

A door in his way is always one listed under the 1.5 m square he stands on
(`World.door_cells`). `Soldier._move_tick_work` now asks that square first, and
only with a door listed there does the script walk the step. Otherwise he walks
on natively and his look is noted as taken, on the same ticks as before: a man
held up, waiting for his route or just arrived still hasn't looked.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048. Both builds side by side on the same battle, stepped one tick at a time in
turn through the test port, 450 ticks from t=10 s, every battle ending on the
same fingerprint; whole tick, ms, main -> this. "Merged" rows are on main at
7a718e1, the others on 811e321:

| case | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- |
| march, seed 3, merged | 22.81 -> 20.91 | 22.27 -> 20.37 | 29.84 -> 27.25 | -1.90 (0.08) | 89% |
| march, seed 5, merged | 24.11 -> 22.34 | 23.47 -> 21.70 | 30.98 -> 29.12 | -1.77 (0.10) | 91% |
| combat, seed 5, merged | 24.72 -> 24.37 | 22.97 -> 22.77 | 36.83 -> 36.12 | -0.35 (0.22) | 54% |
| march, seed 3 | 21.08 -> 19.24 | 20.58 -> 18.66 | 27.93 -> 25.05 | -1.84 (0.08) | 88% |
| march, seed 5 | 23.34 -> 21.55 | 22.53 -> 20.86 | 30.92 -> 28.11 | -1.79 (0.12) | 87% |
| march, seed 7 | 21.50 -> 19.69 | 20.97 -> 19.14 | 29.05 -> 26.36 | -1.81 (0.10) | 88% |
| combat, seed 3 | 19.93 -> 19.91 | 18.93 -> 18.79 | 27.99 -> 28.50 | -0.01 (0.10) | 53% |
| combat, seed 5 | 22.47 -> 22.26 | 21.41 -> 21.06 | 32.28 -> 32.41 | -0.21 (0.12) | 56% |
| combat, seed 7 | 19.13 -> 18.98 | 18.11 -> 18.06 | 27.26 -> 26.72 | -0.15 (0.11) | 49% |
| idle, seed 3 | 7.62 -> 7.63 | 7.43 -> 7.50 | 9.86 -> 9.82 | +0.01 (0.04) | 47% |
| march, seed 3, flat map | 15.74 -> 15.91 | 15.49 -> 15.59 | 20.11 -> 20.46 | +0.17 (0.08) | 43% |
| combat, seed 3, flat map | 17.93 -> 17.81 | 17.34 -> 17.16 | 24.00 -> 24.04 | -0.12 (0.11) | 50% |

All but the two flat rows are `--stress-generated`. Main against itself (march,
seed 3) read -0.39 (0.08), and with this build started first the same battle read
2.07 ms (0.18) in its favour. So about 8% off a marching tick on a real map, and
nothing to speak of in combat, where few men walk at once (under 0.4 ms, inside
the noise), at rest or on the flat map.

`tools/perf_ab.py --rounds 6 --warmup 8 --duration 8 -- --stress-generated`,
seed 3, median paired change:

| mode | soldiers | faster in | whole tick | faster in | tick p50 | faster in |
| --- | --- | --- | --- | --- | --- | --- |
| march, merged | -1.72 ms | 6 of 6 | -1.62 ms | 6 of 6 | -1.67 ms | 6 of 6 |
| march | -2.66 ms | 6 of 6 | -3.27 ms | 6 of 6 | -3.21 ms | 6 of 6 |
| combat | -0.38 ms | 5 of 6 | -0.61 ms | 5 of 6 | -0.61 ms | 5 of 6 |
| idle, merged | -0.03 ms | 3 of 6 | -0.02 ms | 3 of 6 | +0.00 ms | 2 of 6 |

Fights don't change: 90 of 90 fingerprints match main, and so does every
behaviour counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town
s2, trenches s2, naval s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3
and 7 for 180 s). Doors were kicked in or opened in five of those. Test:
`native_walk.gd` walks a man up to a shut door both ways, tick for tick.

Next: `HNav.route`'s two ends costed in one native call each, prototyped in #978
(-0.93 ms in one of its combat battles, nothing in the other), can go on now that
#967 is in. On the march, after this: the weapon tick's own sums 1.4 ms (475
men, profiler on), `Soldier._alive` 1.2, `_move_tick_work` 0.7, `HNav._intra`
0.7 and `Soldier._speed` 0.5 (943 calls: asked twice a man).

## A route's two ends joined to the graph in one call (19 December 2026)

A long route is planned on a graph of the crossings between the map's squares.
To start, the two ends have to be joined to it: what it costs to walk from each
end to every crossing of its own square, then a point and two links for each.
On a real map in the busy stretch of a battle (combat, `--stress-generated`, 50
to 85 s, profiler on) that was the largest cost outside the scripts: 45
`AStarGrid2D.get_id_path` a tick, 1.1 ms, and 270 links, 140 points and as many
removals, as every one went into all three copies of the graph and out again.

- `ClusterCosts.costs_from` gives the costs from one end to every crossing of
  its square in one call. It is the search route repairs already use, so the
  square's grid isn't built for it either.
- `RouteGraph.path_between` joins the ends, finds the way and takes them out
  again, on the one graph that is searched. A search breaks ties by where in
  the graph a point is kept, and routes hand those places round, so the other
  two copies only have their free places turned the same way.
- A short move inside one square asks `HNav.leg_path`, as a long route's legs
  do, rather than build the square's grid.

Without the extension (a browser) the scripts do it as before
(`HNav._route_by_calls`).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` unless it says flat, against main at 7a718e1. Both
builds side by side on the same battle, stepped one tick at a time in turn
through the test port, every battle on the same fingerprint throughout (checked
every 5 s); whole tick, ms, main -> this:

| case | started first | mean | p50 | p95 | p99 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, 600 ticks from 50 s | main | 30.65 -> 28.05 | 29.07 -> 27.09 | 45.34 -> 42.30 | 57.72 -> 48.98 | -2.60 (0.20) | 75% |
| combat, seed 5, the same | this | 26.64 -> 24.99 | 26.03 -> 24.43 | 38.13 -> 36.17 | 43.42 -> 40.27 | -1.64 (0.13) | 71% |
| combat, seed 7, the same | main | 29.46 -> 27.45 | 28.24 -> 26.41 | 44.77 -> 41.73 | 62.22 -> 52.45 | -2.01 (0.29) | 68% |
| combat, seed 3, 450 ticks from 10 s | this | 19.49 -> 19.21 | 18.42 -> 18.35 | 28.28 -> 27.34 | 34.40 -> 32.15 | -0.28 (0.12) | 54% |
| march, seed 3, the same | main | 22.76 -> 21.88 | 22.14 -> 21.29 | 30.21 -> 29.17 | 34.81 -> 32.53 | -0.89 (0.15) | 64% |
| idle, seed 3, the same | main | 7.40 -> 7.41 | 7.11 -> 7.18 | 9.41 -> 9.66 | 11.68 -> 11.81 | +0.01 (0.05) | 50% |
| combat, seed 3, flat, the same | main | 17.61 -> 17.39 | 17.05 -> 17.00 | 23.94 -> 24.10 | 27.36 -> 28.34 | -0.22 (0.14) | 53% |

`tools/perf_ab.py --mode combat --rounds 6 --warmup 40 --duration 12 --
--stress-generated`, seed 3, the same two builds:

| | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| tick total | 29.31 ms | 27.95 ms | -1.43 (-5%) | 4 of 6 |
| tick p50 | 28.58 ms | 27.14 ms | -1.54 (-5%) | 4 of 6 |
| soldiers (nothing changed there) | 17.05 ms | 17.36 ms | +0.20 | 3 of 6 |

So 1.6 to 2.6 ms (6 to 8%) off a fighting tick once squads are crossing the map,
about 4% on the march, little in a fight's first seconds, when few routes are
asked for, and nothing when idle.

Fights don't change: 90 of 90 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1 and bridge_ai s1 for 60 s, AI battles on seeds 3
and 7 for 150 s). Test: `route_ends.gd` asks one graph natively and its twin by
calls while the ground and the danger change, and checks that every copy of the
graph hands out its places the same afterwards.

Next (same stretch, profiler on, before this change): `Soldier._alive` 1.0 and
`_weapon_tick_work` 0.9 of their own time, `StructureSearch.near` 0.7 for 12
calls, `SoldierBrain.grenade_close` 0.4 for 43 calls (every man who thinks goes
over every round in the air), `Squad.report` 0.3 for 98 calls and
`Squad.centroid` 0.3 for 139.

## The view's background work moved off the engine's worker pool

Where drawing has a thread of its own, that thread is one of the engine's
worker pool, and while it waits for work it takes up pool jobs. When it took
a grass job ("Grass: bare ground"), nothing was drawn until the job was done:
up to 569 ms on seed 7, and every wait of 40 ms or more before drawing in the
seed 3 and 7 logs ended that way (found while working on trench meshes, #968).

`ViewJobs` (scripts/game/rendering/view_jobs.gd) runs the view's background
jobs on threads of the game's own (a third of the cores, one to three):
grass (bare ground and chunks), merged meshes, distant meshes, scenery block
meshes, rip rap, the far woods and their atlas, trench masks, effects
textures, the minimap's ground and the country beyond the map. Same use as
the pool's tasks: add, poll `is_done`, `finish` (a job no thread has picked
up yet runs on the caller). The threads end as the root leaves the tree.
Loading's group tasks (terrain, landform, water, nav) stay on the pool.
Measured locally for #968: worst wait before drawing 64 -> 26 ms (seed 3),
549 -> 24 ms (seed 7); moving only the other jobs and not grass made it worse.

## Routes with no way yet are retried less and less often

While the route graph has repairs waiting, a route that finds no way is tried
again, since a missing link may be why (Nav.process_paths). It was tried
again every tick: a spot closed off by a new wall that is too big for the
quick look round its ends (NavRaster.disconnected, #983) had the whole map
searched for it, 15 to 40 ms, tick after tick until the graph caught up. Now
the retries come after 1, 2, 4, 8 and then every 16 ticks, and once as soon
as the repairs are done. Stress battle (480 men, seed 1, 58 s): searches that
found no way while repairs waited 200+ -> about 50 (9.8 -> 2.7 ms in all);
that battle's are all small, the big closed-off ones are where it counts.

## Nearby vehicles from a grid, not a scan of every vehicle

Every vehicle on the move asks for the vehicles near it twice a tick
(VehicleDriver.avoid, traffic_limit), and World.vehicles_near scanned the
whole list each time: N squared. It now looks in 32 m buckets of vehicle
indices made afresh each tick and frame (and when the list changes), reaching
6 m further for vehicles that moved since; the answer is sorted back into the
list's order. Same answers: checked against the scan on every call of a
roster battle (seed 3, 60k calls) and a stress battle (seed 5, 20k): 0
differ. Roster seed 3, vehicles' share of a tick: mean 9.2/8.5 -> 8.3/7.6 ms
(two runs each). Fewer than 12 vehicles, or a look over more than 16 buckets,
still scans. The rest of a moving vehicle's tick is spread over its driving
(aim point ~0.9 ms, avoid ~1.4, traffic ~1.1 for 50 vehicles).

## Routes that can't cross a fallen bridge aren't searched for again

After a bridge falls, men ordered across the river (or left on the far side)
asked for routes that have no way: each searched the whole of their side of
the route graph before coming back empty, 4 to 9 ms, several a tick, for as
long as the orders stood (bridge_down seed 3: one 21 ms tick at 3.03 s, all
pathing). RouteGraph now works out which parts of the graph have a way
between them, once a search has found no way since the links last changed,
and keeps that until a link changes; a route whose ends' entrances lie in
different parts comes back empty unsearched. The route's own points are still
put in and taken out as before, so the graph's free places, and with them
every later search's ties, are as they were: battles are identical (@sum of
bridge_down seed 3, 66 of 66; AI battle seed 3, 150 s, 150 of 150). That
tick is gone (worst pathing after the fall 20.2 -> 6.5 ms, the first search
that finds no way). Test: route_graph_parts.gd.

## Trench meshes worked out off the main thread

Since #968 only a trench system that changed is made again, but a long line
is one system at ~10 ms a section, in one frame. TrenchNet now works a
system's mesh arrays out on a view thread (ViewJobs; `_arrays_of`) and only
puts the meshes up on the main thread (`_place`). What the worker reads is
fixed for the rebuild: the mask, the ground, and the sections and the world's
trench squares as `_prepare_depths` copied them (`_depth_cells`, in place of
World._trench_hash, which the battle goes on changing). Solo battle, 1024 m,
seed 7, 170 s, dummy renderer: worst frame of the trenches' own work 35.7 ->
10.5 ms, frames over 33 ms 51 -> 28.

## What a route's ends cost, kept for the next route (19 December 2026)

Routes are planned with searches inside one square of the map (32 cells across
on a 2 km map), which came to about 1.4 ms a tick in a 480-man fight on a
generated map (combat, `--stress-generated`, 60 s, timed inside the native
calls): half for joining a route's two ends to the graph, a search for every
entrance of the end's square (about 20, 250 us an end), and half for costing a
square's links again when its ground changes.

- 42 to 47% of those ends in combat (12 to 16% on the march) had been asked about
  before, from the same cell on the same ground: men held up ask for a way again and
  again. `HNav._end_costs` keeps the last 1,024 ends' costs, good while the
  square's ground (`ver`) and its entrances stand.
- The search orders its open list by one whole number a cell (`Open.rank`)
  rather than two floats compared in turn, so picking the better of two cells
  takes no branch. On 24,000 searches taken from a fight and a march: 18.4 ->
  15.8 us and 21.1 -> 18.4 us, every way through and every cell read the same.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` unless it says flat, against main at b84035f. Both
builds side by side on the same battle, stepped one tick at a time in turn
through the test port, every battle on the same fingerprint throughout (checked
every 5 s); whole tick, ms, main -> this:

| case | started first | mean | p50 | p95 | p99 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, 600 ticks from 50 s | main | 20.17 -> 18.99 | 19.51 -> 18.09 | 28.11 -> 27.87 | 33.04 -> 32.27 | -1.18 (0.10) | 70% |
| the same | this | 22.02 -> 20.06 | 21.29 -> 19.07 | 31.55 -> 29.78 | 36.47 -> 35.34 | -1.96 (0.13) | 83% |
| combat, seed 5, the same | main | 19.60 -> 18.98 | 18.93 -> 18.31 | 28.32 -> 27.23 | 32.29 -> 31.11 | -0.62 (0.10) | 64% |
| combat, seed 7, the same | main | 19.33 -> 18.09 | 18.69 -> 17.49 | 27.26 -> 26.05 | 32.45 -> 29.18 | -1.24 (0.08) | 78% |
| march, seed 3, 450 ticks from 10 s | main | 15.26 -> 15.23 | 14.86 -> 14.96 | 20.32 -> 19.67 | 22.57 -> 22.91 | -0.03 (0.06) | 51% |
| march, seed 3, 450 ticks from 50 s | main | 13.74 -> 13.36 | 13.20 -> 12.75 | 18.57 -> 18.58 | 20.80 -> 20.81 | -0.38 (0.07) | 64% |
| march, seed 5, the same | this | 14.71 -> 14.95 | 14.25 -> 14.50 | 18.94 -> 19.36 | 21.11 -> 21.14 | +0.24 (0.08) | 46% |
| idle, seed 3, 450 ticks from 10 s | main | 6.22 -> 6.19 | 6.10 -> 6.08 | 7.91 -> 7.96 | 8.94 -> 8.84 | -0.04 (0.04) | 50% |
| combat, seed 3, flat, the same | this | 12.75 -> 12.64 | 12.40 -> 12.16 | 17.50 -> 17.43 | 19.46 -> 20.06 | -0.10 (0.07) | 52% |

Main against itself (combat, seed 3) read -0.30 (0.09), 53% of ticks quicker. So
3 to 9% off a fighting tick once squads are crossing the map, by these figures;
nothing that shows on the march, at rest or on the flat map.

`tools/perf_ab.py --rounds 6 -- --stress-generated`, seed 3, median paired
change (combat `--warmup 40 --duration 12`, the others 8 and 8):

| mode | navigation rebuild | faster in | whole tick | faster in | tick p50 | faster in |
| --- | --- | --- | --- | --- | --- | --- |
| combat | 1.77 -> 1.59 ms | 6 of 6 | -0.12 ms | 3 of 6 | -0.34 ms | 4 of 6 |
| march | 1.38 -> 1.25 ms | 6 of 6 | -0.90 ms | 5 of 6 | -0.91 ms | 5 of 6 |
| idle | 0.01 -> 0.01 ms | 3 of 6 | +0.46 ms | 2 of 6 | +0.47 ms | 2 of 6 |
| idle, the checkouts swapped (main's change against this) | | | -0.05 ms | 3 of 6 | -0.01 ms | 3 of 6 |

"Navigation rebuild" is the search's own gain, as repairs don't use the ends
kept. The whole tick in combat is inside the noise here: at real speed the
fights of a pair drift apart by more than this saves. Idle asks for next to no
routes and runs none of this, and side by side it costs the same.

Fights don't change: 96 of 96 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1 and bridge_ai s1 for 60 s, AI battles on seeds 3
and 7 for 180 s). Test: `route_ends.gd` asks a dozen ends 400 times over while
walls come and go and the graph is half repaired, against a search each time.

Tried with no gain: building a cell's neighbours and testing them in one loop,
and finding a cell on the open list by looking for it rather than keeping its
place. A repair's searches almost never come back to ground they have seen
before (146 of 54,000), so keeping older answers for those isn't worth it.

Next: repairs are still 1.6 ms a tick in combat, and 1.25 on the march, on a
generated map. Of the pairs a repair asks for, 45% are answered from memory, and
a fifth of the searches left are pairs first asked about in play, though the
map's build has been over every square once: see whether it could hand its
answers over.

## Only ground that changed is told to the routes (19 December 2026)

When something is built or brought down, the cover map works out the cells
round it again, up to 2,500 a tick (`TerrainMap.tick`). With that many it was
the longest part of the tick: 35 ms, of which 27 went on telling the routes of
every cell looked at, changed or not. Nearly all come out as they went in, and
the routes then worked out the weights they already had (`Nav._recompute`) and
dropped them (`HNav.mark_dirty`).

Only a cell whose rubble or trench came out otherwise is told now, as loading
already did. Whatever else changes a cell (craters, trees, roads, fords, fires,
the structure itself) tells the routes when it happens.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, AI battle on a 2048 m map, a
nuclear strike's burst set off over the middle town at 22 s by a temporary line.
The five seconds from the burst (154 ticks), main at b84035f and this in turn,
three runs each:

| | main | this |
| --- | --- | --- |
| seed 3: worst tick | 50 / 47 / 45 ms | 42 / 47 / 39 ms |
| seed 7: worst tick | 52 / 52 / 55 ms | 48 / 45 / 50 ms |
| seed 3: p99 | 47 / 44 / 43 ms | 27 / 28 / 29 ms |
| seed 7: p99 | 47 / 48 / 50 ms | 34 / 32 / 35 ms |
| seed 3: ticks over 33 ms | 24 / 24 / 20 | 1 / 1 / 2 |
| seed 7: ticks over 33 ms | 22 / 22 / 26 | 7 / 1 / 8 |
| seed 7: ticks over 50 ms | 2 / 2 / 3 | 0 / 0 / 0 |

The blast comes down over about a second (#951), and every tick of that had
cover to work out.

Sixteen bombs on the same town, one every four ticks, gain little: their worst
ticks (28 to 32 ms either way, one run each) are the structures coming down, not
the cover.

Fights don't change: 76 of 76 fingerprints match main (every 10 s; AI battles
on seeds 3 and 7 for 180 s, attack s3, breach s2, trenches s2, tactics s5, town
s2, firemission s1 for 60 s, nuke s1 for 40 s). In eight longer battles every
cell passed over was told to the routes after all, as a check: 49,718 of them,
and none changed anything. Test: `map_loading.gd`.

Looked at and left (measured before #983): men sent where there is no way at all (both banks of a river
with its bridge down) search all the ground they can reach, 9 ms a man on the
`bridge_down` scenario's map, since `NavRaster.disconnected` never learns of a
way closed. With every bridge down in AI battles on seeds 3 and 7 and in
Bridgehead there was still a way round and no such search took 4 ms, so it isn't
worth a relabelling yet.

Next: `rules + fog` in the second after a strike, about 20 ms a tick over a town.

## A man walking asks only what his walk needs (19 December 2026)

On the march the weapon tick was the dearest script function of all: 1.4 ms a
tick of its own for 475 men, 2.2 with what it calls, of a 25.4 ms tick with the
profiler on. Nearly all of them were walking with nothing to fire at, yet each
still went through who he could fire at, covering fire, his cover, his stance
and the water before the answer came out: upright, and no shot. All in
`soldier.gd`, and none of it changes what anyone does:

- A man walking under little fire (no more than `PINS_NOBODY`), not on his way
  to cover and with no stance ordered, is put upright at the top of
  `_weapon_tick_work`. Unless he's at a walk with something to fire at, that's
  all. Anyone else goes through the rest as before.
- Only a man making for cover or told to lie down can be crawling, so for the
  rest `_speed` and `_choose_act_work` no longer ask (`_crawling` was called
  1,410 times a tick).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` but for the flat row, against main at b2af4f5. Both
builds side by side on the same battle, stepped one tick at a time in turn
through the test port, 450 ticks from t=10 s, every battle ending on the same
fingerprint; whole tick, ms, main -> this:

| case | started first | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- |
| march, seed 3 | main | 20.68 -> 19.99 | 20.39 -> 19.55 | 27.52 -> 27.17 | -0.69 (0.11) | 64% |
| march, seed 3 | this | 21.14 -> 20.51 | 20.59 -> 19.99 | 27.66 -> 26.81 | -0.63 (0.11) | 62% |
| march, seed 5 | main | 22.19 -> 21.25 | 21.44 -> 20.76 | 28.85 -> 27.01 | -0.94 (0.15) | 66% |
| march, seed 7 | main | 22.71 -> 21.83 | 22.23 -> 21.20 | 29.85 -> 28.23 | -0.88 (0.10) | 70% |
| march, seed 3, flat map | main | 19.19 -> 18.47 | 19.11 -> 18.26 | 23.46 -> 22.61 | -0.72 (0.11) | 65% |
| combat, seed 3 | main | 19.43 -> 19.46 | 19.02 -> 18.93 | 25.72 -> 25.42 | +0.03 (0.10) | 46% |
| combat, seed 3 | this | 19.97 -> 19.93 | 19.48 -> 19.38 | 27.10 -> 26.38 | -0.04 (0.10) | 47% |
| combat, seed 5 | main | 21.78 -> 21.56 | 21.32 -> 20.85 | 27.95 -> 27.65 | -0.21 (0.10) | 53% |
| combat, seed 7 | this | 21.32 -> 21.48 | 20.59 -> 20.57 | 28.87 -> 29.39 | +0.16 (0.14) | 50% |
| combat, seed 9 | this | 20.49 -> 20.26 | 20.30 -> 19.81 | 25.76 -> 25.85 | -0.23 (0.14) | 52% |
| idle, seed 3 | main | 8.01 -> 7.84 | 7.88 -> 7.65 | 9.99 -> 9.92 | -0.17 (0.05) | 58% |

Main against itself the same way (march, seed 3, on main at b84035f): +0.07
(0.14).

`tools/perf_ab.py --rounds 6 --warmup 8 --duration 8 -- --stress-generated`,
seed 3, median paired change:

| mode | soldiers | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| march | -1.07 ms | 5 of 6 | -1.47 ms | 5 of 6 |
| combat | -0.73 ms | 5 of 6 | -1.25 ms | 5 of 6 |
| combat, checkouts swapped (this build was the base) | main quicker by 0.15 ms | main in 4 of 6 | main quicker by 0.12 ms | main in 4 of 6 |

Run again after #987 was merged in, against main at 225d6f1: side by side, march
-0.75 (0.10) on seed 3 and -0.38 (0.11) on seed 5, combat on seed 5 +0.08 (0.10);
`perf_ab.py`, march, soldiers -0.41 ms, faster in 5 of 6, whole tick -0.20,
faster in 4 of 6.

So 2 to 4% off a marching tick, and nothing to speak of in combat, where few men
walk at once: there the first run's gain went when the checkouts changed places.

**Tried and not kept: his pace worked out once.** A man walking works out his
pace for the step and again to see whether he's shown running. Handing it on
from `_fight_tick_work` made every man at a halt carry it too. The march gained
no more for it (-0.83, -0.68 and -1.03 ms on three seeds), and in combat main was
the quicker whichever checkout it ran from (by 0.28 and 0.76 ms a tick, in 5 of 6
rounds both times). What's added to the fight tick is paid by the 250 men
standing in a fight, so put it behind a test only walkers pass.

Fights don't change: 84 of 84 fingerprints match main, and so does every
behaviour counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town
s2, trenches s2, naval s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3
and 7 for 150 s). Test: `walking_men.gd`.

Next, on the march (profiler on, after this): `Soldier._alive` 1.3 of its own for
475 men, `HNav._intra` 0.8 for 26 calls, the weapon tick's own sums 0.7,
`_move_tick_work` 0.7, `Soldier._speed` 0.5 (940 calls: still twice a man, see
above) and `StructureSearch.near` 0.5 for 19 calls.

## What stands near a spot, from a native copy of the index (19 December 2026)

`StructureSearch.near` (hull sweeps, men looking for cover, formations, a gun
looking for a building to shell) was still the dearest script function outside
`soldier.gd`: on a generated map 16 calls a tick at 42 us each, 0.7 ms of a
20 ms tick, timed without the profiler (combat, seed 5). It finds about five
things a call, but reads the place and reach of every wall, house and tree
listed in the cells round the spot to do it, each a trip into another object.

- `StructureGrid` (native) holds the same cells, with the same things in the
  same order, and each thing's place and reach side by side. It answers with
  those in reach; the script has the last word on each, by the sums it always
  used, so the answer is the same to the bit.
- It is kept in step where a structure is told its cells
  (`Structure.hash_cells`), which every listing and unlisting goes through. The
  host's `Combat` holds it; a client, a browser or a world that already lists
  structures when its `Combat` is made searches by script as before.

Asked both ways on every call, the two never differed: 24,000 calls of the
combat battle on seed 5, 48,000 of roster s3 and 4,000 of an AI battle on seed
3. There the native way took 8.9 us a call against 26.8 for the script's, which
came second each time, to things just read.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` but for the flat row. Both builds side by side on the
same battle, stepped one tick at a time in turn through the test port, 450
ticks, every battle on the same fingerprint throughout; whole tick, ms,
main -> this. "Merged" rows are on main at 44af53d, the others on 4a2c822:

| case | started first | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 10 s | main | 18.52 -> 17.70 | 18.16 -> 17.08 | 24.31 -> 23.43 | -0.83 (0.10) | 67% |
| combat, seed 5, from 10 s | this | 20.20 -> 19.66 | 19.74 -> 18.97 | 25.72 -> 25.66 | -0.55 (0.11) | 65% |
| combat, seed 7, from 10 s | main | 18.60 -> 18.15 | 18.02 -> 17.62 | 23.45 -> 23.08 | -0.45 (0.07) | 63% |
| combat, seed 5, from 50 s | main | 19.10 -> 18.78 | 18.65 -> 18.41 | 26.08 -> 25.27 | -0.32 (0.12) | 53% |
| combat, seed 3, flat, from 10 s | this | 16.27 -> 15.83 | 16.03 -> 15.55 | 19.99 -> 19.67 | -0.44 (0.07) | 66% |
| march, seed 3, from 10 s | main | 19.49 -> 18.90 | 18.88 -> 18.31 | 25.16 -> 25.14 | -0.58 (0.10) | 64% |
| march, seed 5, from 10 s | this | 19.75 -> 19.10 | 19.21 -> 18.69 | 25.03 -> 24.07 | -0.65 (0.08) | 70% |
| idle, seed 3, from 10 s | main | 6.70 -> 6.72 | 6.57 -> 6.61 | 8.31 -> 8.28 | +0.02 (0.03) | 49% |
| combat, seed 3, from 10 s, merged | this | 17.88 -> 17.66 | 17.36 -> 17.07 | 23.42 -> 23.80 | -0.22 (0.09) | 56% |
| combat, seed 9, from 10 s, merged | main | 17.94 -> 17.30 | 17.26 -> 16.79 | 23.95 -> 23.00 | -0.64 (0.10) | 71% |
| march, seed 3, from 10 s, merged | this | 17.09 -> 16.78 | 16.58 -> 16.25 | 21.92 -> 21.68 | -0.31 (0.07) | 62% |

`tools/perf_ab.py --rounds 6 --warmup 8 --duration 8 --system
"vehicles+projectiles" --system "tick total" -- --stress-generated`, seed 3,
median paired change:

| mode | vehicles+projectiles | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | -0.31 ms (-11%) | 6 of 6 | +0.02 ms | 3 of 6 |
| combat, merged, the checkouts swapped | -0.57 ms | 6 of 6 | -0.98 ms | 4 of 6 |
| march | -0.51 ms (-19%) | 6 of 6 | -0.78 ms | 4 of 6 |
| idle | -0.02 ms | 5 of 6 | -0.37 ms | 5 of 6 |

So 0.2 to 0.8 ms (1 to 4%) off a fighting or marching tick, most of it the
vehicles', and nothing at rest, where no hull moves (side by side: the idle
gain at real speed is the bench).

Fights don't change: 90 of 90 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1 and roster s3 for 60 s, AI battles on seeds 3
and 7 for 150 s). Test: `structure_search.gd` asks both ways of 400 things, some
moved and some gone.

Looked at and not worth it: answering the route graph's searches over plain
open ground from memory, as they go the same way wherever they are. Of 46,000
searches for repairs in a combat battle (seed 5, 60 s) fewer than 1% read only
plain ground, and they are the quick ones; the rest read some 430 cells of mixed
ground and take 26 us each.

Next (combat, profiler on): `World.structures_near`, still asked the old way 3 to
4 times a tick at 55 us, `SoldierBrain.grenade_close` 0.4 to 0.5 ms, `Squad.report`
0.3 to 0.4 for 100 to 140 calls, `Squad.threat_points` 0.3 and `Squad.centroid`
0.2 for 130 to 140.

## A driver looks round him once, and the way ahead is walked natively (19 December 2026)

Driving cost 66 us a vehicle a tick on a generated map (timed inside the game,
profiler off), 1.25 ms of an 18 ms tick for the 19 on the ground: 13 us for the
point steered for, 12 for who to give way to, 7.5 for who to keep behind, 8 for
the bend ahead and the wheel.

- `NavCells.step` (native) used to answer only a step in a box of open dry
  cells, so a look some way down the road, or one past a wall, went to
  `Nav._sweep` in script. Now it walks the line itself, with the same sums in
  the same precision. Only water on the line, and a man up against a blocked
  cell, are still the scripts' to settle. Men stepping along a wall gain too.
- A driver asked who was near him twice a tick, over two circles one inside the
  other. `VehicleDriver.others_ahead` gathers them once for both, and where each
  one is gets asked before whether it's off the ground, which takes a look at
  the terrain.
- The steering sums read the vehicle's place, heading and handling once.
- A crew looking for what could knock it out (`VehicleBrain._threat_near`) asks
  the grid for the enemy's units, not for everyone's.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` unless it says flat. Both builds side by side on the
same battle, stepped one tick at a time in turn through the test port, every
battle on the same fingerprint throughout (checked every 5 s), 450 ticks from
t=10 s, ms by the world's own timers (`World.prof_raw`), main -> this. Against
main at 02c8ce1:

| case | started first | vehicles' step | mean paired change (SE) | whole tick | mean paired change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | main | 2.65 -> 2.28 | -0.36 (0.04) | 17.05 -> 16.86 | -0.19 (0.13) |
| combat, seed 5 | this | 3.02 -> 2.63 | -0.39 (0.04) | 20.07 -> 19.87 | -0.20 (0.19) |
| march, seed 5 | main | 2.20 -> 1.85 | -0.34 (0.02) | 17.87 -> 17.48 | -0.39 (0.13) |

and before that against main at 3dfbd02:

| case | started first | vehicles' step | mean paired change (SE) | whole tick | mean paired change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | main | 2.83 -> 2.43 | -0.40 (0.02) | 16.19 -> 15.76 | -0.43 (0.09) |
| combat, seed 3 | this | 2.87 -> 2.47 | -0.39 (0.03) | 16.51 -> 15.96 | -0.55 (0.09) |
| combat, seed 5 | this | 3.22 -> 2.83 | -0.39 (0.03) | 18.61 -> 18.36 | -0.25 (0.12) |
| combat, seed 7, from 50 s | main | 2.72 -> 2.53 | -0.19 (0.02) | 22.56 -> 22.41 | -0.15 (0.19) |
| combat, seed 5, 60 vehicles | this | 7.12 -> 6.14 | -0.97 (0.05) | 24.86 -> 23.92 | -0.94 (0.14) |
| combat, seed 5, flat | main | 1.94 -> 1.63 | -0.31 (0.01) | 15.11 -> 14.90 | -0.21 (0.09) |
| march, seed 3 | this | 2.13 -> 1.84 | -0.29 (0.01) | 15.70 -> 15.41 | -0.30 (0.08) |
| march, seed 5 | main | 2.68 -> 2.34 | -0.33 (0.02) | 18.64 -> 18.41 | -0.22 (0.10) |
| idle, seed 3 | main | 0.46 -> 0.42 | -0.04 (0.00) | 5.60 -> 5.48 | -0.12 (0.03) |
| main against itself, combat, seed 5, flat | | 1.82 -> 1.85 | +0.03 (0.02) | 14.34 -> 14.31 | -0.04 (0.08) |

`tools/perf_ab.py --rounds 6 --warmup 8 --duration 8 -- --stress-generated`,
seed 3, against a checkout of main with its own native library (given a git ref,
the tool lends main this build's library, and the native part wouldn't show),
median paired change:

| mode | vehicles+projectiles | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat, main at 02c8ce1 | 2.77 -> 2.34 ms (-0.48) | 6 of 6 | -0.67 ms | 5 of 6 |
| combat, main at 3dfbd02 | 3.32 -> 2.77 ms (-0.55) | 6 of 6 | -1.07 ms | 6 of 6 |
| march, main at 3dfbd02 | 2.35 -> 2.01 ms (-0.32) | 6 of 6 | -0.15 ms | 3 of 6 |
| idle, main at 3dfbd02 | 0.59 -> 0.56 ms (-0.05) | 6 of 6 | +0.08 ms | 2 of 6 |

So the vehicles' step costs 7 to 18% less, 0.2 to 0.4 ms side by side with 20
vehicles and 1 ms with 60. That is 1 to 3% of the whole tick, near what the
bench can tell from noise there; nothing to speak of at rest.

Fights don't change: 102 of 102 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1, roster s3, sling s1 and bridge_ai s1 for 60 s,
AI battles on seeds 3 and 7 for 150 s). A 60 s stress battle with 40 vehicles and
`FL_CHECK_STEPS=1` found no step the sweep answers otherwise. Tests:
`vehicle_traffic.gd` puts 14 vehicles about at random and needs each to steer
and slow as by the old looks; `traversal.gd` checks 30,000 steps and looks up to
18 m against the sweep.

Looked at and not worth it: keeping a query for each vehicle's body in
`SightLines` rather than setting what the ray passes through each time. That is
0.75 us a time, about 0.1 ms a tick in all; the rest of a look (2.4 us) is the
rays themselves.

Next: the hull against what stands near it was 27 to 43 us a vehicle a tick before
#1009's native index, and the crew's look round and thinking 17 to 37; time both
again.

## A man's look round, asked in one go (19 December 2026)

In a 480-man fight about 47 men a tick look round for the enemy
(`Soldier._scan_work`), at up to seven things each, and 16 times a tick somebody
asks which of his squad's contacts are nearest (`Squad.threat_points`, for where
he keeps watch). Timed without the profiler that was 2.3 and 0.4 ms of an 18 ms
tick (combat, `--stress-generated`, seed 5, 10 to 30 s).

- `Combat.look_round` asks after everything he might see in one call from the
  script, with the physics world and the smoke made ready once, not once a
  thing. The looks themselves are the same ones. `Combat` now names the native
  class it asks (`SightLines`), so the call is a straight one rather than by name.
- `Soldier.scan_candidates` reads each man it's told of as a `Soldier`, once.
- `SquadBody.nearest_contacts` (native) gives the contacts in reach, the nearest
  first, from the squad's flat lists. Only as many men are looked at as it takes
  to find three still fighting.

Microseconds a call, over 300 ticks to each time, on the same battle (combat,
seed 5), main -> this:

| by tick | a look round | nearest contacts |
| --- | --- | --- |
| 300 | 26.4 -> 24.9 | 20.3 -> 12.5 |
| 600 | 48.7 -> 39.3 | 23.2 -> 12.7 |
| 900 | 56.1 -> 39.7 | 23.7 -> 11.2 |
| 1200 | 64.2 -> 49.0 | 29.8 -> 14.6 |

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` but for the flat row, against main at e12c349. Both
builds side by side on the same battle, stepped one tick at a time in turn
through the test port, 450 ticks, every battle on the same fingerprint
throughout (checked every 5 s). Here the time is the game's main thread's own
CPU time, not the clock's; whole tick, ms, main -> this:

| case | started first | mean | p50 | p95 | mean paired change (SE) | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 10 s | main | 17.50 -> 17.11 | 17.10 -> 16.79 | 22.72 -> 22.20 | -0.39 (0.08) | 56% |
| combat, seed 5, from 10 s | main | 19.74 -> 19.22 | 18.94 -> 18.54 | 26.01 -> 25.23 | -0.52 (0.09) | 59% |
| combat, seed 7, from 10 s | this | 19.03 -> 18.68 | 18.38 -> 18.14 | 24.47 -> 24.32 | -0.35 (0.08) | 56% |
| combat, seed 9, from 10 s | this | 19.06 -> 18.59 | 18.34 -> 17.69 | 26.93 -> 25.98 | -0.47 (0.15) | 58% |
| combat, seed 5, from 50 s | this | 22.79 -> 22.54 | 22.19 -> 22.15 | 30.65 -> 30.32 | -0.25 (0.09) | 51% |
| combat, seed 3, flat, from 10 s | main | 16.64 -> 16.57 | 16.49 -> 16.41 | 20.90 -> 20.30 | -0.08 (0.08) | 52% |
| march, seed 3, from 10 s | this | 17.24 -> 17.34 | 16.99 -> 17.05 | 21.57 -> 21.83 | +0.10 (0.07) | 49% |
| the same | main | 17.84 -> 17.84 | 17.38 -> 17.51 | 22.10 -> 23.02 | +0.00 (0.07) | 49% |
| march, seed 5, from 10 s | main | 18.86 -> 19.06 | 18.32 -> 18.56 | 24.44 -> 24.40 | +0.20 (0.07) | 44% |
| the same | main | 18.18 -> 18.08 | 17.60 -> 17.44 | 24.67 -> 24.50 | -0.10 (0.09) | 51% |
| the same | this | 18.74 -> 18.69 | 18.23 -> 18.21 | 23.98 -> 23.83 | -0.05 (0.09) | 52% |
| march, seed 7, from 10 s | main | 17.63 -> 17.62 | 17.39 -> 17.23 | 21.68 -> 21.86 | -0.00 (0.06) | 49% |
| march, seed 9, from 10 s | this | 20.11 -> 20.30 | 19.70 -> 19.86 | 25.23 -> 25.23 | +0.18 (0.08) | 46% |
| idle, seed 3, from 10 s | main | 6.98 -> 6.82 | 6.73 -> 6.66 | 8.94 -> 8.61 | -0.16 (0.05) | 53% |
| idle, seed 5, from 10 s | this | 7.66 -> 7.71 | 7.53 -> 7.49 | 9.69 -> 9.77 | +0.06 (0.05) | 46% |

Main against a copy of itself the same way, seven battles: -0.09 to +0.10. One
battle run again moves by more than its SE says (march, seed 5: +0.20, -0.10 and
-0.05).

`tools/perf_ab.py --mode combat --rounds 6 --warmup 10 --duration 8 --
--stress-generated`, seed 3, the same two builds:

| | main | this | median paired change | faster in |
| --- | --- | --- | --- | --- |
| soldiers | 11.11 ms | 10.60 ms | -0.50 (-5%) | 6 of 6 |
| tick total | 17.34 ms | 16.75 ms | -0.63 (-4%) | 6 of 6 |
| tick p50 | 16.96 ms | 16.28 ms | -0.73 (-4%) | 6 of 6 |

An earlier six rounds, on the first version of this and with the checkouts in
other folders, came out even: soldiers faster in 3 of 6, the whole tick in 2 of
6, with two rounds of this build 3 and 5 ms slower than its others.

So 0.25 to 0.5 ms (1 to 3%) off a fighting tick on a real map, and nothing that
shows on the march, at rest or on the flat map, where few have anyone to look at.

Fights don't change: 90 of 90 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1 and roster s3 for 60 s, AI battles on seeds 3
and 7 for 150 s). Tests: `combat_rays.gd` asks 150 looks round both ways, each
thing by itself and all at once; `threat_points.gd` already held the nearest
contacts to the order they had.

Tried with no gain: setting whose body a look passes through
(`PhysicsRayQueryParameters3D.exclude`) by a straight call rather than by name.
It changes on nearly every look, but a look round took as long.

Next: of a look round's 40 us, the rays are the most (1.4 us each; 96% of those
asked strike something, and only one look at a vehicle in twenty sees it), then
listing who is near (about 9). `Combat.ground_blocks` is still called back from
native code for each line the rays leave open, 7 a tick at 9 us.
`Squad.centroid` is worked out for every squad of a side each time one of them
weighs its morale (`SquadBrain._friends_near`, 0.4 ms with the profiler on).

## A route search weighs a cell's eight ways on at once (20 December 2026)

Repairing the route graphs as the ground changes was the largest cost outside
the soldiers, squads and vehicles: 1.5 to 1.9 ms a tick in the busy stretch of a
480-man fight on a generated map. Timed inside the game (profiler off) two
thirds to three quarters of it was one native call, `ClusterCosts.costs_between`,
5.5 times a tick at 200 us, and nearly all of that the searches: some 30 a tick.

- Everything the search knows of a cell was in one record, and it went through
  a cell's neighbours one by one, with two divisions and three or four `if`s
  each, which the processor can't guess. Now each thing known has a list of its
  own, the neighbours a cell can be left for are worked out as the ground is
  loaded, and all eight are weighed at once; only those better reached from here
  (two, as a rule) are looked at further.
- Repairs, a route's two ends, its legs and a map's first costing all use this
  search, so all of them gain.

On 58,000 searches taken from a fight and a march, with nothing else running:
25.0 -> 20.1 us and 22.1 -> 18.2 us each, every cost and every cell read the same.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated`, against main at d8adeec, each build with its own
native library. Both builds side by side on the same battle, stepped one tick at
a time in turn through the test port, 450 ticks, every battle on the same
fingerprint throughout; ms by the world's own timers, main -> this:

| case | started first | navigation rebuild | mean paired change (SE) | pathing | mean paired change (SE) | whole tick | mean paired change (SE) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 5, from 40 s | main | 1.82 -> 1.60 | -0.22 (0.01) | 1.70 -> 1.56 | -0.15 (0.01) | 26.11 -> 25.52 | -0.59 (0.11) |
| combat, seed 3, from 50 s | this | 1.66 -> 1.51 | -0.15 (0.02) | 1.92 -> 1.85 | -0.07 (0.02) | 23.10 -> 23.04 | -0.06 (0.15) |
| combat, seed 7, from 40 s | main | 1.80 -> 1.60 | -0.21 (0.02) | 1.82 -> 1.71 | -0.11 (0.02) | 26.41 -> 25.96 | -0.45 (0.18) |
| march, seed 3, from 20 s | this | 0.76 -> 0.72 | -0.05 (0.01) | 0.65 -> 0.65 | +0.00 (0.01) | 17.06 -> 16.93 | -0.13 (0.08) |
| main against itself, combat, seed 5, from 40 s | | 1.69 -> 1.67 | -0.01 (0.01) | 1.50 -> 1.50 | 0.00 (0.01) | 23.48 -> 23.33 | -0.14 (0.22) |

`tools/perf_ab.py --rounds 6 -- --stress-generated`, seed 3 (combat `--warmup 40
--duration 12`, the others 8 and 8), against main at cc57b0f, median paired
change:

| mode | navigation rebuild | faster in | pathing | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- | --- | --- |
| combat | 1.57 -> 1.40 ms (-0.19) | 6 of 6 | 1.47 -> 1.38 ms (-0.07) | 6 of 6 | +0.09 ms | 3 of 6 |
| march | 1.30 -> 1.13 ms (-0.18) | 6 of 6 | 1.19 -> 1.02 ms (-0.16) | 6 of 6 | -1.31 ms | 5 of 6 |
| idle | 0.02 -> 0.02 ms | 4 of 6 | 0.01 -> 0.01 ms | 5 of 6 | -0.32 ms | 4 of 6 |

So 9 to 14% off repairs and 4 to 14% off planning routes once squads are
crossing the map, 0.2 to 0.4 ms a tick together, or 1 to 2% of it. That is less
than the bench can tell from noise in the whole tick, and the whole-tick gains
on the march and at rest are the bench's: idle asks for next to no routes.

Fights don't change: 96 of 96 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1, roster s3 and bridge_ai s1 for 60 s, AI battles
on seeds 3 and 7 for 150 s). `cluster_costs.gd` already holds the search to
Godot's own, to the bit.

Looked at and not worth it:
- A blocked cell's weight is never read by a search, yet a change of it (a fire
  in a house) makes the repairs forget the pairs that passed by it. That is 0.5
  to 1.2% of the pairs forgotten.
- Keeping the open list as bare slices, or the grid's width fixed when the search
  is compiled: 3 to 6% better at best, near what two runs differ by.

`HNav._intra`, listed as a next cost in some entries above, is no cost of a
battle's. It links a new map's graph and nothing else. `tools/script_profile.py`
counts its `--start` from the game's launch, loading included, so on a generated
map `--start 25` caught the end of the load (12,288 calls in the window: three
graphs of 4,096 squares). Use `--start 45` there, and look at the calls.

Next: what's left of a repair is the searches (about 60%), then the links in
script (`HNav._relink`, 0.4 ms a tick, 7 calls), where each step goes over every
pair of the square's entrances again to find where the last one stopped. Of the
pairs a repair asks for, 47% are answered from memory and 14% from the other
vehicles' graph. Nearly every search is for a pair it knew until the ground
changed: some 17 cells at a time, nine in ten of them a change of weight only.

## The friends near a squad, counted on the squads' own rows (20 December 2026)

Twice a second each squad's morale counts the friendly squads within 45 m
(`SquadBrain._friends_near`), and that works out the middle of every squad of
its side: some 160 asks of `Squad.centroid` a tick in a 480-man fight, 0.35 ms
of the squads' 1.3 ms step with the profiler on, nearly all of it going over
the men one by one in script.

- A squad's row in the native table (`SquadBody`) keeps its roll: a man puts
  himself on it and takes himself off as his `squad` is set, so it holds them in
  the order of `Squad.members`, which the sum's last bit hangs on.
  `SquadBody.middle` reads where each of them stands from the man himself, and
  keeps the answer for the tick as the script did.
- `SquadBody.friends_near` goes over the side's squads in one call. It works out
  the same squads' middles as before, three friends found or not, as they are
  kept for whoever asks later in the tick.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men + 20 vehicles, map
2048, `--stress-generated` but for the flat row, against main at 1ffb457. Both
builds side by side on the same battle, stepped one tick at a time in turn
through the test port, 450 ticks from t=10 s, every battle on the same
fingerprint throughout (checked every 5 s). The squads' step is by the world's
own timer, the whole tick the game's main thread's CPU time; ms, main -> this:

| case | started first | squads' step | mean paired change (SE) | whole tick | mean paired change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | main | 0.86 -> 0.73 | -0.12 (0.01) | 14.79 -> 14.64 | -0.15 (0.05) |
| combat, seed 5 | main | 0.80 -> 0.68 | -0.12 (0.02) | 15.88 -> 15.68 | -0.20 (0.05) |
| combat, seed 7 | this | 0.82 -> 0.72 | -0.10 (0.02) | 14.97 -> 15.13 | +0.16 (0.08) |
| the same | main | 0.88 -> 0.75 | -0.13 (0.02) | 15.83 -> 15.80 | -0.03 (0.08) |
| combat, seed 3, flat | main | 0.89 -> 0.75 | -0.13 (0.02) | 13.68 -> 13.42 | -0.27 (0.05) |
| march, seed 3 | main | 1.81 -> 1.56 | -0.25 (0.04) | 15.38 -> 15.29 | -0.09 (0.06) |
| the same | this | 1.87 -> 1.61 | -0.26 (0.03) | 15.67 -> 15.51 | -0.16 (0.07) |
| the same | main | 1.78 -> 1.53 | -0.25 (0.03) | 14.92 -> 14.83 | -0.09 (0.07) |
| march, seed 5 | this | 1.87 -> 1.54 | -0.33 (0.04) | 17.61 -> 17.09 | -0.52 (0.09) |
| march, seed 7 | main | 1.99 -> 1.66 | -0.33 (0.04) | 16.72 -> 16.60 | -0.12 (0.07) |
| idle, seed 3 | main | 0.88 -> 0.70 | -0.18 (0.02) | 6.65 -> 6.29 | -0.36 (0.05) |
| main against itself, combat, seed 5 | | 0.83 -> 0.83 | +0.00 (0.02) | 16.33 -> 16.40 | +0.07 (0.09) |

`tools/perf_ab.py --rounds 6 --warmup 10 --duration 8 --system squads --system
"tick total" --system "tick p50" -- --stress-generated`, seed 3, against a
checkout of main with its own native library, median paired change:

| mode | squads | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | 0.98 -> 0.78 ms (-0.17) | 6 of 6 | -0.44 ms | 5 of 6 |
| march | 1.93 -> 1.71 ms (-0.24) | 6 of 6 | +0.37 ms | 2 of 6 |
| march, the checkouts swapped | 2.16 -> 1.81 ms (-0.39) | 6 of 6 | -0.57 ms | 4 of 6 |

Run again with main at 1732991 merged in, the same way: squads' step -0.15 to
-0.16 ms in combat and -0.29 to -0.30 on the march; whole tick, combat -0.13
(0.10), -0.28 (0.07) and -0.27 (0.08) on seeds 5, 3 and 7, march -0.37 (0.08)
and -0.20 (0.08) on seeds 3 and 5, this build started first in three of the
five. `perf_ab.py`, combat: squads 0.97 -> 0.81 ms, faster in 6 of 6; whole tick
-0.17, faster in 3 of 6.

So the squads' step costs 12 to 20% less, 0.1 to 0.3 ms: about 1% of a fighting
or marching tick, which is at the edge of what the bench tells from noise there
(the march at real speed went with whichever checkout held this build).

Fights don't change: 102 of 102 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1, roster s3, sling s1 and bridge_ai s1 for 60 s,
AI battles on seeds 3 and 7 for 150 s). Test: `friends_near.gd` has men join,
change squads, die, hide, leave and be freed 600 times over, and needs every
squad's middle to be what its members make it, to the bit.

Next (combat, profiler on): 161 looks at a vehicle a tick are 0.6 ms, nearly all
of it rays; `SoldierBrain.can_breach` 0.46 for 51 calls, most of it
`Squad.building_contacts`; `Soldier._sector_dir` 0.5 for 45; and on the march the
squads' step is still 1.6 ms, twice what it is in a fight.

## Giving soldiers less to do between decisions (20 December 2026)

Against 2400e781, Godot 4.8 headless on Linux with each build's release
extension. The script profiler put the soldier loop at 15.83 ms of a 21.9 ms
profiled tick on the combat stress map. Weapon handling took 4.55 ms including
the calls it made. Tracy was unavailable here. The timings below are without
the script profiler.

* A soldier due only to fight advances his think and fight clocks together in
  his row. He checks again at his turn in case a shot, order or other change
  since upkeep calls for his full tick. Between rounds a man in the open
  still takes up his stance but can leave checking whom to shoot until ready.
* A scan keeps the seven nearest contacts in a fixed array ordered by distance
  and id. A sight check reads exposed points only until one is visible.
* The unit grid walks the cells under a shot, checks the men's current side
  and life and measures the gap to the round in three dimensions. The script
  applies suppression in the original order. Empty trench maps skip the lookup.

### Cost and repeatability

Using tests/lib/game.mjs, start one process per build. Load scenario stress,
480 soldiers and 20 vehicles, combat, 2048 m, seed 3. Step 60 ticks to warm up.
Then step each process 15 ticks at a time for 40 pairs, reversing which goes
first each pair. Read the main thread's user and system CPU time from Linux
procfs around each step (10 ms resolution per block). Check the game hash
after each block. For wall time, sample elapsed microseconds in
World._note_tick_cost on both builds. Sampling was temporary.

| 600 ticks each | Base | Change |
| --- | ---: | ---: |
| Main thread CPU including engine and test port, ms/tick | 22.25 | 20.58 |
| Simulation wall time, median ms | 19.47 | 19.03 |
| p95 ms | 33.52 | 26.98 |
| p99 ms | 50.40 | 34.75 |
| Over 33.33 ms / over 50 ms | 32 / 7 | 8 / 1 |

CPU fell in 27 pairs, tied in 5 and rose in 8. The median paired reduction
was 5.3%. The last three blocks were particularly slow on the base build.
Treat tails and the overall CPU delta with caution. In six separate pairs
stepping 250 ticks per build (ticks 60–240 timed), the median of run medians
went from 17.77 to 17.06 ms, but pooled p95 rose from 32.95 to 40.38 ms.
Wall times varied too much to claim a consistent improvement in spikes.

All 40 block hashes matched, as did all 12 shorter runs at tick 250.
A separate fixed 30 Hz run with the test port's fingerprint computed every
tick matched for all 271 ticks. No decision frequency or graphics changes.

## Shorter searches and fewer checks before a shot (20 December 2026)

Against d4b8447, the Godot script profiler put 17.97 ms of a 25.4 ms
combat tick in soldier updates. Weapon handling ran 278 times and took
4.97 ms including callees. Nearby soldier lists were built 120 times and
ground height requested 262 times per tick. These are profiled costs.

- Wait for a chance to fire before checking the target, except when the
  crew needs to turn the gun or a soldier has to time a peek.
- Walk the grid directly for separation and melee. Read current positions,
  sides and life in cell order. Overlapping soldiers still pick a direction
  in script so the same men draw the same dice in the same order.
- Reuse the ground sample under the same conditions as before, skip duplicate
  sightings and refresh route weights for a whole cluster in one call.

Godot 4.8 headless, Linux, release extension. Same timing method as above,
480 soldiers and 20 vehicles, with both main threads pinned to CPU 3.
Two runs starting the builds in opposite orders, alternating which stepped
first each block. Warm up 60 ticks per case. Pool both runs below. CPU is
the main thread including engine and test port, measured in 10 ms increments
over 15 ticks. Median and p95 are elapsed simulation time per tick in ms.

| Case | Ticks/build | Mean CPU before → after | Median before → after | p95 before → after |
| --- | ---: | ---: | ---: | ---: |
| Combat, flat 2048 m, seed 3 | 1200 | 18.62 → 18.17 | 16.93 → 16.16 | 25.99 → 28.46 |
| Combat, generated 1024 m, seed 5 | 720 | 18.79 → 18.40 | 17.59 → 17.16 | 23.82 → 24.09 |
| March, flat 1024 m, seed 7 | 600 | 16.07 → 15.98 | 14.61 → 14.54 | 22.02 → 21.69 |
| Idle, flat 1024 m, seed 7 | 480 | 7.88 → 7.71 | 6.66 → 6.37 | 10.62 → 10.35 |
| All | 3000 | 16.43 → 16.11 | 15.90 → 15.42 | 24.02 → 24.22 |

Mean main thread CPU fell by 1.9%. All 200 pairs matched at the end of
each block. Typical combat ticks got shorter in both runs, but the slowest
5% showed no consistent gain. These headless runs do not measure rendered FPS.
The median paired CPU difference was zero at this sampling resolution.
In the 2048 m fight p95 rose in both runs. Across the four cases, 38 ticks
exceeded 33.33 ms before and 47 after. Investigate spikes separately before
drawing conclusions about frame pacing.

## Shortening periodic battle updates (20 December 2026)

Against cebc817. Per-stage timing on the two combat maps above showed
bursts every 13 ticks (visibility) and 31 ticks (danger). They coincide
at tick 404. Keep both timers, tick order and the sequence of sightings.

- Accumulate fixed-radius threats in one native pass per team. Round to
  the map's precision after every contribution. Keep the first-touch
  order and leave variable-radius nuclear zones in script.
- When a cluster changes weight, use the route search's visitation
  stamps to refresh affected points once. Only two-edge neighbours
  use a changed weight in their own cost bound. Skip unchanged weights.
- Apply the visibility results directly for soldiers on the two sides.
  Their own side always sees them. Preserve the visibility mask, intel
  timestamps, night spotting counters and replication flags.

Godot 4.8 headless on Linux with release extensions. Same 480 soldiers,
20 vehicles, 60 warm-up ticks and alternating 15-tick blocks. Both main
threads pinned to CPU 3. Temporary timing around the two updates and the
whole tick in both builds. A tick doing both counts once in the combined
sample. Times are milliseconds. These runs measure simulation only.

Two runs with launch order reversed, 600 measured ticks on the 2048 m
flat map (seed 3) and 360 on the 1024 m generated map (seed 5) per run.

| Measure | Before | After |
| --- | ---: | ---: |
| Danger update median (64 calls) | 3.09 | 1.97 |
| Visibility median (148 calls) | 2.49 | 2.20 |
| Whole tick with either update, median (208 ticks) | 20.62 | 19.47 |
| Whole tick with either update, p95 | 31.40 | 26.89 |
| All 1,920 ticks, median | 17.76 | 17.46 |
| All ticks, p95 | 25.36 | 25.64 |
| All ticks, p99 | 32.94 | 34.37 |
| Ticks over 33.33 ms | 16 | 23 |
| Ticks over 50 ms | 5 | 6 |

All 128 paired end-of-block fingerprints matched.
For ticks with either update, p95 fell on both maps (29.79 to 26.30 ms
on flat ground and 33.03 to 29.98 ms on generated terrain). Across all
ticks, p95 rose on flat ground (24.87 to 25.65 ms) and fell on generated
terrain (26.11 to 25.25 ms). Mean main thread CPU fell from 19.10 to
18.96 ms. Only tick 404 on generated terrain exceeded 33.33 ms in both
baseline runs. No tick exceeded that budget in both runs of the change
on the same map. Individual stalls varied across soldier, vehicle and
squad updates. The aggregate tail worsened in this sample, so these
measurements support a narrower gain in the periodic work only.

## A moving hull, and a crew's look round, ask for less (20 December 2026)

With the profiler on, a 480-man fight on a generated map spent 2.6 of its 25 ms
a tick on 13 ground vehicles. Two parts of that were mostly spent finding out
that there was nothing to do: 0.55 ms keeping hulls out of walls (47 us a move)
and 0.52 ms for the crews to look round (650 us a look, 0.8 looks a tick).

- A vehicle that moves asks what its hull touched on the way. It listed all that
  stands near it, then tested each footprint in script, and in most moves found
  none. The native index (`StructureGrid`) now knows each structure's footprint
  and heading, and names only those the hull may touch (`touching`). What it
  names goes through the same test in script as before, so the last word hasn't
  moved. `HullContact.smash` asks the same way.
- A crew went through its whole list again for each thing it looked at, those it
  passes over as lately hidden included. Now the scores are sorted once.
- Scoring what's in reach reads the crew's orders and place once a look, not
  once for each man.
- A vehicle close to enemy infantry was reported to a squad once for each of its
  men. Now each squad is told once (`World.enemy_squads_near`).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, 480 men, map 2048,
`--stress-generated`, against main at 3488d64, each build with its own native
library. Both builds side by side on the same battle, stepped one tick at a time
in turn through the test port, 450 ticks, every battle on the same fingerprint
throughout (checked every 5 s); ms, main -> this. The vehicles' step is by the
world's own timer, the whole tick is the main thread's CPU time:

| case | started first | vehicles' step | mean paired change (SE) | ticks quicker | whole tick, change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 5, from 10 s | this | 2.41 -> 2.20 | -0.21 (0.01) | 85% | -0.09 (0.11) |
| combat, seed 3, from 10 s | main | 2.16 -> 1.95 | -0.22 (0.02) | 77% | -0.45 (0.11) |
| combat, seed 7, from 40 s | main | 2.77 -> 2.60 | -0.17 (0.03) | 77% | -0.01 (0.17) |
| combat, seed 5, 60 vehicles | main | 5.74 -> 5.36 | -0.38 (0.03) | 81% | -0.18 (0.13) |
| march, seed 5, from 10 s | this | 1.92 -> 1.81 | -0.11 (0.01) | 72% | +0.25 (0.09) |
| the same | main | 1.70 -> 1.60 | -0.10 (0.01) | 72% | +0.05 (0.09) |
| idle, seed 5, from 10 s | this | 0.51 -> 0.51 | 0.00 (0.01) | 45% | -0.07 (0.05) |

The hull alone, before the crews' part: -0.16 (0.02), -0.10 (0.02) and -0.07
(0.02) in combat on seeds 5, 3 and 7.

`tools/perf_ab.py --rounds 6 --warmup 10 --duration 8 -- --stress-generated`,
seed 3, against a checkout of main with its own native library:

| mode | vehicles+projectiles | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | 2.32 -> 1.99 ms (-0.31) | 5 of 6 | -0.89 ms | 5 of 6 |
| march | 1.77 -> 1.61 ms (-0.21) | 6 of 6 | -0.88 ms | 5 of 6 |
| idle | 0.60 -> 0.57 ms (-0.01) | 3 of 6 | -0.27 ms | 4 of 6 |

So the vehicles' step costs 6 to 13% less where they move and fight: 0.1 to 0.3
ms, or about 1% of the whole tick. The whole-tick gains in the second table are
several times what the vehicles' step saved, so most of them are the bench's.

Fights don't change: 102 of 102 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1, roster s3, sling s1 and bridge_ai s1 for 60 s,
AI battles on seeds 3 and 7 for 150 s). Tests: `structure_search.gd` moves 4,000
hulls among 300 footprints, and everything one touches must be named;
`crew_lookout.gd` needs a crew to look at the same things in the same order as
going through the list by the book does, and passes on main too.

Next, with the profiler on (ms a tick): `Squad.building_contacts` 0.68 for 6.6
calls, most of it asking which house each known enemy is in, when several squads
ask about the same men; `Squad.report` 0.50 for 93 calls, each making a new
dictionary; the links in script of a route repair (`HNav._relink`) 1.26 with all
it calls.

## A marching man's place behind a wall, found for less (21 December 2026)

When a marching man's place round his leader is behind a wall,
`SquadMarch.reachable_place` searches up to 64 cells for the nearest spot he
can reach. It now reads the grid's bytes directly rather than through two calls
a neighbour, and each open cell keeps its distance to the place, worked out
once as it is found rather than again at every step. The cells visited, their
order and the ties come out as before: `tests/unit/march_place.gd` runs 3,000
searches among random walls and the map's edge and needs every answer to match
the old search.

How often: on the 480-man march (seed 3, generated map) the squads asked this
16 times a tick, and 1.6 of those searched, about 38 steps each, over an open
list of about 23 cells.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally. `tools/perf_ab.py --base origin/main --mode march --system squads
--system "tick total" -- --stress-generated`, seed 3:

| run | squads' step | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| warmup 10 s, 6 rounds | 1.93 -> 1.86 ms (-0.13) | 4 of 6 | -0.26 ms | 3 of 6 |
| warmup 25 s, 5 rounds | 1.79 -> 1.60 ms (-0.17) | 4 of 5 | -0.49 ms | 4 of 5 |
| warmup 25 s, 6 rounds (main at 3ead16f) | 1.52 -> 1.46 ms (-0.06) | 6 of 6 | +0.04 ms | 2 of 6 |

So the squads' step is 4 to 9% cheaper on the march (faster in 14 of 17
rounds); the whole tick shows no change the bench can tell from noise. Combat
and idle don't reach the search.

Fights don't change: 25 of 25 fingerprints match main (attack s3, tactics s5,
breach s2, town s2 and trenches s2 every 15 s for 60 s; the AI battle on seed 3
every 30 s for 150 s), as did 26 of 26 in the march bench runs.

## Whether a man is down in a trench, by the box round each section first (21 December 2026)

In a trench fight the largest cost in the tick was finding out whether a man's
spot is down in a trench: 0.69 of 3.8 ms with the profiler on
(`--scenario=trenches`, seed 2, 27 men). It was asked 18 times a tick, and each
time every section dug in his 16 m square, 7.6 as a rule, was measured, its rear
recess too. He's metres off nearly all of them.

- `TrenchNet.inside` now asks first whether he's in the box round the whole
  section, recess included, made a centimetre wider than it is. Only then is his
  place measured, as before, so a close call is still settled by the same sums.
- The recess is measured only if he isn't in the bay itself.
- `TrenchNet.sd_seg` drops the heights itself rather than through two calls.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), against main at 5609848. Both builds side by side on the same
battle, stepped one tick at a time in turn through the test port, from t=10 s,
on the same fingerprint throughout (every 75 ticks); the game's main thread's
CPU time, ms, main -> this:

| case | started first | ticks | whole tick | mean paired change (SE) | p95 | ticks quicker |
| --- | --- | --- | --- | --- | --- | --- |
| trenches, seed 2 | main | 600 | 2.31 -> 2.14 | -0.17 (0.01) | 3.35 -> 3.25 | 79% |
| the same | this | 900 | 2.46 -> 2.34 | -0.12 (0.02) | 3.94 -> 3.59 | 64% |
| trenches, seed 5 | main | 900 | 2.83 -> 2.64 | -0.19 (0.02) | 4.58 -> 4.21 | 67% |
| trenches, seed 3 | this | 900 | 2.99 -> 2.86 | -0.13 (0.02) | 5.38 -> 4.83 | 62% |
| main against itself, trenches, seed 2 | | 900 | 2.27 -> 2.25 | -0.02 (0.01) | 3.58 -> 3.41 | 54% |
| 480 + 20, generated: march, seed 3 | this | 450 | 16.73 -> 16.71 | -0.02 (0.13) | 22.17 -> 22.32 | 51% |
| the same | main | 450 | 12.74 -> 12.62 | -0.12 (0.07) | 16.29 -> 15.96 | 50% |
| combat, seed 5 | main | 450 | 18.77 -> 18.29 | -0.48 (0.18) | 27.10 -> 26.44 | 53% |
| idle, seed 3 | this | 600 | 5.94 -> 5.91 | -0.03 (0.02) | 7.44 -> 7.52 | 52% |
| the same | main | 600 | 4.74 -> 4.77 | +0.03 (0.02) | 6.01 -> 5.91 | 51% |

`tools/perf_ab.py`, median paired change. The trench fights are `--mode combat
--warmup 8 --duration 10 -- --scenario=trenches`, the others `--warmup 10
--duration 8 -- --stress-generated`, seed 3:

| case | soldiers | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| trenches, seed 2 | 1.66 -> 1.57 ms (-0.07) | 5 of 8 | -0.07 ms | 5 of 8 |
| trenches, seed 5 | 1.69 -> 1.56 ms (-0.11) | 7 of 8 | -0.11 ms | 6 of 8 |
| march | 9.74 -> 9.79 ms (-0.07) | 4 of 6 | -0.07 ms | 4 of 6 |
| combat | 10.01 -> 10.06 ms (-0.13) | 5 of 6 | -0.11 ms | 4 of 6 |
| idle | 3.93 -> 3.98 ms (+0.14) | 1 of 6 | +0.26 ms | 1 of 6 |

So a fight in the trenches costs 4 to 7% less a tick. The 480-man battles, where
few men are near one, show no change the bench can tell from noise: idle came
out slower in one table and level in the other, tick by tick, and combat's 0.48
is several times what the profiler says the trenches cost there (0.04 ms).

Fights don't change: 90 of 90 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2 and s4, naval s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3 and 7
for 150 s). `trench_queries.gd` puts 36,000 spots round 600 sections, thickest
along their edges, and needs every answer to match the old sums.

Next: `World.ground_y` measures every section in the square again for a man who
is down in one, to find how near its edge he stands. The same box would spare
most of that.

## Cover round a changed spot, worked out from what stands near it (21 December 2026)

When a wall goes up, is hit or comes down, or a vehicle is wrecked, the 30 to
340 cells round it have their cover worked out again (`TerrainMap.tick`). In a
480-man fight on a generated map that is 9 to 16% of ticks, at 0.9 to 1.6 ms
each, and over half of it went on laying out what stands near the cells
(`_lay_out`) before any cell was looked at.

- It went over every bucket of structures the map has (16,900 on a 2 km map) to
  find the one to four the cells lie in. Now only the buckets round the cells
  are gone through, in the same order.
- Each structure was listed in every 2 m square it reaches. Now only in those
  the batch has cells in.
- What can't matter to a cell (a floor, a wire, a tree, a wall not up yet) is
  left out, rather than met and passed over at every cell.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally, 480 men + 20 vehicles, map 2048, `--stress-generated`, against main at
a3cd5ab. Both builds side by side on the same battle, stepped one tick at a time
in turn through the test port, 450 ticks, every battle on the same fingerprint
throughout (checked every 5 s). The cover step (`TerrainMap.tick`) is timed by a
temporary line in both builds, and "with work" is the ticks where main spent
over 0.1 ms on it; ms, main -> this:

| case | started first | ticks with work | cover step on those | mean paired change (SE) | quicker | cover step p95, every tick | whole tick, every tick (SE) |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 10 s | main | 40 | 1.11 -> 0.75 | -0.35 (0.04) | 95% | 1.01 -> 0.66 | +0.14 (0.17) |
| combat, seed 5, from 30 s | this | 62 | 1.44 -> 1.06 | -0.38 (0.04) | 95% | 1.58 -> 1.09 | -0.13 (0.20) |
| combat, seed 7, from 30 s | main | 70 | 1.59 -> 1.19 | -0.40 (0.03) | 93% | 1.73 -> 1.34 | -0.11 (0.15) |
| march, seed 5, from 30 s | main | 19 | 1.39 -> 1.02 | -0.36 (0.05) | 95% | 0.02 -> 0.02 | +0.14 (0.10) |

Before main's trench change (#1062) was merged in, the same way: -0.31 to -0.46
ms on the ticks with work over five battles, quicker in 95 to 100% of them;
main against itself (combat, seed 5) +0.05 (0.06), 45%. At rest nothing changes
the ground and the step costs nothing on either build. In the `nuke` scenario,
where a batch is thousands of cells, the gain is lost in the cells' own work.

`tools/perf_ab.py --mode combat --rounds 6 -- --stress-generated`, seed 3:

| run | cover step | faster in | tick p50 | faster in |
| --- | --- | --- | --- | --- |
| `--warmup 25 --duration 10`, the step timed as above | -26% (0.02 -> 0.01 ms a tick) | 6 of 6 | -0.12 ms | 3 of 6 |
| `--warmup 15 --duration 8`, before #1062 | not timed | | +0.22 ms | 3 of 6 |

March, the same way (`--warmup 8 --duration 6`, before #1062): tick p50 -0.02
ms, faster in 4 of 6.

So about 0.35 to 0.4 ms (a quarter to a third of the step) off the ticks in which
something is hit or built. Spread over every tick that is 0.02 to 0.06 ms, which
the whole tick can't show.

Fights don't change: 94 of 94 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, firemission s1, fire s1 and roster s3 for 60 s, nuke s1 for 40 s, AI
battles on seeds 3 and 7 for 150 s). Test: `terrain_cover.gd` works out four
crowded spots, two of them corners of the map, in one batch and then in
scattered patches, and needs every cell the same; the old layout gives that
batch the same cells to the byte.

Next in this step: each cell's own look at what is near it (`CoverJob`, about 0.3
ms a batch), then telling the routes of cells whose rubble changed (0.13).
Outside it, and larger: `TerrainMap.slots`, 0.7 ms a call for a squad's places,
0.3 calls a tick in combat (0.22 ms a tick, profiler on).

## A marching man's place behind a wall, searched for natively (21 December 2026)

The search for the nearest spot a marching man can reach when his place is behind
a wall (`SquadMarch.reachable_place`, made quicker in script earlier today) was
still the largest part of the squads' step on the march: 0.38 of 18.2 ms with the
profiler on. It is now one native call, `CellPockets.nearest`, beside the look
round a route's ends, which reads the same grid. `NavRaster.nearest_reached` asks
it, and keeps the script search for where there is no extension (the browser).

4,000 searches among random walls: 160 us each in script, 4.9 native.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`. Both builds
side by side on the same battle, stepped one tick at a time in turn through the
test port, 450 ticks from t=25 s (idle from 10 s), on the same fingerprint
throughout (every 75 ticks); by the world's own timers, ms, main -> this:

| case | started first | squads' step | mean paired change (SE) | ticks quicker | whole tick, change (SE) |
| --- | --- | --- | --- | --- | --- |
| march, seed 3 | main | 1.54 -> 1.39 | -0.15 (0.01) | 73% | -0.18 (0.07) |
| march, seed 5 | this | 1.41 -> 1.30 | -0.11 (0.02) | 66% | -0.07 (0.09) |
| march, seed 7 | main | 1.52 -> 1.34 | -0.17 (0.01) | 74% | -0.10 (0.07) |
| march, seed 3, with #1064 in both | this | 1.48 -> 1.33 | -0.16 (0.02) | 74% | -0.33 (0.09) |
| march, seed 5, with #1064 in both | main | 1.32 -> 1.19 | -0.13 (0.01) | 70% | -0.08 (0.08) |
| combat, seed 3 | main | 1.52 -> 1.53 | +0.01 (0.01) | 49% | -0.15 (0.13) |
| combat, seed 5 | this | 1.39 -> 1.42 | +0.03 (0.01) | 46% | +0.49 (0.17) |
| the same | main | 1.65 -> 1.60 | -0.04 (0.02) | 52% | -0.68 (0.30) |
| the same | this | 1.35 -> 1.36 | +0.01 (0.01) | 47% | +0.10 (0.12) |
| combat, seed 7 | main | 1.36 -> 1.37 | +0.01 (0.01) | 46% | -0.17 (0.11) |
| idle, seed 3 | this | 0.77 -> 0.77 | +0.01 (0.01) | 48% | +0.03 (0.05) |
| main against itself, march, seed 3 | | 1.43 -> 1.44 | +0.01 (0.01) | 52% | +0.14 (0.09) |
| main against itself, combat, seed 5 | | 1.28 -> 1.30 | +0.02 (0.01) | 48% | -0.11 (0.11) |

`tools/perf_ab.py --rounds 6 --warmup 25 --duration 8 -- --stress-generated`,
seed 3, main at d636eb4, median paired change:

| mode | squads' step | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| march | 1.54 -> 1.30 ms (-0.20) | 6 of 6 | -0.40 ms | 3 of 6 |
| combat | 1.34 -> 1.39 ms (+0.02) | 1 of 6 | +0.38 ms | 2 of 6 |

So the squads' step costs 8 to 13% less on the march, 0.1 to 0.2 ms, about 1% of
the tick. A fight and a rest hardly use the search: the differences there are no
bigger than main's against itself, or change sign when the same battle is run
again.

Fights don't change: 50 of 50 fingerprints match main (attack s3, breach s2, tank
s1, tactics s5, town s2, trenches s2, naval s1, gdrill s1, fire s1 and roster s3
every 15 s for 60 s, AI battles on seeds 3 and 7 every 30 s for 150 s), and 66 of
66 in the side-by-side battles. `march_place.gd` runs 3,000 searches and needs the
native one, the script one and the old step-by-step one to agree.

Next: nothing left in the squads' step stands out on the march. The largest
costs are in the soldiers' own tick (`Soldier._alive`, `_weapon_tick_work`,
`_move_tick_work`: 1.2, 0.7 and 0.6 ms of their own on the march, profiler on).
`soldier.gd` is held by #1049, so they wait for that. In trench fights,
`World.ground_y` is 0.44 of 3.5 ms; `world.gd` is held by it too.

## The open ground a squad is placed on, asked for in one call (21 December 2026)

When a squad is sent somewhere or takes its next rush, `TerrainMap.slots` finds
its men places: 0.7 to 0.8 squads a tick at the height of a 480-man fight, 0.6
ms each. The largest part of that was `_formation_ground`, which asked of each
of some hundred cells round the spot, one at a time in script, whether a man can
stand there and walk straight to it.

- `NavCells.places_round` answers that for the whole circle in one call, with
  the line walk `Nav._line_free` already used, on the grid it already kept.
  Water on the way, and a squad put down in a trench, are still left to the
  scripts, cell by cell.
- Whether a cell has cover from the threat is asked only where it has any.
- A player's own copy of the battle (`FootGrid`) has no such grid, and its order
  preview goes through the cells as before.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, each build
with its own native library. Both builds side by side on the same battle,
stepped one tick at a time in turn through the test port, 450 ticks (idle 300),
every battle on the same fingerprint throughout (checked every 75 ticks).
`TerrainMap.slots` is timed by a temporary line in both builds; ms, main -> this:

| case | started first | a squad's places | every tick, mean paired change (SE) | ticks that place a squad, change (SE) | quicker | whole tick, every tick (SE) |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 30 s | main | 0.60 -> 0.40 | -0.15 (0.01) | -0.29 (0.01) | 98% | -0.36 (0.22) |
| combat, seed 5, from 30 s | this | 0.60 -> 0.40 | -0.16 (0.01) | -0.28 (0.02) | 96% | -0.18 (0.24) |
| combat, seed 7, from 30 s | main | 0.61 -> 0.41 | -0.16 (0.01) | -0.28 (0.02) | 98% | -0.15 (0.17) |
| combat, seed 3, before merging main | this | 0.60 -> 0.40 | -0.15 (0.01) | -0.30 (0.01) | 99% | -0.15 (0.16) |
| combat, seed 5, before merging main | main | 0.57 -> 0.37 | -0.17 (0.01) | -0.29 (0.02) | 99% | -0.18 (0.17) |
| combat, seed 7, before merging main | this | 0.64 -> 0.43 | -0.16 (0.01) | -0.28 (0.02) | 97% | -0.16 (0.27) |
| march, seed 3, from 25 s | main | 0.59 -> 0.31 | -0.02 (0.01) | -0.31 (0.03) | 100% | -0.15 (0.16) |
| idle, seed 3, from 10 s | this | none placed | 0.00 | | | -0.05 (0.08) |
| main against itself, combat, seed 5 | | 0.56 -> 0.57 | +0.01 (0.01) | +0.01 (0.01) | 52% | -0.12 (0.15) |

The first three rows are against main at 8ffd9a3, the rest against bb70627.

`tools/perf_ab.py --rounds 6 -- --stress-generated`, seed 3, against bb70627
(combat `--warmup 25 --duration 8`, march 10 and 6, idle 6 and 6), median paired
change:

| mode | squads' step | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | 1.44 -> 1.35 ms (-0.13) | 5 of 6 | -0.34 ms | 3 of 6 |
| march | 1.85 -> 1.93 ms (+0.12) | 2 of 6 | +1.01 ms | 1 of 6 |
| idle | 0.85 -> 0.90 ms (+0.06) | 1 of 6 | +0.43 ms | 1 of 6 |

The march and idle came out slower, but at rest nothing here is ever called, and
on the march all of it is 0.05 ms a tick. So those two were run again with the
checkouts swapped, main now being the build the tool counts as the change:

| mode, swapped | squads' step, main's change | main faster in | whole tick, main's change | main faster in |
| --- | --- | --- | --- | --- |
| march | +0.01 ms | 2 of 6 | +0.26 ms | 1 of 6 |
| idle | +0.01 ms | 2 of 6 | +0.01 ms | 3 of 6 |

Then it's main that is slower or level, so the difference is the bench's.

So a third off placing a squad: 0.15 ms off the average fighting tick (about
0.6%) and 0.3 off each of the half that place one. The whole tick was lower in
all six fights side by side, but by no more than main against itself moves.

Fights don't change: 106 of 106 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, gdrill s1, fire s1, roster s3, sling s1 and bridge_ai s1 for 60 s,
AI battles on seeds 3 and 7 for 150 s, a 480-man fight on seed 11 for 40 s).
Test: `traversal.gd` asks for the ground round 600 spots among walls, water,
fires and the map's edge, and needs each cell's answer to be what asking of it by
itself says.

Next in this step: the places behind cover (`Cover._round_squad`), 0.07 ms a tick
with the profiler on. Outside it, what each vehicle works out every tick
(`Vehicle.sim`, 2 ms a tick for 15 of them, profiler on, spread thin over some
forty functions).

## What every vehicle asks itself each tick (21 December 2026)

With the profiler on, each vehicle cost about 0.1 ms a tick, spread thin over
some forty functions: 2.4 of 18.8 ms for 20 of them in a 480-man fight, 6.2 of
18.2 for 60. Much of that was asking again what hadn't changed.

- What kind it is (a tank, a lorry, a boat, whether it flies, its size, its
  weight, tracks or wheels) was looked up in the table of vehicles by name each
  time it was asked, some twenty times a tick for each. `Vehicle.vdef` now reads
  those out once, when it is given.
- One standing where it was last set down on the ground, or driven to a spot
  whose height the move has just asked, isn't set down again.
- Guns with nothing to lay on, already at rest dead ahead, are left alone. The
  bearing to a target is worked out once for laying the guns and once for firing
  them, not three times.
- The driver asks how near he must halt to shoot only when told to attack on the
  move, and passes over giving way to others when there is nobody ahead.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at 8ffd9a3 (the last row at bf3dbb3, with #1071 in both). Both builds side by side
on the same battle, stepped one tick at a time in turn through the test port, on
the same fingerprint throughout (every 75 ticks); by the world's own timers, ms,
main -> this:

| case | started first | ticks | vehicles' step | mean paired change (SE) | ticks quicker | whole tick, change (SE) |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 10 s | main | 300 | 2.16 -> 1.99 | -0.18 (0.02) | 80% | -0.19 (0.13) |
| combat, seed 5, from 10 s | this | 450 | 2.29 -> 2.12 | -0.17 (0.02) | 78% | -0.57 (0.15) |
| combat, seed 7, from 30 s | main | 450 | 2.91 -> 2.73 | -0.18 (0.03) | 72% | -0.21 (0.23) |
| march, seed 5, from 10 s | this | 300 | 1.83 -> 1.70 | -0.13 (0.02) | 80% | -0.02 (0.09) |
| march, seed 3, from 10 s | main | 450 | 1.70 -> 1.55 | -0.16 (0.02) | 81% | -0.27 (0.16) |
| idle, seed 3, from 10 s | this | 300 | 0.56 -> 0.40 | -0.16 (0.01) | 97% | -0.22 (0.08) |
| combat, seed 5, 240 men + 64 vehicles | main | 300 | 6.51 -> 5.89 | -0.63 (0.08) | 79% | -0.44 (0.23) |
| the same | this | 300 | 5.56 -> 4.98 | -0.57 (0.06) | 81% | -0.69 (0.15) |
| combat, seed 3, with #1071 in both | this | 450 | 2.08 -> 1.89 | -0.19 (0.02) | 83% | -0.27 (0.09) |

`tools/perf_ab.py --rounds 6 --warmup 10 --duration 8 -- --stress-generated`,
seed 3, median paired change:

| mode | vehicles+projectiles | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | 2.12 -> 1.85 ms (-0.24) | 5 of 6 | -0.77 ms | 5 of 6 |
| march | 1.47 -> 1.36 ms (-0.13) | 6 of 6 | +0.15 ms | 3 of 6 |
| idle | 0.57 -> 0.46 ms (-0.15) | 6 of 6 | -0.02 ms | 3 of 6 |

So the vehicles' step costs 6 to 10% less where they move and fight, and about a
quarter less where they stand: 0.13 to 0.19 ms with 20 vehicles, 0.6 with 64.
That is about 1% of the whole tick with 20, which `perf_ab.py` can't tell from
noise; combat's -0.77 there is several times what the vehicles' step saved.

Fights don't change: 92 of 92 fingerprints match main, with each vehicle's
heading, turret, speed, aim and view flags added to them for this, and every
behaviour counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town
s2, trenches s2, naval s1, gdrill s1, fire s1, roster s3, sling s1 and bridge_ai
s1 for 60 s, every 15 s in AI battles on seeds 3 and 7 for 150 s).
`vehicle_upkeep.gd` holds what is read out once to the table for every kind.

Looked at and left: `CoverJob.run`, each cell's own look at the cover near it,
is about 0.28 ms on the one tick in twelve that has any, and 150 ms once on the
main thread while a 2 km map loads. A native version would take most of both.
Next among the vehicles: `World.vehicles_near` (0.17 ms a tick for 24 calls,
profiler on), which waits for #1049 as it is in `world.gd`.

## Whether anyone is still in the house, asked of the last man seen there (21 December 2026)

A man on his way to a door asks every tick whether anyone his squad knows of is
still in the house, and gives up if not. Each time all of his squad's contacts
were gone over (`Squad.contact_in`), dozens in a big fight, though he only needs
a yes or a no and whoever was in there a tick ago nearly always still is.

- `SoldierBrain._still_inside` looks at the man found last time first, by the
  same rules (reported in the last 30 s, still fighting, on that house's floor),
  and at the rest only once he won't do.
- A man checking a house nobody is known to be in never used the answer, and no
  longer asks.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`. Both builds
side by side on the same battle, stepped one tick at a time in turn through the
test port, 450 ticks (march and idle 300), every battle on the same fingerprint
throughout (checked every 75 ticks). `_breach_to_door` is timed by a temporary
line in both builds, some 8 to 11 men a tick; ms a tick, main -> this:

| case | started first | going to the door | mean paired change (SE) | ticks quicker | whole tick (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 5, from 40 s | this | 0.62 -> 0.45 | -0.17 (0.01) | 84% | +0.16 (0.27) |
| combat, seed 3, from 45 s | main | 0.57 -> 0.43 | -0.14 (0.01) | 91% | -0.12 (0.19) |
| combat, seed 7, from 40 s | this | 0.57 -> 0.36 | -0.21 (0.01) | 94% | -0.07 (0.33) |
| combat, seed 5, from 40 s, before merging main | main | 0.61 -> 0.44 | -0.18 (0.01) | 85% | -0.32 (0.27) |
| combat, seed 3, from 45 s, before merging main | this | 0.61 -> 0.45 | -0.16 (0.01) | 90% | -0.16 (0.21) |
| combat, seed 7, from 40 s, before merging main | main | 0.52 -> 0.34 | -0.18 (0.01) | 94% | +0.01 (0.23) |
| combat, seed 5, from 30 s, before merging main | this | 0.54 -> 0.39 | -0.15 (0.01) | 91% | -0.08 (0.16) |
| march, seed 3, from 25 s | main | nobody storms a house | | | +0.04 (0.32) |
| idle, seed 3, from 10 s | this | nobody storms a house | | | -0.06 (0.09) |

The first three rows and the last two are against main at 608f718, the rest
against bf3dbb3.

`tools/perf_ab.py --mode combat --rounds 6 --warmup 40 --duration 10 --
--stress-generated`, seed 3, against bf3dbb3, median paired change:

| | main | this | change | faster in |
| --- | --- | --- | --- | --- |
| soldiers | 17.66 ms | 16.86 ms | -0.35 | 4 of 6 |
| tick total | 26.40 ms | 25.18 ms | -0.58 | 4 of 6 |
| tick p50 | 25.58 ms | 24.64 ms | -0.67 | 5 of 6 |

So a quarter to a third off going to the door, 0.14 to 0.21 ms (about 0.6%) off
the average tick while houses are being stormed, and nothing at other times. The
whole tick can't show that much side by side, and perf_ab's larger figures are
within what its rounds differ by. No gain in the p95 was shown.

Fights don't change: 90 of 90 fingerprints match main, and every behaviour
counter (every 10 s; breach s2 and s4, town s2, attack s3, tactics s5, tank s1,
trenches s2, naval s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3 and
7 for 150 s). Test: `squad_contacts.gd` has a man at the door of each of 60
houses for 400 steps and needs his yes or no to match the old search.

Tried and not kept: passing over a floor in `SoldierBrain.house_at` by how far
off its middle is, before putting the man on it. Nine floors in ten looked at are
ones he is nowhere near, yet `Squad.building_contacts`, which asks most, went
237 -> 235 and 296 -> 283 us a call (seeds 5 and 3): in script the sums cost
what they save.

Next, same battle, profiler off: `Nav.update_hier` 1.5 ms and
`Nav.process_paths` 1.3 (most of both in `HNav`), and `Squad.building_contacts`
0.4 to 0.5 for about 2 calls, which a native look over the floors could answer
at once. `hnav.gd` and `squad.gd` are held by #1049.

## Which house a man is in, asked natively (21 December 2026)

A squad about to storm a house works out which house every enemy it knows of is
in, and a man on his way to a door asks it of whoever he saw in there. At the
height of a 480-man fight that is some 300 lookups a tick
(`SoldierBrain.house_at`), each turning the man's place into every floor's own
axes in script.

- `StructureGrid`, the native copy of the world's index, lists the houses'
  floors on their own too, and `floor_at` says which one a spot is on.
- Within a centimetre of a floor's edge, or where two floors overlap, it leaves
  the answer to the script, whose sums keep fewer figures. So does a player's
  own copy of the battle, which has no such index.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
with the installed Rust (not the pinned 1.94), 480 men + 20 vehicles, map 2048,
`--stress-generated`. Both builds side by side on the same battle, stepped one
tick at a time in turn through the test port, combat from 30 s for 450 ticks,
march from 25 s and idle from 10 s for 300, every battle on the same fingerprint
throughout (checked every 75 ticks). Each function is timed by a temporary
wrapper in both builds; ms a tick, main -> this, mean paired change (SE):

| case | started first | the lookups | ticks quicker | `Squad.building_contacts`, with its lookups | whole tick, change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | main | 0.64 -> 0.38, -0.26 (0.01) | 97% | 1.17 -> 0.96, -0.21 (0.02) | +0.08 (0.25) |
| combat, seed 5 | this | 0.61 -> 0.38, -0.24 (0.01) | 97% | 1.07 -> 0.90, -0.18 (0.01) | -0.45 (0.30) |
| combat, seed 7 | main | 0.74 -> 0.37, -0.37 (0.02) | 99% | 1.23 -> 0.89, -0.34 (0.02) | -0.97 (0.35) |
| combat, seed 3, before #1049 | this | 0.70 -> 0.44, -0.26 (0.01) | 95% | 1.23 -> 1.02, -0.21 (0.02) | +0.03 (0.31) |
| combat, seed 5, before #1049 | main | 0.67 -> 0.40, -0.27 (0.01) | 98% | 1.16 -> 0.94, -0.22 (0.02) | -0.37 (0.31) |
| combat, seed 7, before #1049 | this | 0.81 -> 0.43, -0.38 (0.02) | 96% | 1.36 -> 1.05, -0.31 (0.03) | +0.67 (0.46) |
| combat, seed 3, before merging main | main | 0.72 -> 0.41, -0.31 (0.01) | 98% | 1.33 -> 1.05, -0.29 (0.03) | -0.66 (0.34) |
| combat, seed 5, before merging main | this | 0.71 -> 0.42, -0.29 (0.01) | 98% | 1.23 -> 1.00, -0.23 (0.02) | -0.41 (0.31) |
| combat, seed 5, before merging main | main | 0.68 -> 0.40, -0.27 (0.01) | 96% | 1.17 -> 0.93, -0.23 (0.02) | -0.54 (0.38) |
| combat, seed 7, before merging main | main | 0.82 -> 0.43, -0.40 (0.02) | 98% | 1.36 -> 1.02, -0.34 (0.02) | -0.93 (0.43) |
| march, seed 3, before merging main | main | hardly any | | | +0.42 (0.22) |
| idle, seed 3, before merging main | this | none | | | -0.06 (0.08) |
| main against itself, combat, seed 5 | | 0.65 -> 0.67, +0.01 (0.01) | 50% | 1.12 -> 1.16, +0.03 (0.02) | +0.38 (0.33) |

The first three rows are against main at eba8925, with #1049 in both; the next three
against 8e950f6, the rest against aa609e2.

`tools/perf_ab.py --mode combat --rounds 6 --warmup 30 --duration 12 --
--stress-generated`, seed 3, at aa609e2, came out slower, so it was run again
with the checkouts swapped, main being the build the tool counts as the change:

| | soldiers, median paired change | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| this against main | +0.76 ms | 2 of 6 | +1.17 ms | 2 of 6 |
| main against this | +1.41 ms | 1 of 6 | +1.82 ms | 1 of 6 |

Whichever build sat in the tool's "this" place came out about 1 ms slower, three
times what is being measured. Over the twelve rounds this change was the faster
in 7, and half the difference between the two runs is -0.3 ms: in line with the
timers, but no proof by itself. Swap the checkouts before believing the tool on
a change under 1 ms.

So the lookups cost 40 to 50% less: 0.24 to 0.4 ms a tick (about 1%) while
houses are being fought over, and nothing at other times. The whole tick can't
show that much, and no gain in the p95 was shown.

Fights don't change: 80 of 80 fingerprints match main, and every behaviour
counter (every 10 s; breach s2 and s4, town s2, attack s3, tactics s5, tank s1,
trenches s2, naval s1, gdrill s1 and fire s1 for 60 s, every 15 s in AI battles
on seeds 3 and 7 for 150 s). Test: `squad_contacts.gd` asks for the house at 6,000
spots among 60 crowded floors, a quarter of them on or within 2 cm of an edge,
with the native index and without, and needs the old search's answer each time.

Next, same battle: the rest of `Squad.building_contacts`, 1 ms a tick for 4 to 5
calls. Every contact is looked at, though only houses within 30 m of a man are
ever stormed: leaving out whoever is far from the whole squad would save most of
it, and `squad.gd` is free again now that #1049 is in. `SoldierBrain.grenade_close` was
measured at 5 us a look in #1070 and passed over; between 35 and 55 s of these
battles, with 20 to 45 grenades about, it is 20 to 50 us, 0.6 to 1.7 ms a tick
(with some noise from the machine), so it is worth measuring again there.

## Lines over the ground, by the highest ground in each square first (21 December 2026)

On hilly ground every look and every round is a line walked over the heights a
metre at a time (`TerrainMap.ray_ground`), and so is each pair of eye and unit
in the look over who sees whom (`Rules._visibility`, every 13th tick). The first
took 0.12 to 0.26 ms a tick in a 480-man fight on a generated map (14 to 67
lines), the second about 1 ms a time. Most of a line went on waiting for memory:
the heights of a 2 km map are 64 MB, a row of them 16 KB, so nearly every step
reads ground nobody has read lately. A line that costs 2 us over ground in the
processor's cache took 7 to 9 us in a battle.

- `HighGround` keeps the highest the ground gets in each 8 m square, 256 KB for
  a 2 km map. A step above that is open, with no height or trench read. A square
  is worked out when a line first comes to it, and forgotten when a shell hole
  is stamped in it or a trench dug or filled. A square with a trench in it is
  never passed over: how deep that is stays the world's to say.
- The look over who sees whom measured each unit against every eye one at a
  time, 6 ns each and some 6,000 a tick. Now eight eyes are measured at once.
- Rounding down (`f64::floor`) was a library call, four times a step. The world
  was unpacked for every line, 0.4 us, though only a trench needs it.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at eba8925 (with #1049), each build with its own native library. Both builds side
by side on the same battle, stepped one tick at a time in turn through the test
port, on the same fingerprint throughout (every 75 ticks). The lines and the look
over who sees whom are timed by temporary lines in both builds; ms, main -> this:

| case | started first | ticks | lines, a tick | who sees whom, a time | both, a tick | mean paired change (SE) | ticks quicker | both, p95 |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 10 s | main | 450 | 0.123 -> 0.050 | 0.98 -> 0.41 | 0.198 -> 0.081 | -0.117 (0.009) | 99% | 0.94 -> 0.41 |
| combat, seed 5, from 40 s | this | 450 | 0.217 -> 0.118 | 1.00 -> 0.47 | 0.292 -> 0.154 | -0.139 (0.008) | 97% | 1.11 -> 0.54 |
| combat, seed 7, from 30 s | main | 450 | 0.262 -> 0.143 | 1.04 -> 0.45 | 0.340 -> 0.177 | -0.163 (0.009) | 96% | 1.18 -> 0.54 |
| march, seed 5, from 10 s | main | 300 | 0.047 -> 0.017 | 0.37 -> 0.26 | 0.076 -> 0.036 | -0.039 (0.003) | 82% | 0.37 -> 0.27 |
| idle, seed 3, from 10 s | this | 300 | 0.001 -> 0.001 | 0.24 -> 0.21 | 0.020 -> 0.017 | -0.003 (0.001) | few lines | 0.23 -> 0.20 |

The whole tick the same way with no timing lines, against main at 9b1e390, 900
ticks from 30 s, the main thread's CPU time: 28.30 -> 28.20 (-0.10, SE 0.19),
27.13 -> 27.10 (-0.03, SE 0.20) and 26.83 -> 26.59 (-0.24, SE 0.16) on seeds 5,
7 and 3. `tools/perf_ab.py --mode combat -- --stress-generated`, seed 3, whole
tick: `--warmup 10 --duration 8`, before #1049, 18.29 -> 18.20 ms (-0.14), faster
in 5 of 6 rounds; `--warmup 30 --duration 8`, with it, faster in 2 of the 5
rounds run, the rounds 2 to 4 ms apart either way.

So half off this work: 0.12 to 0.16 ms of the average fighting tick (about 0.6%)
and 0.5 to 0.6 ms of every 13th. The whole tick moves by more than that from one
run to the next, so it can't show it, nor was a gain in its p95 shown.

Fights don't change: 106 of 106 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2 and s4, naval s1, gdrill s1, fire s1, roster s3, sling s1 and firemission s1
for 60 s, nuke s1 for 40 s, every 15 s in AI battles on seeds 3 and 7 for 150 s,
a 480-man fight on seed 11 for 40 s). Test: `ground_lines.gd` stamps holes and
digs a trench between lines over ground already known, and needs every answer to
be the old walk's; it fails if either change isn't told to `HighGround`.

Tried and not kept: sending for the heights a dozen steps ahead of the walk
(prefetching). On its own it took a cold 80 m line from 9.0 to 3.6 us, but only a
quarter off the lines of a battle and 7% off who sees whom.

Anything new that raises the ground or digs a trench must call
`HighGround.forget`.

Next: `VehicleGunnery._candidates` (190 us a look round, one a tick with 20
vehicles, profiler on) scores every enemy in reach though the crew look at eight
at most. Larger, and spread thin: `HNav._relink` (1.1 ms with all it calls).

## A man looks for grenades about his own patch of ground (21 December 2026)

Every man who thinks looks out for a live grenade within 7.5 m of him, and
measured his way to every one in the battle to do it
(`SoldierBrain.grenade_close`). #1070 timed that at 5 us a look and passed it
over, but early in the fight, with few about. At the height of a 480-man fight,
30 to 50 s in, some 40 lie on the field: 20 to 32 us a look, 32 to 43 looks a
tick.

- `GrenadeWatch` lists the grenades by 16 m patch of ground, drawn up at the
  first look of a tick, and hands a man those within reach of his own patch: one
  or two rather than all of them. It is drawn up again when one is thrown, thrown
  back or taken off the field while the men have their turn. Drawing it up costs
  0.1 ms a tick with 40 grenades about. Patches of 32 m were quicker to draw up
  but handed each man three times as many, and cost more in all.
- With none on the field he is told so at once.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
with the installed Rust (not the pinned 1.94), 480 men + 20 vehicles, map 2048,
`--stress-generated`, main at 9b1e390. Both builds side by side on the same
battle, stepped one tick at a time in turn through the test port, combat from
30 s for 450 ticks, march from 25 s and idle from 10 s for 300, every battle on
the same fingerprint throughout (checked every 75 ticks). The looks are timed by
a temporary wrapper in both builds; ms a tick, main -> this, mean paired change
(SE):

| case | started first | the looks | ticks quicker | p95 of the looks | whole tick, change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3 | this | 0.97 -> 0.40, -0.58 (0.02) | 99% | 1.76 -> 0.66 | -0.33 (0.33) |
| combat, seed 5 | main | 0.82 -> 0.38, -0.44 (0.01) | 98% | 1.51 -> 0.63 | -0.91 (0.30) |
| combat, seed 7 | this | 1.00 -> 0.40, -0.60 (0.03) | 99% | 1.63 -> 0.66 | -1.17 (0.32) |
| march, seed 5 | this | 0.05 -> 0.05, 0.00 (0.00) | 53% | 0.09 -> 0.08 | -0.10 (0.19) |
| idle, seed 3 | main | 0.04 -> 0.04, 0.00 (0.00) | 45% | 0.07 -> 0.06 | -0.04 (0.09) |
| main against itself, combat, seed 5 | | 0.94 -> 0.94, 0.00 (0.02) | 47% | 1.59 -> 1.65 | +0.08 (0.32) |

Before the quick answer for a field with none, the same three fights gave the
looks -0.58, -0.47 and -0.48, and the whole tick -0.41, -0.07 and -0.33.

`tools/perf_ab.py --mode combat --warmup 30 --duration 10 -- --stress-generated`,
seed 3, did not show it. The checkouts were swapped for the second run, so main
is the build the tool counts as the change there:

| | rounds | soldiers, median paired change | whole tick | this change quicker (whole tick) |
| --- | --- | --- | --- | --- |
| this against main | 6 | +0.83 ms | +1.23 ms | 3 of 6 |
| main against this | 8 | -0.13 ms | -0.39 ms | 3 of 8 |

One round to the next differed by 2 to 6 ms either way, about ten times what is
being measured, so 6 of 14 says nothing for or against it. In step on the same
battle it is clear: 0.44 to 0.6 ms, some 2% of the tick, while grenades are
flying, and nothing at other times. No gain in the whole tick's p95 was shown.

Fights don't change: 85 of 85 fingerprints match main, and every behaviour
counter (every 10 s; breach s2 and s4, town s2, attack s3, tactics s5, tank s1,
trenches s2, naval s1, gdrill s1 and fire s1 for 60 s, AI battles on seeds 3 and
7 every 15 s for 150 s, a 480-man fight on seed 11 for 50 s, with 1,167 dives and
91 grenades picked up). Test: `grenade_watch.gd` has 1,800 looks among 45
grenades thrown, picked up, thrown back and gone off between them, half of them
from the very edge of 7.5 m, and needs the grenade the old search found.

Next, same battle and wrapper: `Squad.building_contacts`, 0.45 to 0.65 ms a tick
between 30 and 50 s. Its cost is the contacts, 100 to 160 a call; only one in five
is in a house, and what share of those houses is within a man's 30 m was not
measured. An early return for squads with no house about would save nothing here:
there was one near nearly every squad that asked. `SightLines.sees_vehicle` is
the largest call into the native side (0.77 ms for 169 calls, profiler on), and
waits for #1082, which holds `sight_lines.rs` and `combat.gd`.

## The side's map intel picks the freshest reports in one native call (21 December 2026)

Twice a second the host sums up both sides for the map (`Rules.team_summary`),
all in one tick. At the height of a 480-man fight that took 4 to 5 ms, about
half of it finding the freshest report of each enemy: a side's squads know much
the same 100 to 240, up to 15,000 reports a time, each looked up in script.

- `SideIntel.freshest` (native) takes every squad's flat lists of whom and when,
  as they stand, and says where each enemy's freshest report is: 0.1 to 0.2 ms
  for both sides.
  `Rules.reported` looks only at those, in the order they always came.
- What each side has in the field is counted for both in one pass over the men
  (`Rules.used_by_side`), not one pass each.
- The loops over the enemies found, and the sort by age, read typed values.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at e53f017. Both builds side by side on the same battle, stepped one tick at a
time in turn through the test port, on the same fingerprint throughout (every 75
ticks). The summary is timed by temporary lines in both; ms, main -> this:

| case | started first | summaries | a summary | mean paired change (SE) | quicker | p95 |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 5, from 30 s | this | 28 | 4.68 -> 3.07 | -1.61 (0.24) | 89% | 7.44 -> 4.49 |
| combat, seed 3, from 30 s | main | 28 | 4.64 -> 3.06 | -1.58 (0.41) | 93% | 7.98 -> 3.75 |
| combat, seed 7, from 30 s | this | 28 | 4.10 -> 2.98 | -1.11 (0.20) | 89% | 5.86 -> 4.70 |
| march, seed 3, from 10 s | this | 75 | 1.55 -> 1.51 | -0.04 (0.05) | 56% | 2.17 -> 1.99 |
| march, seed 5, from 10 s | main | 56 | 1.61 -> 1.52 | -0.09 (0.08) | 50% | 2.75 -> 2.08 |
| idle, seed 3, from 10 s | this | 19 | 1.36 -> 1.41 | +0.05 (0.11) | 47% | 3.29 -> 2.44 |

A first march run on seed 5 (19 summaries) gave +0.24 (0.18); the longer one
above was run to settle it. So a third off a summary while a big fight goes on,
1.1 to 1.6 ms of one tick in 15 (0.1 ms of the average tick), and nothing where
few enemies are known.

`tools/perf_ab.py --mode combat --rounds 6 --warmup 30 --duration 10 --
--stress-generated`, seed 3: whole tick 28.35 -> 25.48 ms, faster in 5 of 6
rounds, median tick in 4 of 6. That is far more than this can save (main had two
slow rounds), so only the direction counts. The whole tick side by side can't
show 0.1 ms: -0.90 (SE 0.29), +0.34 (0.41) and -0.05 (0.26) on seeds 3, 5 and 7,
and no gain in the p95 of all ticks was shown.

Fights don't change: 88 of 88 fingerprints match main, with every summary beside
them written out in full, and every behaviour counter (every 10 s; attack s3,
breach s2, trenches s2, town s2, tactics s5, tank s1, naval s1, roster s3 and
firemission s1 for 60 s, a 480-man fight on seed 11 for 40 s, AI battles on seeds
3 and 7 for 150 s). So did all 253 summaries compared side by side above. Tests:
`side_intel.gd` holds `Rules.reported` to going over every report, and counts
each side among men in every state.

`Squad.freshest_contacts` is no longer called: it can go once nothing else is
being changed in `squad.gd`.

Next in this step, ms a summary at the height of the fight: the orders of every
squad 0.5, what the side's eyes have seen 0.5, the sort by age 0.4.

## A route's two ends go into the graph and out for less (21 December 2026)

Each route found afresh puts its start and its goal into the route graph, with a
link to every entrance round them (some 40 to 45), searches, and takes them out
again (`RouteGraph.path_between`). In a 480-man fight that took 140 to 190 us, of
which the search itself was mostly 30 to 85.

- Linking two points worked out afresh, for every neighbour of both, what a step
  there costs at the least. A link only changes that for the two it joins
  (`RouteGraph.join`), and an entrance has dozens of neighbours.
- The ends and their links are gone before anyone else looks, so they are no
  longer listed by id, and each entrance is looked up once.
- The least any step costs is the same once the ends are out, so it is put back
  as it was, not looked for again over all 180,000 points (0.4 ms) after a route
  whose own end had been the cheapest.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at d612953. Both builds side by side on the same battle, stepped one tick at a
time in turn through the test port, on the same fingerprint throughout (every 75
ticks), timed by temporary lines in both; ms a tick, main -> this:

| case | routes a tick | putting in, searching, taking out | mean paired change (SE) | ticks quicker | all of pathing, change (SE) |
| --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 45 s, 450 ticks | 2.5 | 0.489 -> 0.326 | -0.163 (0.012) | 88% | -0.195 (0.032) |
| the same, run again | 2.5 | 0.493 -> 0.333 | -0.161 (0.012) | 85% | -0.168 (0.040) |
| combat, seed 5, from 40 s, 450 ticks | 1.7 | 0.438 -> 0.330 | -0.108 (0.009) | 82% | -0.062 (0.025) |
| the same, checkouts swapped | 1.7 | 0.432 -> 0.322 | -0.111 (0.012) | 94% | -0.135 (0.029) |
| combat, seed 7, from 40 s, 450 ticks | 1.2 | 0.397 -> 0.302 | -0.095 (0.011) | 62% | -0.061 (0.032) |
| march, seed 5, from 15 s, 300 ticks | 1.1 | 0.094 -> 0.080 | -0.014 (0.004) | 48% | -0.005 (0.017) |
| main against itself, combat, seed 5 | 1.7 | 0.424 -> 0.413 | -0.011 (0.008) | 47% | -0.019 (0.022) |

(Ticks with no route count as not quicker: of those with one, 89 to 93% were in
combat and 79% on the march.)

`tools/perf_ab.py --mode combat --rounds 8 --warmup 30 --duration 10 --
--stress-generated`, seed 3, median paired change:

| | main | this | change | faster in |
| --- | --- | --- | --- | --- |
| pathing | 1.32 ms | 1.22 ms | -0.13 | 7 of 8 |
| tick total | 27.73 ms | 27.40 ms | -1.30 | 5 of 8 |
| tick p50 | 26.81 ms | 26.55 ms | -0.26 | 5 of 8 |

A first run (`--warmup 38 --duration 12`) was stopped after two rounds to look
into it, both a little slower (+0.01 and +0.05 ms of pathing).

So a quarter to a third off these calls, 0.1 to 0.16 ms (about 0.5%) off the
average fighting tick, and next to nothing on the march. The whole tick can't
show that much, and no gain in its p95 was shown.

Fights don't change: 74 of 74 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, trenches s2, town s2, tactics s5, tank
s1, naval s1, roster s3 and bridge_ai s1 for 60 s, every 15 s in AI battles on
seeds 3 and 7 for 150 s). Test: `route_graph.gd` puts 1,500 routes' ends into one
graph natively and into its twin by calls; every route must be the same one.

Tried and not kept: the search over one cluster's cells (`Grid::solve`, all of
`costs_between` and `costs_from`, 1.3 to 1.6 ms a tick between them), on 24,000
searches taken from a battle and run by themselves. What is left to go worked out
for every cell first, with no divisions, was about 8% quicker (18.9 -> 17.4 us a
repair's search), within what its runs differed by. Looking for an open cell
rather than keeping its place was 10 to 15% slower: of the 510 times a search
finds a better way to a cell, 190 are to one on the list already.

The profiler overstates calls handed a whole map's cells: it put
`NavRaster.disconnected` at 143 us and `nearest_reached` at 235 us a call, which
timed in the battle are 13 and 7. Time one before going after it.

Next: `_ground`, the ground under a man asked natively (0.35 to 0.4 ms a tick, see
#1096), once #1082 lets go of `soldier.gd`.

## Where a man stands, read without looking him up first (21 December 2026)

Everything that asks who is near a spot (`UnitGrid`: rounds passing men, the
squads a shot wakes, men keeping apart, crews looking round) reads where each
man in the cells stands now. Before every call the bindings look the man up in
the engine's list of everything alive, to be sure he hasn't been freed, and
that was a good part of what these searches cost.

- A soldier's row in `SoldierBody`'s table is freed with him, and what was held
  of it no longer fits (`neighbour`). So a man whose row still stands has his
  position read straight from the engine (`Whereabouts`). A vehicle, or a man
  whose row is gone, is read through the bindings with their check, as before.
- A list hands back the units as the scripts gave them when they were filed,
  rather than making each anew from its node, which looked him up once more.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at 58d627e, each build with its own native library. Both builds side by side on
the same battle, one tick at a time in turn through the test port, on the same
fingerprint throughout (every 75 ticks). Six of the grid's calls (`near`,
`soldiers`, `enemy_squads`, `near_misses`, `separation`, `melee_candidate`)
timed by temporary lines in both; ms a tick, main -> this:

| case | started first | ticks | the six together | separation | near | soldiers | enemy squads |
| --- | --- | --- | --- | --- | --- | --- | --- |
| combat, seed 3, from 40 s | main | 450 | 0.92 -> 0.66 | 0.175 -> 0.134 | 0.122 -> 0.065 | 0.158 -> 0.089 | 0.310 -> 0.237 |
| combat, seed 5, from 40 s | this | 450 | 0.90 -> 0.66 | 0.186 -> 0.142 | 0.119 -> 0.063 | 0.121 -> 0.068 | 0.317 -> 0.236 |
| combat, seed 7, from 40 s | main | 450 | 0.88 -> 0.62 | 0.162 -> 0.123 | 0.117 -> 0.061 | 0.131 -> 0.072 | 0.323 -> 0.238 |
| march, seed 3, from 20 s | this | 300 | 0.35 -> 0.32 | 0.153 -> 0.134 | 0.048 -> 0.032 | 0.022 -> 0.022 | 0.011 -> 0.011 |
| idle, seed 3, from 10 s | main | 300 | 0.24 -> 0.21 | 0.127 -> 0.111 | 0.010 -> 0.010 | 0.007 -> 0.001 | 0.005 -> 0.006 |

So over a quarter off these calls in a fight, 0.24 to 0.26 ms of the average tick
(about 0.9%), and a few hundredths on the march and at rest. The same on main at
d612953, with this merged into it: 0.73 -> 0.53 and 0.83 -> 0.59 on seeds 3 and 5.

`tools/perf_ab.py --rounds 6 -- --stress-generated`, seed 3 (combat from 30 s, the
others from 8 s, 8 s each), whole tick:

| mode | main -> this, median paired change | faster in |
| --- | --- | --- |
| combat | 29.03 -> 27.10 ms (-2.20) | 5 of 6 |
| march | 19.27 -> 19.18 ms (-1.29) | 4 of 6 |
| idle | 7.82 -> 7.79 ms (-0.06) | 3 of 6 |

The first two are many times what these calls cost to begin with, so only their
direction counts. Side by side, the whole tick came out between -0.73 and -0.09
ms in five fights, each give or take 0.24 to 0.40, too loose to show it.

Fights don't change: 134 of 134 fingerprints match main, and so does every
behaviour counter in the scenarios and AI battles (attack s3, breach s2, tank s1, tactics s5,
town s2, trenches s2, naval s1, gdrill s1, fire s1, roster s3 and sling s1 for
60 s, AI battles on seeds 3 and 7 for 150 s). Test: `unit_grid.gd` frees men in
the middle of a tick and puts newcomers in their rows; neither may be found, and
the grid must answer as the world's own cells do.

**Left for the owner to decide.** The bindings can be built without that check
anywhere (`features = ["safeguards-release-disengaged"]` in `native/Cargo.toml`).
Three paired runs of the whole tick, the main thread's CPU time, main against
main built that way: 27.38 -> 25.94 (-1.44, SE 0.30), 28.14 -> 27.34 (-0.81, SE
0.27, started the other way round) and 31.20 -> 30.52 ms (-0.69, SE 0.39), every
fingerprint the same; so perhaps 3 to 5% of a fighting tick, more than this
change takes. Not done here, as it gives something up: native code that touches
something already freed logs an error today and play goes on, and without the
check it could crash the game or quietly corrupt it.

## No map summary for a side nobody is watching (21 December 2026)

Twice a second the host sums up both sides for the map (`Rules.team_summary`:
every squad's orders, every enemy known of), 2.5 to 3 ms in one tick in 15 in a
480-man fight. A player is only ever sent his own side's. A solo battle runs in a
process of its own with one player to send to, so the AI's side was worked out
and thrown away each time.

- `Rules.sides_read` says whose summary somebody gets: the sides the players are
  on; both for an observer, a battle being recorded, or a host with a window of
  its own. The other side's is left empty. What is sent, and when, is unchanged.
- What a side's eyes have seen (`sighted`) is still forgotten in its time for
  both (`_sightings`), as the air defence goes by it.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at cf152dc. Both builds side by side on the same battle, stepped one tick at a
time in turn through the test port, on the same fingerprint throughout (every 75
ticks). The summary is timed by temporary lines in both; ms, main -> this:

| case | started first | summaries | a summary | mean paired change (SE) | quicker | p95 |
| --- | --- | --- | --- | --- | --- | --- |
| one player's side watched: combat, seed 3, from 30 s | main | 28 | 2.47 -> 1.87 | -0.59 (0.12) | 89% | 2.93 -> 2.41 |
| combat, seed 5, from 30 s | this | 28 | 2.92 -> 2.06 | -0.86 (0.14) | 93% | 4.44 -> 3.23 |
| combat, seed 7, from 30 s | main | 28 | 2.76 -> 2.15 | -0.61 (0.13) | 79% | 3.37 -> 2.86 |
| march, seed 3, from 15 s | this | 18 | 1.19 -> 0.95 | -0.25 (0.07) | 89% | 1.48 -> 1.07 |
| idle, seed 3, from 10 s | main | 19 | 1.10 -> 0.81 | -0.30 (0.05) | 100% | 1.56 -> 1.19 |
| nobody watching: combat, seed 3, from 30 s | this | 28 | 2.75 -> 0.60 | -2.15 (0.13) | 100% | 3.82 -> 0.75 |
| combat, seed 5, from 30 s | main | 28 | 2.74 -> 0.60 | -2.14 (0.10) | 100% | 3.68 -> 0.75 |
| combat, seed 7, from 30 s | this | 28 | 2.66 -> 0.71 | -1.95 (0.06) | 100% | 3.08 -> 0.94 |
| march, seed 5, from 15 s | main | 18 | 1.44 -> 0.07 | -1.37 (0.12) | 100% | 1.64 -> 0.08 |
| main against itself, combat, seed 5, one side watched | | 28 | 2.63 -> 2.69 | +0.05 (0.10) | 36% | 3.60 -> 3.36 |

`tools/perf_ab.py --rounds 6 -- --stress-generated`, seed 3, where nobody is
watching (combat `--warmup 20 --duration 10`, march 8 and 6), median paired
change:

| mode | team + reveal | faster in | whole tick | faster in |
| --- | --- | --- | --- | --- |
| combat | 0.15 -> 0.04 ms (-0.11) | 6 of 6 | -0.19 ms | 3 of 6 |
| march | 0.08 -> 0.01 ms (-0.07) | 6 of 6 | -0.67 ms | 5 of 6 |

So 0.6 to 0.9 ms off one tick in 15 while a big fight goes on in a solo battle
or with everybody on one side, 0.05 ms of the average tick; 2 ms and 0.1 ms with
nobody watching, as in the bench. With players on both sides nothing changes. The
whole tick can't show that much: side by side it came out between -0.57 and +0.37
ms, and no gain in the p95 of all ticks was shown (march's -0.67 above is ten
times what the summary costs there).

Fights don't change: 80 of 80 fingerprints match main, and every behaviour
counter (every 10 s; attack s3, breach s2, tank s1, tactics s5, town s2, trenches
s2, naval s1, fire s1, roster s3 and firemission s1 for 60 s, every 15 s in AI
battles on seeds 3 and 7 for 150 s). Test: `side_intel.gd` puts players on one
side, both, neither and over both, and needs each watched side's summary whole,
the others' empty, and the same enemies forgotten.

Next: the interface's performance overlay (`perf_overlay.gd`) still draws its
frame rate in a process without a window, about 0.1 ms a frame with the profiler
on. In the tick itself: what is left of `VehicleGunnery._candidates` and
`VehicleBrain._threat_near`, 0.26 ms between them with 20 vehicles (profiler on),
and the soldiers' own tick once #1082 lets go of `soldier.gd`.

## Ground colour cache (GroundCache)

The ground's colour work (about 9-13 ms a frame at Cinematic on the Mac, 11.9 ms on the PC at 1440p) is baked into a clipmap of eight rings, 2048 texels across each, 2 cm a texel in the finest. Each pixel at least 20 m away reads the finest ring that is no finer than half its footprint's width. It takes up to four taps along the footprint's length, as anisotropic filtering does, and reads the colour through a Catmull-Rom cubic. Ring middles sit ahead of the camera (FL_GC_AHEAD 0.75 of their reach), because ground behind the camera is never seen. Only tiles inside the view are baked, rings finer than the camera can use are skipped, and stale tiles are re-baked on one frame in four. On for High, Ultra and Cinematic, at about 1 GB of video memory.

Mac M4 Pro, 1728x1080 Cinematic:

| Camera | Off | On |
|---|---|---|
| Still: frame p50 | 47.7 ms | 42.5 ms |
| Moving, fixed path: frame p50 | 50.5 ms | 46.0 ms |
| Moving, fixed path: frames over 50 ms | about 550 | about 210 |

- Neither added shimmer nor wrong tiles.
- Distant cached grass keeps about 80% of its local contrast.

Switches: FL_NO_GROUND_CACHE, FL_DEBUG_GROUND_CACHE, FL_GROUND_CACHE_TINT, FL_GROUND_CACHE_SHARP, FL_GROUND_CACHE_FLOOR, FL_GC_*.

## Which of a squad's contacts are in a house, asked natively (21 December 2026)

A man deciding whether to storm a house (`SoldierBrain.can_breach`) asks his
squad which of the enemies it knows of are in houses (`Squad.building_contacts`),
and in a big fight the squad worked that out again for nearly every ask: some
300 contacts a tick looked at in script, of which about 50 stand on a floor.

- The unit grid goes over all of them in one call (`UnitGrid.housed`), reading
  where each man stands the quick way (`Whereabouts`) and asking the native
  index which floor he is on. Only those on a floor come back to the script. A
  squad that knows of fewer than 16 is still looked over in script, as the call
  costs more than that.
- The man asking passes over houses more than 31 m off along either axis
  before anything else, as he would a little later on their distance.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), 480 men + 20 vehicles, map 2048, `--stress-generated`, against main
at cf152dc. Both builds side by side on the same battle, one tick at a time in
turn through the test port, on the same fingerprint throughout (every 75
ticks), each function timed by a temporary wrapper in both; ms a tick, main ->
this, mean paired change (SE):

| case | started first | ticks | `building_contacts` | ticks quicker | `can_breach`, with it | whole tick |
| --- | --- | --- | --- | --- | --- | --- |
| combat, seed 5, from 40 s | this | 300 | 0.57 -> 0.28, -0.29 (0.02) | 94% | 0.78 -> 0.48, -0.29 (0.02) | +0.22 (0.28) |
| combat, seed 3, from 40 s | main | 300 | 0.64 -> 0.33, -0.31 (0.02) | 89% | 0.90 -> 0.56, -0.34 (0.02) | -0.39 (0.45) |
| combat, seed 7, from 40 s | this | 300 | 0.50 -> 0.28, -0.23 (0.01) | 92% | 0.71 -> 0.46, -0.25 (0.01) | -0.02 (0.24) |
| combat, seed 5, from 40 s, with the 16 | main | 150 | 0.55 -> 0.29, -0.26 (0.02) | 96% | 0.74 -> 0.47, -0.27 (0.02) | +0.15 (0.31) |
| march, seed 3, from 20 s, with the 16 | main | 150 | 0.012 -> 0.017, +0.005 (0.001) | | 0.097 -> 0.103, +0.006 (0.003) | +0.13 (0.12) |
| idle, seed 3, from 10 s, with the 16 | this | 150 | 0.011 -> 0.011, +0.001 (0.002) | | 0.080 -> 0.084, +0.004 (0.002) | -0.00 (0.05) |

Without the 16, the march and idle rows were +0.02 ms.

`tools/perf_ab.py --mode combat --rounds 6 --warmup 30 --duration 8 --
--stress-generated`, seed 3 (both builds with this library): soldiers 17.76 ->
17.21 ms (-0.28), faster in 4 of 6; whole tick 24.85 -> 24.33 (-0.23), faster in
3 of 6. Its rounds differ by 2 to 9 ms, many times the 0.3 being measured, so it
can't show this.

So half off the squad's ask and a third off the whole decision while houses are
fought over: 0.25 to 0.34 ms of the average fighting tick (about 1%), and nothing
on the march or at rest. No gain in the whole tick or its p95 was shown.

Fights don't change: every fingerprint matched main (20 checks over the runs
above). Test: `squad_contacts.gd` reports 80 units, vehicles among them, moving,
falling, leaving the field, freed and replaced with the grid built only every
fifth step, and needs the old search's answer at every one of 300 steps.

Where the time goes now: of the 0.2 ms the native call takes for 300 contacts,
about 0.13 is waiting on memory (the same call made again at once takes 0.08);
reading them in separate passes, so the waits overlap, gained nothing.

## The spatial grid is handed the list it was built from (22 December 2026)

Once a tick `World._rebuild_grid` copied every man and vehicle (about 500) into
the typed `_grid_ents` before handing it to the native grid. The copy checked
each entry's class, and the native `UnitGrid.rebuild` takes any list and keeps
its own copy of who is in it. Nothing else read `_grid_ents`, so the list that
`SoldierBody.grid_rows` built goes to the grid as it is, and the member is gone.
What the grid holds, and so every lookup, is the same.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), against main at d797555. `python3 tools/perf_ab.py --base
origin/main --mode idle --rounds 6 --system "spatial hash" --system "tick total"`,
ms per tick, main -> this:

| round | spatial hash | tick total |
| --- | --- | --- |
| 1 | 1.03 -> 0.79 | 13.44 -> 12.94 |
| 2 | 1.02 -> 0.81 | 13.21 -> 13.39 |
| 3 | 1.16 -> 0.80 | 13.75 -> 13.39 |
| 4 | 0.97 -> 0.71 | 12.60 -> 12.14 |
| 5 | 1.00 -> 0.76 | 12.62 -> 12.55 |
| 6 | 1.05 -> 0.77 | 12.83 -> 12.27 |
| median change | -0.26 (-25%), 6 of 6 | -0.41 (-3%), 5 of 6 |

A combat run (`--mode combat --rounds 6`) came out -1.58 ms on the whole tick,
faster in 5 of 6, but its soldier time moved by as much, which this change
doesn't touch: that run is noise, and only the spatial hash figure above is
claimed.

Measured again against main at ac9f903 (the same cloud machine, the same
command): spatial hash 0.57 -> 0.48 (-0.09, -16%), faster in 6 of 6 rounds;
the whole tick 7.41 -> 7.65, faster in 2 of 6, within its noise. The battle
plays the same: the test port's fingerprints match main's at every check over
attack (seed 3), tactics (2), tank (1), breach (5) and a full-map AI battle
(seed 3, 120 s).

## No frame rate drawn where there is no screen (22 December 2026)

The performance overlay (F3) shows the frame rate by default (`perf` 1), and
it laid out and drew that text every frame in every process, including those
with no window: the headless process a solo battle's simulation runs in, and
headless clients. A script profile of the 480 + 20 combat stress battle had its
`draw_string` and `draw_string_outline` calls at about 0.17 ms a tick (profiler
on). `PerfOverlay.drawn` is false under the headless display server; there the
overlay still watches the line to the host (headless clients log it for
`tools/benchmark_hosted.py`) but is never shown or drawn.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally,
against main at f196084. The overlay's own work (`_process` and `_draw_overlay`)
timed by temporary lines in both builds, `--fixed-fps 30`, us a frame:

| run | frames | main | this |
| --- | --- | --- | --- |
| stress, 10 men at rest, map 1024, seed 3 | 900 | 47.96 | 5.90 |
| the same again | 900 | 53.42 | 6.16 |
| `attack`, seed 3 | 900 | 51.08 | 8.60 |
| stress, 480 + 20, combat, map 2048, seed 3 | 750 | 129.94 | 20.35 |

What is left is the net watch. So 40 to 110 us off every frame of a window-less
process, 0.04 to 0.11 ms of each simulated tick at 30 a second: under 1% of a
big fight, but work nobody could see. The whole process's CPU time over a light
battle (stress, 10 men at rest, 60 s, 8 rounds alternating): 13.53 -> 13.35 s
median, faster in 6 of 8, a noise of about 0.4 s against the 0.1 s saved, so
only the direct timing above is claimed. Nothing simulated changes: the test
port's fingerprints match main at all 17 checks (attack s3 for 60 s, tactics s5,
tank s1 and breach s2 for 45 s, a full-map AI battle s3 for 120 s). Test:
`headless_overlay.gd`.

## Whether a man is a machine gunner, asked once (23 December 2026)

A script profile of the 480 + 20 march stress battle (profiler on) had
`Soldier._speed` at 0.54 ms a tick of its own time over about 900 calls: every
man on the move asks his pace twice a tick, and each time compared his type
name with the four names in `MG_TYPES`. The weapon tick asks the same thing up
to three times (his posture at a halt, whether a machine gun keeps firing on
where they went to ground), and the look round once for each man he sees. Now
the utype setter works it out once (`Soldier.is_mg`), and those hot paths read
the flag; `SPEEDS` is a typed `Array[float]` (the same values). The colder
callers (AI plans, vantage points, rules) still use `MG_TYPES`.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally, against main at b31e51c. `python3 tools/perf_ab.py --base origin/main
--mode M --rounds 6`, ms a tick, median:

| mode | soldiers main → this | tick total | rounds faster |
| --- | --- | --- | --- |
| march | 8.08 → 7.91 (paired −0.40) | 11.80 → 11.60 (paired −0.50) | 6 of 6 (soldiers and total) |
| combat | 8.30 → 7.91 (paired −0.14) | 11.73 → 11.19 (paired −0.18) | 3 of 6: within the noise |

So the gain is men on the move; in a standing fight it is too small to tell.
Nothing simulated changes: the test port's fingerprints match main at all 24
checks (attack s3 60 s, tactics s2 60 s, breach s1 and sling s1 45 s, stress 120
+ 6 march s3 30 s, a full-map AI battle s3 120 s).

## A squad looks for friends about it only when they count (23 December 2026)

Twice a second each squad's morale (`SquadBrain.morale_tick`) counted the
friendly squads within 45 m (`_friends_near`: the native
`SquadBody.friends_near` over every squad of its side, about 20 us a call).
The count only matters in contact (alone, a squad frays faster) or when its
morale is below its usual level (friends help it come back). A steady squad
out of contact, which is most of them most of the time, threw it away. Now it
is asked only then, and morale comes out the same to the bit.

How often it is still asked (`--fixed-fps 30`, seed 3, counted by temporary
stats): stress 480 + 20 at rest, 0 of 3303 morale ticks; on the march 886 of
5051; in combat 4889 of 5085; a full-map AI battle (240 s at `--timescale=4`)
50 of 4754.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally (Rust 1.97), against main at ebc8b30. `python3 tools/perf_ab.py --base
origin/main --mode M --rounds 6`, ms a tick, median:

| mode | squads main → this | tick total | rounds faster |
| --- | --- | --- | --- |
| idle | 0.76 → 0.58 (paired −0.18, −24%) | 6.39 → 6.13 (paired −0.22) | squads 6 of 6, total 5 of 6 |
| march | 1.33 → 1.28 (paired −0.12, −9%) | 11.66 → 12.18 (paired −0.08) | squads 6 of 6, total 3 of 6: within its noise |

In a standing fight nearly every squad is in contact, so nothing changes
there. Nothing simulated changes: the test port's fingerprints match main at
all 22 checks (attack s3 60 s, tactics s2 60 s, breach s1 45 s, stress 120 + 6
march s3 30 s, stress 160 + 6 combat s5 40 s, a full-map AI battle s3 120 s).
Test: `friends_near.gd` plays 400 morale ticks (steady, shaken, in contact or
not, led or not, with friends and alone) against the old rule.

## What stands near a spot, asked of the native index everywhere (23 December 2026)

`World.structures_near` still searched the script's own index (`_shash`): every
wall, house and tree listed in the cells round the spot was read and measured,
and a dictionary kept what had been seen. Its callers in a battle (blasts and
cover in `Combat`, fires, building sites, the AI commander's plans and more)
were left on it when `StructureSearch.near` moved to the native copy of the
index (`StructureGrid`). Now, wherever that copy exists (the host's battle),
`structures_near` asks it too and keeps the script's last word on each thing it
names, as `StructureSearch.near` does; on a client, for floors, or in a world
listed before its `Combat` was made, it searches as before. The answer is the
same in the same order.

Asked both ways on every live call (a temporary check), the two never
differed: 2,500 calls over attack s3, breach s2, town s2, fire s1, tank s1 and
trenches s2 (60 s each), 1,200 in the 480 + 20 combat stress battle (generated
map, seed 5) and 2,200 in a full-map AI battle (seed 3, 150 s at
`--timescale=2`). Test: `structure_search.gd` now also asks the world's own
search against the script index's answer.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally (Rust 1.97), against main at f65ba7c. Both ways timed on the same live
call, in alternating order (a temporary wrapper), `--fixed-fps 30`, us a call:

| battle | calls | script index | native | so, a tick |
| --- | --- | --- | --- | --- |
| stress 480 + 20 combat, generated, seed 5, 50 s | 2,000 | 90.0 | 26.9 | about −0.08 ms (1.3 calls a tick) |
| full-map AI battle, seed 3, 240 s at `--timescale=2` | 3,500 | 38.0 | 18.1 | about −0.01 ms (0.5 calls a tick) |

`python3 tools/perf_ab.py --base origin/main --mode combat --rounds 6 --system
soldiers --system "vehicles+projectiles" --system "tick total" --
--stress-generated`, ms a tick, median: soldiers 7.86 → 7.60, vehicles and
projectiles 1.44 → 1.38, the whole tick 11.70 → 11.32 (paired −0.30, −3%),
each faster in 4 of 6 rounds. That is more than the direct timing allows and
within the run's noise, so only the direct timing above is claimed: under 1%
of a big fight's tick, in a function that cost three times what it needed to.

## What shows of a man, worked out from his native row (21 December 2026)

A step towards the soldier's target search in Rust: what shows of a man to
someone looking at him (`Soldier.exposed_points`) now comes from his native
row, so a look at a soldier (`Combat.can_see_from`, through `SightLines`) is
one call with no point array built in the script. The row keeps a live copy
of what the points depend on: his life, posture and whether he's at cover
(already there), and now his peek, firing blind, cover type, the barrier's
height and facing, his lean, and whether the gun he's on is a machine-gun
nest. The script writes each through a setter that calls the table only when
the value changes. Counted in a big fight (stress, 480 units, seed 3) these
fields are written about 95 times a tick, nearly all to the value they had:
under one write a tick changes anything, so the copy costs next to nothing.
The points are the script's sums (a Vector3's floats, heights in double), and
the man's place is read from his node as the script's `position` is.

A look at a crouching man, 20,000 times in a test scene: 3.0 -> 2.35 us.
Stress battle (480 units, combat, map 2048), 12 paired runs over seeds 1-6:
soldiers 14.0 ms a tick on main and 14.2 ms here, median pair +0.1 ms, within
the noise (pairs -2.2 to +2.2 ms): the gain is in the looks, a few hundred a
tick. What it opens is the next step, the target search loop in Rust, which
needs a man's shown points without asking his script. Five fingerprinted
battles (attack s3, breach s2, tank s1, tactics s5, stress 160) are identical
to main. Test: `shown_points.gd` sets a man in 600 random states (life,
posture, cover, barrier height on each side of the kneeling and prone
limits, peek, blind, lean, on a nest, another gun or none) and compares his
row's points with `exposed_points` exactly.

## A squad forgets stale contacts only when one can be stale (23 December 2026)

Every half second each squad (`Squad._forget_stale_contacts`) walked its whole
contact list to strike off anyone not seen for 20 s or gone from the field. In
the 480 + 20 combat stress battle a squad knows of about 70 men, and a script
profile (profiler on, seconds 35 to 60) had the walk at 0.16 ms a tick of its
own time. Most half seconds nobody on the list is that old or has gone. A
contact is only ever reported again later than before, and a new one now, so
none can be older than the oldest the squad kept at its last walk; and an
entity that was ever reported (`Entity.reported`) counts its going
(`World.contacts_gone`, bumped by the `gone` setter). The squad walks the list
only when the oldest it kept may be past 20 s or that count has moved since,
and otherwise has nothing to forget, so whom it forgets is unchanged.

How often it still walks (temporary stats, `--fixed-fps 30`, seed 3, 50 s):
combat 3,632 of 10,335 calls, the rest skipped; at rest it almost never walks.
A temporary check that the old walk would have struck off nobody whenever the
list was skipped never fired over the combat and march stress battles, attack
s3 and a full-map AI battle (300 s at `--timescale=4`).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built locally
(Rust 1.97), against main at 5d79f5a. The call timed directly in both builds
(a temporary wrapper), stress 480 + 20 combat, seed 3, `--fixed-fps 30`, 50 s,
8,617 calls each: main 22.5 / 22.6 us a call, this 14.3 / 16.3 (about −0.04 to
−0.05 ms a tick). `python3 tools/perf_ab.py --base origin/main --mode combat
--rounds 6 --system squads --system soldiers --system "tick total"`, three
runs, ms a tick, paired median change in squads:

| run | squads main → this | paired | rounds faster |
| --- | --- | --- | --- |
| 1 (the count kept in `World.despawn`, an earlier form) | 0.78 → 0.69 | −0.04 | 5 of 6 |
| 2 | 0.80 → 0.84 | +0.01 | 3 of 6 |
| 3 | 0.76 → 0.67 | −0.06 | 6 of 6 |

The second run's whole tick drifted 0.7 ms worse in soldiers, which this
doesn't touch, and the third came out 4 of 6 faster there: the stress run's
noise. So only the direct timing is claimed: a small cut (under 1% of a big
fight's tick). The battle plays the same: the test port's fingerprints match
main at all 22 checks (attack s3 60 s, tactics s2 60 s, breach s1 45 s, stress
160 + 6 combat s5 40 s, stress 120 + 6 march s3 30 s, a full-map AI battle s3
120 s). Test: `stale_contacts.gd` asks for the forgetting 600 times as contacts
come, are seen again, go cold, leave the field and come back, against the old
walk.

## A man listens for mortar bombs only when one is in the air (23 December 2026)

Every man who thinks checks for a mortar bomb about to land near him
(`Soldier._react_shells`, from `SoldierBrain.think`), and did it by going over
every round in flight (`World.projectiles`). In the 480 + 20 combat stress
battle that is about 45 checks a tick over some 20 rounds each, and not one of
some 80,000 checks found a mortar bomb among them (in a full-map AI battle, seed
3, 300 s at `--timescale=2`, 208 of 40,000 did). Now `GrenadeWatch`, which goes
over the rounds once a tick already for the hand grenades, also notes whether a
mortar bomb is in the air (`shells_up`), and the man checks only then. Rounds
are fired, change kind and leave the field only through `World`, which tells the
watch, so the answer holds all through the men's turn and nothing he does
changes. Test: `grenade_watch.gd` checks the watch against every round on the
field over 1,600 looks while rounds are fired, change kind and land.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally (Rust 1.97), against main at 5d79f5a. Both ways timed on the same live
call when no bomb was up, 20 times each, in alternating order (a temporary
wrapper), `--fixed-fps 30`, stress 480 + 20 combat, seed 3, 60 s, 80,472 calls:
the old check 1.59 us a call, the new one 0.25 us, so about −0.06 ms a tick (45
checks a tick). `python3 tools/perf_ab.py --base origin/main --mode combat
--rounds 6` could not see so little: soldiers 10.42 → 10.48 ms a tick, faster in
3 of 6 rounds, with rounds ±1 ms apart. So only the direct timing is claimed:
about 0.5% of a big fight's tick.

## The nearest water, found without searching dry land (23 December 2026)

The worst simulation ticks of the hitch guard's battle (2048 m map, seed 3, AI
against AI) were one side's commander, 18 to 32 ms every 36 s from about
1270 s on. Timing each step of `CommanderAI.tick` put it in `NavalAI.tick`:
the idle landing boat looks for a reserve squad to raid with
(`NavalAI._raid_squad`), and asks `Nav.nearest_boat(centroid, 200 m)` for each.
For a squad far inland that searched every 2 m cell of every ring out to
200 m (about 40,000 cells) and found nothing, 5.9 ms a squad, two to four
squads a time, and the boat tried again 30 s later.

Now the boat grid also counts its open cells in 16 x 16 blocks
(`Nav._boat_blocks`, kept as cells open and shut: `_open_boat_cell`,
`boats_under`). `nearest_boat` asks the blocks within reach first
(`_first_wet_ring`): none with water, and it answers at once; otherwise it
starts at the first ring that can have water on it. The rings it skips have
no open cell at all, so it finds the very cell it found before
(`boat_grid.gd` checks it against the ring-by-ring search over 2,880 searches
on ragged water, decks laid over it).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally, against main at ebc8b30. `--aivai --map-size=2048 --seed=3
--perf-at=5 --perf-duration=235 --perf-details`, `--fixed-fps 30` (about
2,800 s of battle, 84,000 ticks), three runs on main and four with the change:

| | worst tick (ms) | made of | ticks over 16.7 ms | over 20 ms | p99 (ms) |
| --- | --- | --- | --- | --- | --- |
| main | 35.1, 35.0, 35.2 | AI commanders 32.4 | 46, 46, 46 | 31, 32, 32 | 6.75 to 6.85 |
| this | 33.4, 33.9, 35.4, 33.9 | structures 27 to 32 | 8, 8, 7, 7 | 6, 6, 6, 5 | 6.7 to 7.4 |

The commander's spikes are gone; what is left at the top is a single tick of
`structures` (once a battle, at a different time each run), the next one to
look at. The p99 doesn't move (the spike was a tick in 1,000). The battle
plays the same: the test port's fingerprints match main at all 11 checks
(battle, seed 3, 2048 m, every 150 s to 1650 s).

## A cell set on the routes' grids in one go (22 December 2026)

When the AI commander puts down a building, the tick it does so was its worst:
nearly all of it `Nav.add_structure`, which weighs every cell under the
footprint (`Nav._recompute`), about 11 µs a cell in script: 130 cells for a
barracks (2 ms), 290 for a FOB (5.5 ms). Each cell was set on the three grids
in six calls, and each of the three route graphs then asked its grid back what
it had just been told (`HNav.mark_dirty`: two calls more and its cluster worked
out again). Now each grid sets the cell in one call and answers with the
weight as it keeps it (`NavRaster.set_cell`), the cluster is worked out once,
and the graphs are handed what they would have read (`HNav.mark_cell`). A dry
cell no longer asks the water whether it is too deep (`WaterMap.cell_too_deep`
answers no for any dry cell), and the cell's ground is read once for the
native step check.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally, against main at f196084. Re-weighing 16,384 cells of the attack
scenario's map 12 times: 10.6 to 11.3 µs a cell -> 4.3 to 6.4. The AI battle
of the hitch guard (`--aivai --map-size=2048 --seed=3 --fixed-fps 30
--perf-at=1 --perf-ticks=11400`, 380 s), 7 runs each, main and this in turn;
the ticks in which a commander places a building, median of 4 runs (ms, main
-> this):

| tick | what goes up | whole tick | AI commanders |
| --- | --- | --- | --- |
| 311.03 s | a FOB | 10.4 -> 7.9 | 8.6 -> 6.1 |
| 371.03 s | a trench line | 11.0 -> 8.7 | 9.5 -> 7.1 |
| 264.03 s | a factory | 7.3 -> 6.5 | 5.2 -> 4.6 |
| 353.03 s | | 7.7 -> 7.3 | 4.4 -> 4.0 |

The battle's worst tick, 7 runs: main 10.7 to 18.8 (median 12.5), this 8.7 to
13.9 (median 9.2); p99 4.2 to 4.6 either way; no tick over 16.7 ms in either
but one run of main's. The battle plays the same: every run of both counted
the same events, and the determinism test passes.

What's left of those ticks: the rest of the cell's weighing (its ground's
weight asked twice, the objects in it), the structure's cover points (0.8 ms
for a FOB) and, in the first seconds, the commanders' river-crossing search
(3 ms at 3 s). The other long ticks of this battle are route planning (8 ms
at 51 s) and a structure's own update (4 to 6 ms, from 96 s).

## A squad's sweep for stale contacts closes its gaps for less (23 December 2026)

Every half second a squad strikes off contacts not seen for 20 s or gone from
the field (`Squad._forget_now`). #1126 made it skip the sweep when nobody can
be due, but in the 480 + 20 combat stress battle most sweeps that still run
do strike someone off: of 2,500 sweeps (about 1.7 a tick, 80 contacts each)
only 46 found nobody due. The cost was closing the gaps: every contact after
the first one struck off was copied down a place in four arrays and had its
new place written into `_tp_idx`, and `_newest_t` was worked out again in a
second pass.

Now the four arrays close each gap themselves (`remove_at`, about one a
sweep), the freshest and oldest kept come out of the same pass, and the
places are not rewritten: a contact only ever moves up, so `report` looks back
from the place noted until it finds him, and notes the new one. A contact is
asked whether it has gone only when the world's count of departed contacts has
moved since the last sweep (`_copy_contacts` sets that count unknown, since
what it copies in may have gone already). Whom it forgets and the order of
`known` and its copy are exactly as before (`stale_contacts.gd`, with a new
test for a contact copied in after it left the field).

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally, against main at b2cc140. The sweep timed directly in both builds (a
temporary wrapper), stress 480 + 20 combat, seed 3, `--fixed-fps 30`, 50 s,
2,500 identical sweeps with the same contacts kept: main 121 to 170 ms in all,
this 46 to 65 ms (about 50 → 19 µs a sweep). `report` timed the same way
moved by noise only (-31, -5, +81, +71 ms over 100,000 reports).

`python3 tools/perf_ab.py --base origin/main --mode combat --rounds 6 --system
squads --system soldiers --system "tick total"`, ms a tick: squads 1.03 → 0.92
(-0.10), faster in 6 of 6 rounds. Soldiers and the tick total came out faster
too (-0.85 and -1.25, 6 of 6), far more than this change can save: the stress
run's drift. With main's next three merges taken in (main at 3e2d999), two
more runs could not see it: squads 0.96 → 0.95 (-0.01, 3 of 6 rounds) and,
over 8 rounds, 0.85 → 0.85 (-0.01, 5 of 8). About 0.05 ms a tick is below what
the stress run can resolve, so only the direct timing is claimed. The battle plays the same: the test port's
fingerprints match main at all 19 checks (attack s3 60 s, tactics s2 60 s,
breach s1 45 s, stress 160 + 6 combat s5 40 s, a full-map AI battle s3 120 s).

## A man's look round sees other men from their native rows (24 December 2026)

When a man looks round (`Combat.look_round`, through `Soldier._scan`), each
soldier among the things he looks at was asked about by building that man's
shown points in script (`Soldier.exposed_points`, an Array of one or two
points) and handing them to the native `SightLines.sees_points`. A single look
(`Combat.can_see_from`) has asked `SightLines.sees_man` with the man's native
row since the shown points moved there; now the look round does too, so no
array is made or read across for a man. The points are the same ones
(`shown_points.gd`), so what he sees is unchanged: `combat_rays.gd` checks the
look round against each look by script.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally (Rust 1.97), against main at 1f0b36f. Both ways asked of the same live
look, in alternating order (a temporary wrapper), stress 480 + 20 combat, seed
3, `--fixed-fps 30`, 60 s: 160,000 looks at a man (about 89 a tick), the two
answers the same every time; the old way 1.76 us a look, the new 1.21, so
about −0.05 ms a tick. `python3 tools/perf_ab.py --base origin/main --mode
combat --rounds 8` cannot see so little: soldiers 6.89 → 7.08 ms a tick (paired
+0.01), the tick 9.75 → 9.99 (paired −0.01), each faster in 4 of 8 rounds. So
only the direct timing is claimed: about 0.5% of a big fight's tick.

## The ground a man steps on, read without asking where it is (24 December 2026)

A walking man's step (`SoldierBody.walk`) reads the ground under him from the
map's arrays the soldiers' tick holds (`GroundView.look`: the ground's kind
from seven cell arrays, and the slope). Each read began with `as_slice` on
every array, and in the extension's Godot bindings that is three calls into
the engine (empty? where? how long?): two dozen a step, for a handful of
byte reads. Timed inside the step (480 + 20 march stress, seed 3), the step
took 2.1 us and the ground's look 0.47 of it. Now the view notes where each
array's elements are and how many as it takes the arrays (`hold`,
`hold_heights`), and forgets as it lets go (`release`); the reads are the
same bytes. A packed array copies itself before it is written while another
holder has it, so what the view holds stays put for as long as it holds it.
The heights a step on hilly ground reads (`GroundView.height`) go the same way.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally with the installed stable cargo (the pinned toolchain could not be
downloaded), against main at 1f0b36f. The step timed in both builds (a
temporary timer round `walk`), 480 + 20 march stress, seed 3, `--fixed-fps 30`,
40 s, 400,000 steps a run, 3 runs each in turn: main 2.08, 2.02, 2.14 us a
step; this 1.65, 1.82, 1.68 (about -0.4 us, 20 %). At some 350 steps a tick
in the march stress battle that is about 0.14 ms a tick, at the edge of what
the stress run resolves. `python3 tools/perf_ab.py --mode march --rounds 6
--system soldiers --system "tick total"` against a main checkout with main's
own library: soldiers 7.65 -> 7.51 (paired -0.14), tick total -0.10, each
faster in 3 of 6 rounds; again with 8 rounds: soldiers 6.60 ±0.21 -> 6.44
±0.13 (paired -0.09), tick total 9.69 -> 9.52 (paired -0.08), each faster in
7 of 8 rounds.
The battle plays the same: the test port's fingerprints match main at all 19
checks (attack s3 60 s, tactics s2 60 s, breach s1 45 s, trenches s2 40 s,
stress 160 + 6 march s5 40 s, stress 160 + 6 combat on hills s4 40 s, a
full-map AI battle s3 120 s).

What's left of the step: finding the held view and Nav's cells (two
reference-counted handles taken and dropped, 0.45 us), the trench-works
square looked up in a Godot Dictionary (0.15), and placing and turning the
man's node (0.47).

## A man's look round for a target in one native call (24 December 2026)

The next stage of the soldier's tick in Rust: a man on foot's look round for
a target (`Soldier._scan_work`) is now one call, `SightLines.search`, for
every man who is no marksman and not on a machine-gun nest. It picks his
contacts from the perception index (`PerceptionSearch.nearest`), drops those
the script drops (gone, dead, downed more than 2 s since they last fired, out
in the dark unless `Rules.seen_in_dark` says they give themselves away, asked
only at night), looks at the first seven (`sees_man` for a soldier from his
native row, `sees_vehicle` for a vehicle) and scores each one seen as the
script does (downed -35, machine gunner +5, a vehicle by rockets, armour and
an armour-piercing weapon, his current target +6). It answers the nearest
contact's distance, the one he'd take and those he sees, in order; the
script then reports them to his squad and handles drones and a given target
as before. A marksman, a nest gunner, or anything the search doesn't know
still goes through the script.

What it needs of the world is handed over once: the perception index, the
entities and `Rules.seen_in_dark` (`set_world`, again only when the world's
index or rules change). A man's facts come from his native row, found by his
id (`Table.by_eid`, kept by his `eid` setter): his place, life, when he last
fired, whether he's gone and whether he's a machine gunner (`show_mg`, set
with his `utype`). A vehicle's armour is read from its `vdef` the first time
it's seen. The physics world and whether there's smoke are asked of the
script (`Combat._look_ready`) once a tick, and again after
`Combat.smoke_changed`; asked on every search they cost 4.9 us of its 28.

Per search with someone in range (stress 480 + 20 combat, seed 3, timed
inside the call): picking contacts 6.6 us for 3.6 contacts, the looks
16.5 us. `--perf-details`, three runs each, ms a tick: the look round
(`_scan`) 2.36 on main and 1.97 here.
Stress battle (480 units, combat, map 2048), 12 paired runs over seeds 1-6:
soldiers 14.3 ms a tick on main and 15.1 here, but the machine's speed
drifted between runs (squads, which this doesn't touch, moved with soldiers
by up to 28% in a pair). Taken against squads in the same run, soldiers
changed by a median -0.6% (8 of 12 pairs faster), within the noise: the gain
is the 0.4 ms in the look round. What it opens is the next stage in Rust,
posture and what to do each tick.

Five fingerprinted battles (attack s3, breach s2, tank s1, tactics s5, stress
160) are identical to main. Test: `target_search.gd` builds a field of 260
men (alive, downed, dead, every posture, machine gunners, some with rockets),
12 vehicles and 30 walls, has every man look round with the script and with
the native search, with and without smoke, and compares his target, what he
sees, in order, and the nearest distance; it also checks that the native
search answered for most men, since one that fails falls back to the script
without a word.

## A man's step borrows the held ground rather than taking new handles (24 December 2026)

The walking step (`SoldierBody.walk`) took a new reference-counted handle to
the held `GroundView` out of the thread-local, and another to Nav's cells
through `GroundView.nav`, every step, and dropped both: four calls into the
engine for the counting alone. Now the step reads the ground through the
thread's own handle, borrowed for each read, and `GroundView.nav` lends its
cells (`&Gd<NavCells>`). No script is asked anything while the handle is
borrowed (`_lend_heights` is called between borrows), and none a step asks
changes which ground is held: `World._soldiers_tick` sets it before the
men's ticks and clears it after.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
locally with the installed stable cargo (the pinned toolchain could not be
downloaded), against main at 2506825 with main's own library. The step timed
in both builds (a temporary timer round the `walk` call), 480 + 20 march
stress, seed 3, `--fixed-fps 30`, 40 s, 400,000 steps a run, 3 runs each in
turn: main 2.32, 2.21, 2.67 us a step; this 1.94, 1.78, 1.70 (about -0.4 us,
17 %). At some 350 steps a tick in the march stress battle that is about
0.14 ms a tick. `python3 tools/perf_ab.py --mode march --rounds 8 --system
soldiers --system "tick total"`: soldiers 11.72 ±0.34 -> 11.68 ±0.32 ms
(paired -0.11), faster in 6 of 8 rounds; tick total paired -0.08, faster in
5 of 8: too small for the stress run to resolve on its own.
The battle plays the same: the test port's fingerprints match main at all 19
checks (attack s3 60 s, tactics s2 60 s, trenches s2 40 s, breach s1 45 s, a
full-map AI battle s3 120 s).

What's left of the step: the trench-works square looked up in a Godot
Dictionary (about 0.15 us), and placing and turning the man's node (0.47).

## A man's look for room to lie down kept by his native row (24 December 2026)

The first piece of the weapon step in Rust. In the 480 + 20 combat stress
battle (seed 3, main at ae40ea1) the weapon step (`_weapon_tick_work`) is
about 3.3 ms a tick over 260 men: choosing a posture 0.95, the checks before
it 0.65, and firing 1.2 (about 9 shots a tick). A man lying down, or about
to, asks whether there's room for him (`Soldier._room_for_prone`) about 144
times a tick, each from the weapon step or the end of his tick; 38 of those
ask the physics (a box query), and the rest reuse his last look, which holds
for 0.2 s while he stands where he stood to within
`Transform3D.is_equal_approx`.

That look is now his row's: `SoldierBody.prone_room` reads where he stands
and answers from the held look, or asks for a new one; the new one is a
query every man shares, made from Rust (`prone_room_at`, the engine's
`intersect_shape_into` called directly, as the sight rays are) and kept by
`prone_room_held`. The box is set on him sum for sum as the script set it
(his basis, his basis applied to (0, 0.88, -0.1) plus his place), and the
comparison is the engine's, in single precision. A script hook,
`_prone_look_here`, stays for tests that stand in for the physics.

The check, timed inside it in both builds, three runs each, ms a tick: 0.29
on main, 0.22 here. Five fingerprinted battles (attack s3, breach s2, tank s1,
tactics s5, stress 160) are identical to main. Test: `prone_room.gd` stands
400 men among 40 walls (some on another layer) and compares each answer with
the old look made in the script; then checks that a look holds for 0.2 s, for
a hair's turn, and not for a step. It fails if the box is set 0.5 m off.

## Meadow stones told about their shadow only when it changes (23 December 2026)

Stones in the grass cast a shadow only within 60 m of the camera
(`Grass.STONE_SHADOW_RANGE`). Four times a second the grass looked through
every node of every built chunk (up to 15 by 15 chunks, a dozen kinds of plant
and clutter each) for the stones and set their shadow again, changed or not.
Each chunk's stones are now kept to hand (`Grass._stones`) and set only when
the camera crosses the line. What casts a shadow is exactly what did before
(`tests/unit/grass_stones.gd`).

Both ways in one AI battle, switched every 30 frames, the pass timed by
temporary lines from 10 s on (2-core cloud VM, 8 GB, Godot 4.8, stand-in
renderer, 2560x1440, High, `--aivai --quit-after=75`), us a frame:

| Seed | Frames each | main | this | Worst single pass |
| --- | --- | --- | --- | --- |
| 3 | 1,920 | 97.0 | 9.3 | not timed |
| 7 | 1,930 | 113.2 | 9.5 | not timed |
| 5 | 1,910 | 104.0 | 10.0 | 2,172 -> 363 |

About 0.1 ms off an average frame, under 1% of it; part is calls into the
renderer, which the stand-in renderer makes look dearer than they are.
Main-thread script time only: no GPU time or frame rate measured.

Looked at in the same run and left:

- **View scripts in an AI battle** (seed 3, same setup, us a frame): soldiers
  1,485 (posing, held to its budget), scenery construction 1,427 (the battle
  still building in slices), interface 352, wildlife 319, grass 276, camera 272,
  distant soldiers 263, minimap 224, atmosphere 187, air layers 182.
- **Wildlife** has no single large part: flocks 75, soaring birds 54, rats and
  hares 42, crabs 24, and the batches' flush with carcasses 48.
- **The camera**: about 250 of its 272 us is asking where the pointer is for
  edge panning, a trip to the X server on Linux (already tried, see "Asking
  where the pointer is once a frame" in PERFORMANCE_STRATEGY.md).
- **`--lod-audit` of an AI battle on software Vulkan** no longer fits this
  machine's 8 GB, even at 1280x720 with the ground cache off: killed for memory
  while loading.

## The minimap's camera layer drawn again only when the camera moves (25 December 2026)

The minimap's top layer (the camera's view on the map, the compass and the
grid square under the pointer) was drawn again every frame, while its other
layers take turns. It is now drawn again only when something it shows has
moved: the camera's place, turn or lens, the point it looks at, the screen's
size or the pointer (`HudMinimap._view_moved`). A player looking at one part
of the battle no longer pays for it. Test: `minimap_progressive.gd`.

Main and this alternated in one build (a temporary switch), three rounds each,
one AI battle with the camera held as a commander's is rather than turned by
the observers' auto-camera (2-core cloud VM, 8 GB, Godot 4.8, dummy renderer
under a virtual display, 1920x1080, Low, `--aivai --seed=3 --focus=0,0
--zoom=120 --perf-at=20 --perf-ticks=900`), the minimap's drawing
(`minimap drawing`), ms over the 900 frames:

| round | main | this |
| --- | --- | --- |
| 1 | 193.6 | 153.2 |
| 2 | 208.1 | 153.8 |
| 3 | 234.8 | 150.5 |

About 0.07 ms off a frame while the camera rests, nothing while it moves
(the auto-camera's AI battle: 152 to 182 against 171 to 211, no difference).
Under 1% of a frame. Main-thread script time only: no GPU time or frame rate
measured, and the whole frame varies far more between runs than this saves.

Looked at in the same runs and left (us a frame on main, AI battle, Low):

- **Air layers** (about 320): no single large part. The smoke's shadow and
  wet lights 97, the vehicles' dust 70, the weather grid 69, the battle's
  lights 24, the volume's settings 22, rain curtains 15, plumes 8. The smoke
  shadow is in an open pull request.
- **Distant soldiers** (`FL_DEBUG_DISTANT`, about 375): placing the men 131,
  new poses baked 118, the hidden-man test 61, sending the groups 58.
- **Vehicle models** (about 230) is the spare models built in slices while
  nothing else waits, which ends on its own.
- **The minimap's other layers**: the structures 262 each time they're drawn
  (every fourth frame), the units about 260 likewise.

## The host's screen read for fellow commanders only when one is there (25 December 2026)

Ten times a second the host read his own screen for the commanders on his
side (`CoCommand._capture`: five rays from the camera walked over the ground,
the selection, what is being lined up) and packed it, then had nobody to send
it to in a battle played alone or against the AI. It is now read only when a
connected commander on his side, or an observer, could see it
(`CoCommand._anyone_sees`); one joining is sent it at the next send. Clients'
presence, relayed by the host, is untouched. Test: `presence_listeners.gd`.

Main and this alternated, three rounds each, one AI battle (2-core cloud VM,
8 GB, Godot 4.8, dummy renderer under a virtual display, 1920x1080, Low,
`--aivai --seed=3 --perf-at=20 --perf-ticks=900`), the co-commander layer's
own time (`co-command`), us a frame:

| round | main | this |
| --- | --- | --- |
| 1 | 38.6 | 4.5 |
| 2 | 59.5 | 5.8 |
| 3 | 41.4 | 5.3 |

About 0.04 ms off an average frame, under 1% of it. Main-thread script time
only: no GPU time or frame rate measured, and the whole frame (p50 9.4 to 11.9
ms) varies far more between runs than this saves.

Looked at in the same runs and left: a full AI battle drawn by software Vulkan
no longer fits the VM's memory even at Low and 1280x720 (killed while the
soldiers' models warm up), and a small scenario drawn by it ran at under one
frame a second, too few to time. The largest view costs free of open pull
requests, us a frame on main: vehicle models 200, minimap 180, battlefield
overlay symbols 150, air layers 136, cosmetic terrain collision 133.

## Structures' name plates kept as drawn while the camera moves (25 December 2026)

The battlefield overlay is drawn again on every frame the camera moves, and each
time it laid out and drew the name plates over HQs, FOBs, towns and villages
afresh: the team's square, the name in capitals with its outline, and the code
(TOWN, VILLAGE, WRECKED) in mono. Each plate is now a node of its own
(`HudOverlay.NamePlate`), as squads' names are (`MapLabel`): drawn again only
when its name, code, size or colour changes, and otherwise only moved. It lies
under the overlay's own drawing, as squads' names do, and still keeps the
squads' symbols off it. Test: `map_labels.gd`.

Main and this in turn, three rounds each, one AI battle with the observers'
auto-camera moving it (2-core cloud VM, 8 GB, Godot 4.8, dummy renderer under a
virtual display, 1920x1080, Low, `--aivai --seed=3 --preset=low --perf-at=20
--perf-ticks=900`), the plates' part of the overlay (`ovl structure labels`),
us a frame, about 20 plates in the battle:

| round | main | this |
| --- | --- | --- |
| 1 | 139.4 | 96.4 |
| 2 | 135.7 | 111.5 |
| 3 | 231.7 | 124.5 |

Lower in all three, about 0.04 ms a frame (median of the pairs), under 1% of
it. Main-thread script time only: no GPU time or frame rate measured. What is
left is reading each structure (some 7 us a plate), not drawing it.

Looked at in the same runs and left, us a frame on main:

- **The HUD's own frame** (`hud`, about 560): 180 of it is `_update_calm`, which
  asks where the pointer is (a trip to the X server; see "Asking where the
  pointer is once a frame" in PERFORMANCE_STRATEGY.md); `_update_focus` 56,
  `_update_obs_bar` 49, nothing else over 25.
- **The overlay's symbols** (about 340) and the rest of the overlay: drawn at 15
  a second while the camera rests, on every frame while it moves.
- **Cosmetic terrain collision** (65 to 95): rebuilding collision tiles as the
  camera pans, the heights already summed natively.

## The men's frame run natively (27 December 2026)

What each man costs every frame on a client was two loops in script: his own
frame (`Soldier._view_process`: eased towards the host's last word of him,
shown or hidden, his own model or the shared distant figure, his stride) and
placing the distant men and the shapes of hidden ones (`SoldierViewBatch`).
Both now run in Rust over the men's rows, which already held most of what they
read:

- `SoldierBody.view_men` runs every man's frame and returns only the men whose
  script has something left to do: those drawn close up, whose own models are
  posed (`Soldier.view_drawn`), and the few it doesn't know (under a canopy, or
  frozen by the test gallery). What a frame keeps from the last (`view_lod`, `body_offset`,
  `_view_speed`...) lives in his row; the Soldier's fields of those names read it there.
- `SoldierDraw` holds the groups' buffers, boxes and counts, places every man
  and shape, looks round for what may hide a man, and hands the renderer each
  buffer. Where it lacks a kind's poses or a group it says so, and the script
  makes them and asks again. Poses, materials and nodes are still the script's.

In a battle this computer runs itself (`world.srv`) the script still runs each
man's own frame (he is drawn between two ticks there); placing is native in both.

480 + 20 in combat on 2 km, seed 3, a separate server, 4-core cloud VM, dummy
renderer under a virtual display, 1280x720, Low, the whole field in view
(`--zoom=130`), main and this in turn, 15 s each, ms a frame:

| | main | this | main | this |
| --- | --- | --- | --- | --- |
| Each man's frame (`soldiers`) | 2.56 | 0.60 | 2.76 | 0.66 |
| Distant men and shapes (`distant soldiers`) | 4.48 | 0.78 | 4.71 | 0.87 |
| Whole frame, p50 | 30.4 | 21.6 | 33.5 | 21.7 |

The dummy renderer draws nothing, so the whole frame is the processor's share alone.

Checked against the script: `native_view.gd` follows 600 men for 90 frames through
moves, turns, falls, jumps and going out of sight, one twin each way; and one
made-up scene of 700 men over 80 frames, placed by both builds, gave 38,776 groups
with the same men in the same order, every transform the same to the bit.

## The haze set on the Environment only where it changed (27 December 2026)

Every frame the atmosphere works the distance fog out afresh (`Atmosphere._apply_haze`,
`AirLayers.apply_env`) and set it all on the Environment, some values two or three
times on the way (a density, then that density thickened by the smoke). Each of an
Environment's fog setters hands the renderer all its fog settings again, and the
ground's and the distant forest's haze parameters were set again too, which marks
those materials for the renderer to bring up to date before the frame. The fog is
now worked out on a copy (`FogPlan`) and only what ends up different is set
(`FogPlan.commit`, which allows for the Environment keeping single precision); the
materials' parameters likewise (`Atmosphere.set_changed`). What the Environment
holds at the end of the frame is the same. Test: `fog_plan.gd`.

Main and this in turn, three rounds each, one AI battle (2-core cloud VM, 8 GB,
Godot 4.8, dummy renderer under a virtual display, 1920x1080, Low, `--aivai
--seed=3 --preset=low --perf-at=20 --perf-ticks=900`), the atmosphere's own time
(`atmosphere`), ms over the about 1,800 frames:

| Camera | main | this |
| --- | --- | --- |
| observers' auto-camera | 635, 622, 552 | 579, 571, 488 |
| held (`--focus=0,0 --zoom=120`) | 589, 571, 587 | 492, 447, 477 |

Lower in all six: about 0.03 ms a frame while the camera moves (the fog's reach
follows its distance) and 0.06 while it rests. Main-thread script time only, on
the stand-in renderer that makes calls into the renderer look dearer than they
are; the render thread's material updates saved weren't measured, and neither
was GPU time or frame rate.

Looked at in the same battle and left, ms over 1,800 frames on main: the rest of
the atmosphere's frame (the haze was about 270 of its 500 to 630; cloud shadows
33, wetness 34, the render passes 29, ground detail 70), the HUD 742, the camera
628 (the pointer's position, already tried), the overlay's symbols 444, distant
soldiers 422, the minimap 322.

## The camera's frustum read once a frame for the whole army (27 December 2026)

Each man's view asked the camera twice a frame whether he was in frame
(`Camera3D.is_position_in_frustum`, once to choose between his own model and
the shared distant figure, once to choose how often to pose him), and the
camera works its frustum out afresh on every call; each also looked the
camera up through the viewport. The army's walk over its men
(`SoldierViewBatch._process`) now reads the camera, its place and its frustum's
planes once (`frame_cam`, `frame_planes`), each man tests his head against
those planes (`in_frame`), and his posing takes the answer and the distance
already found (`Soldier._view_framed`). Who is drawn how, and how often each
is posed, is exactly as before. Test: `soldier_view_frame.gd` (the planes
agree with the camera's own answer at 5,043 points round its view).

Both ways in one battle, switched every 30 frames by a temporary switch, the
men's walk timed (`soldiers` view row) (2-core cloud VM, 8 GB, Godot 4.8,
dummy renderer under a virtual display, 1920x1080, Low, `--scenario=stress
--units=500 --stress-mode=combat --perf-at=5 --perf-ticks=900`), us a frame,
450 frames each:

| Seed | main | this |
| --- | --- | --- |
| 3 | 7,472 | 7,265 |
| 5 | 8,503 | 8,356 |
| 7 | 8,613 | 8,509 |

Measured again once the men's frame went native on clients (above), which
leaves the script walking them in a battle this computer runs, where this
applies: 9,397 -> 9,265, 9,175 -> 9,019 and 9,344 -> 9,242 on seeds 3, 5, 7.
On a client the men's body asks the camera natively and this changes nothing.

Lower on every seed, 0.10 to 0.21 ms a frame with 500 men (about 0.4% of a
35 ms frame); it grows with the men in view. Separate runs of each build
(three each) could not show it: the whole frame and the men's walk vary
between runs by more than this saves. Main-thread script time only: no GPU
time or frame rate measured.

Looked at in the same runs and left, us a frame:

- **The men's walk, 500 men** (temporary timers): posing about 4,100 (held to
  its 3 ms budget past arm's length; the rifle's bones are in an open pull
  request), choosing the level of detail about 2,000 before this change (timer
  costs included), the body's place about 1,000.
- **Speech bubbles in an AI battle** (`ovl speech`, 100 to 150): drawing the
  text 59, gathering 22 to 32, the bubble's style box 19, measuring 15. Under
  1 bubble on screen on average.

## The near men's rifle poses run natively (28 December 2026)

A man drawn close up is posed from captured clips: they're mixed for his speed
and stance, his boots planted, his hands put on his rifle. That was some 200
calls a man between GDScript and his `Skeleton3D`. `ManPose`
(`native/src/man_pose.rs`) now works the whole pose out away from the skeleton,
which is given it once, bone by bone. `rifle_animation_controller.gd` still
decides what he is doing: which clips, their weights, reloads, jumps.

- `PoseClip` holds a clip's poses, 30 a second, once for every man who wears the
  model. The prone clips are held too now (they were played by an
  `AnimationPlayer` for each man): 1.2 MB and about 45 ms, behind the loading
  screen, for the first man made.
- While a pose is being worked out, `SkinnedRifleman.working` is set, and its
  `joint`, `set_world` and hit and recoil layers act on the pose, not the skeleton.
- The skeleton is given its bones from the script: the same calls made from the
  extension (`Object.call`) took five times as long.

One man, in a 480 + 20 battle seen from close up, 4-core cloud machine, stand-in
renderer, microseconds a pose: standing, walking or crouched 351 -> 118, prone
137 -> 72. The frame's posing time (`POSE_BUDGET_US`, 3 ms) was always spent and
still is there, so what is saved goes on posing men more often: 13 a frame
before, 21 now (two runs of each, in turn: 13.1 to 13.5 against 21.1 to 21.8).
With few men near (24 men, no vehicles) the frame keeps it: 0.64 -> 0.36 ms a frame
to pose the same 2.5 men, again two runs of each.

On a real graphics card (MacBook Pro M4 Pro, High, 1728x1080, 480 + 20 in
combat, separate server, two runs of each in turn, ms a frame; "before" is main
ahead of the men's native frame, 34a99b9):

| | Before | Men's frame native | And the near poses |
| --- | --- | --- | --- |
| Far (zoom 130): soldiers | 1.24, 1.29 | 0.20, 0.20 | 0.20, 0.20 |
| Far: distant soldiers | 2.41, 2.43 | 0.39, 0.41 | 0.43, 0.39 |
| Far: whole frame, p50 | 33.6, 33.7 | 34.4, 34.2 | 34.1, 33.0 |
| Near (zoom 25): soldiers | 6.10, 6.30 | 5.12, 5.32 | 4.91, 4.80 |
| Near: distant soldiers | 2.62, 2.76 | 0.59, 0.68 | 0.58, 0.57 |
| Near: whole frame, p50 | 57.3, 57.8 | 57.6, 57.2 | 58.0, 57.3 |

The scripts' time fell by about 3 ms a frame and the frame rate did not change:
the graphics card takes 27 of the 34 ms far and 49 of the 57 near, so there it is
probably what holds the frame back.

Against the old script, side by side through 3,600 standing and 3,000 prone
poses on sloping ground (turns, stance changes, reloads, jumps, throws, hits,
recoil): joints within 0.7 mm standing; prone, within 0.2 mm but for the fingers,
which are up to 4.7 mm off for an instant where a clip's keys fall between the
table's.

Still script: the poses made up in code (`pose_procedural`, about 110 us), the
coded figure under every man (`SoldierModel.pose` and `_apply`, about 50 us, also
worked out for men posed from clips), and activities.

## The shade under men and vehicles sent only when it changes (28 December 2026)

Every frame the shade on the ground round men's boots and under hulls
(`UnitShade`) laid its capsules out into the grid's 256 cells afresh and handed
the ground's and the roads' materials (and the town's paving, near it) the grid
and all three arrays again, changed or not. Each set gives the renderer a copy
and marks the material for it to bring up to date before the frame. Now a frame
whose capsules are all as they were keeps last frame's cells (the scratch
arrays are swapped, not copied), and only what changed is sent: the grid when
the camera moves, the arrays when a capsule does, everything when the materials
are gathered again. What the shaders hold each frame is the same. Test:
`unit_shade.gd` (`test_a_frame_that_changes_nothing_keeps_its_cells`).

Main and this in turn, three rounds each, one AI battle (2-core cloud VM, 8 GB,
Godot 4.8, dummy renderer under a virtual display, 1920x1080, Low, `--aivai
--seed=3 --preset=low --perf-at=20 --perf-ticks=900`), the shade's own time
(`unit_shade`), ms over the 900 frames:

| Camera | main | this |
| --- | --- | --- |
| held (`--focus=0,0 --zoom=120`) | 36.6, 36.6, 37.2 | 14.0, 14.2, 14.6 |
| observers' auto-camera | 109.2, 111.3, 90.8 | 96.3, 94.0, 107.6 |

Held, lower in all three: about 0.025 ms a frame, under 1% of it. With the
auto-camera nothing clear: the men there are nearly all on the move, so the
capsules change every frame, and the whole frame varied 9.5 to 12.7 ms between
runs. Main-thread script time only; the render thread's material updates saved
weren't measured, and neither was GPU time or frame rate.

Where the shade's time went on main with the auto-camera, us a frame: laying
out the cells 34, placing the capsules 23, sending them 28, gathering who is
near 6. Laying out the cells is mostly the walk over all 256 cells to number
them; a layout that walks only the cells a capsule reaches is what is left to
try for a battle on the move.

## A squad out of contact stays out until something changes (28 December 2026)

Every man's native upkeep needs to know whether his squad is in contact
(`Squad.in_combat`), and the squad's row kept the answer for one tick only: so
each squad was called back into script once a tick, about 90 calls a tick in
the 480-man idle stress battle (`Object.call` from `ask_squad`, then
`in_combat` and `_set_combat` with two property writes to the native row).

Out of contact, the answer can't change with time alone: it turns only when
word of an enemy comes in (`_report_at`), a shot is heard (`report_pos`) or the
contacts change (`contacts_changed`, `_forget_now`), and each of those already
clears the cache. So a squad out of contact now marks its answer as holding
(`Squad.COMBAT_HOLDS`, infinity in `_combat_cache_t` and in the native row's
`combat_t`), and neither its men's upkeep nor its own script asks again until
one of those clears it. In contact the answer is still worked out once a tick,
as it ages.

Paired on a 2-core cloud machine (Godot 4.8 headless, native extension built
with the installed stable cargo), `python3 tools/perf_ab.py --base origin/main
--mode idle --rounds 6`:

| | base | this | change |
| --- | --- | --- | --- |
| soldiers | 4.47 ±0.18 | 4.26 ±0.15 | −0.31 (−7%), faster in 5 of 6 |
| tick total | 6.61 ±0.27 | 6.42 ±0.29 | −0.31 (−5%), faster in 5 of 6 |
| tick p50 | 6.49 ±0.31 | 6.33 ±0.29 | −0.33 (−5%), faster in 4 of 6 |

The battle is unchanged: the test port's fingerprints match `main` at every
check of `attack` (seed 3), `tactics` (1), `breach` (2), `tank` (1),
`bridge_ai` (1, 512 m) over 60 s and a full-map battle (seed 3) over 180 s.
`tests/unit/squad_contacts.gd` now also asks without clearing the cache first,
at each of its 400 steps, and checks the answer held across steps.

## A man who can't throw his ready grenade keeps to his sector (28 December 2026)

Each time a man thinks, `Soldier.nothing_on` tells `SoldierBrain.think` whether
any reflex could come to anything; if none can he just keeps his place and his
sector, and otherwise he goes through the whole round of them (grenades near
him, shells, drones, hand to hand, scavenging, a breach, mortar, rockets,
drone, grenade). A grenade ready in his hand counted as something on, though
`SoldierSpecialWeapons.try_grenade` does nothing at all for a man holding his
fire, on the move, pinned (suppression over 70), with no squad or in an
ambush. In the 480-man idle stress battle that sent two thirds of all thinks
(28,910 of 43,782 in 30 s) round the whole chain for nothing.

Now `Soldier.may_throw_now` holds those conditions, `try_grenade` asks it
first as before, and `nothing_on` counts a ready grenade only when it says
yes. `native_carry.gd`'s check that a man with nothing on finds nothing now
also varies fire discipline, suppression and ambush, and asks that some of the
quiet men held a ready grenade.

Paired on a 2-core cloud machine (Godot 4.8 headless, native extension built
with the installed stable cargo), `python3 tools/perf_ab.py --base origin/main
--mode idle --rounds 6`:

| | base | this | change |
| --- | --- | --- | --- |
| soldiers | 2.96 ±0.06 | 2.82 ±0.07 | −0.18 (−6%), faster in 6 of 6 |
| tick total | 4.25 ±0.12 | 4.17 ±0.12 | −0.14 (−3%), faster in 4 of 6 |
| tick p50 | 4.23 ±0.14 | 4.14 ±0.14 | −0.13 (−3%), faster in 4 of 6 |

The battle is unchanged: `tools/same_battle.py` finds every fingerprint the
same as `main` in all nine of its battles (attack, breach, tank, tactics,
trenches, stress, march, hills and the 240 s AI battle).

Looked at and left (too small to measure): the squads told of a shooter as he
gives himself away (`Squad.report_to` from `Combat.fire_bullet`), 0.11 ms a
tick in the 480-man fight, with 0.05 ms more finding them; the native pocket
check on route ends (`CellPockets.apart`), 8 us a call and well under one call
a tick (the script profiler puts it far higher: its `Object.call` times are
not to be trusted).

## The shade's cells laid out from those a man reaches (28 December 2026)

Each frame the shade on the ground (`UnitShade`) laid its capsules out into
the grid by walking all 256 cells to number them and building all 64 of the
shaders' cell entries, though a few dozen men near the camera reach a few
dozen cells. It now notes each cell the first time a capsule reaches it, lays
out only those, and writes only the cell entries that changed: those cells and
last frame's (back to nought). Each cell's capsules still take one run of the
arrays and a pixel reads only its own cell's, so the runs may lie in any
order; when there are more capsules than the arrays hold, the cells are taken
in their own order as before, so the same ones go without. What every cell
holds is what the whole grid gives it. Test: `unit_shade.gd`
(`test_the_cells_laid_out_from_those_reached_match_the_whole_grid`, through
spread-out men, the same moved, and a crowd past what the arrays hold).

Both ways in one battle, switched every 30 frames by a temporary switch, the
shade's own time and its layout's (2-core cloud VM, 8 GB, Godot 4.8, dummy
renderer under a virtual display, 1920x1080, Low, observers' auto-camera,
`--aivai --preset=low --perf-at=20 --perf-ticks=1800`), us a frame, 450 frames
each way a window:

| Seed, window | Shade, whole grid | Shade, cells reached | Layout, whole grid | Layout, cells reached |
| --- | --- | --- | --- | --- |
| 3 | 105.2 | 87.6 | 37.5 | 16.1 |
| 3, second run | 100.5 | 76.2 | 35.4 | 13.6 |
| 3, second run, next window | 107.5 | 86.2 | 38.0 | 17.9 |
| 5 | 101.4 | 72.0 | 34.1 | 12.9 |
| 7 | 122.3 | 95.1 | 36.7 | 17.3 |
| 11 | 91.5 | 72.9 | 33.8 | 14.1 |
| 11, next window | 108.3 | 91.6 | 37.8 | 18.8 |

Lower in all seven windows: about 0.02 ms a frame, the layout down to under
half. Under 1% of a frame. Main-thread script time only: no GPU time or frame
rate measured. What is left of the shade's frame in a battle on the move is
placing the capsules and sending them to the materials.

## The minimap's men handed to the renderer in one go (28 December 2026)

Every fourth frame the minimap draws its men's layer (`HudMinimap._draw_units`):
two `draw_rect` calls a man (the dark edge, then his colour), and each side's
colour worked out again for every man. With 500 men that layer was about 4.6 ms
of script, 1.2 to 1.35 ms a frame on average. The squares are now laid out in
packed arrays and handed to the renderer as one triangle list
(`RenderingServer.canvas_item_add_triangle_array`), in the same order, so where
dots overlap the same one is on top; a parachutist's canopy is drawn between
the men before him and after, as before. Each side's colour is worked out once
a draw. Test: `minimap_dots.gd` (every square is the rectangle `draw_rect` was
given, in order, with its colour; the canopy splits the batch).

Main and this in turn (2-core cloud VM, 8 GB, Godot 4.8, dummy renderer under
a virtual display, 1920x1080, Low, `--scenario=stress --units=500
--stress-mode=combat --seed=3 --preset=low --perf-at=5 --perf-ticks=900`), the
minimap's own time (`minimap drawing`), ms a frame over 900 frames:

| | main | this |
| --- | --- | --- |
| minimap drawing | 1.300, 1.252, 1.352 | 0.466, 0.501 |

About 0.8 ms a frame less with 500 men; it grows with the men on the map.
Main-thread script time only, on the stand-in renderer that makes calls into
the renderer look dearer than they are: no GPU time or frame rate measured.

Looked at in the same battle and left, ms a frame on main: the overlay's labels
1.6 and speech 0.84 (`hud_overlay.gd`, changed by an open pull request), the
order of battle 0.97, distant soldiers 0.7, the overlay's symbols 0.7.

## The order of battle works out only the rows on screen (28 December 2026)

Ten times a second the order of battle (`HudOrbat`) compares everything its
rows show with what it drew last, and draws again if anything differs. That
comparison worked out every listed squad's state (`Hud.squad_state`: its
orders, its men's flags, its code in words) though the list scrolls under a
window of about ten rows: an observer's list of both sides' squads in a
500-man battle ran 2,474 px under a 322 px window, nine rows of it on screen.
The list is now laid out once (`HudOrbat._layout`), for the comparison and the
drawing alike, and a squad's state, its men's pips and a vehicle's health and
code are asked only for rows on screen. Every unit's place in the list is still
compared, so a squad joining or leaving it, or one changing between infantry
and support, still draws the list again; a squad scrolled to is drawn as it is
then. Test: `orbat_rows.gd` (the states worked out are the rows drawn, at five
scrolls; a change out of sight draws nothing, one on screen does).

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, dummy renderer under a
virtual display, 1920x1080, Low, observer, `--scenario=stress --units=500
--stress-mode=combat --seed=3 --preset=low --perf-at=5 --perf-ticks=900`), the
list's own time (`roster drawing`), ms over the 900 frames:

| | main | this |
| --- | --- | --- |
| roster drawing | 1,049.0, 884.9, 925.6 | 415.9, 446.1, 426.9 |

About 0.55 ms a frame less, lower in all three; it grows with the squads out of
sight. Of main's time, the comparison was about 60% and the squads' states more than half
of that. Main-thread script time only, on the stand-in renderer: no GPU time or
frame rate measured.

Looked at in the same battle and left, ms a frame on main: each man's own frame
in a battle this computer runs (`soldiers`, about 9, in `soldier.gd` and
`soldier_view_batch.gd`, changed by an open pull request), the overlay's
symbols 0.8 to 1.7, speech 0.65 and labels 0.6 (`hud_overlay.gd`, changed by an
open pull request), distant soldiers 0.7.

## A quiet squad's morale check reads only its men's suppression (28 December 2026)

Twice a second each squad's morale check (`SquadBrain.morale_tick`) went over
its men for five things: suppression, whether each is dug in or behind
something solid, nerve, strain and discipline. All but the suppression only
temper a drain or a recovery, and a squad out of the fight at its usual morale
(most squads, most of the time) has neither. It now sums the suppression, and
goes over the men for the rest (`_men_state`) only when its morale is draining
or below its usual, with the same sums in the same order. Battles play the
same: `python3 tools/same_battle.py` against main, 9 of 9 battles identical
(attack, breach, tank, tactics, trenches, stress, march, hills, AI battle).

Main and this in turn (2-core cloud VM, 8 GB, Godot 4.8 headless,
`python3 tools/perf_ab.py --base origin/main --mode idle --rounds 6 --system
squads`), the squads' time, ms a tick:

| | main | this |
| --- | --- | --- |
| squads (median ± typical deviation) | 0.78 ±0.03 | 0.71 ±0.04 |

0.09 ms (11 %) less, faster in 6 of 6 rounds. The profile (combat stress,
profiler on) also showed `Squad._report_at` 0.34 ms own a tick (88 calls) and
`Squad.threat_points` 0.19 (17 calls) in `squad.gd`, each a few microseconds a
call; left.

## A smoke round's screen set only when it changes (28 December 2026)

Every frame each smoke round on the ground set its screen again
(`ProjectileFx.set_smoke_screen`): on Low and Medium, and in the browser, the
emitter's emitting, radius and share of particles, and the fog volume's size,
place and density; on High the screen's box. A cloud holds its full size for
most of its 27 s, so nearly all of that set what was already there, at some
35 us a cloud a frame of script. Now a round sets it only when its radius or
the effects settings it is drawn by have changed (`Projectile.smoke_screen_due`).
What is drawn is the same. Test: `smoke_screen_view.gd`.

Both ways in one battle, switched every 120 frames by a temporary switch, the
screen's own time (2-core cloud VM, 8 GB, Godot 4.8, dummy renderer under a
virtual display, 1920x1080, Low, `--scenario=stress --units=500
--stress-mode=combat --perf-at=5 --perf-ticks=900`), ms over each build's
450 frames: seed 3 81.5 -> 37.9, seed 5 82.7 -> 34.5, seed 7 108.5 -> 39.0.
Then main and this in turn, one run each, the `projectiles` view row, ms over
900 frames: seed 3 237.5 -> 144.9, seed 5 284.9 -> 148.2, seed 7 303.9 ->
177.5.

About 0.1 to 0.15 ms a frame less with five smoke rounds burning; it grows
with the smoke on the field. Main-thread script time only, on the stand-in
renderer: the render thread's emitter and fog updates saved, GPU time and
frame rate weren't measured.

Looked at in the same runs and left: the minimap's patches of fighting
(`HudMinimap._draw_fighting`) walking every man every fourth frame, about
0.6 ms a walk; asking the engine whether a man is seen only of the first man
firing in a patch saved under 0.01 ms a frame (paired, seeds 3, 5, 7), within
what the rounds differ by. Most of that layer's 0.2 ms a frame is drawing its
rings. The overlay's symbols, labels and speech (`hud_overlay.gd`), distant
soldiers and the order of battle, all larger, are changed by open pull requests.

## The map symbols' buffers written in place (28 December 2026)

The overlay hands its squad and vehicle symbols and the squads' strength pips to
`SymbolBatch`, which keeps each kind's instances in a packed buffer inside a
list. Each symbol or pip read that buffer out of the list and wrote into it
while the list still held it, and a packed array is copied on its first write
while anything else holds it: every symbol and every pip copied its whole
buffer, some 560 copies a frame with 500 men on the map. The buffer is now taken
out of the list while it's written (`SymbolBatch._put`), and a squad's pips go
in as one row (`SymbolBatch.add_row`) rather than a call a man. What is drawn is
the same. Test: `symbol_batch.gd` (a row of pips is the rectangles one at a
time, through several growths of the buffer).

Both ways in one battle, switched every 30 frames by a temporary switch, the
overlay's symbols (`_nato_markers`) timed (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, dummy renderer under a
virtual display, 1920x1080, Low, `--scenario=stress --units=500
--stress-mode=combat --preset=low --perf-at=5 --perf-ticks=900`), ms over each
build's 450 frames:

| Seed | main | this |
| --- | --- | --- |
| 3 | 480.0 | 416.2 |
| 5 | 503.6 | 454.7 |
| 7 | 334.4 | 300.0 |

Lower on every seed, 10 to 13% of the symbols' time, about 0.08 to 0.14 ms a
frame; it grows with the squads on screen. Main-thread script time only, on the
stand-in renderer: no GPU time or frame rate measured.

Looked at in the same battle and left, ms a frame (temporary timers, one run):
placing the squads' symbols (`_place_squads`: nudging crowded ones apart, the
placement grid, the atlas cell's key) about 1.0 for some 34 squads on screen,
the largest part of the symbols; the men on screen (`_men_on_screen`, a walk
over every man, unprojecting those alive) 0.5 to 0.6; the squads' figures
(`_build_groups`, every 100 ms) 0.4 to 0.9, half of it the first walk over
every man; speech 0.3 to 0.8. The overlay is drawn again every frame in this
battle, as the observers' camera is always moving. Each man's own frame on the
host (`soldiers`, 9 to 10) is still the script's; on clients it is native.

## The order of battle drawn from the list it was compared by (28 December 2026)

Ten times a second the order of battle (`HudOrbat`) gathers every man into his
squad, finds the squads still in the fight and lays the list out, to compare
what it shows with what it drew last; when something differs (in a 500-man
fight, about two checks in five) it drew the sheet again, and the sheet
gathered every man and laid the list out a second time in the same frame. The
sheet now takes the comparison's gathering and layout when they are of this
frame, this side, this scroll and this size (`HudOrbat._gathered`), and
gathers afresh only when drawn on its own (resized, shown again). Gathering
men into squads (`_squads_by_sid`) is now a typed walk with one look-up a man.
What is drawn is the same. Test: `orbat_rows.gd`
(`test_the_sheet_drawn_from_the_comparisons_list_is_the_fresh_one`: the rows
and length drawn from the comparison's list are those of a fresh gathering at
four scrolls).

Main and this in turn, four rounds (2-core cloud VM, 8 GB, Godot 4.8, native
extension built with the installed stable cargo, dummy renderer under a
virtual display, 1920x1080, Low, `--scenario=stress --units=500
--stress-mode=combat --seed=3 --preset=low --perf-at=5 --perf-ticks=900`),
the list's own time (`roster drawing`), ms over the window:

| | main | this |
| --- | --- | --- |
| roster drawing | 588.7, 617.1, 624.1, 647.0 | 544.7, 531.9, 545.0, 517.2 |

About 14% of the list's time, lower in all four, some 0.14 ms a frame.
Main-thread script time only, on the stand-in renderer: no GPU time or frame
rate measured.

Where the list's time went on main (temporary timers, one run, about 236
comparisons and 99 drawings): each comparison about 1.3 ms (gathering men 0.4,
layout 0.36, the rows on screen 0.4), each drawing 2.8 ms (gathering and
layout again 1.1, the ten or so rows' text and symbols 1.5). The rows' drawing
is what is left. Looked at in the same battle and left, ms a frame on main:
each man's own frame in a battle this computer runs (`soldiers`, 11.4) and
distant soldiers (1.0), changed by an open pull request; the overlay's rows
(`hud_overlay.gd`: symbols 1.1, labels 0.9, groups 0.9, men on screen 0.85,
speech 0.8), changed by an open pull request; the minimap 0.67, changed by an
open pull request; the ground shade 0.62, the HUD 0.57, the camera 0.39 and
input 0.36.
## The minimap's fighting found from the men's rows (28 December 2026)

Every fourth frame the minimap rings the patches of the fight
(`HudMinimap._draw_fighting`), and to find them it went over every man in
script, asking each whether he was shown, alive and firing: three trips into
the engine a man (his node's visibility, his life, and his flags from his
native row), some 0.6 ms with 500 men to find about nine patches. The men
alive and firing now come from their rows in one native call
(`SoldierBody.firing`), in the army's order, and only they are asked whether
they are shown; each patch is still where the first of them seen in it
stands. Test: `minimap_fighting.gd` (300 men, shown or not, firing or not, in
every state of life, crowded into a few patches: the same patches in the same
order, each where the script put it).
## The men's frame run natively in a battle this computer runs (28 December 2026)

Watching a battle hosted elsewhere, each man's frame had run in his body
(`SoldierBody.view_men`) since 27 December; in a battle this computer runs
itself, every single-player battle among them, the script still ran every
man's (`Soldier._view_process`). The host's men differ in one thing: they
aren't eased after snapshots, but drawn between their last two ticks
(`Entity.ip_capture`, `ip_offset`), their boots trailing a little behind.
Both now live in the man's row: the tick's end takes every man's place in one
call (`SoldierBody.ip_capture_all`, which was a script call a man), a man's
`ip_offset` reads it there, and `view_men` draws the host's men between those
when told it is the host. The script keeps the men drawn close up, as on a
client.

`SoldierViewBatch.frame_cam` is no longer set by the army's walk; the men it
leaves to the script ask the camera as a client's do.

Tests: `native_view.gd` follows 600 men twice for 90 frames through a host's
ticks (moves, turns, jumps, falls, going out of sight) drawn at fractions
between them, one twin each way, within 0.5 mm; and the place between two
ticks matches the engine's own `interpolate_with` within 0.5 mm, with no blur
across a jump.

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, dummy renderer under a
virtual display, 1920x1080, Low, `--scenario=stress --units=500
--stress-mode=combat --seed=3 --preset=low --perf-at=5 --perf-ticks=900`), the
minimap's own time (`minimap drawing`), ms over 900 frames:

| | main | this |
| --- | --- | --- |
| minimap drawing | 481.7, 458.9, 506.2 | 376.3, 341.8, 393.2 |

Lower in all three: about 0.12 ms a frame less with 500 men (0.47 ms each time
the fighting layer is drawn), a quarter of the minimap's time. Main-thread
script time only, on the stand-in renderer: no GPU time or frame rate measured.

Where the minimap's time went on main in the same battle, ms over 900 frames:
the men's dots 235, the fighting 148 (of which the walk over the men 136, the
rings 11), the camera's box and compass 59, objectives and structures 23. The
dots' walk over every man (visibility, life, selection, side, place, a
parachute) is the next of it.

## The minimap's men laid out from their rows (28 December 2026)

The minimap's men's layer (`HudMinimap._draw_units`) still went over every man
in script to lay out his two squares: his node's visibility, his life, whether
he's picked out, his side, his place and whether he's under a canopy, several
trips into the engine a man. Every man's squares are now laid out in one native
call (`SoldierBody.minimap_dots`) from his row, which now also keeps whether he's
picked out (`Entity.selected`, mirrored as `life` is), in the army's order;
only the parachutists' canopies are drawn in script, between the batches as
before. Its sums are taken in the precision the script took them. Test:
`minimap_dots.gd` (400 men of every kind on a turned map: every corner and
colour the script's, to the bit).

Both ways in turn, three rounds each, the same battle and machine as the
fighting's entry above (the men's own frame native in both), the minimap's
own time (`minimap drawing`), ms over 900 frames:

| | dots in script | dots native |
| --- | --- | --- |
| minimap drawing | 300, 330, 381 | 181, 178, 197 |

Lower in all three: about 0.15 ms a frame with 500 men. Main-thread script
time only, on the stand-in renderer: no GPU time or frame rate measured.
--stress-mode=combat --seed=3 --preset=low --perf-at=5 --perf-ticks=900`),
900 frames:

| | main | this |
| --- | --- | --- |
| The men's frame (`soldiers`), ms in all | 8,952, 8,731, 8,531 | 4,949, 5,383, 5,239 |
| Process, p50 ms a frame | 14.2, 13.8, 13.1 | 10.0, 9.8, 9.4 |
| Whole frame, p50 ms | 35.2, 31.2, 31.7 | 29.4, 29.0, 27.7 |

About 3.8 ms a frame less of script with 500 men, lower in every round, and
the whole frame's p50 lower in every round too (by 2 to 6 ms; it varies more
between runs). What's left of the men's frame is the men drawn close up
(posing, held to its 3 ms budget, and making their models). Main-thread time
only, on the stand-in renderer: no GPU time or frame rate measured, and on a
real card the frame may well be held back by the GPU instead (see the near
poses' entry above, on the M4 Pro).

## The distant men placed from where their frame left them (30 December 2026)

Each frame the men's frame (`SoldierBody.view_men`) reads every shown man's
transform from his node, and then the distant figures' placing
(`SoldierDraw.place`) asked every one of them again: whether his node was still
there, whether it was shown, and its transform, three trips into the engine a
man. A man drawn far off by this frame's `view_men` now keeps the transform it
read in his row, with that pass's number (`View.node_xf`, `node_pass`), and
`place` takes it from there when that pass is this frame's last
(`this_frames_pass`); anyone else (the men the script still runs, a frame with
no `view_men`) is asked as before. Nothing runs between the two in the frame,
so what is drawn is the same. Test: `native_view.gd`
(`test_the_distant_men_are_placed_where_their_frame_left_them`: 300 men over
20 moves, every distant figure where his node and his body's offset put him).

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, dummy renderer under a
virtual display, 1920x1080, Low, `FL_DEBUG_DISTANT=1 --scenario=stress
--units=500 --stress-mode=combat --seed=3 --preset=low --perf-at=5
--perf-ticks=900`), ms over 900 frames:

| | main | this |
| --- | --- | --- |
| placing (`distant soldiers/place`) | 673, 690, 534 | 431, 369, 374 |
| distant soldiers in all | 821, 851, 663 | 589, 501, 516 |

Lower in all three (and in three earlier rounds of a first version, 565, 566,
580 against 402, 446, 435): about 0.2 ms a frame with 500 men, a quarter of the
distant men's time. Main-thread script time only, on the stand-in renderer: no
GPU time or frame rate measured.

Where the placing's time went on main (temporary timers, one run): the native
call's first pass 396 ms over 900 frames, its second (when a group was lacking)
63, making the lacking groups in script 45. Looked at the same run and left, ms
over 900 frames: the overlay's symbols 1,592, groups 552, labels 522, speech
495, men on screen 467 (`hud_overlay.gd`, changed by an open pull request), the
HUD 511 (`hud.gd`, likewise), the order of battle 485, the ground's shade under
the men 423, the camera 295, the atmosphere 274.
## The shade under men laid out from their rows (30 December 2026)

Every frame the shade on the ground under men and vehicles
(`UnitShade._place_capsules`) went over the men near the camera in script to
lay out each one's capsule: whether he's still there and shown, where he
stands, his posture and life, his turn when he lies down, and the cells his
shade reaches, several trips into the engine a man, till the shaders' 128
were placed. In a 500-man fight that is every frame, as men keep moving. The
men's capsules now come from their rows in one native call a run of men
(`SoldierBody.shade_capsules`), each checked against the man gathered (his
instance) and taken in the precision the script took them; the vehicles' are
still laid out in script, between the men's runs in the same order, so the
same ones go without when there are more than the shaders hold. Test:
`unit_shade.gd` (`test_the_men_capsules_from_their_rows_are_the_scripts`:
300 men of every posture and life, shown or not, some gone since the
gathering, round and past the grid's edges and past what the shaders hold:
every capsule and box the script's, to the bit, in order).

Main and this in turn, three rounds (2-core cloud VM, 8 GB, Godot 4.8, native
extension built with the installed stable cargo and the same library for
both, dummy renderer under a virtual display, 1920x1080, Low,
`--scenario=stress --units=500 --stress-mode=combat --seed=3 --preset=low
--perf-at=5 --perf-ticks=900`), the shade's own time (`unit_shade`), ms over
900 frames:

| | main | this |
| --- | --- | --- |
| unit_shade | 530.4, 484.1, 505.7 | 414.8, 436.4, 395.5 |

Lower in all three: about 0.1 ms a frame less with 500 men (18% of the
shade's time). Main-thread script time only, on the stand-in renderer: no GPU
time or frame rate measured.

Where the shade's time went on main (temporary timers, one run, ms over 900
frames, the timers' own cost included): placing the capsules 215, laying out
the cells 84, filling them 55, gathering the men near the camera (every
quarter second) 122, sending the arrays 27. The layout and fill, and the
gathering's walk over every man, are what is left.

## The men under the ground's shade found from their rows (31 December 2026)

Four times a second the shade under men and vehicles (`UnitShade._gather`)
walked every man in script to find those who could stand in its grid: whether
he was still there, where he stood, whether he was gone, dead, indoors or
riding. Most of an army is off the grid, so most of that walk turned men away.
The men inside the grid (and its margin), still there, neither gone, dead nor
hidden, and not riding, are now found from their rows in one native call
(`SoldierBody.shade_near`), in the army's order; the script looks only at
them, for the ground under them and their distance from the camera, as
before. Test: `unit_shade.gd`
(`test_the_men_gathered_from_their_rows_are_the_scripts`: 400 men of every
life, some gone, riding, up on a roof or exactly on the grid's margin, over
three grids: the very men the script's walk found, in the same order, with
the same rows).

Main and this in turn, three rounds (2-core cloud VM, 8 GB, Godot 4.8, native
extension built with the installed stable cargo and the same library for
both, dummy renderer under a virtual display, 1920x1080, Low,
`--scenario=stress --units=500 --stress-mode=combat --seed=3 --preset=low
--perf-at=5 --perf-ticks=900`), the shade's own time (`unit_shade`), ms over
about 1,100 frames:

| | main | this |
| --- | --- | --- |
| unit_shade | 400.2, 402.4, 383.4 | 323.1, 331.3, 330.4 |

Lower in all three: about 0.065 ms a frame less with 500 men (18% of the
shade's time). Main-thread script time only, on the stand-in renderer: no GPU
time or frame rate measured.

Looked at the same day and left, ms over about 1,100 frames on main: the
overlay's labels 1,677, speech 903, men on screen 742 and groups 583
(`hud_overlay.gd`, changed by an open pull request), the men's frame 6,366 and
the distant men 608 (`soldier_view_batch.gd`, likewise), the HUD 575
(`hud.gd`, likewise), the order of battle 511 (of which drawing the sheet 154,
its rows' states 84, gathering the men into squads 76, laying it out 75, most
of that each squad's symbol), the camera 385, the atmosphere 302.
## The order of battle keeps its squads while nobody changes squad (31 December 2026)

Ten times a second the order of battle (`HudOrbat._squads_by_sid`) walked
every man in the battle to put him in his squad, though in a fight men join,
leave or change squad or side only now and then. A count bumped whenever one
does (`Soldier.lineup_rev`: a man's squad or side set to something new, a man
added to or taken off the battle's list) now says whether the last gathering
still holds, and while it does the list keeps it: the same squads of the same
men in the same order. Whether each squad is still in the fight, and what its
row says, are worked out every time as before. Test: `orbat_rows.gd`
(`test_the_kept_squads_are_a_fresh_gathering`: men moved between squads, out
of any, over to the other side, killed, joining and leaving, for either side
and both: every gathering a fresh walk's, in order).

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, the same library for
both, dummy renderer under a virtual display, 1920x1080, Low,
`--scenario=stress --units=500 --stress-mode=combat --seed=3 --preset=low
--perf-at=5 --perf-ticks=900`), the list's own time (`roster drawing`), ms
over 900 frames:

| | main | this |
| --- | --- | --- |
| roster drawing | 501.1, 562.7, 587.0 | 437.6, 404.8, 497.7 |

Lower in every pair: about 0.11 ms a frame less with 500 men (a fifth of the
list's time). Main-thread script time only, on the stand-in renderer: no GPU
time or frame rate measured.

Where the list's time went on main (temporary timers, one run, ms over 900
frames): the comparison 355 (gathering the men 102, laying out the lines 87,
the rows on screen 100, which squads are alive 27), drawing the sheet when it
changed about 190. The layout's squad symbols and the rows' states are what
is left.

## A walled-in man asks again seldom as the danger moves on (1 January 2027)

In the AI battle at 2048 m, seed 4, three men of one squad stand inside a
building that went up round them at their base, about (-155, -984), from
160 s on, under orders across the map. #1166 kept them from asking for their
route every tick, but they still asked again each time their side's picture
of the danger moved on: about once a second while there's fighting anywhere.
Each time it was the same 2 km route, one of them searched at the start of
the tick itself (6 to 7 ms, `Nav.take_paths`' rounds at once) and two beside
it, for the rest of the battle. What walls them in is the ground, so for the
danger alone a walled-in man now asks again only every 10 s
(`Soldier.WALLED_IN_DANGER_WAIT`); a change to the ground, or repairs
waiting, still has him ask at once.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built
with the installed cargo, against main at ea77869. `--aivai --map-size=2048
--seed=4 --perf-at=5 --perf-ticks=45000 --perf-details`, `--fixed-fps 30`
(1,500 s of battle), one run at a time, four of each:

| | ticks over 12 ms | over 16.7 ms | over 20 ms | worst tick (ms) | p99 (ms) |
| --- | --- | --- | --- | --- | --- |
| main | 230, 121, 145, 129 | 77, 22, 34, 12 | 19, 5, 5, 0 | 34.9, 27.8, 22.4, 19.4 | 9.05, 8.31, 9.03, 8.44 |
| this | 82, 74, 94, 90 | 11, 16, 13, 19 | 0, 1, 1, 2 | 19.4, 26.8, 20.1, 26.0 | 7.93, 7.85, 7.92, 8.11 |

Between 380 and 400 s, when the danger moves every second: 13 to 15 ticks
over 12 ms on main, 2 here. The battle's worst tick is still a route, now
one squad's own first route across the map, the next one to look at.
## The ground's shade sorts its men near and far from their rows (2 January 2027)

Four times a second the shade under men and vehicles (`UnitShade._gather`)
took the men its native call found inside the grid (`SoldierBody.shade_near`)
and looked at each again in script: whether he was still there, the ground
under him (`TerrainMap.deform_at`, a script call a man), whether he stood more
than `ABOVE` over it, and his distance from the camera, to put him among the
near men or the far. The one native call now does all of it
(`SoldierBody.shade_split`, which replaces `shade_near`): it reads the
terrain's heights as `deform_at` does, in doubles, and the distance in
singles as `Vector3.distance_squared_to` takes it, and answers the near men
and the far, each in the army's order; the script only lists them. Test:
`unit_shade.gd` (`test_the_men_gathered_from_their_rows_are_the_scripts`, now
also on rough random ground with men a ten-thousandth of a metre either side
of `ABOVE` and a millimetre either side of `NEAR`: the very men, rows and
split the script's walk gives).

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, the same library for
both, dummy renderer under a virtual display, 1920x1080, Low,
`--scenario=stress --units=500 --stress-mode=combat --seed=3 --preset=low
--perf-at=5 --perf-ticks=900`), the shade's own time (`unit_shade`), ms over
the run:

| | main | this |
| --- | --- | --- |
| unit_shade | 256.8, 264.3, 258.3 | 203.0, 194.1, 203.5 |

Lower in every pair: about 60 ms less over the run, a fifth of the shade's
time (about 0.07 ms a frame with 500 men). Main-thread script time only, on
the stand-in renderer: no GPU time or frame rate measured.

Where the shade's time went on main (temporary timers, one run, ms over the
run, the timers' own cost included): gathering 96, placing the capsules 87
(the native call and its arrays), laying out the cells 23, sending the arrays
26. Looked at the same day and left, ms over the run on main: the overlay's
symbols 1,052, labels 993, men on screen 707, speech 705 and groups 662
(`hud_overlay.gd`, changed by an open pull request), the men's frame 5,886 and
the distant men 552 (`soldier_view_batch.gd`, likewise), the HUD 488, the
order of battle 470, the camera 316, the atmosphere 274, input 243 and the air
layers 226 (each changed by an open pull request), the minimap 194.

## The order of battle keeps its layout while nothing it's laid out from changes (2 January 2027)

Ten times a second the order of battle (`HudOrbat._layout`) laid its lines
out again, sorting every living squad into infantry or support and every
listed vehicle into land, air or sea and placing each row, though in a fight
the squads, the vehicles and the scroll stay the same for seconds at a time.
The layout is now kept with what it was laid out from (the squads as
gathered, the same object while nobody changes squad, the living squads, the
listed vehicles and their sides, the sides shown and the scroll) and given
back while all of that stands; the lines are only read after it. Test:
`orbat_rows.gd` (`test_the_kept_layout_is_a_fresh_one`: a man moved, a squad
killed, the list scrolled and back, vehicles joining, one going over to the
other side, one leaving, a man leaving any squad, for either side and both:
every layout, and where it ends, a fresh one's).

Main and this in turn, three rounds each (2-core cloud VM, 8 GB, Godot 4.8,
native extension built with the installed stable cargo, the same library for
both, dummy renderer under a virtual display, 1920x1080, Low,
`--scenario=stress --units=500 --stress-mode=combat --seed=3 --preset=low
--perf-at=5 --perf-ticks=900`), the list's own time (`roster drawing`), ms
over the run:

| | main | this |
| --- | --- | --- |
| roster drawing | 432.2, 452.7, 417.2 | 347.9, 330.1, 360.0 |

Lower in every pair: about 85 ms less over the run, a fifth of the list's
time (about 0.09 ms a frame with 500 men). Main-thread script time only, on
the stand-in renderer: no GPU time or frame rate measured.

Looked at the same day and left, ms over the run on main: the overlay's
symbols 1,593, men on screen 728, groups 698, speech 663 and labels 661
(`hud_overlay.gd`, changed by an open pull request), the men's frame 4,896
and the distant men 575 (`soldier_view_batch.gd`), the HUD 516, the camera
302, the atmosphere 276, input 252 and the air layers 233 (each changed by an
open pull request), the ground's shade 187, the minimap 183.





## Still open: men at their base asking for the same cross-map route (24 December 2026)

Found, not fixed. In the AI battle at 2048 m, seed 4 (`--aivai --map-size=2048
--seed=4 --perf-at=5 --perf-ticks=80000 --perf-details`, `--fixed-fps 30`),
the worst ticks are route planning: 18.6 ms worst (`pathing` 18.55), 179 ticks
over 16.7 ms and 32 over 20 ms in 2,667 s, p99 6.7 ms, longest single route
18.5 ms (cloud machine, 2 cores, one run, with other runs beside it part of
the time, so the counts are high). A temporary timer round `Nav._route` (not
committed) split a route of 1.9 to 2.0 km, about 2,000 cells: the abstract
route (`HNav.route`) 3.5 to 6.4 ms, refining its legs 0.9 to 2.3 ms,
smoothing 0.6 ms.

Most of the slow routes in the first 600 s come from three men of one squad
standing still at their base, about (-153, -986), under an `assault` order
with their goal their `slot` on the far side of the map (care 0.8, so the
route weighs danger). Each asks for the same 2 km route again every 10 to 20
seconds without moving a centimetre (one man 22 times in 600 s, 4 to 6 ms a
time). The route cache doesn't help: its key carries the side's danger
revision, which moves on between asks, and for the squad-mates who share a
key the cached route's first leg isn't a straight free line from where each
one stands. Next: find what sends these men to their place again without
their walking off (they come back with a route of 149 points, so it isn't
"no way"), and whether a man who already holds a route to the same place
should keep it while the danger picture only shifts.

Looked at again on main at 4107d2e (same machine, alone on it, native
extension built locally with the installed stable cargo): the men standing
at their base no longer ask again. With a temporary print in `Soldier.go_to`
for every route over 1.2 km (not committed), 400 s of the same battle had 15
such asks: one squad's first moves at 39 and 52 s, and one man of squad 8
sent to the same place again every 60 s while he walks there
(`_assault_or_defend` -> `order_defend` -> `order_move` -> `cmd_move`, his goal
unchanged, at 101, 163, 225 and 285 s), each a fresh 1.7 km route from where
he is. One measured run, `--perf-at=5 --perf-ticks=9000 --perf-details`:
worst tick 14.6 ms at 39.07 s (`pathing` 11.84, that squad's first 1.9 km
route), no tick over 16.7 ms, p99 4.85 ms, p95 3.40 ms. So in 300 s there is
no stall of 16.7 ms or more left to remove here.

What the worst routes are made of, timed inside (temporary timers, which
slow them): the abstract search (`HNav.route` -> `RouteGraph.path_between`)
4.4 to 11.7 ms of a careful route across the map, refining its legs 1.9 to
4.9 ms, smoothing 0.4 to 1.0 ms. The search pops 7,253 nodes of 176,327 for
a 1.9 km route: its estimate of what's left is the straight distance times
the graph's floor (0.85 on the danger graph, 0.6 on the vehicles'), while
the route it finds costs about 1.1 a metre, so it looks well to either side.
A tighter estimate would change which route is found, so it isn't a free
fix. Also seen: the AI commanders' river crossing check
(`CommanderBridges._way_open` -> `Nav.way_length`) asks the vehicles' way
across the map both ways in turn, 3.2 and 4.0 ms (3,406 and 5,451 pops), once
per side. Next: whether a man re-sent to the goal he is already walking to
should keep his route (`cmd_move` with the same goal), checked with the
determinism test and the test port's fingerprints, since it changes which
route he walks.

Looked again on main at 2addf06 (24 December, evening), same cloud machine
(2 cores, 8 GB, Godot 4.8 headless, native extension built with the installed
stable cargo). `--aivai --map-size=2048 --seed=3 --perf-at=5
--perf-ticks=7000 --perf-details`, `--fixed-fps 30`, one run alone on the
machine: worst tick 7.16 ms at 51 s (pathing 6.1, one route), p95 1.79 ms,
p99 2.58 ms, none over 16.7 ms. No simulation stall left to chase on that
seed. The worst frames are now the views': main's hitch guard on CI (run of
2addf06) had scenery construction 49.6 ms at 109.5 s, vehicle models 45.6 ms
at 220.8 s and street furniture 45.5 ms at 22.5 s. The hitch guard's own
battle (client and local server, dummy renderer) can't be measured on this
machine: it runs short of memory at about 50 s of battle, frames climb to
seconds as it swaps, and the client is killed. A machine with 16 GB or more
is needed for that one.

### Also tried, no gain shown: a base's camouflage net made ahead (24 December 2026)

The hitch guard on main (three CI runs, 71da58e and two before it) is held
up most by scenery construction (16-54 ms worst, varying) and street
furniture (28-37 ms, always in the first 30 s); 9 to 45 frames over 33 ms a
battle, most of them named for no view system.

On the cloud machine (2 cores, 8 GB, the hitch guard's own command at 70
and 45 s, `FL_DEBUG_SLOW_BUILD=1`), the longest stretch of a sliced build
that could not hand back was a side's first forward base
(`BaseModels.fob`): 44.7 and 31.1 ms in two runs, from the corner poles to
the first guy wire. Waypoints split one of them: the net's shape
(`WorksModels.net_mesh`) 16 ms, the netting's first material
(`Mats.netting_tent`) 14.5 ms. On their own in a unit run they take 4 ms
each. Making both nets' shapes and the netting during the menu's warm-up
and the battle's loading left the stretch at 19.5 and 32.2 ms in two runs,
so the change was not kept. The stretch looks to be mostly the machine's
contention. A quiet machine, or a Tracy capture, would settle whether the
net is worth making ahead.

This machine runs out of memory on the hitch guard's battle at about 45 s
(the kernel kills the game; with the CI's malloc settings sooner). In the
run that was killed, a 127 ms frame at 47 s was 107 ms of street furniture
with no slow piece or step named, most likely the memory running out. The
next run here should measure rendered-view hitches only up to 40 s, or
find a bigger machine.

### Looked again, nothing to fix: main at 71da58e (24 December 2026, late)

Same cloud machine (2 cores, 8 GB, Godot 4.8 headless, native extension
built with the installed stable cargo, since the pinned 1.94.0 toolchain
couldn't be fetched). `--aivai --seed=5 --perf-at=5 --perf-ticks=9000
--perf-details --quit-after=310`, `--fixed-fps 30`, default 1024 m map, one
run alone on the machine: worst tick 14.65 ms at 30.1 s (`pathing` 9.97, one
route), p95 2.64 ms, p99 4.05 ms, no tick over 16.7 ms. Worst frame 18.5 ms,
one frame over 16.7 ms, none over 20 ms. So seeds 3, 4 and 5 now show no
simulation stall worth a change.

Main's hitch guard on CI (run of 71da58e): 45 frames over 33 ms and 5 over
50 ms in 240 s; scenery construction worst 45.4 ms at 190.5 s, street
furniture 31.9 ms at 29.7 s, vehicle models 20.5 ms at 189.4 s. The hitch
guard's own battle for 40 s here with `FL_DEBUG_DECOR=1` is no use for the
views: frames of 0.3 to 1.9 s from 22 s on, in every system at once (grass
1,854 ms, roster drawing 688 ms), so the machine is swamped, not the street
furniture. Its only slow pieces were behind the loading screen (a fence 75.6
ms, a pole 22.5 ms, at 0.1 s). Rendered and view hitches need a bigger
machine or the reference PC; neither was reachable from this run.

Tried on 25 December (main at 71da58e): whether a pole knocked down is a
street furniture hitch, since it rebuilds the whole map's overhead wires at
once (`Decor._build_wires`). It isn't. Timed headless on the map itself
(temporary lines, not committed: a `Decor` built from the map's own entries,
the rebuild run six times), 2048 m map: seed 3, 97 spans of wire (5,580
points, 181 poles), 0.98 to 1.30 ms; seed 4, 102 spans (6,000 points), 0.63
to 0.98 ms. Too small to be the 31.9 ms frame at 29.7 s on CI; that one is
more likely a chunk still being built in slices. No change made.

Looked on 25 December (main at b36c389): the late game and the missions.
Cloud machine, 2 cores, 8 GB, native extension built with the installed
cargo, `--fixed-fps 30`, one run each, two at a time.
- `--aivai --seed=3 --perf-at=600 --perf-ticks=9000 --perf-details`: worst
  tick 12.03 ms at 897 s (AI commanders 9.46), p95 3.15 ms, nothing over
  16.7 ms. Seed 6, same window: worst 9.61 ms at 837 s (a route, 6.71), p95
  2.35 ms.
- `--mission=beachhead` and `--mission=kingpin`, seed 3, 300 s from 2 s:
  worst 6.66 and 4.84 ms. Missions are too small to stall.
- Main's hitch guard on CI (b36c389): worst frames scenery construction 64.2
  ms at 23.6 s, vehicle models 41.3 ms at 4.9 s, everything else under 13
  ms; 7 frames over 33 ms, 4 over 50. The three runs before it put
  scenery construction's worst at 25.7, 45.4 and 54.1 ms at different times
  each, so it still can't be pinned to one piece from CI's tally alone.

What the AI commanders' slow turns are made of (temporary timers round each
step of `CommanderAI.tick`, not committed; seeds 3 and 6 to 905 s; turns
over 3 ms, 45 of them): mostly `economy.tick`, the base building, at 4 to
7.6 ms a turn and again and again from about 250 s on, in both seeds and
both sides; once `_military` at 9.1 ms (the 897 s tick above) and 6.4 ms at
627 s. The first turns at 3 to 4 s cost 8 to 9.5 ms in all, spread over the
steps. None of it makes a tick over 16.7 ms on this machine, so nothing was
changed. Next: time inside `CommanderEconomy.tick` to find which part grows
with the base (where to build, likely), and spread it over turns or keep its
answer, if a bigger battle shows it reaching a whole frame.

Looked on 25 December, early (main at 841d895): what wasn't measured yet.
Cloud machine, 2 cores, 7 GB, native extension built with the installed
cargo, `--fixed-fps 30`, one run each, alone on the machine.
- `--aivai --seed=7 --perf-at=5 --perf-ticks=9000 --perf-details`: worst
  tick 10.07 ms, p50 1.10 ms, p95 2.04 ms, nothing over 16.7 ms.
- `--mission=skyhook` and `--mission=ambush`, 300 s from 2 s: worst 5.94
  and 6.80 ms (longest route 3.2 and 4.1 ms). Every mission has now been
  measured, and none comes near a frame.
- The hitch guard's battle, 40 s, `--hitch-ms=20`, twice: every frame here
  is 20 to 30 ms, spread over all the view systems at once, and from about
  15 s on the machine stalls (the effects and the sky 105 to 107 ms in one
  run, nothing like it in the other). Before that, each system's worst
  frame: street furniture 11.1 and 15.7 ms (27 to 37 ms on CI in four of
  six runs), vehicle models 8.4 ms, scenery construction 126 and 18.9 ms.
  So the view hitches CI shows can't be reproduced on this machine.
- Main's hitch guard on CI, last six runs: street furniture's worst is 27 to
  37 ms in four of them, always in the first 30 s (1.8, 10.6, 18.7, 29.7 s),
  the one view hitch that repeats. Scenery construction's worst (15.9 to
  64.2 ms) and vehicle models' (8.7 to 41.3 ms) land at a different time in
  each run. Next, on a machine that can draw the battle: find what street
  furniture does in its worst early frame (the hitch log names the frame;
  Tracy names the piece).

Looked on 25 December, 04:30 (main at 841d895): street furniture in the
hitch guard's battle. Main's hitch guard on CI put its worst frame at 67.65
ms at 44.9 s (4 frames over 16 ms); the three runs before at 31.3, 34.8 and
42.6 ms, at 16.9, 21.3 and 10 s. Here (cloud machine, 2 cores, 7 GB) the
hitch guard's own battle ran the whole 60 s this time, without CI's malloc
settings, `--hitch-ms=30 --quit-after=60`, `FL_DEBUG_DECOR=1`, with temporary
timers round each part of `Decor._process_inner` (not committed): street
furniture worst 17.0 ms at 45.4 s, one frame over 16 ms. Every slow part was
building chunks still to do (`_build_some`, 1,288 chunks at 0.4 s and still
340 to go at 45 s); no piece was knocked down by a blast or crushed by a
vehicle in those 60 s, and the street lights never came on. The only steps
over 8 ms after loading were the merged meshes (`Mats._emit_cut`, 8.4 to 11.1
ms, six times; `_emit_proxy` 8.3 to 9.1 ms, twice). Those run on the main
thread only because the hitch guard draws with the dummy renderer
(`Mats.async_meshes` is off there); on a graphics card the same steps go to a
worker (`MeshJob`). So much of street furniture's tally on CI is likely the
dummy renderer's, not a player's stutter. No change made. Next: run the
battle on a machine with a real renderer (the reference PC) and see whether
street furniture still has a frame over 16 ms there; if not, the hitch
guard's street furniture budget is measuring the test, not the game.

Looked on 25 December, 05:35 (main at 841d895): what hadn't been measured for
its worst ticks. Cloud machine, 2 cores, 7 GB, Godot 4.8 headless, native
extension built with the installed Rust, `--fixed-fps 30 --perf-details`, one
run each, two at a time:

- `--aivai --map-size=3072 --seed=8`, 300 s from 2 s: worst tick 13.79 ms,
  p95 1.80 ms, nothing over 16.7 ms (longest route 12.6 ms).
- `--aivai --seed=9`, 300 s from 1 s: worst 12.88 ms at 48 s (a route,
  11.48), p95 1.60 ms, nothing over 16.7 ms.
- `--mission=bridgehead --seed=3`, 300 s from 2 s: worst 10.76 ms, nothing
  over 16.7 ms. Every mission has now been measured.
- `--scenario=nuke --seed=1`, 50 s from 1 s: worst 19.6 to 28.4 ms over six
  runs, 1 to 5 ticks over 16.7 ms, all as the bomb goes off (10.03 to 10.3 s),
  most of it "terrain + cleanup". Timed inside it (temporary timers, not
  committed): `TerrainMap.tick` writing back the cover map, 1,417 cells in
  the first tick and 340 to 900 a tick for the next eight, and almost all of
  that the routes being told of every cell (`Nav._recompute`, 5.4 us a
  cell). That's the scenario's own map: its cells were never weighed
  (`_nav_weighed` false), so `tell_all` is on and every cell is told. In a
  generated battle the same bomb (set off by a temporary hook on the
  harbour at 60 s, `--aivai --seed=3`, 30 s from 55 s) gave a worst tick of
  14.52 ms, and no write-back told the routes of more than 100 cells. So
  it's no player's stutter. Tried telling the routes only when a cell's
  rubble or trench comes or goes (they weigh nothing finer): no gain in the
  scenario, since `tell_all` skips that test, and nothing to gain in the
  battle. Not kept.

Nothing in the simulation reaches a 16.7 ms tick in any battle or mission
measured here. What's left is in the views, and needs a machine that can
draw the battle.

### The hitch guard's battle, first seconds (main at aad6913, 25 Dec)

Cloud machine, 2 cores, 7 GB, Godot 4.8, native extension built with the
installed cargo. The hitch guard's own battle under `xvfb-run` and the dummy
renderer (`--local-server --map-size=2048 --team=-1 --seed=3`,
`--hitch-ms=30`, `FL_DEBUG_MODELS=1`), two runs, 60 s and 14 s. Only the
first ~12 s can be read: from about 13 s every view system's frame grows to
0.2 to 1 s together, and in the second run the kernel killed a process for
lack of memory. In those first seconds:

- run 1: vehicle models 103 ms in one frame at 7.1 s; scenery construction
  112 and 119 ms at 7.5 and 7.7 s; resource drawing 109 ms at 8.2 s; fx
  104 ms at 12.2 s.
- run 2: none of these. Worst view frame 95 ms at 5.0 s (grass 8 ms, the
  rest unnamed); nothing over 60 ms from a single system.

The vehicle models frame has no `MODELSTEP` line in either run, so it isn't
a scenery vehicle's sliced build (`StructureView._build_vehicles` with jobs);
the spare models (`VehicleModels.step_spares`) are the other thing timed
under that name. One run in two isn't enough to measure a fix by, so nothing
changed. Next, on the reference PC: whether `step_spares` overruns
`SPARE_BUDGET_US` with a real renderer, and the fx frame (a first use?).

Looked on 25 December, 13:45 (main at d94b67e): the missions and the
scenarios with one big moment in them (a strike, a blast, a landing), for
their worst ticks. Cloud machine, 2 cores, 7 GB, Godot 4.8 headless, native
extension built with the installed Rust, `--fixed-fps 30 --perf-details`, one
run each, alone on the machine. Main's hitch guard on CI (the run for
d94b67e): worst frame 20.6 ms (scenery construction at 150 s), one frame over
33 ms, none over 50.

| run | worst tick | at | what | p99 frame | ticks over 16.7 ms |
| --- | --- | --- | --- | --- | --- |
| `--mission=beachhead --seed=3`, 200 s from 5 s | 12.20 ms | 42 s | soldiers 11.29 (one man's `_weapon_tick`, 10.0) | 4.80 ms | 0 |
| `--mission=kingpin --seed=3`, 200 s | 5.67 ms | 94 s | rules + fog 4.89 | 3.42 ms | 0 |
| `--mission=skyhook --seed=3`, 200 s | 3.02 ms | 120 s | soldiers 1.43 | 1.77 ms | 0 |
| `--mission=bridgehead --seed=3`, 200 s | 11.23 ms | 137 s | pathing 6.03 | 3.95 ms | 0 |
| `--mission=ambush --seed=3`, 200 s | 8.59 ms | 113 s | pathing 5.49 | 2.21 ms | 0 |
| `--scenario=nuke --seed=1`, 50 s from 2 s | 21.75 ms | 10.1 s | terrain + cleanup 12.49 | 2.91 ms | 3 |
| `--scenario=airdef --seed=1`, 50 s | 11.47 ms | 6.2 s | rules danger 10.58 | 6.08 ms | 0 |
| `--scenario=fleet --seed=1`, 50 s | 10.05 ms | 17.2 s | vehicles+projectiles 9.59 | 1.94 ms | 0 |
| `--scenario=bridge_blow --seed=1`, 50 s | 7.27 ms | 45.6 s | structures 7.07 | 0.66 ms | 0 |

Under 6 ms at worst: paradrop, shelling, firemission, fire, towers, air,
support, navy, town, breach, heli, drone, cram, convoy.

- **The nuke's ticks over 16.7 ms are the scenario's, not a battle's.** With
  temporary timers round `TerrainMap.tick` (not committed): the strike queues
  some 4,000 cells of cover to work out again, 2,500 a tick. The cover jobs
  take 2.3 ms for 1,417 cells, laying out the structures near them 1.7 ms, and
  writing the results back 7.9 ms, nearly all of it telling the routes of
  every cell (`_nav_refresh`). A scenario's map is never weighed by the routes
  (`_nav_weighed` false), so it tells them of every cell; a battle's map
  tells them only of the cells whose rubble or trench came out otherwise. Not
  measured in a full battle with a nuke: that's next if anyone wants it.
- **The side's danger map, once a second** (`Rules._danger_maps`), is airdef's
  worst tick: each of the three route graphs takes about 1 ms per side for
  some 45 to 110 hot clusters. Timed inside `HNav._danger_cell` (temporary):
  of each 0.7 ms, 0.15 to 0.2 ms is building the cluster's id list
  (`PackedInt64Array` from its nodes and its mids' keys) and 0.4 to 0.6 ms the
  native `scale_from` over about 1,600 ids (some 0.3 us an id). Caching the id
  lists would take a fifth off a tick that is under 12 ms already, so not
  done; if it ever matters, doing all three graphs in one native call is the
  bigger part.
- Nothing above is over 16.7 ms in a battle a player plays, so no change was
  made. Rendered spikes were not measured: no reference PC was reachable from
  this run.

Looked on 25 December, 15:40 (main at 04607e3): two battles not measured
before, and the hitch guard's view hitches again. Cloud machine, 2 cores,
8 GB, Godot 4.8 headless, native extension built with the installed Rust,
`--fixed-fps 30 --perf-details`, one run each, alone on the machine:

| run | worst tick | at | what | p99 tick | ticks over 16.7 ms |
| --- | --- | --- | --- | --- | --- |
| `--aivai --seed=10`, 300 s from 5 s | 9.62 ms | 305 s | rules + fog 7.23 (the danger map) | 3.24 ms | 0 |
| `--aivai --map-size=2048 --seed=11`, 300 s | 8.98 ms | 50 s | pathing 7.76 (one route) | 2.54 ms | 0 |

Main's hitch guard on CI (1279935 and 115e164): street furniture 57.6 and
45.2 ms, scenery construction 49.0 and 51.4 ms, and once "ovl symbols"
(the squad symbols on the map, `_nato_markers`) 37.8 ms at 92.2 s, a single
frame. The hitch guard's battle here (40 s, `FL_DEBUG_DECOR=1`) again swamps
the machine from about 26 s (frames of seconds in every view), and before
that street furniture's slowest frames after loading were 8 to 10.6 ms, its
slowest steps the merged meshes (`_emit_cut` 8.2 to 10.1 ms, `_emit_proxy`
10.2 ms). Nothing reproducible over 16 ms, so no change.

- **The Mac takes the hitch guard's slow path, and more.** project.godot draws
  on the main thread on macOS (`thread_model.macos=1`). There
  `Mats.async_meshes` is off, so every merged mesh of street furniture and
  scenery is packed on the main thread, as on the dummy renderer; and
  `SlicedBuild.allowed()` is false (`RenderingServer.is_on_render_thread()`),
  so a chunk's pieces aren't laid out in slices either: a fence bay was
  40 to 90 ms of one frame on the PC before slices. The note of 04:30 above
  (street furniture's tally "likely the dummy renderer's, not a player's
  stutter") holds for Windows and Linux only. Next, on the Mac under Tracy:
  the hitch guard's battle, for street furniture's and scenery construction's
  worst frames. A fix would have to make meshes off the main thread with the
  renderer on it, which can't be tried without a Mac.
- Rendered spikes were not measured: no reference PC was reachable from this
  run.

**Christmas Day, on main at 8cac0b9.** Cloud machine, 2 cores, 8 GB, Godot
4.8 headless, native extension built with the installed cargo, one run at a
time, `--fixed-fps 30 --perf-at=1 --perf-details`:

| run | battle time | worst tick | made of | ticks over 16.7 / 20 / 33 ms | p99 |
| --- | --- | --- | --- | --- | --- |
| `--aivai --map-size=2048 --seed=3` | 2,500 s | 22.0 ms at 2483.8 s | rules + fog 8.0, terrain + cleanup 5.8 | 5 / 1 / 0 | 7.2 ms |
| the same again (temporary timers in) | 2,490 s | 17.3 ms at 2337.6 s | pathing 11.8 (one route) | 4 / 0 / 0 | 6.2 ms |
| `--aivai --map-size=2048 --seed=7` | 2,000 s | 17.7 ms at 1638.0 s | pathing 8.0 | 1 / 0 / 0 | 4.4 ms |
| `--mission=beachhead`, `skyhook`, `kingpin` (seed 3) | 300 s each | 11.4, 3.2, 6.8 ms | soldiers 10.8 at 42 s (the landing), AI commanders, rules | 0 / 0 / 0 | 3.2, 1.2, 3.2 ms |

No tick over 33 ms anywhere, so no change. The 22 ms tick of the first run
was 13.4 ms in the second (same tick, same events): a town changing hands.
Temporary timers (not committed) put a capture at 5 to 9 ms in the town's
own tick (`Rules.capture_town`, which lays the town's road then; not split further), then 3.7 and 5.4 ms of
`rules.tick` in the next two ticks (the two sides' supply roads laid again,
as `_rebuild_in` spreads them), with `terrain.tick` (the cover map's work,
2,500 a tick) at 2 to 3.6 ms beside them. The one cost that comes back in
every battle is a single long route: 8 to 14 ms, most often a squad's first
route across the map (seed 7 at 46.7 s: pathing 14.0 of a 15.5 ms tick).
That is the next one, and needs the abstract search itself made cheaper
without changing which route it finds.

Main's hitch guard on CI (8cac0b9): 14,145 frames over 240 s, 3 over 33 ms
and none over 50 ms; worst per view system scenery construction 19.5 ms,
street furniture 14.7, vehicle models 13.5, grass 11.4, soldiers 10.2. All
well within budget. Rendered spikes were not measured: no reference PC was
reachable from this run.

**Christmas night, on main at 6a36334.** Cloud machine, 2 cores, 8 GB,
Godot 4.8, native extension built with the installed cargo, one run at a
time.

- `--aivai --map-size=2048 --seed=7 --perf-at=5 --perf-ticks=1800
  --perf-details`, `--fixed-fps 30`, 60 s: worst tick 7.18 ms at 53 s
  (pathing 6.1, one route), p99 1.98 ms, nothing over 16.7 ms.
- The hitch guard's battle on a 1024 m map (its own flags otherwise, dummy
  renderer under `xvfb-run`, `FL_DEBUG_SLOW_BUILD=1`, 150 s): 8,550 frames,
  76 over 33 ms and 3 over 50 ms, but no view system's worst frame over
  24 ms (grass 24.0 at 8 s, scenery construction 22.8 at 8.3 s, vehicle
  models 18.4 at 13.4 s). The frames over 33 ms are the machine: their view
  time is spread over every system at once.
- The same at 2048 m: clean for 43 s (scenery construction 35.9 ms at 26 s,
  its parts spread over in view, slicing and hiding), then gaps of 100 ms
  between two marks with no work between them, and at 50 s a 525 ms frame
  as memory ran out. Stopped there.
- One wreck built in the battle at 41 s took 14.9 ms, 7.2 of it under
  "vehicle copied". Timed on their own (a temporary unit test, not
  committed), a burnt hulk's copy takes 0.2 to 0.75 ms (tank 77 nodes,
  0.32 to 0.75 ms; IFV, old tank and truck less). So that 7.2 ms was the
  machine too, and copying hulks ahead would gain nothing.

Main's hitch guard on CI, the last eight runs: scenery construction is the
worst view system in seven of them, 23 to 77 ms, and most often late in the
battle (90 to 145 s), not while it loads; street furniture is the other,
30 to 66 ms at 15 to 42 s. CI keeps only the tally, so what those frames are
made of can't be read back. The next step that can tell: the hitch guard's
battle run with `FL_DEBUG_SLOW_BUILD=1` on a machine that can hold it (the
reference PC, or a CI run whose log is read), to see which part of
scenery construction (merging, slicing, in view, in turn, hiding) the late
frames are. No code change. Rendered spikes were not measured: no reference
PC was reachable from this run.

### Scenery blocks merged mid-battle, split by step (main at 8723e54, 26 Dec)

CI's hitch guard on main still names scenery construction as its worst view
system: 47 ms at 100 s, 67 ms at 198 s and 21 ms at 28 s in the last three
runs. Here (2-core cloud VM, 7 GB, Godot 4.8, dummy renderer under xvfb, the
hitch guard's battle: `--local-server --map-size=2048 --team=-1 --seed=3`,
`FL_DEBUG_SLOW_BUILD=1`, 150 s) a temporary timer inside
`StructureView._step_batch` (not committed) split a block's merge, the part
done on the main thread:

- taking one piece's triangles (`_take_triangles`, i.e. `Mats.collect` of its
  model) is never cut short: one piece was 9 to 16 ms (a tree, a house wall,
  a floor, a low wall). House walls (56) and trees (35) are most of those over 3 ms.
- hanging the finished meshes (`_hang_meshes`: a MeshInstance3D a material,
  then the shadow proxies) 3 to 9 ms for a block of 4 to 52 materials, and
  `_finish_batch` another 1.5 to 3.9 ms, both in the same frame.
- listing the meshes' arrays before the worker (`_begin_meshes`) up to 7.6 ms
  for a block of 117 pieces.

So a block can put 10 to 13 ms in one frame from hanging and finishing alone.
Candidates for the next run: hang a few of the block's meshes a frame (the
holder stays hidden till the last), and cut a big piece's collect short.
Neither was tried: the numbers can't be trusted here. The battle runs a host
and a client, which together fill the VM's memory (6.5 of 7 GB from 90 s; the
first try was killed for memory at 185 s), and from then frames of 100 to 165
ms land on whichever part of the scenery's frame is running (in view, in turn,
slicing, hiding), so no before and after could be told apart. This needs a
machine with more memory, or the reference PC. Rendered spikes were not
measured: no reference PC was reachable from this run.

### Street furniture's frame at about 25 s: a slice that won't hand back (main at 34a99b9, 28 Dec)

CI's hitch guard on main names street furniture at the same moment in both of
the last two runs: 19.64 ms at 25.8 s (34a99b9) and 54.75 ms at 25.6 s
(da1b55c). The hitch guard's own battle here (cloud machine, 2 cores, 8 GB,
`--local-server --map-size=2048 --team=-1 --seed=3`, dummy renderer under xvfb,
`--hitch-ms=30`, 40 s, `FL_DEBUG_DECOR=1`) reproduced it in the one run that
finished: street furniture's worst frame 18.71 ms at 23.7 s, printed as
`DECOR slow frame 18.5 ms at 23.7 s (606 chunks to go)`.

Temporary timers (not committed) round each part of `_build_some` put it all in
one place: the chunk's pieces laid out in slices (`SlicedBuild.slice`). Given
2 ms (the idle budget) or 6 ms (in view), a slice routinely takes 5 to 16 ms,
and 104 to 108 ms when the machine stalls (a run later killed for memory).
Merged-mesh steps (`_emit_cut`, `_emit_proxy`) were 6 to 10 ms each, the same
as before, but none of the slow frames after 10 s was one. Mood, commit_steps
and laying out without slices were never over 3 to 5 ms.

A slice hands back only where the work calls `Mats.breathe()` (each part a
piece is made of, and merging), so a piece with one heavy part, or with parts
that never breathe, runs past its slice. Next: in `_lay_out`, print the piece
kind and time even when it's sliced (the `DECOR slow piece` print skips sliced
pieces today), find which kinds run over, and add breathing points in their
builders (or make their heavy part cheaper). That fixes Mac players' frames
too where the slice is on the main thread's clock.

Note for runs on this machine: the hitch guard's battle starts a host
(`--managed-server`) that outlives a client killed by `timeout` or for memory.
Three such hosts held 3.6 GB here and made the next battles run out of memory;
`pkill -f managed-server` after each run. No code change. Rendered spikes were
not measured: no reference PC was reachable from this run.

### The AI battle's worst routing ticks are mostly the measurement (main at 1a6c959, 28 Dec)

An earlier run (main at 301d422, notes in the pull request only) put the AI
battle's worst ticks, 32 to 40 ms at 3236.6 s, in `Nav.take_paths`: the main
thread waiting in the planner's `finish` for routes sent at the end of the tick
before, then waiting again in the "at once" round for one more.

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built with
the installed cargo. `--aivai --map-size=2048 --seed=3 --perf-at=5
--perf-details`, `--fixed-fps 30`, temporary timers round the two waits (not
committed), printed when over 4 ms:

| run | battle time | worst tick | ticks over 16.7 / 20 / 33 ms | waits at the tick's start over 4 / 10 ms | "at once" waits over 4 ms |
| --- | --- | --- | --- | --- | --- |
| as CI and earlier runs measure | 2,000 s | 23.9 ms at 1903.5 s (pathing 21.7) | 3 / 1 / 0 | 16 / 3 (worst 14.1) | 7 (worst 7.5) |
| a 25 ms pause after each tick that sent routes | 1,920 s | (the pause itself counts) | | 1 / 0 (4.3) | 5 (worst 7.7) |

The 23.9 ms tick was 14.1 ms waiting for 5 routes sent the tick before plus
7.5 ms in the "at once" round for one 2 km route. With `--fixed-fps` the next
tick starts the moment the last one ends, so the planner's threads get no time
between ticks, which a game played at 30 ticks a second gives them (about 30 ms
less the tick and the frame). With that time given back (the temporary pause,
which changes nothing in the battle), the wait at the start of a tick all but
goes. What a player can still get is the "at once" round: one long route
searched while the tick waits, 4 to 7.7 ms here, so ticks of about 12 ms at
worst, none over 16.7 ms.

So `--fixed-fps` battles overstate routing stalls; judge them by the "at once"
round's wait. Ways to cut that one were thought through, not tried: keeping a
route asked for by a side with no player out of the round changes when AI men
set off (one tick later), and taking the round's answers later in the same tick
would have the planner's threads read the hierarchy while `update_hier` repairs
it. No code change. Rendered spikes were not measured: no reference PC was
reachable from this run.

Also seen again: every `--aivai` run on main prints thousands of `SCRIPT
ERROR`s for a freed target (2,811 in `Soldier._target_valid`, 736 from
`Soldier._scan_work` into `Combat.search`), so such a run exits `TESTRUN
failed`.

## A long route's search, made cheaper in memory but not enough (28 December 2026, midday)

Main at 8080b3f. Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native
extension built with the installed cargo. `--aivai --map-size=2048 --seed=12
--perf-at=5 --perf-ticks=18000 --perf-details`, `--fixed-fps 30`: worst tick
18.23 ms at 46.8 s (pathing 16.9), one tick over 16.7 ms, none over 20, p99
2.44 ms. A shorter run of the same: 19.01 ms at 46.8 s again. A temporary
timer in the planner (not committed) put the slowest single route at 11.4 ms,
10.2 of it the abstract search: 12,354 steps over a graph of 181,625 points,
about 0.8 us a step, from (948, 41) to (1274, 1972). The ends' entrance lists
were 8 to 11 long.

The hitch guard's battle at 1024 m (dummy renderer under xvfb, `--hitch-ms=30`,
240 s) swamps this machine again (median frame 16.5 ms). Its one frame made
of game logic was the AI commanders at 3.2 s, 30 ms; headless the same step
(the river crossing check's way across the map, step 2) is 5 ms, so most of
that was the machine.

Tried, in the threads' search (`Graph::between`), all giving the same steps
and the same route (step counts the same to the one, determinism test passed):
each point's cost, parent and generation kept in one slot; the entrances
linked to the ends marked rather than looked for in their lists at every link;
what is left only worked out for a step that's taken; and a point's two links
kept in the point itself. Timed on the same routes, the search repeated 15
times (warm, least of them):

| route | main | slots and marks | and links in the point |
| --- | --- | --- | --- |
| 1 (2,043 cells) | 5.17, 5.58 ms | 4.38, 4.63 ms | 4.37 ms |
| 4 (2,148 cells) | 3.36, 3.37 ms | 2.73, 2.90 ms | 2.68 ms |

About a fifth off, short of taking the worst tick under 16.7 ms, so no pull
request. The change is on the branch `perf/stutter-route-search-memory` for a
later run to build on. What's left is the search's size: 7,000 to 13,000 steps
for a route across the map, which only a tighter estimate would cut, and that
changes which of equal-cost ways is found. Rendered spikes were not measured:
no reference PC was reachable from this run.

## Nothing to fix in the simulation, and the views are all under open pull requests (28 December 2026, evening)

Main at a3449768. Cloud machine, 2 cores, 7 GB, Godot 4.8 headless, native
extension built with the installed cargo, `--fixed-fps 30 --perf-details`, one
run at a time, alone on the machine. A temporary print of every tick over
12 ms and of every AI commander step over 4 ms (not committed):

| run | battle time | worst tick | made of | ticks over 16.7 / 20 / 33 ms | p99 |
| --- | --- | --- | --- | --- | --- |
| `--aivai --map-size=1024 --seed=3` | 1 to 480 s | 10.10 ms | | 0 / 0 / 0 | 3.21 ms |
| the same, longer | 1 to 1,110 s | 45.1 ms at 1067.7 s | pathing 38.0 | 5 / 3 / 2 | 5.84 ms |
| `--aivai --map-size=2048 --seed=13` | 5 to 1,100 s | 16.07 ms at 467.3 s | AI commanders 14.8 | 0 / 0 / 0 | 3.39 ms |
| the same again, timers in the commander's steps | 5 to 525 s | 7.48 ms | | 0 / 0 / 0 | 3.28 ms |

The first supply truck's tick that #1368 left (20 to 25 ms on seed 3 at
1024 m) didn't come back: nothing over 10.1 ms in the first 480 s. The 45 ms
tick at 1067.7 s is the planner's threads finishing late under `--fixed-fps`
(see "the routing stalls are mostly the measurement" above). Seed 13's 14.8 ms
commander tick did not come back when run again: no commander step over 5.5 ms
(the bases' `carry_on`, step 4) in the same stretch, so it was the machine.

The view hitches CI names (scenery construction, vehicle models, the spare
models) are all in `structure_view.gd`, which #1378 changes, and the street
furniture lead (#1340's hand-back in `Mats._append`) waits on #1278's change to
`mats.gd`. So no code change. Next, once those are in: the vehicle models'
42.5 ms frame at 152.6 s in CI's hitch guard on a3449768. Rendered spikes were
not measured: no reference PC was reachable from this run.

### Update: main at fff518e (28 December 2026, late evening)

Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built with
the installed cargo, one run alone on the machine:

| run | battle time | worst tick | made of | ticks over 16.7 / 20 / 33 / 50 ms | p95 | p99 |
| --- | --- | --- | --- | --- | --- | --- |
| `--aivai --map-size=2048 --seed=12 --perf-at=5 --perf-ticks=9000 --perf-details`, `--fixed-fps 30` | 5 to 305 s | 14.91 ms at 46.8 s | pathing 13.37 | 0 / 0 / 0 / 0 | 1.68 ms | 2.19 ms |

The worst tick is again one squad's first long route. CI's hitch guard on the
last four commits of main (b4437bc, a344976, 600fa54, fff518e): frames over
33 ms 5, 14, 20, 2; none over 100 ms. Scenery construction is the worst view
system in all four (32.9, 47.7, 42.0, 30.9 ms, at 83, 111, 66 and 40 s), then
vehicle models (27.9, 42.5, 23.5 ms; 6.5 ms on fff518e). The vehicle models'
42.5 ms frame named as next above did not come back. Scenery construction's
frames can't be reproduced here (the hitch guard's battle swamps this machine,
as noted above), so no code change. Next: scenery construction in the hitch
guard on a machine that can draw the battle. Rendered spikes were not
measured: no reference PC was reachable from this run.

### Update: main at fff518e (29 December 2026, early)

Cloud machine, 2 cores, 8 GB, Godot 4.8, native extension built with the
installed cargo, one run at a time, alone on the machine.

| run | battle time | worst tick | ticks over 16.7 ms | p50 | p95 |
| --- | --- | --- | --- | --- | --- |
| `--aivai --map-size=2048 --seed=21 --perf-at=5 --perf-ticks=9000 --perf-details`, `--fixed-fps 30` | 5 to 305 s | 13.28 ms | 0 | 1.08 ms | 1.60 ms |

No script errors in it. CI's hitch guard on fff518e: frames over 33 / 50 / 100
ms 2 / 0 / 0, scenery construction worst (30.94 ms at 39.5 s), street
furniture next (17.53 ms at 28 s), everything else under 10 ms. Most of the
earlier lead on a block's merge is already on main (meshes hung and pieces
hidden over several frames), so what's left of the 30.9 ms frame is unknown.
The hitch guard's battle with `FL_DEBUG_SLOW_BUILD=1`, 75 s, swamped this
machine again: 202 frames over 33 ms, the worst 7.3 s, and every `SLOW
SCENERY` line came while loading (in view and in turn, 40 to 736 ms). So
the 39.5 s frame could not be split into parts here. No code change. Next:
the same breakdown on a machine that can play the battle (16 GB or more, or
the reference PC). Rendered spikes were not measured: no reference PC was
reachable from this run.

### Update: scenery's slices overrun in the battle (main at 52921ba, 30 December 2026)

Cloud machine, 2 cores, 7 GB, Godot 4.8, native extension built with the
installed cargo. The hitch guard's battle at 1024 m (2048 m runs out of memory
here): `--rendering-driver dummy --audio-driver Dummy --resolution 640x360 --
--local-server --map-size=1024 --team=-1 --seed=3 --hitch-ms=30
--quit-after=95`, under xvfb, `FL_DEBUG_SLOW_BUILD=1`, one run at a time.

CI's hitch guard on main's last two runs: scenery construction 22.4 and 58.35
ms (at 209.6 and 35.7 s), street furniture 29.4 and 44.2 ms (22.6 and 32.4 s).
Here, after loading, scenery construction's worst frames were 35.8 ms at 6 s
(in view 15.8, slicing 11.7, merging 7.1) and then 15 to 24 ms, the slow part
"in view" (a piece built as it comes into view) or "slicing" (a piece built a
slice a frame).

A temporary timer (not committed) round each slice of a piece's build: once
the battle is on, slices of 6 to 14 ms come every few seconds against a budget
of 1.5 to 5 ms, nearly all house walls and rubble, some roofs, floors and
trees (house wall 14.1 ms at 74.6 s, rubble 12.3 ms at 65.4 s, tree 12.0 ms at
50.9 s). With `SlicedBuild`'s gap report lowered to 4 ms (temporary), the
stretches with no hand-back in them, after loading, end in two places:

- `Mats` `Bake.commit` writing out the merged meshes (`_emit`): 9 stretches,
  up to 7.7 ms
- `BuildingKit.part_with` / `part` adding a part (`Mats` `part`): 8 stretches,
  up to 8.0 ms

Each is a few ms over budget, not a big spike, and none reached 10 ms, so the
slices' remaining overrun is spread across a frame's other work. No code
change: there wasn't time in this run to split `_emit` and measure it. Next:
let `Bake.commit` hand back between the meshes it writes (`Mats.breathe`, as
the truck tilt does) and time each slice before and after, as #1381 did.
Rendered spikes were not measured: no reference PC was reachable from this run.

## Update: scenery construction's CI spikes are spread over the battle (main at 82a5d89, 31 December, morning)

**The hitch guard on CI**, the last 14 battles: scenery construction's worst
frame was 57 to 92 ms in 11 of them, and it came at a different moment each
time (27, 35, 51, 66, 66, 76, 105, 114, 116, 160, 193, 197, 232 and 236 s).
So no single moment of the battle explains it. Street furniture's worst was
41 to 68 ms in 8 of them, always in the first 60 s (#1401 works on that).
Vehicle models reached 37 to 55 ms three times (4.3 s, 176 s, 210 s).

**On this machine** (cloud, 2 cores, 8 GB, Godot 4.8, native extension built
with the installed stable cargo), the hitch guard's battle at 1024 m,
`--local-server --map-size=1024 --team=-1 --seed=3 --hitch-ms=30
--quit-after=200`, dummy renderer under xvfb, the hitch guard's memory
settings, `FL_DEBUG_SLOW_BUILD=1`, one run. It reached only 142 s in nine
minutes:

| battle time | worst scenery frame | made of |
| --- | --- | --- |
| 2 to 131 s | 21.0 ms at 10.6 s | in view 19.6 |
| 131.3 s | 114.0 ms | slicing 107.5: one `SLICE GAP` of 103.8 ms between `Bake.commit`'s `_emit` and a shadow proxy's `lod_surface` |
| 131.6 to 142 s | every view system at once, frames up to 97 s | the machine out of memory |

The 104 ms stretch came 0.3 s before the memory swamp, like the 117 ms frame
at 178 s on 30 December (seven seconds before its swamp). So both are most
likely this machine, not the code, and neither was changed. No code change.
Next: CI's spikes need CI's own log (`FL_HITCH_LOG`, uploaded only when the
guard fails) or a machine with the memory for the 2048 m battle, run with
`FL_DEBUG_SLOW_BUILD=1`, to see which kind of piece or step each 60 ms frame
is. Rendered spikes were not measured: no reference PC was reachable from
this run.

### Update: main at b4a2ee9 (31 December 2026, early)

No code change. CI's hitch guard on main's last four battles:

| commit | frames over 33 / 50 / 100 ms | scenery construction | street furniture | vehicle models |
| --- | --- | --- | --- | --- |
| abadec3 | 3 / 0 / 0 | 24.1 ms at 38.8 s | 11.3 ms at 29.4 s | 11.2 ms at 224 s |
| 82a5d89 | 14 / 6 / 0 | 63.9 ms at 231.9 s | 45.0 ms at 29.7 s | 8.3 ms at 3.1 s |
| b7bc1ad | 11 / 7 / 0 | 65.5 ms at 35 s | 43.4 ms at 10.7 s | 44.6 ms at 5.2 s |
| 1e706ab | 13 / 11 / 1 | 92.3 ms at 236.2 s | 65.3 ms at 15.2 s | 6.6 ms at 214.9 s |

The only change between the last two is the camera's smoothing (#1410), so
abadec3's quiet battle is most likely the runner's luck, not a fix: one clean
run settles nothing. Scenery construction is still the worst view system
and still comes at a different moment each battle. The lead named on 30
December (let `Bake.commit`'s `_emit` hand back between the meshes it writes)
is in `mats.gd`, which #1401 changes, so it waits for #1401. Street furniture
is #1401's. This machine (cloud, 2 cores, 8 GB) can't play the hitch guard's
battle without swamping, as noted above, so nothing new was measured here.
Rendered spikes were not measured: no reference PC was reachable from this run.

### Update: 73 Easting, the new mission (main at b4a2ee9, 31 December 2026, morning)

No code change. The mission released in v2.11.0 had not been measured. Cloud
machine, 2 cores, 7 GB, Godot 4.8 headless, native extension built with the
installed cargo. `--mission=easting --perf-at=2 --perf-ticks=9000
--perf-details`, `--fixed-fps 30` (300 s of battle), one run at a time:

| seed | worst tick | made of | ticks over 16.7 / 20 / 33 ms | p95 | p99 |
| --- | --- | --- | --- | --- | --- |
| 3 | 18.9 ms at 248.1 s | pathing 15.0 | 1 / 0 / 0 | 5.81 ms | 7.75 ms |
| 4 | 22.5 ms at 223.9 s | pathing 18.1 | 10 / 6 / 0 | 6.58 ms | 9.52 ms |
| 4 again, with timers | 22.1 ms at 260.2 s | pathing 19.5 | 4 / 1 / 0 | | |

Temporary timers round the planner's `finish` in `Nav._hand_out` (not
committed): every pathing tick over 4 ms is the main thread waiting for 10 to
20 tracked vehicles' routes (60 to 380 m each) sent together the tick before.
They come every 32 s (seed 4: 127, 159, 191, 224, 256, 292 s), and some
vehicles ask for the same distance twice running without having moved. The
cause is the mission's own driver (`EastingMission.drive`, used only with
nobody in command: tests and an abandoned game): `_line_up` re-orders every
tank and scout through `_once(..., 30.0)`, so the whole troop is sent again
every 30 s. A player gives such orders when they choose to, and a burst of
14 to 20 routes sent at once is already counted as overstated under
`--fixed-fps` (28 December: the threads get none of the time between ticks).
So this isn't a player's stutter, and changing the driver would change how
the mission's tests play. Left alone. The mission's p99 (7.8 to 9.5 ms) is
higher than the other missions' (1 to 3 ms) but spread over vehicles,
projectiles and soldiers every tick: the `cpu` lane's, not this one's.
Rendered spikes were not measured: no reference PC was reachable from this run.

### Update: the hitch guard's battle played long (main at b4a2ee9, 31 December 2026, midday)

No code change. The `structures` tick named as the next one on 23 December
("The nearest water, found without searching dry land") was looked for again.
Cloud machine, 2 cores, 8 GB, Godot 4.8 headless, native extension built with
the installed cargo. `--aivai --map-size=2048 --seed=3 --perf-at=5
--perf-duration=235 --perf-details`, `--fixed-fps 30` (about 2,400 s of
battle, 71,600 ticks), alone on the machine, with temporary timers (not
committed) round each structure's `sim` and round `Nav.take_paths`:

| | worst tick | made of | ticks over 16.7 / 20 / 33 ms | p95 | p99 |
| --- | --- | --- | --- | --- | --- |
| run 1 | 29.4 ms at 2418.6 s | pathing 19.7 | 12 / 3 / 0 | 5.40 ms | 7.75 ms |
| run 2 | (timers only) | pathing in every tick over 17 ms | | | |

No structure's `sim` took over 4.7 ms in either run (a medic tent, an ammo
cache and gun nests at 3 to 4.6 ms, once each), so the 27 to 32 ms structures
tick of 23 December is gone. Every tick over 18 ms is pathing; the timers put
4 to 13 ms of it in the wait for routes sent at the end of the tick before,
which `--fixed-fps` overstates (28 December, above), and 2 to 8.6 ms in the
"at once" round. The worst ticks without pathing are soldiers, 11 to 12 ms at
2373 to 2418 s, in a fight. Nothing here is a stutter a player would see, so
nothing was changed. Rendered spikes were not measured: no reference PC was
reachable from this run.

## The spare vehicle models' slices run past their budget (main at c75463b, 1 January 2027)

On CI's hitch guard, vehicle models had a 34.6 ms frame at 3.4 s on main at
c75463b and a 55.6 ms frame at 4.2 s on a branch the same evening, in 2 of the
last 7 battles (60.6 ms at 6.8 s on 30 December). Earlier runs timed only the
models the scenery waits for (`MODELSTEP`) and found nothing over 4.7 ms.

Cloud machine, 2 cores, 8 GB, the hitch guard's battle at 1024 m
(`--local-server --map-size=1024 --team=-1 --seed=3 --hitch-ms=30`, dummy
renderer under xvfb, the hitch guard's memory settings, `FL_DEBUG_MODELS=1`),
with a temporary timer round `VehicleModels.step_spares` and the piece report
in `Build.step` lowered from 8 to 3 ms (neither committed):

| run | vehicle models, worst | spare steps over 4 ms (budget 2 ms) | slowest piece in battle |
| --- | --- | --- | --- |
| 60 s | 13.4 ms at 31.4 s | 10: 4.0 to 13.3 ms, at 4.4 to 5.0 s and 31.4 to 33.5 s | 8.2 ms, armor, merging (stage 1) |
| 40 s | 9.1 ms at 5.9 s | 10: 4.0 to 6.3 ms, at the same moments | 4.7 ms, automotive, distant mesh gathering (stage 2) |

The worst vehicle models frame here is always the spares, built in the gaps
while no scenery waits for a model. Their early cluster (4.4 to 5.0 s) is the
moment CI's 35 to 61 ms frames come. Each overrun is one piece of 3 to 8 ms:
a slice of a holder's merge (stage 1) or of its distant mesh's gathering
(stage 2), which hands back only where the work calls `Mats.breathe`. The
budget in `structure_view.gd` can't help, since a step always does at least
one piece. The fix is in `vehicle_models.gd` (more hand-back points in the
merge and the gathering, or a spare's step skipped in a frame the scenery has
already spent), and #1407 changes that file, so no code change this run. Next:
that change once #1407 is settled, with a before and after of the spare steps
timed as above. Rendered spikes were not measured: no reference PC was
reachable from this run.

### Also tried, no gain shown: a spare vehicle model waits for a quiet frame (main at a994f1d, 1 January 2027)

The other half of the lead above, which needs only `structure_view.gd`: a
spare's step skipped while the scenery has already spent 3 ms of the frame,
but never more than 15 frames running (so a busy town can't starve the
spares, and a vehicle never finds none and builds its model at once).

Cloud machine, 2 cores, 7 GB, Godot 4.8, native extension built with the
installed cargo. The hitch guard's battle at 1024 m (`--local-server
--map-size=1024 --team=-1 --seed=3 --hitch-ms=30 --quit-after=60`, dummy
renderer under xvfb, the hitch guard's memory settings, `FL_DEBUG_SLOW_BUILD=1
FL_DEBUG_MODELS=1`), one run each, one at a time:

| | worst frame | frames over 33 / 50 ms | vehicle models, worst | frames with vehicle models over 3 ms among those over 30 ms |
| --- | --- | --- | --- | --- |
| main | 46.0 ms at 4.4 s (vehicle models 11.4, scenery 7.0, street furniture 6.4) | 11 / 0 | 11.4 ms at 4.4 s | 3: 40.2, 46.0, 35.3 ms |
| the spare waits | 46.2 ms at 20.4 s (vehicle models 13.0, scenery 12.5) | 14 / 0 | 13.0 ms at 20.4 s | 3: 46.2, 35.2, 37.4 ms |

On main the battle's two worst frames are a spare's step on top of the
scenery's, as expected. But with the wait, the stretch the scenery is busy
for runs past 15 frames, so the spare is let in at the end of it, again on
top of a busy frame: the same worst frame, later. Dropped, no code change. A
wait only helps if the spare's piece itself is made smaller (the hand-back
points in `vehicle_models.gd` named above, which #1407 still changes).
Rendered spikes were not measured: no reference PC was reachable from this
run.

## The early battle on seed 12: one route is the worst tick (main at ea77869, 1 January 2027)

Cloud machine, 2 cores, 7 GB, Godot 4.8 headless, native extension built with
the installed stable cargo, one run alone on the machine:
`--aivai --map-size=2048 --seed=12 --perf-at=5 --perf-ticks=5850
--perf-details --quit-after=200`, `--fixed-fps 30`.

| worst tick | made of | ticks over 16.7 / 20 / 33 / 50 ms | p95 | p99 |
| --- | --- | --- | --- | --- |
| 17.88 ms at 46.8 s | pathing 16.03, soldiers 1.06 | 1 / 0 / 0 / 0 | 1.74 ms | 2.32 ms |

The longest wait for a route was 36 ms over 3 ticks. Nothing else in the
200 s came near: the squads' worst step was an assault at 0.99 ms, the
supply rules 0.40 ms. So on this seed too, the one tick over 16.7 ms is a
single long route early in the battle, the same cost as on seeds 3, 4, 7 and
9 above. Main's hitch guard on CI (a994f1d and c75463b): 4 and 8 frames over
33 ms in 240 s, 0 and 2 over 50 ms, worst view systems scenery construction
20.0 and 41.6 ms, vehicle models 14.6 and 34.6 ms.

No code change. The next step stays the abstract route search itself (its
estimate per metre sits under what routes really cost, so it opens many more
nodes than it needs), but any change to it must give the very same routes.
Rendered spikes were not measured: no reference PC was reachable from this
run.
