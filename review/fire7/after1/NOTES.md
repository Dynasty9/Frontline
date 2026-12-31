# The new flames up close

Filmed at 75c915d, Cinematic, on an M4 Pro, with no script or shader errors. `details.jpg` has before on the left and after on the right. Each `_strip` is six frames 0.1 s apart.

The befores of the grass, hedge, crate and first roof views are from 48a9e14. Those of the wreck, pickup, trees, later roof and window are from cc1088d, the main commit that 75c915d sits on. Flames are laid out afresh on each run, so compare the look, not lick by lick.

| View | Better | Still wrong next to real fire |
| --- | --- | --- |
| Grass front, day | No more little bonfires. Small licks of different sizes run along a glowing edge, and they change from frame to frame. | At eye height it is now sparse: a few small teardrops with long bare stretches. |
| Grass front, dusk | The low burning line joins up. | The smallest licks break into square blocks. |
| Hedge end | No slanted cards and no gaps. | From above it is one thick roll with a rounded end, and it hides the hedge that is burning. Few separate tongues at the top. Speckled with small blocks. |
| Crates | Fire has depth and wraps round the stack. | Too big: from above, a ball of fire hides the lower crate. Flames stick out sideways from the small crate, beyond the wood, while its lid is bare. Marbled swirls. |
| Roof | Flames at the ridge are fuller and less even. | Smoke still starts on bare tiles with a rounded lower end. From above, the ridge flames have straight, cut-off feet. |
| Window, straight on | The room is alight and the window bars still show. | The flame above the bars is made of clear square blocks. The fire in the room is one flat bright picture, nearly white in places, with no room behind it. Soot on the wall is very faint. |
| Window, from the side | Fire comes out of the opening and climbs to the eaves. Nothing pokes through the wall. | It starts at the upper bar with a rounded underside, out in front of the glass, so it does not join the fire inside. The doorway at the right is a flat, evenly bright sheet to its very edge. |
| Tank | Fire covers the deck with no flat cards. | Fine wavy lines like wood grain, one orange throughout, blocks near the edges. The old flames had crisper tongues. |
| Pickup | Fire fills the cab and rises as one column. | From above, a smooth ball with curled stripes. |
| Trees | Less blown out than before. | The worst for swirls: long zigzag streaks like marbled paper. From above, the sides are nearly straight and upright. |

No view shows a pool of burning fuel on open ground: the `pool` views show a pickup with scorched ground round it.

Six frames cover half a second, so they show the flames changing smoothly, but cannot rule out popping over a longer time.

## Likely causes, from reading film_fire.gdshader (not tested)

- **Swirls:** the place looked up in the film is bent by the rolling air (`r2 * 0.25` across, `r1 * 0.12` up), and more so through `p` along the ray. On a big flame that stretches the film into streaks.
- **Blocks:** each group of 2 x 2 pixels shares its result through `DDX`/`DDY`, and the film position is then divided by a depth that is close to nothing at a flame's edge.
- **One orange:** the colour is scaled down to `vec3(1.05, 0.7, 0.42)` everywhere, so little is left between dark orange and yellow.
