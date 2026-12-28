| Before | After |
| --- | --- |
| ![Before: A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.](https://raw.githubusercontent.com/Dynasty9/Frontline/b6ddc0c3f03d0c3175c813372dbccdfb83385d0f/changelog/unreleased/no-blue-beside-hits/before.jpg) | ![After: A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.](https://raw.githubusercontent.com/Dynasty9/Frontline/b6ddc0c3f03d0c3175c813372dbccdfb83385d0f/changelog/unreleased/no-blue-beside-hits/after.jpg) |

*A tank hit near the middle of the view: the soot above the flash turned navy blue; now it stays black.*

A bright hit near the middle of the view tinted the dark smoke and soot beside it navy blue, and what lay on its other side red. The lens glow there now keeps the colour of the flash.

## What was wrong

Each lens ghost was split into red, green and blue by the same distance everywhere in the picture. Near the middle all five ghosts of a flash lie on top of each other, so their blue parts added up on one side and their red parts on the other. On light paint that hardly shows, on dark soot it turned plainly blue.

## What changed

The split grows with the distance from the middle of the lens and is nothing at its centre, as in real glass. Ghosts further out look as before.

## Checked

- A flash drawn through the game's own lens pass at the place and strength of the hit that showed it. Just above the flash the colour was (126, 143, 103) before, a teal wedge, and is (166, 144, 104) now, the warm colour of the flash.
- The cinematic lighting test passes. There is no new automated test, as the tests run without a graphics card.
- Filmed on the Mac: the soot beside the hit is navy blue before and black after, at the same moment of the same battle.
