+++
title = "Programs can command a side through a bot API"
summary = "A battle started with --bot-api opens a local socket where a program of your own can see its side's battle and give orders, as a commander would, while the battle runs at its normal pace."
kind = "new"
+++

- Start a battle with `--aivai --bot-api=0 --bot-sides=0` and a program on the same computer can command the Coalition: it sees what that side sees, through the fog of war, and gives the orders a commander gives.
- Nothing waits for the program. The battle runs at its own pace, so a program that is slow to decide loses that time, just as a player does.
- Orders come at a commander's pace: a burst of 40, then 10 a second.
- The weekly AI benchmark plays its entries through it. docs/AI_BENCHMARK.md has the details.
- Every battle a program plays can be kept as its orders (`--record-orders=FILE`): a few KB, from which the game plays the whole battle again exactly. Open one from **Replays** in the menu to watch it.
