# The soldiers' tick in native code

The log of moving each soldier's whole tick to Rust, a stage at a time, each
one leaving every battle as it was. Earlier pieces (upkeep, the walking step,
the look round, room to lie down) are in [SCALING_PROGRESS.md](../SCALING_PROGRESS.md).

How each stage is checked: `python3 tools/same_battle.py --base origin/main`
plays nine seeded battles on both builds and compares the game's own
fingerprints of them, and a unit test puts a few thousand men in every state a
fight leaves them in through the script's way and the native way.

## Where a man's tick goes (25 December 2026)

480 + 20 on 2 km hills in combat, seed 3, a 4-core cloud machine, a temporary
timer between the steps (its own cost, some 0.05 to 0.1 us, is in every row).
Soldiers cost about 8 ms a tick there.

| Step | us each | a tick | ms a tick |
| --- | --- | --- | --- |
| The look round, in `_think` | 27.8 | 51 | 1.41 |
| The brain (`SoldierBrain.think`), in `_think` | 32.7 | 51 | 1.66 |
| Making room (`_compute_sep`), in `_think` | 2.3 | 51 | 0.12 |
| Firing a round (`_shoot`) | 82 | 8 | 0.65 |
| The walking step | 5.5 | 72 | 0.40 |
| At a halt: stepping aside, settling on the ground, facing | 2.5 | 312 | 0.77 |
| Carrying himself, the native answer and acting on it | 1.3 | 257 | 0.33 |
| The same for men it leaves to the script | 5.0 | 56 | 0.28 |
| From the top of `sim` to `_alive`, water, and the clocks | 3.2 | 336-375 | 1.11 |
| The end of the tick (`_posture_sanity`) | 1.2 | 351 | 0.43 |

A native call with a dozen plain arguments costs 0.03 to 0.05 us in a tight loop,
and 0.8 in a battle, where each man's row and object have to be fetched
from memory first. Reading a field of `SoldierBody` as a property costs 0.06
and writing one 0.10, against 0.02 for calling its getter: hot code calls the
getter (`body.get_suppression()`).

So moving one step at a time gains little: what a step's sums cost in script is
about what it costs to visit the man again. The gain comes when a man at a halt
is visited once.

## Stage 1: how he carries himself, and what he's doing (25 December 2026)

`SoldierBody.carry` picks a man's posture and whether he could fire from it,
for a man on no stance order and not fighting over or round a barrier (five in
six of those who ask). The script still does it for the rest, and
whenever the answer needs the script: water underfoot, a new look for room to
lie down. What he's doing (`_choose_act_work`) is worked out in the call that
already ends his tick (`SoldierBody.own`), for all but men who may be crawling,
blown, or at their ease.

Seven paired runs of the battle above, soldiers' ms a tick, median: 8.32 on main, 8.15
here, but the machine's speed drifted by up to half between runs. Against squads and
vehicles in the same run, which this doesn't touch: 4.10 on main, 4.02 here. About 2 %,
at the edge of what the runs resolve. It is there for the stages after it.

All nine battles are identical to main. Test: `native_carry.gd` (20,000 men run once, 3,000
in the suite). Run the script's way with `FL_GD_CARRY=1`.
