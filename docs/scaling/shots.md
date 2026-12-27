# What a shot costs the simulation

A 4-core cloud machine, headless, `--fixed-fps 30`: the stress battle of 480 men
and 20 vehicles on 2 km (`--stress-generated --stress-mode=combat --seed=3`),
`Combat.fire_bullet` timed in place over 18,000 shots in its first 60 s.

## 25 December 2026: where it goes

A shot costs about 80 µs (the script profiler, which slows what it watches, had
said 130), and there are some ten a tick: 0.8 ms of a tick of about 14.

| part | µs a shot |
| --- | --- |
| telling the enemy squads near who fired (`Squad.report`) | 29 |
| what it met: walls, hulls, damage | 16 |
| the ray | 11 |
| the men it cracks past (`_suppress`) | 7 |
| finding the squads near | 7 |
| counting it (`BattleStats.shot`) | 4 |
| the rest | 6 |

A man who fires is given away once every 1.5 s, to 24 squads each time in this
battle, at 5 µs a squad.

Not worth doing: moving the shot into native code. All but the ray and two
searches, native already, is calls between scripts, each under a twentieth of a
millisecond a tick. Telling fewer squads, or less often, would save more, but it
changes how battles play.
