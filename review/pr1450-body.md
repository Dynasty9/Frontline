## What changed

On a shared computer, imports and builds could wait behind renders that had joined the line after them: with two builds waiting, a younger render slipped in before the second in 5 of 8 tries.

A render and a build may not run together (50 % and 40 % of the CPU, with 80 % for everything), so they take turns. But only the first job in each line said it was waiting, and only after it had looked. When a build ended, the next one had said nothing yet, and a younger render that looked first took the turn.

Now a job works out from the queue's own files whether an older job of any kind could have the next turn, and waits for it. Two exceptions, so that nobody is held up for nothing:

- an older job whose own slot is taken doesn't count, as its turn hasn't come
- an older job short of memory doesn't count while nothing else is running, as no job here can free that memory

The limits are as they were: 80 % of the CPU in all, one render at a time, the same memory checks. No running job is touched.

Checkouts without this change still work in the same line, and their jobs give way to waiting jobs that have it. Merge main to get it for your own jobs.

## How I tested it

- [x] Three new tests on whose turn it is; two of them failed before the change
- [x] All 12 queue tests pass
- [x] Two builds and a younger render, eight times over: the render overtook in 5 of 8 before, 0 of 8 after, and 0 of 8 with the render running the old copy
- [ ] Multiplayer: not touched, this is a tool for developers

## Presentation

Nothing a player sees, so there is no changelog entry.
