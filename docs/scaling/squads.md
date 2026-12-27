# Squads

What `Squad.tick` and the calls into it cost, and what has been tried. Each
squad thinks twice a second, some five squads a tick with 480 men.

## Less said twice (25 December 2026)

600 ticks of the hills battle (480 men, 20 vehicles, seed 3, `--fixed-fps 30`),
total ms, middle of three runs on main and of two on this:

| | main | this |
| --- | --- | --- |
| squads, all of it | 476 | 400 |
| decisions (the behaviour tree) | 157 | 121 |
| upkeep and morale | 176 | 135 |
| shots telling squads of their firer | 41 | 37 |

`tools/perf_ab.py`, 6 rounds of 20 s: squads 0.76 to 0.71 ms a tick, cheaper in 6
of 6; the whole tick no different beyond the noise. The goal was 0.6.

- **The tree's thirteen questions** were each a sequence of a question and a
  deed, so a "no" took five calls. `BT.when` is both in one: two.
- **Contacts are read from the flat copy** in `_enemies_near` and `can_resume`,
  not from each contact's dictionary.
- **A man reported again** has his place and time put into the entry he has,
  where a new one was made. `Squad.report_to` tells several squads in one call.
- **Tanks near a squad** are looked for among the armour alone, listed once a
  tick, and before asking whether any man has a rocket.
- **The friends near a squad** go by each squad's last centre if it is under a
  second old. Every squad's was worked out again each tick: 0.1 ms.

All but the last leave a battle the same to the bit (two AI battles of 300 s and
a stress battle, by their snapshot sums). The last can put a friend a few steps
in or out of the 45 m that counts for morale.

### What's left

- orders carried out: moving on after a contact, with the search for each man's
  place (`formation`), some 0.1 ms a tick
- the shots' reports: a call a squad, 24 squads a time
- engineers looking for work about them, 0.05
- `_forget_stale_contacts`, 0.03
