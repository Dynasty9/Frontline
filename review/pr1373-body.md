| Before | After |
| --- | --- |
| ![Before: On foot, turning beside your squad: the men next to you were plain grey figures; now they are in helmet and uniform.](https://raw.githubusercontent.com/Dynasty9/Frontline/b34f7866845665797d5466099e2cbb57f6d974a0/changelog/unreleased/no-grey-men-at-the-edge/before.jpg) | ![After: On foot, turning beside your squad: the men next to you were plain grey figures; now they are in helmet and uniform.](https://raw.githubusercontent.com/Dynasty9/Frontline/b34f7866845665797d5466099e2cbb57f6d974a0/changelog/unreleased/no-grey-men-at-the-edge/after.jpg) |

*On foot, turning beside your squad: the men next to you were plain grey figures; now they are in helmet and uniform.*

A soldier lying half out of the picture was drawn as the plain grey figure meant for men far off. He now keeps his uniform and gear until he is wholly out of view.

## What was wrong

Whether a man near the camera is drawn as himself was decided by one point, his chest. With that point just past the edge of the picture he counted as out of view, though his legs, body or rifle were still in it.

## What changed

He counts as in view until his chest is 2 m past the edge, which is as far as he reaches when lying down and drawn at his largest. The same holds for how often he is posed. The script and the native code decide it alike.

## Checked

- New test in `tests/unit/soldier_view_frame.gd`: a man 1 m past the edge is drawn as himself, one 6 m past it is not. It fails without the change.
- The tests that hold the native and script views together, the soldier drawing tests, typing and clippy pass.
- Frame rate has not been measured. A strip 2 m wide round the picture adds a few men at most.
