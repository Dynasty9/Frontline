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

## Stage 2: a man standing his ground, in one visit (25 December 2026)

The world no longer calls into script for each man in turn. `SoldierBody.run_men`
goes down the list, runs each man's tick itself where it can, and comes back only
for a man who needs his script (`World._men_in_turn`). The men keep their order, so
none sees a later man's new state.

A man at a halt on a war footing goes on doing the same, tick after tick, until
something happens. At the end of a full tick his script says so (`may_stand`), with
what his row hasn't got: where the ground is, the sector he watches, whether others
stand too close. From then on `stand` runs his tick: his clocks, settling onto the
ground, turning to his cover or sector, his posture, room to lie down (the physics
asked from there), his reload, his spell ducked behind a barrier or keeping watch over it,
and what he's doing. Anything it can't answer goes back to the script: at the top,
with nothing changed, or from his weapon on (`Soldier.sim_from_weapon`) when his gun is
ready and there may be something to fire at. A field another man or an order may change between
his ticks (his stance, cover, `base_y`, a chat) takes `standing` back in its setter.
`fire_t`, `reload_t` and `peek_t` now live in his row.

In the battle above about 270 of the 480 men a tick no longer reach the script. The
pass itself costs 0.4 ms a tick for all of them. Four paired runs against main,
soldiers' ms a tick, median: 8.22 to 6.93 (stage 1's share included); the whole tick 11.0 to 9.7.

What is left, ms a tick: men due a look round and a decision 4 (45 of them at 85 us),
men on the move 1.4, halted men the script still runs 1.2, the dead 0.2, labels 0.25.

All nine battles are identical to main. Test: `native_carry.gd` runs 1,500 men twelve ticks each way,
with orders, fire, reloads and shoves coming between the ticks.

## Stage 3: men on the move, and men with a target (25 December 2026)

`march` runs the ticks of a man on his way somewhere, on the card `Soldier._march_on`
leaves: his clocks, his step (`walk`, now called from there), settling, his posture and
what he's doing. He goes back to the script for a door in his square, a vault, a slide,
the end of his route, water, or when his weapon is up at a walk with something to fire at.
Men on their way to cover stay with the script. Where he is on his route, whether another
is coming, his ground height and his speed now live in his row.

A man with a target used to go back to the script for one question: is it still one? His
row now holds his target's row (`set_mark`), so `stand` answers that itself. It
holds how long he's known to have no line of sight to it too (`no_los_till`), so a loaded man
who can't see his target isn't asked again until his next look, and it follows a man up over
his barrier until his spell there ends.

A look round used to cost a man his card until his next fight tick, up to six ticks
later. When that tick doesn't fight, `_before_fight` now writes him a new card at once.

Four paired runs against main, soldiers' ms a tick, median: 8.38 to 6.43; the whole
tick 11.2 to 9.2. Halted men still in script went from about 45 a tick to 20. What is left: a look
round and a decision 3.6 to 4.4, halted men 0.6, the men firing 0.5, moving men 0.35, the native pass
0.5, the dead 0.3, labels 0.27.

All nine battles are identical to main. Test: `native_carry.gd` runs 1,500 halted men and 1,500 on the
move twelve ticks each way, with a target that comes in and out of view or falls, looks round, changed orders
and paces, and halts between the ticks.

## Where he keeps watch (26 December 2026)

A man at a halt picks the way he watches at every look round (`_sector_dir`: towards the
threats his squad knows of, spread by where he stands in it). `SoldierBody.sector` works it out
in one call. The script still asks the squad for the threats. Four paired runs against main
before stage 3: 8.24 to 6.40, so 0.03 or so more than stage 3 alone, within what the runs can tell apart.

## Stage 4: the look round, and the dead (26 December 2026)

What a look round and a decision cost, us each, about 50 men a tick: the search for enemies 22 (physics
rays, already native), getting ready for it 5, what follows it 4.5, room to the next man 2.4,
a dozen checks for things to react to or use (grenades, shells, drones, a man at arm's reach, ammunition,
a house to clear, his special weapons) 17, his cover 3 (110 for the two a tick who look for new cover), where he
watches 8.

- `Soldier.nothing_on` answers that dozen in one go, for two looks in three, by their clocks and counts.
  A shot is nearly always in flight somewhere, so it asks for grenades near him, not for any round at all.
- `_sector_dir_work` hands his body the squad's briefing while it holds, without asking the squad.
- A dead man who has settled where he lies runs no script (`Man::lies`) till something moves him, the
  ground changes, or his body is due to go. 27 calls a tick become 7.

- A halted man whose script had to start his tick (a look round, or no card) has the rest of it, from his
  fight tick on, run by his body (`Soldier._fight_in_body`, `SoldierBody.fight_here`). Half of them end there.
  A man backing off to lie down is left out: he doesn't settle, so asking his ground height early
  would move the clock it is refreshed by.

The first three, three paired runs against main after stage 2, soldiers' ms a tick, median, stage 3 included: 6.94 to
6.21. With the last, three single pairs: 6.92 to 5.86; the whole tick 10.3 to 9.2. All nine battles are identical. Tests: the last two in `native_carry.gd`.

## Stage 5: labels, and stepping aside (27 December 2026)

- What players are shown a man is doing is worked out in his row every quarter of a second (`Man::plain_label`),
  and his script is called only when it has changed or something out of the ordinary goes on: 60 calls a tick saved, 0.2 ms.
- A man with others too close steps aside in script, and his body runs the rest of that tick too.

Three paired runs against main with stage 4, soldiers' ms a tick, median: 5.57 to 5.48 (squads, untouched, ran 4 % slower in
these runs than in main's, so about 5 % is nearer). All nine battles are identical.

What is left, ms a tick: sight rays 1.05 (a man looks at up to seven men a look, already native), the rest of a look round
and a decision about 2, men firing 0.5, halted men with nothing of the above 0.4, moving men 0.3, the native pass 0.4.
Each remaining step costs little by itself, so more stages of this kind would gain a few per cent each.

### What is left with 900 men

The generated hills battle with 900 men and 40 vehicles, seed 3, one run with timers added by hand (they add a
little themselves). ms a tick, averaged over two stretches of 300 ticks once the fight is on, 11.2 in all:

| Men, by what brought them back to script | Men a tick | ms a tick |
| --- | ---: | ---: |
| Halted, with a look round or a decision due | 86 | 6.5 |
| Working a weapon (firing, loading, aiming) | 73 | 1.4 |
| Halted, anything else | 50 | 1.2 |
| On the move, with a look round or a decision due | 11 | 0.8 |
| Everyone's native pass | all | 0.7 |
| On the move, anything else | 11 | 0.3 |
| The dead, labels and the rest | 36 | 0.3 |

Inside the 7.3 of the men with a look round or a decision due:

| Step | ms a tick |
| --- | ---: |
| Searching for enemies: sight rays and the search round them, native | 2.2 |
| Things to react to or use: grenades, shells, a man at arm's reach, ammunition, houses, special weapons | 0.95 |
| Getting ready for the search, and what follows it | 0.75 |
| Which way he watches | 0.65 |
| Looking for new cover (about 4 men a tick, 80 us each) | 0.35 |
| Whether to keep his cover | 0.25 |
| Room to the next man | 0.25 |
| Not split further: his fight tick after the decision, the call itself, the timers | about 1.9 |

The search is the largest single piece, and it can't shrink while every man looks for himself and battles must replay
identically. Fewer looks or shared ones would change how fights play. The other steps are worth a few per cent each.
