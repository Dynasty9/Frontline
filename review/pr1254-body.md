| Before | After |
| --- | --- |
| ![Before: The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.](https://raw.githubusercontent.com/Dynasty9/Frontline/676aeee90ed921df04a3a23e07290317be14f14e/changelog/unreleased/nuke-torpedo-wakes-and-fords/nuke-before.jpg) | ![After: The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.](https://raw.githubusercontent.com/Dynasty9/Frontline/676aeee90ed921df04a3a23e07290317be14f14e/changelog/unreleased/nuke-torpedo-wakes-and-fords/nuke-after.jpg) |

*The burnt ground ended at a hard black edge and the thin dust was striped with lines; now both fade out softly.*

| Before | After |
| --- | --- |
| ![Before: Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.](https://raw.githubusercontent.com/Dynasty9/Frontline/676aeee90ed921df04a3a23e07290317be14f14e/changelog/unreleased/nuke-torpedo-wakes-and-fords/wake-before.jpg) | ![After: Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.](https://raw.githubusercontent.com/Dynasty9/Frontline/676aeee90ed921df04a3a23e07290317be14f14e/changelog/unreleased/nuke-torpedo-wakes-and-fords/wake-after.jpg) |

*Torpedoes left evenly spaced white dots and a boat's bow wave; now they leave a streak of bubbles.*

| Before | After |
| --- | --- |
| ![Before: the ford was overlapping pale slabs, with loose white shards on the grass.](https://raw.githubusercontent.com/Dynasty9/Frontline/e774c67761d58a1c83d64a1f5a239684f26a3ad0/review/fourteenth/pairs/ford-before.jpg) | ![After: the ford is laid with the same broken rock as the banks.](https://raw.githubusercontent.com/Dynasty9/Frontline/e774c67761d58a1c83d64a1f5a239684f26a3ad0/review/fourteenth/pairs/ford-after.jpg) |

*The stone ford was overlapping pale slabs with loose white shards on the grass; now it is laid with the same broken rock as the banks.*

## What changed

**Nuclear strike, the ground.** Everything within 260 m was painted solid black up to a hard, saw-toothed edge, except a disc at ground zero that stayed green. The burnt ground is now black in the middle and fades out into the grass. Earth thrown up by earlier shells is no longer wiped away.

**Nuclear strike, the cloud.** The stem ended on the ground in a flat disc with a crisp rim. It now thins out into the dust it stands in. The thin dust and the dust ring no longer show stepped lines.

**Torpedoes.** The evenly spaced white dots and the boat's bow wave are gone. A torpedo leaves a narrow band of white water that fades behind it.

**Stone fords.** The paving was tilted cubes laid through one another, and up the bank only their corners showed. It now uses the same broken rock as the river banks, dark where it is wet.

**Rockets and missiles.** Each launch logged a script error and lost the light its motor throws on its smoke and on the ground at night. Both are back.

## What is left

- From far off, a faint curved step still shows in the dust under the cap, and the thinnest dust is slightly grainy.
- The outer part of the ground inside the dust ring stays green.
- By day a few small pale faces catch the light on a stone ford.
- The light of missiles on the ground at night has not been checked in a picture.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no script or shader errors
- [x] New unit tests: the burnt ground fades out with no step and takes in ground zero, a torpedo lays no bow wave, a ford's stones lie level and bedded in the ground, and a missile's motor lights its smoke. The shader budget, typing and stone ford tests pass
- [x] The nuke near and far, torpedoes, a ford at dawn and by day, and missiles by day, all at Cinematic on the MacBook Pro (M4 Pro)
- [ ] Multiplayer: not applicable, no replication change

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Before and after pairs from the same cameras, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
