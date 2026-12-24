| Before | After |
| --- | --- |
| ![Before: The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.](https://raw.githubusercontent.com/Dynasty9/Frontline/373bb1ed389b698421b37aad02fb6dbacaac6645/changelog/unreleased/no-straight-edges-in-snow-and-sky/crossroads-before.jpg) | ![After: The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.](https://raw.githubusercontent.com/Dynasty9/Frontline/373bb1ed389b698421b37aad02fb6dbacaac6645/changelog/unreleased/no-straight-edges-in-snow-and-sky/crossroads-after.jpg) |

*The pale square in the middle of the crossroads is gone, and the wheel tracks run on across it.*

| Before | After |
| --- | --- |
| ![Before: The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.](https://raw.githubusercontent.com/Dynasty9/Frontline/373bb1ed389b698421b37aad02fb6dbacaac6645/changelog/unreleased/no-straight-edges-in-snow-and-sky/clouds-before.jpg) | ![After: The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.](https://raw.githubusercontent.com/Dynasty9/Frontline/373bb1ed389b698421b37aad02fb6dbacaac6645/changelog/unreleased/no-straight-edges-in-snow-and-sky/clouds-after.jpg) |

*The big cloud left of centre ended in a straight wall and now ends in a rounded, lumpy edge.*

## What changed

**Snowy crossroads.** Crossroads, their corners, zebra crossings and parking bay lines are separate pieces laid over the streets, and in snow they were shaded as plain ground: a flat pale square with cloud-like blotches. Each piece now carries its place on the street, so it is ploughed like the road round it: a grey film, dark wheel tracks that run on across the middle, and white banks at the kerb that curve round the corners. T-junctions keep a bank along their closed side. In the town in the pictures, the streets, crossings and corners now meet without a step.

**Clouds.** Where flat sheet cloud gives way to heaped cloud there is a clear lane. It was laid so narrowly that the heaped side stopped at a tall straight wall. The lane now follows the cloud pattern itself, so clouds thin out and end in rounded edges. There is more open blue in a fair sky than before. Rain skies are left closed.

## What is left

- Some clouds still have a steep, near-straight side: top right in the pair above, just under the corner.
- The big snow drift on the left pavement still has a torn-looking edge.

Both were there before.

## How I tested it

- [x] Every script compiles (`godot --headless --path . --import` shows no `SCRIPT ERROR`), and the Mac renders log no shader errors
- [x] New unit tests in `tests/unit/street_marks.gd`: the crossroads marks read back as the arms and widths they were made from, the pieces keep their shape, and the marks survive the merge into one mesh
- [x] AI battle in a snowy town, shelling seen on foot, and a rain sky, all at Cinematic on the MacBook Pro (M4 Pro), one still of each
- [x] Dry crossroads in a battle at Cinematic on the MacBook Pro: they look like the road round them
- [ ] Multiplayer: not applicable, no replication change

The camera stands a little differently from run to run, so the pairs don't line up exactly. Stills can't show flicker over time.

## Presentation

- [x] Changelog overview is understandable without opening the details
- [x] Two before and after pairs, one for each fix, rendered on a real GPU (M4 Pro, Forward+, Cinematic)
- [x] Presentation inventory and changelog validation pass
