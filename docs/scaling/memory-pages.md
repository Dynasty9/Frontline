# Large memory pages, and a tuned engine build

What a big battle's tick waits for is memory: a native call that costs 0.03 us in a tight loop costs 0.8 us in a battle
([soldiers.md](soldiers.md)). Two ways round it that change no script were tried on 30 December 2026, on a 4-core cloud
machine with the exported game (Godot 4.8's own release template), `--scenario=stress --stress-mode=combat
--map-size=2048 --stress-generated --scenery=0 --seed=3 --units=900 --vehicles=40 --perf-at=10 --perf-ticks=600`.
Mean tick, ms, three runs of each:

| | runs | against the shipped game |
| --- | --- | --- |
| The shipped game | 17.55, 17.15, 17.87 | |
| Memory in large pages | 16.11, 15.49, 17.37 | 8 % less (the medians) |
| An engine tuned on recorded battles | 16.70, 16.39, 17.15 | 5 % less |
| Both | 15.62, 14.76, 16.48 | 11 % less |

**Large pages are on**, for the copies of the game that run a battle on Linux (`LocalServer.launch_sim`, by
`GLIBC_TUNABLES=glibc.malloc.hugetlb=1`): the host's memory peaked at 1,581 MB against 1,550 MB with 480 men.
A dedicated server started by hand can set the same variable. Windows gives large pages only to accounts granted
the right to lock memory, and Apple's processors use larger pages already, so neither gets this.

**The tuned engine isn't used.** It was Godot 4.8 compiled by clang from profiles of three other battles
(`-fprofile-use`, thin LTO). It plays the same battles, but 5 % isn't worth building and testing an engine of our own for
every platform.

The editor's Godot, which every benchmark here runs, is slower than what players get: about 20 ms where the exported
game took 17.5.
