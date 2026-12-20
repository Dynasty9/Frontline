+++
title = "Shorter pauses during large firefights"
summary = "The host spends less time checking who can see whom, helping battles keep pace as hundreds of soldiers exchange fire."
kind = "improved"
+++

In a 500-soldier firefight on a generated map, the median simulation tick fell from 26.8 to 23.3 milliseconds. The 95th percentile fell from 52.2 to 38.4 milliseconds. Heavy fighting can still push the host past its 33.3 millisecond budget.

We measured the same 900 ticks after three simulated seconds on a Linux host running Godot 4.7 headless with the native extension and seed 3. Both runs ended with 489 soldiers alive and matching combat event counts.
