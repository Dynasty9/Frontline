A soldier lying half out of the picture was drawn as the plain grey figure meant for men far off. He now keeps his uniform and gear until he is wholly out of view.

Before and after pictures from the game at Cinematic are still to be taken.

## What was wrong

Whether a man near the camera is drawn as himself was decided by one point, his chest. With that point just past the edge of the picture he counted as out of view, though his legs, body or rifle were still in it.

## What changed

He counts as in view until his chest is 2 m past the edge, which is as far as he reaches when lying down and drawn at his largest. The same holds for how often he is posed. The script and the native code decide it alike.

## Checked

- New test in `tests/unit/soldier_view_frame.gd`: a man 1 m past the edge is drawn as himself, one 6 m past it is not. It fails without the change.
- The tests that hold the native and script views together, the soldier drawing tests, typing and clippy pass.
- Frame rate has not been measured. A strip 2 m wide round the picture adds a few men at most.
