## What changed

Raw films and test stills piled up on the Mac until the disk had 6 GB left and measurements had to stop. The launcher now tidies up after itself.

- `tools/launch.py` writes down every film and still a rendered run leaves. `tools/takes.py` clears films a day after they were made and stills after three days.
- They go sooner, oldest first, if they pass 3 GB together or the disk has under 10 GB free. Nothing goes in its first two hours.
- It only removes a file it wrote down itself and that nobody has changed since. Files git tracks or would track, and the Desktop, Documents, Downloads, Movies and Pictures folders, are left alone (a checkout's own build folder inside them is cleared).
- `--keep` on a run, or `python tools/takes.py keep PATH`, keeps something for good. `python tools/takes.py` lists what is there and when it goes.

Nothing in the game changes, so there is no clip to show.

## How I tested it

- [x] Six new checks in `tools/test_takes.py`, now part of CI: old films before old stills, several shots and film frames, changed files, too many at once, the repository's and the user's own files, and files kept for good
- [x] `tools/test_launch.py`
- [ ] First real run on the Mac after merging

## Presentation

- [x] Not needed: a tool for working on the game
