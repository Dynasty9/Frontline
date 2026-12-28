# Building buildings from shared components

Buildings are put together the way the vehicles are (see [vehicle-components.md](vehicle-components.md)): each
builder owns its footprint, silhouette, collision parts and layout, and takes its walls, roofs, openings,
fittings and wire from shared components, so an improvement to one window frame reaches every window in town.
The collision and cover a structure gives (`Structure._define_parts`) never depends on these: they are looks only.

| File | Class | What it builds |
| --- | --- | --- |
| `scripts/game/structures/building_kit.gd` | `BuildingKit` | Where parts go and in whose frame; primitives; cached shapes |
| `scripts/game/structures/building_materials.gd` | `BuildingMaterials` | Construction materials: surface, colour, dressings, finish |
| `scripts/game/structures/trim_sheet.gd` | `TrimSheet` | Worn edges from one picture: chipped sills, lintels, slab edges, bolted and welded plate, steel angle |
| `scripts/game/structures/building_walls.gd` | `BuildingWalls` | Faces (plinths, bands, boards, sheeting, joints, quoins), copings, piers |
| `scripts/game/structures/building_openings.gd` | `BuildingOpenings` | Windows, sills, heads, shutters, doorways, door leaves, roller shutters, louvres, ribbon glazing |
| `scripts/game/structures/building_roofs.gd` | `BuildingRoofs` | Gables, hipped roofs (and pyramids), flat roofs with parapets (and their wear), single-pitch roofs, canopies, north lights; `underside` for seating things on a slope, `sawtooth_rise` on north lights |
| `scripts/game/structures/building_fittings.gd` | `BuildingFittings` | Gutters, hoppers, downpipes, chimneys, flues, stacks (brick, and guyed steel), pipe runs, plant, masts, aerials, flagpoles, lamps, drums, crates, pallets |
| `scripts/game/structures/building_fences.gd` | `BuildingFences` | Fence bays in nine styles (picket, post-and-rail, railings, close-board, paling, chain-link, bow-top, military security, mesh panels) and their gates |
| `scripts/game/structures/building_wire.gd` | `BuildingWire` | Catenary spans, cables, guys with anchors, insulators, barbed strands, wall-top wire |
| `scripts/game/structures/building_weathering.gd` | `BuildingWeathering` | Ivy, weeds at the foot of walls, the fallen-in roof on a ruin's floor, roof tarps and holes; stains that fade into a wall (soot, rain streaks, scorch), shell scars, bullet strikes, boarded and sandbagged windows |
| `scripts/game/structures/building_furnishings.gd` | `BuildingFurnishings` | Curtains, blinds, nets, window boxes, door lanterns, TV aerials; inside: linings and skirting, radiators, pictures, mirrors, clocks, shelves, rugs |
| `scripts/game/structures/building_shops.gd` | `BuildingShops` | Shop fronts: fascia boards with lettering, blade signs, striped awnings, and the wares a shop puts out (produce stands, cafe tables, sandwich boards, a hardware shop's stock, paper racks) |
| `scripts/game/structures/building_yards.gd` | `BuildingYards` | What people keep round a house: wheelie bins, a woodpile and chopping block, a garden table and chairs (a parasol over some), a kennel, a bicycle, pots of flowers, a garden shed, a trampoline |

## The kit

A `BuildingKit` writes either **nodes** (`BuildingKit.nodes(parent, rng)`: a `MeshInstance3D` per part, merged
with the rest of the model by `Mats.merge_static`, or kept apart when it must move, like a door leaf on its
hinge) or straight into a **bake** (`BuildingKit.baked(bake, rng, at)`: the scenery a town has thousands of,
whose parts never become nodes). `Structure._kit(rng)` picks the right one for the model being built (the kinds
in `Structure.BAKED` bake), and Decor's chunks pass their own bake and holder transform.

Every component works in the kit's frame. For anything on a face (`kit.on_face(point, outward)` or
`kit.at_point(p, rot)`): x runs along the face and is centred on it, y is up from its foot, z points out of it
and the face is at z = 0. Roofs work in a frame whose origin is the building's middle at the ground, the ridge
along x. `kit.moved(xf)` gives the same output in a sub-frame, so components compose.

Parts always carry one of our procedural surfaces (a `Mats` preset) and a colour tint, so `Structure._skin`
leaves them alone and the merged meshes stay one per surface. Keep the number of surfaces a model uses small:
a model merged on its own makes one mesh (one draw call) per surface and shadow setting. Roofs set
`kit.sink.cast_all` so their few tiny shadowless parts don't cost a draw call each.

**Cost.** Things a town has hundreds of are cached as one mesh per shape with `BuildingKit.shape(key, build)`
(window frames, shutters, door leaves and their ironmongery, louvres, gutters, pallets, north-light bars), so a
window frame is one part, not six boxes. Use `kit.plate()` (a plain box) for trims too thin for a chamfer to show
and `kit.box()` (a bevelled `Res.box`) where an edge catches the light; `BuildingKit.ring()` rather than
`Res.torus` for small rings. Square bars (`kit.bar`) are a quarter of a round rod's vertices: downpipes are
square-section. Matched against the models before this kit (best of several runs, a town's worth of preview
models): house walls build in about the same time with 15% fewer vertices and a quarter fewer meshes; a roof costs
about 0.8 ms and 2,000 vertices more (gutters, downpipes, fascia, barge boards, a proper chimney).

**Batching.** House walls, garden walls, floors and crates are merged into 64 m blocks by `StructureView`, which
refuses surfaces in local space. Everything a wall or opening uses is a world-space surface; the test fixture
checks it. Don't dress batched scenery in `roof_tile`, `roof_concrete`, `fabric`, `canvas_l` or the other
`local_space` presets.

## Materials

`BuildingMaterials.PROFILES` names, for each construction material, its surface, its colour, what its dressings
are made of (`trim`, `sill`, `head`, `base`, `cap`) and its `finish`, which decides how a face is built:

| Material | Surface | Finish on a face | Sills / heads | Coping |
| --- | --- | --- | --- | --- |
| plaster | `plaster` | Darker rendered plinth, band under the eaves | Render bands in the wall's paint | Cast cap with drips |
| brick | `brick` | Engineering-brick base | Concrete sills and lintels | Brick-on-edge over a creasing |
| stone | `stone` | Stone base course, dressed quoins | Stone sills, lintel with a keystone | Saddleback |
| fieldstone | `fieldstone` | Random rubble pointed in mortar | (none) | Stones on edge (`cock_and_hen`) |
| concrete | `concrete` | Cast base | Cast | Cast cap with drips |
| precast | `precast` | Sealed panel joints | Cast | Cast cap |
| timber | `wood_painted` | Lapped weatherboards, corner boards | Painted timber | Timber |
| corrugated | `corrugated` | Sheet laps, base angle, top flashing over a concrete upstand | Steel | Steel |

A material with `trim_sheet` set (brick, so far) has its cast sills, lintels, bands and steps drawn from the trim
sheet instead (below).

Roof coverings: `roof_tile` (round ridge, fascia, barge boards), `roof_sheet` (lapped sheets, ridge capping,
drip edges), `roof_concrete` (flat slabs) and `canvas`.

A house's material follows its colour index (`BuildingMaterials.house`, `HOUSE`): most are rendered and painted,
the red-brown ones bare brick, the grey-brown ones rough stone. Brick and stone houses take the material's own
colour (`house_color`), their roofs' gables follow, and their debris is their colour.

A pitched roof's tint is `BuildingMaterials.roof_color`: three in four are clay or concrete tile (`ROOF_CLAY`,
five weathered shades), the rest slate or grey tile (`ROOF_SLATE`); barns take `BARN_SHEET`. Which one is drawn
from a stream of its own, so the roof's other choices are as they were. None is a new tile's bright orange: the
tile photograph carries the tile-to-tile variation, the tint only the roof's age and make. Stone (the `stone`
surface) is coursed rubble: three course heights in turn, a stone length per course, a shade per stone, in pale
lime mortar. A flat roof's deck is covered in one of `FLAT_DECKS` (`deck_color`:
bitumen felt, mineral felt, bare concrete, old asphalt; its own stream), and its stains and patches are of the
same stuff. A house's colour index says its material (`ci % 6`, `BuildingMaterials.HOUSE`) and
which of that material's three colours it is (`ci / 6`): MapGen draws the second from a stream of its own seeded
from where the house is, so rendered houses come in the nine `RENDERS` and brick and stone in three shades each.

A garden's or a field's stone wall (`low_wall` variant 0) is `fieldstone`: random rubble, pointed in darker
mortar, and finished along the top as a waller finishes one, with field stones set on edge across it
(`BuildingWalls.cock_and_hen`): packed tight, a tall one (the cock) and one or two shorter (hens) in turn, each
leaning a little as the one before it, its shoulders and crown rounded and set off its middle, their feet bedded
in a mortar ridge that shows only in the joints. They're the face's own stone (`fieldstone_cap`: the same
pattern with its joints left off, since each piece is a stone of its own, its shade in its vertex colours), so
the skyline is ragged rather than a lid. A wall's top is one part: one cached mesh per length, width and layout
(six layouts, picked from the wall's generator), about 1,100 vertices for 4 m, the first and last stones flush
with the wall's ends so walls in a line run on unbroken.

## The trim sheet

`TrimSheet` lays parts with strips of one picture (`assets/town/trim_sheet_color.jpg` and `trim_sheet_surface.png`,
the `trim` surface): four of cast concrete (`edge`, `lintel`, `sill`, `arris`), a rained-on top (`cap`) and four of
painted steel (`plate`, `weld`, `angle`, `bar`). A strip runs along the part, scaled to its width, so the rounded
arris, the chips, the bolts and the rust are in the picture and the part is a plain box: `TrimSheet.board` for a box,
`band_mesh` for the edge round a slab. Every strip averages one light grey, so a part takes its colour like any other,
and a side's camouflage goes over it (`Camo.PAINTABLE`). However many strips a building shows, they are one surface.
Two parts of a size start at one of four places along the sheet, by where they stand, so neighbours aren't chipped
alike.

The concrete bunker wears it on its roof slab's edge, the frames of its firing slits, its doorway and its steel doors
(`BuildingPillbox.plating`); brick houses on their sills, lintels, bands and door steps. To add a strip, add it to
`STRIPS` in `tools/bake_trim_sheet.py` (a pixel is a millimetre), run the tool and copy the table it prints into
`TrimSheet.STRIPS`; `tests/unit/trim_sheet.gd` checks they agree.

## Lived-in houses and lamplight

`BuildingFurnishings` dresses a house as somebody's home. At the windows: drapes, a roller blind or nets
(`BuildingOpenings.window` opts `curtains` and `curtain`). The glass is opaque, so they hang just in front of it,
behind the glazing bars, which is how they show through it. Outside: flowers in a box on some sills, a lantern
by about half the front doors, a TV aerial on half the pitched roofs. Inside each wall section, facing into the
room: its paint and skirting (`lining`, cut round the openings), a radiator under each window, and on plain
walls a picture or two, a mirror, a clock or a shelf of books. A rug lies on most floors.

**Nothing in a room may stand where a man does.** `Cover` puts fighting positions half a metre off both faces
of every house wall, and men cross the room's middle. So room things hang flat on the walls (within a hand's
breadth below head height; shelves stand out only above 1.85 m) or lie flat on the floor. The fixture samples
the space a standing man takes along a wall over sixteen seeds of `wall_things`.

**Lamplight.** The `window_lit` surface is glass with `lit` set: it glows warm by `window_glow`, a global shader
value (registered in `project.godot`) that `Atmosphere.lamplight(mood)` sets as the time of day changes: 1 at
night, about half at dusk, a little on a dark day, none in sunshine. Each window's brightness varies with where
it is, so a batch keeps every room's own; the brightest room is only just over the glow threshold, so a window
gleams rather than flares. About a third of house windows have a lamp on (and keep their glass), most barracks
windows and the research post's glazing do, and so do the factory's north lights and the door lanterns. It is an
emissive surface, not a light: it costs nothing per window and casts no light round it. A house's lamps go out
(`Structure.dark`, replicated) when it's a ruin from the start, or once it takes a heavy hit (20 damage or more),
loses a wall, or its roof catches fire or comes down: `Structure.house_dark` finds the floor under the wall or
roof and puts out every wall and the roof standing on it, each drawn again without lit glass (the `house_dark`
counter). Render a building at night with `--building-night` in the studio stage.

## Weathering and ruins

`BuildingWeathering` adds what time and the war leave. Weeds tuft along the foot of about half the house walls
(stopping at doorsteps) and of half the garden walls; ivy climbs about one plain house wall in eight, nearer one
in three on stone houses. A ruined house's floor (mapgen marks it, variant 1, without drawing any random
numbers) carries its fallen roof: soot where it burned, charred rafters lying across the room, broken tiles,
lumps of plaster and brick, glass. Like furnishings these keep out of a man's way: ivy and weeds within a hand's
breadth of the wall and below the eaves, a ruin's debris inside the room and no higher than an ankle; the
fixture checks both over ten seeds. Lived-in and weathering choices each draw from a stream of their own
(seeded from the structure's), so adding either never changes a house's chimney, shutters, panes or doors.

Rain and the war mark the house walls too, each wall drawing from a stream of its own. Under about half the
window sills rain has run down the wall in two streaks; above one window or door in fourteen a fire inside has
licked soot up the face; one wall in five has taken a burst of bullet strikes (flakes of the face knocked off
round dark holes, missing the openings); about one plain wall in fourteen has a shell hit: the render blown off
to the brick behind it, scorched round, spattered with strikes. At the windows, the glass of some lived-in houses
is taped in crosses against the blast, some windows are boarded across (with gaps: a window a man can still see
and shoot through) and some have sandbags laid along the sill. Soot, streaks and scorch are
`BuildingWeathering.stain`: a patch of the wall's own surface 6 mm proud, its vertex colours running from the
stain to exactly the tint the wall's body was drawn in (`Structure._tone`), so it fades into the wall with no
edge; the fixture checks the rim comes back to the wall's colour. Everything stays within a hand's breadth of the
face, so cover is unchanged.

Under the war's marks lie the years' (`BuildingWeathering.grime`, on every rendered, brick, stone and panelled
wall and on the storeys over them): grime gathered under the eaves, where the overhang keeps the rain off,
fading down the wall; rain splashed up its foot above the plinth; and now and then a dark run down from a gutter
that overflows. It covers each solid part of a wall's body from plinth to band in one patch (2 mm proud, under
the war's stains at 6 mm), so the joins between the parts a wall is built of no longer show as lines down the
face; its amount wanders along a wall but is the same at both ends, so the walls of a house meet with no step.
Boards and sheet, whose laps stand proud, carry none.

Under both lies what the surface itself draws (`wall_wear` in `Mats`' surface shader, on the `masonry` surfaces:
plaster, brick, stone and the church's stone): damp up from the ground to a tide line that wanders along the wall
(a fifth of a metre to near a metre above the ground the wall stands on, ragged by a hand's breadth), darker and
blotchy under it and green in places, with the salts it carried up dried pale along the line (`salts`); and on
render (`patches`), one panel of wall in six made good, a squarish patch cut back to sound render, either bare
cement grey or painted again a fresher shade, a hairline round it that fades out before it could thicken into a
line at a distance. All of it is read off the wall's place in the world, so it costs nothing to build, every peer
draws it the same, and walls batched together keep it.

## Street furniture

A town's streets carry more than lamps and poles (`BuildingStreet`, laid by `TownGen._street_furniture` once
everything else is down): traffic lights at the four corners of the central crossroads (a head down each street,
the lenses dark: the power's off; now and then one askew or a pole leaning), a telephone box and pillar post
boxes on the main street's pavements, an advertising column on the square, a hoarding over each car park and
bombed-out lot, street names on posts at the junctions, and what people running from the fighting dropped on the
pavements. Each is kept clear of what's on the pavement already and off the drives, from a stream of its own into
a decor list of its own after the rest, so the town is as it was; vehicles and blasts knock them down like the
other street furniture (`Decor.BREAKABLE`). Render the pieces with `--building-kinds=street_kit`; the town views
include the crossroads and the square.

The older pieces are `BuildingStreet`'s too:
- **The square's fountain** (`fountain`): a basin of dressed stone in segments with a moulded lip, a pedestal to a
  lower bowl, a stem to an upper bowl, the finial, weed at the foot. Decor draws the water in it, and in each bowl,
  on its own.
- **The bus shelter** (`bus_shelter`): a steel frame, glazed back and ends (the odd pane shot out), a curved roof
  with its fascia, a bench of slats, a timetable case, the stop's flag.
- **Litter bins** (`litter_bin`): a slatted drum on a post.
- **Planters** (`planter`): a tapered concrete trough with bedding flowers round a clipped box ball.
- **A town's name board** (`town_sign`): a yellow board with its name, a district board under it, enamelled faces
  on bare galvanised backs.

Render them with `--building-kinds=street_pieces`.

## The square

The town square's monuments are `BuildingSquare`'s:
- **The war memorial** (`memorial`, Decor `statue`): three steps, a moulded plinth, the die of dressed granite with
  a bronze plaque of names on each face, a cornice (`monument`). On top stands a bronze soldier (`soldier`) larger
  than life (a man of 1.8 m cast 2.1 m tall) resting on his arms reversed: his rifle upside down before him, its
  muzzle on his base between his boots, his hands folded on its butt, his head bowed under his helmet, in greatcoat,
  belt, pouches and pack. He is sculpted from lofted cross-sections (`BodyMesh`) as the game's soldiers are, with
  their proportions, and cast as one cached shape on his base: one part in the bake. Or (the park's) it's an obelisk
  with its capstone and a bronze laurel wreath fixed flat to its sloping face.
- **Wreaths** (`wreath`): poppies on laurel with a ribbon bow, a cached shape a colour. `wreath_spots` lays two or
  three on the top step in front, each leaning back just far enough that its back rests on the edge of the plinth's
  cap. The fixture checks none is in the stone, the statue or another wreath, that each stands on the step and
  rests on the plinth (3 cm lower, or further back, it would be in the stone), and the soldier's size and part
  count.
- **The market's stalls** (`stall`, Decor `stall`): a timber frame under a pitched canopy of striped canvas,
  scalloped along its eaves, over a trestle of crates heaped with produce, a set of scales and a crate or two
  under it. The canopies are `AWNINGS`.
- **The bollards** (`BuildingFittings.bollard`, Decor `bollard`), 1.6 m apart along the two sides that meet the
  streets (`TownGen._square` stands every other one; `square_posts` puts in the ones between last of all, where
  nothing stands, so every older piece of the town keeps its place and its look), each with its carriageway side
  (+z) to the street: one turned casting of the old pattern (`BOLLARD_BODY`, revolved on twelve sides and cached
  as one shape: a plinth with a rounded arris, a cove, a shaft tapering a little, a square bead between fillet
  steps, a recessed neck, a second bead; then `BOLLARD_DOME`, a cornice that oversails it and a closed dome,
  turned on twenty-four sides because their rims are what the eye runs round from above, its first ring drawn in
  to the twelve faces below so the two meet edge to edge; then a ball on a short neck, `BOLLARD_KNOB` (eight
  sides), its foot hidden in the dome; every turn sharper than `BOLLARD_CREASE` an arris, the cove and the dome smooth), 0.95 m over
  the paving and 0.18 m across the shaft. It goes through the slabs (its anchor is under them, `BOLLARD_PAVING`)
  through a round hole drilled in the slabs, the gap filled flush with mortar, each post's its own (`_mortar`,
  `BOLLARD_MORTAR_SIDES`): a flat ring a couple of centimetres wide round the plinth, round but for a few
  millimetres' wander and a nick here and there, coarse and dark with the street's dirt (`mortar_bed`). Gloss black all over, plinth and ball too (`iron_black`: no metal, smooth, the sky in the dome),
  with a faint film of the road's dried splash round its foot (the surface shader's `road_film`: dust thinning
  out in blotches; grime's darkening alone doesn't show on black), a band of reflective sheeting round the neck
  (`reflective`, with a sheen), a film a millimetre off the neck's faces (`BOLLARD_BAND_R`), grimed a shade at a
  time down to its lower edge, with its overlap. It wears where a real one does, from its own
  generator: at bumper height on the carriageway side, chips through the paint, each a ragged polygon bitten into
  here and there and flat on its face of the casting (grey iron with rust at the heart of some, or rusted right
  over, inside a narrow, uneven ring of the primer, mostly grey, now and then red oxide gone brown, two to four
  clustered where the bumpers come, rust running down, tapering and wandering, from the odd big one), and a bumper's cluster of scratches, bunched and
  spaced at random, long and short, grey (through to the undercoat; one now and then to the iron), now and then
  with a smear of the other car's paint; now and then a plinth kicked to the iron, a post a degree out of plumb,
  and on one post in four the band half torn away along a ragged edge, leaving a strip of glue (`bollard_band`,
  the first thing a post's generator is asked for, so the views can find one: `bollard-peeled`). The fixture
  checks the wear lies on the faces, a millimetre or so proud. Its shadow comes from eight sides hidden inside it
  (`BOLLARD_SHADOW`), not the casting: about 3,000 vertices a post with the shadow. The fixture checks it stands
  0.9-1 m over the paving, set into it and not under it, its band a millimetre off the neck and the shadow caster
  inside the casting. Render a row with `--building-kinds=bollards`; the town views include them (`bollards`,
  `bollards-near`, `bollard-eye` across the row, `bollard-close` and `bollard-foot` from the post's carriageway
  side, where its wear is, `bollard-peeled`) and a parked car (`parked`, `parked-eye`, `parked-eye-far`).

Bronze is a surface of its own (`bronze`): verdigris, worn through in patches to the darker metal, with runs of dirt
down it. Render them with
`--building-kinds=memorial,memorial_obelisk` (the memorial with three stalls beside it) in the studio stage; the
town views include the square.

## Furniture

A house's room is furnished (`BuildingInteriors`): against each wall with no window or door in it
(`Structure._house_wall_detail`, from a stream of its own) a wardrobe, a bookcase, a dresser with the television
or a lamp on it, a settee, a kitchen run (cupboards, the sink, the cooker, wall cupboards) or a desk with its
chair; pictures and a shelf hang only over the low ones. Everything keeps `REACH` (0.65 m) out from its wall and
in from its ends, so two walls meeting in a corner never put things in each other's way. A floor big enough has a
table in the middle with its chairs (one knocked over now and then). It is looks only, in the walls' own
world-space materials so a town's walls still draw together; a chair and a table are one cached shape each, and
books stand in runs. Render three rooms with `--building-kinds=house_rooms`. A shop's floor (variant 3:
`TownGen._plan` marks a shop) is fitted out instead of furnished (`BuildingInteriors.shop`): rows of shelving
running back from the door, stocked in runs of one kind or picked half empty, and the counter across the back
with its till and scales and stock at its end, all clear of the front and of what stands against the walls.
Its walls know it's a shop (the `shop` prop `MapGen._house` gives them) and are fitted out to match
(`BuildingInteriors.shop_wall`, from the same stream and within the same `REACH` as a house's furniture): shelving
the length of a plain wall packed with goods (now and then picked half empty), a cooler of drinks at one end of
some, or a greengrocer's rack of crates under a chalked price board; its windows have a blind or nothing.
Render two with `--building-kinds=shop_rooms`.

## House plans and storeys

A house is more than four walls when the town plans it so (`TownGen._plan`, from a stream of its own seeded from
where the lot is, so the streets and lots are laid out as they were). Many of the bigger houses, most of the
shops near the middle (flats over the shop) and most farmhouses have a floor over the ground floor:
`BuildingStoreys.upper`, drawn with the roof (its eaves 2.8 m higher), with walls on the ground floor's lines,
windows in most bays, curtains and a lamp on in some rooms, a string course at the floor and a band under the
eaves. It is looks only, like the roof: the ground floor's walls are the cover men fight from, the floor above
lifts off with the roof when men go in, and when a wall under it is knocked out (`Structure._bring_down_floors`)
it comes down with the roof rather than stand on air.

A wide house with the garden for it may have a wing out of the back, over whole bays of the back wall: at its
left end (an L; the back downpipe is at the right) or in the middle (a T). `MapGen._house` lays the back wall's
bays as it always did, the same random numbers, only out at the wing's far end; the wing's sides, floor and roof
are spawned after everything else on the map (`MapGen._late`), so the wing itself renumbers nothing (a yard tree
that would stand in it moves or goes, which does). The middle bay of its far end is a back door out to the garden
(the way in for a squad clearing it). On one floor a wing is no deeper than it is wide, so its ridge runs with
the house's; its roof takes the house roof's looks (`Structure.look`: the same covering, tint and pitch). The
garden keeps clear of it (`TownGen._in_wing`). Render four with `--building-kinds=house_plans` (`--building-rear`
for the wings); `--scenario=storeys` blows in a wall under a floor.

## Rubble

A heap of rubble (where the map has a house wall down, or where one is brought down in a fight) is
`BuildingWeathering.heap` over the same boxes it always covered with: a faceted mound of broken masonry, highest
at a crown off to one side, lumpy (humps on its flanks), shaded smooth (not in facets) in the concrete photograph's
grit, which no slope draws out, with lumps of brick (some still mortared together) and slabs of painted plaster on it and down
its slopes and round its foot, a joist or two lying on it (charred or bare, one end buried, the other resting on it
or the ground), and reinforcing rods bent out of it. Only a joist or a rod
stands proud of the cover boxes, and lumps at its edges bed into the ground; the fixture checks every size a
fallen wall leaves. Render two with `--building-kinds=rubble`.

A heap where a house's wall came down is of what that wall was built of: the wall gives the heap its colour index
one up in `size.y` (`Structure._rubble_of`; 0, for any other heap, keeps the mixed brick, stone and concrete), and
the heap takes the house's finish and colours from it. A brick or rendered house's heap is its own bricks (half,
whole, and two courses still mortared together, `BuildingWeathering.piece`) and crumbling lumps of grey-buff
mortar (`MORTAR`) on brick-red and grey-buff dust, a rendered one's with slabs of its paint among them; a stone
house's is its stones; a weatherboarded one's its boards and studs burned to charcoal on ash, a few tiles from its
roof among them. Nothing in the game reads a heap's `size.y` as a height (`_vis_height` and `_fire_box`
leave it out), so its cover, picking and fire are as before.

A house that has gone dark (a ruin, or hit hard, holed or burning: see the lamplight above) also sheds debris at
the foot of every wall (`BuildingWeathering.spill`: lumps of what the wall was built of, flakes of its render or
crumbs of its mortar, roof-tile shards, a splinter of timber, glass), thickest by the wall and thinning out over a
metre and a half, all lying flat. A brick wall drops its own bricks, a rendered one the common brick under its
render and its render painted side up, a stone one its stones, and only a stone one drops stone; a burned
weatherboarded one charred ends of its boards and flakes of its paint; it
comes with the wall's rebuild when the house goes dark. Under a shot-out window lies its glass
(`BuildingWeathering.shards`). Both draw from a stream of their own.

## Ruins

A ruined house's walls break off along their tops. A wall knows it's a ruin's when it's dark and stands on a
ruin's floor (with no world, a dark wall). Its body stands whole to `Structure.RUIN_CUT` (2 m), drawn
square-edged, its inside lining a little higher (`RUIN_LINED`); each of its parts that stood higher is noted with the colour it was
drawn in (`_crown_parts`), and its broken crown is that part's own masonry carried on up in the same surface and
colour, so the break reads as the same wall and not as lumps laid on it.

`RuinWalls.crown_profile` works out the break. A masonry wall is two leaves, the face's and the room's, with a core between,
and each leaf breaks on its own: its runs are `[x0, x1, base, top, colour, leaf]`, `leaf` 1 for the face's, -1 for
the room's and 0 for both (a corner's end, a brick or a stone long, is bonded through and stands as the face does;
where a wall runs on into its next length its end is two leaves and the core, as anywhere along it).
The columns are every width a brick breaks to (a quarter brick to two bricks; a stone's length) between the parts'
and openings' edges, each standing to one of the wall's bed joints (`_ruin_courses`: brick every fourteenth of a
metre, 12 mm up, and stone at its three course heights, where the surface lays them out in the world, so a course
breaks off whole along its joint). Knots along the wall say roughly how high it stands: highest at the ends (the piers and
corners hold best), lowest over an opening (its masonry goes first once the lintel's burned), lower all along a bay
that took a blast. Along that it wanders a course or two up and down, a brick stands proud here and there, one is
knocked out there, and now and then it drops several courses where a crack ran down; then `_ruin_rack` racks each
leaf back as masonry breaks (a few courses at most from one column to the next, never alone more than a course above
both neighbours, a stone never). The room's leaf breaks a few courses above or below the face's, the difference
wandering along the wall; it's common brick, so in a stone house it breaks along a brick's courses. Neither leaf
breaks lower than `RUIN_LOW` (2.25 m, over the cupboards, clocks and lamps that hang or stand on it) or an
opening's head, and a shop's front stands whole under its fascia. Last, `RuinWalls.crown_bond` lays each brick leaf course by
course as a bricklayer's bond breaks: every course ends on one of its own perpend joints (now and then mid-brick, a
half brick) and none reaches out past the course it stands on, so the top steps a course and a half brick at a time
and every edge falls on the photograph's joints. Where those joints are is read off the brick photograph itself
(`Structure.BRICK_PERPENDS`, fourteen courses of five, its bed joints at `BRICK_BED`), placed by where the wall stands
in the world (`RuinWalls.bond_frame`; a wall that isn't square to the world, as the photograph is laid, gets a regular bond).
A preview takes where its caller will stand it (`preview_model(..., at)`) so the studio's walls line up as a town's.

A weatherboarded wall doesn't break, it burns (`RuinWalls.crown_burn`): its break is a line the fire reached, a tenth of a
metre at a time, from the same knots, wandering up and down along the wall, held to the same floor (`RUIN_LOW`, an
opening's head). `RuinWalls.build_timber` draws what a timber frame looks like after the fire, not the wall's body carried
on up. Above its body it's hollow, a frame with a skin either side: its studs (one at each end, either side of an
opening, about 0.6 m apart between, a second row behind the plaster of a house's rooms) charred (the `charred`
surface: timber cracked to charcoal, matte) and standing each to its own height, some above the boards, some burned
to stumps, their tops gone to a point; the boards nailed across them outside, course by course, each burned back to
its own length near that line, their ends charred and tapering (the upper edge goes first, flames climb); boards
inside too (`_ruin_skin`), burned lower and more raggedly, since the fire was in the building; and between the skins, where the frame stood on the body, a charred sole
along each skin and black charcoal with burned ends of boards fallen into it. Every length of board takes its colour
from how far under the burn it is: charcoal just under it (dark grey, some of it furred with ash), then the paint
burned off and the wood under it toasted a pale brown (a band that reads from afar), then the paint blistered,
grey wood showing, then duller paint a metre and a half down, darker over an opening where the smoke poured up.
Every board left outside, above the body and over its top courses (each over its own lap), is one scorch, corner by
corner from the edge the boards burned back to, smoothed along the wall (`_scorch_board`, `_scorch_col`, one
vertex-coloured mesh, closed boxes, so from the room a board's back shows, not a sliver of its top), so it runs on
from board to board, those up at the edge in the `charred` surface; the room's side of the body is scorched the same way
down from the inner skin's line, and the skin itself is smoked dark all over. Studs and posts are
charcoal greyed with ash in places, the `charred` surface cracked in blocks a few centimetres across. A burned
barn's tools burned or fell with its frame, and it sheds charred ends of its boards and flakes of its paint.

`RuinWalls.build_crown` builds it. The face's leaf is the wall's own masonry (under render, the common brick it was laid on,
set in by the render's thickness), the room's is common brick (`Mats.COMMON_BRICK`, the same brick the plaster
shader shows where plaster has come off, from the brick wall's photograph laid where it lays it, so the courses run
on from the flaking plaster into the break), and broken brick is the `ruin_brick` surface (`ruin_brick_z` for a wall
running along the world's z): the brick photograph on its long faces; where a course broke off on top, the beds of
the bricks under it, each a brick of its own (a stretcher long along the wall, a header wide across it, each row
half a brick on, the joints between sunk and dark with the wall's mortar), each its own colour from the photograph
at that brick, the photograph's grain read along the course from inside its own bricks, broken in facets a few
centimetres across, matte, with thin crusts of the bed mortar the course above was laid in still stuck to it; and at
a course's broken end, the bricks' ends: the photograph laid across the wall, a header to each of its bricks, on the
same courses, so nothing is stretched along a face that looks along the wall. Its relief and roughness are read
where its colour is. A course end that steps down to its neighbour has as often as not had its corner knocked off (a
sloping break across it, a cached wedge). A stone leaf's top
course is its own stones, and so is its room's leaf (a stone house's rooms are its rubble stone behind their
plaster, not brick)
(`_ruin_stones`), each its own length and shade, settled a little askew, one here and there gone. Between the leaves
the core (`_ruin_core`, the `ruin_core` surface: broken brick or rubble in lime) stands lower than either, with
broken bits lying on it. The render outside has come away back from the break (`_ruin_render_strip`: one mesh along
each run of the edge, its colours in its vertices, points two to ten centimetres apart): a slow wander by the metre,
and on that scallop after scallop where a flake of it let go, rounded, a hand to a forearm across, now and then a big
bite, the cusps between them blunted; it lets go of the brick's steps rather than following them, and never back to
the body's level top for long. Its thickness shows at the edge as a lip of fresh break, paler than the weathered
face; hairline cracks run down a hand or two from the bottoms of a few bites and a dark streak or two of rain from
others (`BuildingWeathering.stain`); now and then a sheet of it peels off, standing off the face over its own
shadow, and a flake still hangs on at the edge here and there. Inside, the room's plaster stands to
`RUIN_LINED` (2.2 m, everywhere under the room's leaf), the room's leaf flush with it above. It is a few grids
(`RuinWalls.build_lining`) whose vertex colours carry two things to the plaster shader: in their alpha where the fire and
water did most (under the break, round the openings, into the house's corners), where it breaks more of the plaster
off and little mid-wall, each break's edge a pale ridge with a thin shadow on the masonry beside it; in their colour
the paint darkened by the smoke, which the shader lays on the masonry where the plaster's gone too (the paint's own
light is much the same whatever its colour): a charcoal grey, patchy and streaked, from about a metre and a half
up, where the smoke hung under the ceiling, feathering down over half a metre to a grey-brown tide line at its
lowest and a dirtier wash below, heaviest in plumes up from the openings. The room's leaf above it is smoked too. A room's plaster has no cement patches as a render has; a stone house's
(`ruin_plaster_stone`) is on rubble stone.

A burned house is burned inside too. Its windows have lost their glass (a few shards left in the putty) and
curtains; its shutters hang wide or have come off, scorched nearly black; its openings' reveals are charred black
under their heads and smoked down their sides, ash on their sills, and a plume of soot rises over each outside on the
render or the brick of the break (`_plume`), and licks up the face either side of it, black at its edge (a
`BuildingWeathering.stain` each side); its frames and doors are scorched
(`BuildingKit.soot`: everything a kit builds darkened and browned, the more the higher it is), and so is everything
fixed to its rooms' walls, which keep their places, low or high; nothing hangs on them any more. Along the foot of each wall inside lies what fell
(`BuildingWeathering.fallen_in`: flakes of its plaster, smoked or white where they broke, shards of tile, charred
ends, a drift of ash), and its floor (`BuildingWeathering.ruin`) is sooted dark under a film of grey ash, broad drifts
of no shape laid one over another inside its walls with the tiles showing between, darker drifts over it, the
rafters that came down burned through into two or three lengths each and lying askew, the ceiling's plaster in
lumps and slabs, charred laths, broken tiles and glass, a rug in it charred. A brick or a stone lies
knocked askew on a leaf here and there, more lie flat at the wall's foot on either side (a slab of render among
them, none in a doorway), and where the wall still stands to the eaves a joist that bore on it is a charred stub in
its pocket with soot up the brick round it: the fire was in the roof, so that's where the scorch is. Nothing hangs on
a ruin's face above where it may break (no air conditioner up on it, no dish, no hood over the door), and the war's
marks keep to its body; nothing stands or hangs off its room face higher than `RUIN_LOW` but those joist stubs, and
what it drops outside, more than a stride off its face, lies on the ground. The
wall's parts, its cover, stay whole: all of the crown is above a standing man's eyes.
Render a rendered, a brick, a stone and a weatherboarded one with
`--building-kinds=house_ruin_plaster,house_ruin_brick,house_ruin,house_ruin_timber`; the town views `ruin` and
`ruin-command` show one in the world.

## Barns

A farmstead's barn is built as a house but weatherboarded: `BuildingMaterials.HOUSE` ends in `timber`, and
`MapGen._house(..., barn = true)` turns the colour it drew into that material in one of three colours (barn red,
weathered grey, dark green), drawing the same random numbers as before. Its roof is corrugated sheet (rusted,
galvanised or red) pitched four degrees steeper, always a plain gable, with no chimney or aerial and a loft door
under a hoist beam high in each gable end. Its doors are ledged boards, its windows have no curtains or lamps,
its walls no paint or pictures inside, and its floor (variant 2) is bare concrete strewn with straw
(`BuildingWeathering.straw`). Render one with `--building-kinds=barn`; the town views include a
farmstead.

Inside, the floor is fitted out as a working barn (`BuildingFarm.barn`, from the floor's own stream): small bales
stacked in a back corner, each layer laid across the one under it and set back from it, a few pulled down and one
broken open, a fork left in the stack; stalls along the rest of the back wall (boarded partitions, a rail and a
gate shut or swung in, the manger with its hay rack, a bucket, fresh straw); a two-wheeled cart in the middle with
bales, sacks or old straw in it; a workbench, a barrow and churns along one end, feed sacks on a pallet and a bin
along the other. The floor knows which wall the door is in (`Structure.entry`, set by `MapGen._house`, which now
draws the door's side before it spawns the floor: the same random numbers in the same order) and turns the
layout so nothing stands within 2.3 m of it. Nothing on the floor within reach of a wall rises above 1.45 m
(`BuildingFarm.LOW`), and the barn's windowless walls hang their tools above 1.5 m (`BuildingFarm.wall_tools`: a
scythe, a hay rake, a fork, rope, a horse collar, a bow saw, a storm lantern), so the two never meet. Render them
with `--building-kinds=barn_rooms` (roofs off).

Round the yard (`TownGen.farmyards`, after everything else on the map is laid, from a stream seeded from where the
farm is, so nothing else moves) a farm has its tractor (a parked civilian vehicle: Structure `car`, variant 5, cover
like any car), a water trough at the barn's end, a plough and a harrow put away by it, a churn stand at the gate,
a hen house with its run and hens by the farmhouse, a wheelbarrow at the barn door; each at the first of a few
spots that has level ground and room clear of the buildings, the hedges and woods laid since, and the fence. All
of them, like the round bales (below), are Decor pieces a vehicle or a blast knocks over (`Decor.BREAKABLE`).
Render the kit with `--building-kinds=farm_kit`.

## Shop fronts

The town's shops (near the square) each have a front from `BuildingShops`, decided by the kind of shop the town
already drew for it: a greengrocer, a cafe, a baker, a hardware shop or a newsagent. A painted fascia board over
the windows carries the shop's name in raised letters (letter shapes from a small set, so a name reads as a name
from the street, though not in any language), and about half have a sign standing out from the wall on a bracket.
Under the fascia a striped canvas awning on its arms, its scalloped edge no lower than 1.88 m. On the pavement,
clear of the door, one or two lots of what the shop puts out: crates of fruit and vegetables on a stand, a table
and chairs, a sandwich board and tubs of flowers, sacks on a pallet with gas bottles and buckets, a paper rack.
The wares are breakable set dressing, placed from a stream of their own after every other piece of decor, so the
town is otherwise the same.

A shop's street wall is its windows and its door (MapGen marks the bays of a shop's front house wall variant 3):
each bay but the door's is a display window nearly its whole width (`Structure.shop_window_w`) over a 0.7 m stall
riser, up to the fascia (`BuildingOpenings.shopfront`): pilasters up the piers with a console at each head, a
panelled riser and sill, a slim frame with a mullion or two and a transom light, big panes as likely to be shot
out as any. Behind the glass `BuildingShops.display` sets out the stock on a display bed, boxes, tins and jars and
the odd card, with a low screen behind it. Joinery and fascia are painted alike (`BuildingShops.paint`, by the
house's colour index, which every wall and the awning decor know) in the deep colours shopfronts are, on painted
wood. The riser is cover for a man kneeling, and men fight from the window as from any other. Render a parade of three with `--building-kinds=shops` in the studio stage; the town
views include a shop front.

## Roofscapes

A town's pitched roofs differ the way real ones do. Each is pitched anywhere from 24 to 36 degrees, and about a
third are hipped (`BuildingRoofs.hip`: four slopes at one pitch, hip and ridge tiles, a fascia and gutters all
round), which over a square house makes a pyramid. A chimney stands on the lowest point of the slope under it
(`BuildingRoofs.underside` gives the underside's height anywhere over the walls, gable or hip). About one roof in
eight has been mended with a tarpaulin (heaped over the broken tiles, drawn into ridges between the tyres and
sandbag weighting it, its edges pulled in between the corners, cords from its lower eyelets down over the eave,
kept clear of the hips), one in sixteen has a hole with the battens showing (both `BuildingWeathering`), and one in seven a skylight (`BuildingFurnishings.skylight`), two in
five of them lit after dark. The form and the patches each draw from a stream of their own, so tints, chimneys
and aerials are what they were. Roofs are looks only (no collision), so none of this changes cover or movement.
Render four roofs together with `--building-kinds=roofscape` in the studio stage.

Roofs weather too, each from a stream of its own. Every pitched roof grows two to four patches of moss and
lichen, most on the back slope: dark green where it holds the damp, pale yellow-grey where it's dry, mottled,
each kept inside its own slope (clear of the hips and verges). Every flat roof (`BuildingRoofs.flat_wear`) has
one to three dark rings where rain stood in a hollow, sometimes green with algae, up to two patches of newer
membrane over old leaks, moss along the foot of a parapet on most, and a vent pipe or two. The stains are
`BuildingWeathering.stain` on the covering (its own surface, so they fade into it); the fixture keeps a flat
roof's wear on its deck inside the parapets, and the forty-roof check covers the pitched ones.

## Yards

`BuildingYards` builds what the people in a house keep round it, and the town places them round each house
(not the shops) from a stream of its own seeded from where the lot is: two in three houses have a wheelie bin or
two at the front corner away from the door, a third pots of flowers by the door, a quarter a bicycle leaning on
a side wall, and out the back two in five a woodpile against the back wall with its chopping block and axe, two
in five a table and chairs on the grass (a parasol over some), one in seven a kennel in a corner of the garden.
In a garden deep enough, about two in five have a shed at the bottom (in the corner the kennel isn't in, its
door to the house) and some lawns with room for it a trampoline; these are drawn last, so the rest stays as it was.
They're set dressing (Decor, appended after the rest so the town's other dressing keeps its looks): no cover,
and a blast or a truck knocks them over. Render them with `--building-kinds=house_yard` in the studio stage.

## The parish church

A skirmish town has a parish church, built as a house is so men can go in (`MapGen._church`): `TownGen.church`
stands it back from one of the roads into the town with its west tower to the road, first where its whole
churchyard has room, from a stream of its own after the town and its villages are laid out and before the farms.
The tower (Structure "church": coursed stone, the `church_stone` surface, over a plinth, dressed quoins long and
short up its corners, string courses, a clock on its north and south faces, louvred belfry lancets under hood
moulds, battlements, pinnacles, a slate spire with lucarnes and a gilded cross) is solid above its ground stage,
which is the west porch: walls north, south and west (`CHURCH_TOWER_WALL`), the west doorway open under a
pointed arch of two orders and a hood mould (`CHURCH_WEST_DOOR`, its head clear of a man at `CHURCH_DOOR_H`), its
oak doors folded back inside, and a traceried two-light window over it. The nave and the chancel are each a floor
(variant 3: flagstones and the quoins at the walls' outer corners, which the walls stop short of; in the nave
pews either side of a red runner, the font, the pulpit by the chancel arch on the north side and the brass eagle
lectern on the south; in the chancel a tiled floor, choir stalls, the altar on its step with a frontal, cross and
candlesticks, behind a rail), house walls in the "church" material (coursed stone over a dressed plinth,
whitewashed inside) laid by `Structure.church_walls` (bays with a window in each, the south door in the south
side's west bay, the west door at the nave's west end under the tower, the nave's ends either side of the tower
and of the chancel arch), and a roof that draws the walls on up to the eaves by the same plan (`_church_roof`:
the rest of each two-light window - leaded lights with a coloured panel in each, a pointed head with tracery and a
round light, a hood mould - a string course, quoins, stepped buttresses, and the south porch's oak frame and slate
roof) under a 50 degree slate roof. `Structure.church_porch` says where the porch stands; its stone dwarf walls are
low walls of their own (cover). A window's sill is chest high, so men inside fire from it; the roofs lift off when
they go in, and a wall knocked down leaves rubble as a house's does. A squad's places when it's put in the church
are kept inside it (`Terrain.slots`), and its roofs are `church_roof` fuel (`Fires`): slate on oak, hard to light.
The `church` scenario has a fighter cell holding it and two squads clearing it by both doors. Render it with
`--building-kinds=church` (and `church_open`, its roofs off) in the studio stage.

Round it `TownGen._churchyard` lays out the churchyard from the same stream: a low stone wall all round
(Structure "low_wall", cover as a garden wall is) with a gap in front for the path up to the west door and round
to the south porch, rows of graves either side of the nave (clear of the porch) and behind the chancel (Decor "graves": `BuildingYards.graves`, headstones with
round or pointed tops, the odd cross, some leaning, a few kerbed plots), a dark conifer at each front corner;
then the yard is reserved, so nothing the map puts down after it lands among the graves.

## Wall fittings

What's fixed to a house's walls comes from `BuildingFittings` (`meter_box`, `tap`, `wall_unit`, `wall_dish`,
`house_number`, `letterbox`, `doormat`), placed by `Structure._wall_fixtures` from a stream of its own, so
nothing else about a wall changes. About one plain wall in four carries something: the cabinet the mains come in
at (low on the wall with the duct its cable comes up in, or on the ground for the gas), an outside tap on its
copper pipe (a hose coiled on a hook by about half), an air conditioner's outdoor unit on angle brackets with its
pipes in white trunking and its drain run down, or on a concrete pad at the wall's foot, or a satellite dish on
an arm below the gutter with its cable clipped down the wall. By a front door are the house's number on an enamel
or painted plate (seven-segment figures) and often a letterbox, on the side the lamp isn't, and a mat on the step
in half of them. Each keeps within the room `_wall_fixtures` gives it, 0.6 m clear of a wall's ends (where the
downpipes come down), and none goes on a wall with ivy; a barn gets only its meter and tap. The fixture checks
each one's reach and that some plain walls carry one. Render a house showing them with
`--building-kinds=house_fixtures` in the studio stage.

## Window and door surrounds

A house's windows and doors (and its storey's windows) are dressed up their sides as its material says
(`BuildingOpenings.surrounds`): every stone house has dressed jambs, long and short blocks as its quoins are, and
every rendered house a band of smooth render a hand wide from sill to head, picked out in a pale paint
(`SURROUND`, the head band with it); brick and the rest show the brick of the reveal. A doorway's stand proud of
the plinth. One cached shape a size (`surround`), so a wall is one part more. Two brick houses in three
(`soldiers`, by the house's colour so all its openings agree) carry their walls over the openings on a soldier
course, bricks on end a shade darker, rather than a cast lintel.

## Corners

A house's long walls run across its corners and its end walls fit between them, so the corner itself (the end
wall's thickness by the long wall's) belongs to neither. MapGen marks the long walls' end bays (`Structure.ends`,
replicated and in the replay's schema; nothing else changes and no random numbers are drawn), and where a wing
stands out from the back the bays at the ends of its far wall instead; those bays close the corner
(`BuildingWalls.corner`): the masonry to the eaves, the plinth and the band carried round it, and the corner
dressed: dressed quoins long and short up a stone house, bonded round the corner (each face starts the other
way), quoins picked out in the surrounds' paint on two rendered houses in three (`quoined`), pale stone quoins
on a brick shade in three (`BRICK_DRESSING`), a corner board on boards. A storey's long walls close and dress its corners the same way. Quoins are one cached shape a height.

## Roofs close up

A tiled roof's ridge and hips are tiles, not a pipe (`BuildingRoofs.ridge_tiles`): half-round lengths of 0.45 m,
each a little narrower at the end the next one's socket laps over, on mortar that shows as a band at every joint
(two cached shapes a length). Only the arc that shows is built, a little more than half round so it beds onto the
slopes, five faces round: about 1,800 vertices a roof. A tiled gable's verge tiles run on `BuildingRoofs.VERGE` past its barge boards on a
bed of lime mortar that shows as a pale line under them, and the ridge runs out over them. Most tiled roofs have
lost a few tiles to the blasts round about or to rusted nails (`BuildingWeathering.slipped`, a stream of its own:
up to five places, each in its own slope): a gap or two along a course, dark where the felt shows, the tile that
came out often lying askew a little below; a roof in four has been mended in a patch or two of newer tiles, a
shade brighter and warmer than the rest (`retiled`, a stream of its own). A chimney's pots are bedded in a slope of cement, black round their
mouths, some taller and some under a cowl (by where the stack stands, so the roof's draws are as they were), and
lead is flashed round the stack where it comes through the tiles, following the slope: an apron, a back gutter
and steps up the sides. Two gabled roofs in five carry the stack on a gable wall instead, astride the ridge, as
a cottage's fireplace on its end wall does (a stream of its own). A house in three has grass growing in its gutters
(`BuildingWeathering.gutter_weeds`, the only part of this in a surface of its own: the leaf cards), and every
downpipe's shoe throws the water out over a gully. All the rest is in surfaces a roof already has (the tiles' and
the trim's paint), so most roofs are as many meshes as before.

A storey's windows are dressed outside from a stream of their own: two houses in five have shutters up there, in
one paint and style for the house, and a house in three an iron guard across the foot of each front window
(`BuildingOpenings.guard`, one cached shape a width).

## Glass

Each whole pane of a house's window is a shade of its own, lighter or darker, greener or bluer, as old glass
catches the sky (hashed from the wall and the pane, so no random number is drawn for it).

## Cracks

One rendered window in four has a crack running off its head or its sill at a slant, stepping as it goes, up to the
eaves or down to the plinth (`BuildingWeathering.crack`, a stream of its own): hairline runs flat on the face.

## Openings stay open

The holes in a wall are the builder's: its collision parts leave them. Dressings must not fill them. Pass the
openings as `gaps` (Rect2s in face x and y) to `BuildingWalls.face` so plinths, bands, boards and joints stop at
them, as a real wall's do. Frames sit back in the reveal (`inset`); on a solid block with no real hole, pass a
negative inset so the frame stands proud of the face and glaze it fully (`glazing = 1.0`), since a missing pane
would show the block behind. Door leaves that swing are built in their own hinge kit (`BuildingKit.nodes(pivot)`);
`BuildingOpenings.leaf` runs the leaf out along `toward` from the hinge line.

## The playground

A town playground's equipment is `BuildingPlay`'s, built as councils buy it and as ten years of children and
weather leave it: heavy round steel tube powder-coated (a swing's top beam is 114 mm tube, its legs 89 mm, so the
frames still read from the battle camera), moulded panels in a second colour, galvanised chain and fittings, a
stainless chute, rubber seats. Nothing is a catalogue colour: a frame asked for in any colour comes out moss green,
signal red, gentian blue or bare galvanised (`BuildingPlay.frame`), and moulded board in one of four faded
colours (`panel`), all of them chalky and paler, on surfaces of their own (`powder_coat`, `galv_kit`, and `hdpe`
with a slight sheen and the mottle of moulded plastic)
that take the years in the surface shader (`kit_weather`; `kit_rust` none on plastic): what faces up bleached chalky
in patches, the paint chipped
through to grey zinc, mud splashed up the lowest 30 cm of every leg and a collar of wet dirt where it meets the
rubber, rust just above that and blooming here and there:
- **Swings** (`swings`): an A-frame of round tube at each end, the legs going into a cast bracket (a sleeve round the
  beam's domed end, a saddle under it), bearing hangers on bands round the beam, two seats on galvanised
  chain: a flat seat is a strap of rubber sagging between steel clamps, shackled to the chains; one of them is often
  a toddler's cradle seat (`_cradle`): a rubber moulding, its shell wrapping the back and
  sides under a rolled rim that dips at the front, a strap up the front to a rolled bar so the leg holes are either
  side, the chains' shackles through its rim.
- **A tower slide** (`slide`): four 114 mm posts, a deck 1.2 m up, moulded side panels with a rolled rim, bolted
  to the posts at their corners by bolt heads you can see, portholes cut through them (`Geo.holed`) with a lip round
  each, a smooth moulded pitched roof (a rolled lip along its eaves and gables, three rounded ribs a side, a ridge
  cap), a ladder with
  hand loops at the
  top, a bar over the chute to make children sit, and a polished chute (`stainless`, bright and mirror-smooth) in
  coloured sides falling at 32 degrees
  (1.6 m of slope from a 1.2 m deck) to a run-out on its own legs.
- **A climbing dome** (`climber`): a geodesic of 48 mm tube on cast hubs, one triangle in nine filled with a panel
  (more read as a patchwork from the battle camera).
- **A seesaw** (`seesaw`): a box-section beam with rounded ends on a pivot frame bolted to a small concrete plinth
  standing a hand proud of the rubber, moulded rubber seats (a dished pan
  curling up into a back) and hoop handles, and under each seat
  an old car tyre half sunk in the ground for that end to come down on: bulging sidewalls with a moulded rib, two
  staggered rows of tread blocks round the crown.
- **A sandpit** (`sandpit`): sleeper kerbs with a seat board and corner seats, the sand scuffed lumpy, trodden in
  footprints and dug (one of four ways; the hole down to damp, darker sand), its normals steepened so its relief
  catches the light, castles turned out of the bucket, the bucket and a spade stuck in it.
- **A roundabout** (`roundabout`): steel deck plates painted blue, a shade apart plate by plate, chipped back to the
  zinc, inside a galvanised rim, a skirt under it, a hub with six arms bent down to the deck and tied by a ring.
- **Spring riders** (`spring_rider`): a horse or a duck cut twice from 19 mm polyethylene board (`Geo.board`, a
  smoothed outline, `_smooth`, 25 mm two-colour board whose dark core shows round every routed edge), the two
  boards a hand apart either side of a seat block and
  the block the spring bolts to, layers of board in other colours let into each face (`Geo.inlay`: the horse's
  mane, tail, hooves, muzzle and saddle, the duck's wing, the eyes), a rubber pad on the seat, a bar through the
  head with rubber grips, a footrest bar through the body, on one painted coil of 24 mm bar.

**The floor** (`surfacing`, the town's `soft` piece) is wet-pour rubber inside a precast concrete edging, in one of
the colours councils lay (`POURS`: green or terracotta, as faded) with the zones under the swings, at the slide and
round the roundabout poured in a second colour a few millimetres proud, trowelled to a clean edge that curves
smoothly round its corners. Every corner of it carries its own colour
(the `rubber_crumb` surface reads them from its vertex colours): the sun's fading, all over and a little more in
places, the dust and dirt feet bring in greying a stride-wide way from the gate to each piece, sand kicked out round
the sandpit, grit and leaf mould blown into the edges and corners, moss along the back; and,
in the alpha, how far feet have worn it, from where the equipment stands (`TownGen.playground_layout`): under each
swing seat (a trough along the swing's arc, deepest in the middle), at the slide's run-out and its ladder, in rings
round the roundabout's foot and the dome, either side of the seesaw's tyres, round the spring riders, in front of the
benches and along the way in from the gate (where it's worn, and round the sandpit, the base pour has a corner every
30 cm, so the fields follow their spots, not the grid). Those soft gradients are only the fields: the surface does
the rest per pixel. Its coat is a salt-and-pepper of granule clusters close to, each antialiased, giving way to the
share of them it averages to as the pixels grow, so it keeps one tone at any distance; the bays it was trowelled in
show as straight, slightly darker joints every 3.1 m. Dried puddles have left a skin of silt inside a paler tide
line, and green-black algae creeps in from the edging along the shaded back; there is no dirt laid at random, only
where feet and the wind take it. Worn, the coat is first abraded, dulled and greyed, the black
crumb showing in flecks, then through to the base in the trough's middle, the edge crumbling granule by granule
close to and an averaged tone far off; the base is a dusty grey-black that takes the light as the rubber does. Dead leaves lie in drifts
along the edging and in the corners (`_leaves`, a hundred or so, a part per colour), and sand kicked out of the
sandpit lies round it in grains and scatters (`_spilt`). The council's notice stands
on its post just inside the gate. The floor is built once a game per lot (25 to 45 ms, some 12,000 vertices in one
part and 2,500 of leaves and spilt sand; the grain, joints, puddles and worn edges cost nothing on the CPU; a whole
playground 70 to 140 ms cold, 3 to 6 ms cached, 82,000 vertices).

Each piece is a few cached parts (one per colour and surface), built once a game in script (`BuildingPlay.Geo`:
bent tube, swept chutes, slabs) and tinted where it stands. `TownGen.playground_layout` sets them out on the
lot: swings and slide at the back, sandpit, dome and roundabout in front behind the benches, the seesaw between;
on a narrow or shallow lot the rows close up and the dome stands off along the street, and the fixture checks
that no piece stands in another, the railings, the benches or the notice on any lot a playground can be given,
and that the floor keeps inside the railings, faces up, carries its colours and is worn somewhere. The spring
riders are put down after everything else in the town (`TownGen.playground_riders`), so every older piece keeps its
look. Render them with `--building-kinds=playground` (laid out on a lot as a town lays them, on their floor), or
the town's own with `--capture-set=town --capture-views=playground,playground-battle` in
`tests/fixtures/environment-views.gd` (seed 1 has one; `playground-swing`, `-slide`, `-spring-rider` and
`-roundabout` look at the equipment from a few metres off).

## Headquarters

A side's HQ (Structure `depot`) is drawn by `BuildingDepot.compound` where its three solid parts stand. It faces the
way the battle puts it: twelve metres in from its own edge of the map, the enemy ahead (-z), its back to the map's
edge (+z), and the road up from the rear running past its +x side (`TownGen.build_roads`). So its wall and the
command post's slits face the enemy, and its gate, vehicle park, the command post's door and the flag face the rear
and the road, where traffic comes from and where the side's own commander first looks at it from (the battle opens
on the HQ's yaw).
- **Two 20-foot containers** (`BuildingDepot.container`, an ISO 1C box 6.06 by 2.44 by 2.59 m) on sleepers either side
  of the yard. Each has corrugated walls between the frame's corner posts and rails, a casting at each corner,
  forklift pockets, and doors with four locking bars and their number plate. The left one is the signals office,
  turned so its window with its shutter, air conditioner and cable run face the generators behind it, aerials on its
  roof. The right one is the stores, its doors towards the gate. A regular army's are olive, tan or grey (`ARMY`), a
  militia's rust, faded blue, teal or a grey-white off the docks (`COMMERCIAL`).
- **The command post** (`BuildingDepot.command_post`): precast panels under a slab, two courses of sandbags round its
  roof, vision slits with steel shutters (two towards the enemy), a guyed mast and a satellite dish weighted with
  sandbags on the roof. Its steel door is at the back behind a sandbagged blast wall open towards the vehicle park,
  with the side's board beside it and a floodlight over it. Sandbags are `BuildingDepot.sandbags`, laid in courses
  of Structure's filled-sack mesh with the joints broken.
- **The front:** a wall facing the enemy just out from the yard, with returns back along both sides to the
  containers' ends. An army's is HESCO (`BuildingDepot.hesco`, MIL 1 cells, one cached mesh per surface for a
  whole run); a militia's is runs of sandbags (`bag_run`, cached) with earth-filled drums between them.
- **The yard** behind it, under a camouflage net draped from its spreaders down onto the wall's top and down its open
  sides (`BuildingDepot.net`, its own node, since netting doesn't bake): the map table with the set and benches, a
  board of maps, the radio desk along the stores, crated stores, rations and water on pallets.
- **The power**, behind the signals office: two generators on a concrete pad (`generator`), cables along the ground
  (`ground_cable`) to a distribution board on the command post and into the office, fuel drums on a spill pallet,
  jerrycans, an extinguisher, and the long-range biconical aerial (`bicone`).
- **The entry**, behind the stores off the road: the drive in, a barrier across the lane (`boom`), the guard's booth
  sandbagged on its outward sides (`guard_post`), a stop board facing the road, a concrete barrier (`jersey`; drums
  for a militia) between the wall's end and the gate, and the vehicle park on a hardstand with wheel stops, a water
  trailer (`water_trailer`) and a light tower (`light_tower`). The flag stands by the command post's door.

The parts stay as they were, so the HQ plays the same; its model is baked. Render both sides' with
`--building-kinds=depot:0,depot:1` in the studio stage (add `--building-rear` for the side its commander sees), and
both in the map with `--capture-set=hq` of `tests/fixtures/environment-views.gd`: each from its commander's opening
view, closer from the same side, from the enemy's side and from above.

## The field hospital

A side's medic tent is `BuildingTents.field_hospital`, standing where its part is:
- **The tent:** a frame tent 1.8 m to the eaves under a pitched roof, its arches showing through as seams every
  bay. It has clear windows down both long sides with their blinds rolled up, and the door at its -x end open with
  the flap rolled over it and boards for a step.
- **Markings:** a red cross on white on both slopes of the roof and over the door, and a flag with the cross on
  its pole.
- **Rigging and stores:** guy ropes out to pegs; by the door, stretchers on trestles (`stretcher`) and crates of
  medical stores (`medical_crate`); oxygen cylinders at the far end.

A regular army's tent is new olive drab; a militia's is old khaki canvas, faded and patched. Render both with
`--building-kinds=medic_tent:0,medic_tent:1` (`--building-rear` for the door end).

## Bales

A farm's bales (Decor `hay`) are `BuildingFarm.bales`: one to three round bales in a row, a third on the two where
there are three.
- **Straw bales** (the `straw` surface, fibres wound round the roll) are settled a little flat, with a faint net
  wrap round them and the spiral of the roll in rings on their ends.
- **About a third are silage**, sealed in black, dark green or now and then white film (the `film` surface: smooth,
  a soft sheen), their ends puckered with folds round a darker middle.

Render them with `--building-kinds=bales`.

## The helipad

A side's helipad is `BuildingAirfield.helipad`, laid out as a forward pad:
- **Laid to the ground.** The pad keeps the fall of the ground under it (a forward pad is graded, not levelled),
  lifted where the ground humps above that plane so it never sinks into it (`Structure` hands it the ground's
  height). It lies on a bed: a band of gravel at its edge, then earth the colour of the scoured ground round it, out
  across a ragged margin, made up into a shoulder where the ground falls away and cut back where it rises.
- **The ground round it** is the grass's (`Grass`): the downwash has scoured it bare at the pad's edge and flattened,
  thinned and dried the grass to straw for a dozen metres and more, further downwind and reaching out in fingers
  (`Grass.wash_at`). The ground shader draws it from the road field (`Grass.wash_field`: kept below a track's middle
  so no wheel ruts run round the pad, its kind `Grass.WASH_KIND` so the shader knows it from a track) as the meadow's
  own bare soil feathered out into turf dried to straw, and each grass clump carries how hard it's been scoured (its
  custom data's alpha) so the grass shader dries it right down to straw, not just its tips. The trucks have worn a track to the pad from its side's
  nearest FOB or HQ within 90 m (`Grass._pad_track`), or, where that base is too near for one, men a path on foot. A regular army's gravel bed and fuel pit are kept
  clear of grass; a militia's slab has the grass up to its edge. A pad built mid-battle asks for the grass to be laid
  out again (`World`), as a bunker does.
- **The pad.** A regular army's is AM-2 aluminium landing mat, 38 mm thick, with tapered ramp panels staked along its
  edges; a militia's is an old concrete slab standing 0.1 m proud, its edge broken back in a few rounded, ragged
  bites (in 5 cm steps, the arris rounded down to the broken face) with earth, lumps and rubble lying in them.
- **Its surface is a pattern** drawn in the pad's own frame (Mats `landing_mat` and `pad_concrete`, patterns 29 and
  30; `pad_mark` in the surface shader is the 6.8 m touchdown circle, the 3.2 m H and the pad's number, 1 to 4, by
  the pad's place in the world: a stencilled "P" and the figure, on the slab stencilled on again since and spared
  the wear that takes the rest of its paint, `pad_number`). The mat's
  3.66 by 0.61 m panels lie in a brick bond under a dark olive-drab non-skid coat, dusted khaki toward its edges, one mat with only the faintest
  difference panel to panel, the odd single panel swapped in from another mat (a sandier coat, or worn toward the
  metal); dark joints with the dirt packed in either side
  and a locking bar at every panel's end, so the grid reads from the battle camera, every panel's edges rounded down
  into its joints in the bump; the coat chipped to the metal along the panel edges and worn through in hard-edged
  patches of bright, polished metal where the wheels come down and the crews walk from the nozzle. The slab is
  poured in three bays each way, a darker, warmer old grey, its sawn joints spalled along their arrises, a strip of
  green-black algae a few centimetres wide in them and patches of it along its edge, tea-brown stains where water
  stood and dried; a crack across most bays and across the corner of some, dark where it's open and greyer where
  it's hairline, a patchy dirty halo along it, its arrises broken out here and there to paler fresh concrete; worn down to the stones in places (rounded scaled patches in the concrete's own grit and pebbles), some bays cut
  out and poured again, potholes filled with cold asphalt.
  Both carry the paint (the mat's worn thin over the grit; the militia's rolled on by hand, patchy, never put back
  over a patch, the ghost of an older circle round it) and what the helicopters leave: rubber and scuffs where the
  wheels come down and arcs of it scrubbed where an aircraft was turned on the spot, soot in a fan aft of each
  exhaust, streaked along the blast, oil soaked out round under the gearbox and the engines with a darker tide-line
  where it dried, drips round them, and the spill where the hose comes on (`BuildingAirfield.NOZZLE`),
  and the dust the downwash blows back toward the edges. An old pad has had years more of the soot and oil.
- **Round it:** amber edge lights that glow by night (Mats `beacon`); tie-down rings let into the mat, two with their
  chains still shackled on and lying where they were dropped (`BuildingAirfield._chain_mesh`: links lying flat and
  on edge in turn), or the militia's half-buried tyres, their sidewalls painted white and the blocks of their treads left black; a
  standard windsock (3.6 m sock, 0.9 m throat, five bands, a faded orange) on a 5 m galvanised mast hinged at its
  foot (a militia's is a 48 mm scaffold tube in an old drum of concrete), its thin galvanised throat hoop and a
  second hoop inside it hung from a spine and two stays off the swivel's collar, the sock tapering to half its throat, flying with the weather's wind and filled by its
  breeze (`Fires.BREEZE`, a gust either way): held round between the hoops, and past the frame, the less wind, the
  more it bends over where the air gives out and hangs (some 60 degrees at the tail in a breeze of 0.4), tapering to
  under half its throat, its slack fabric flattening and twisting, creased sharp in three big folds, pinched every
  metre or so and rippling (each ring down it bellied out or drawn in in turn), its normals the folded cloth's own
  so they take the light; the fuel off the pad's side toward the corner the windsock and the flag leave free
  (`BuildingAirfield.fuel_pit`: as far from the H as it can lie inside the 5 m ring the pad keeps clear round its
  footprint, where nothing else may be built (`Defs.PAD_CLEAR`, `World.placement_error`); its tank some 8 m from the
  H, inside a rotor's sweep, where a field refuelling point keeps its tanks tens of metres off): a pillow tank (its welded seams across its top, webbing handles round its flange) in a
  lined pit inside a rounded earth bank 0.6 m high, battered back outside at 50 degrees or so and rounded round its corners, its line
  wandering, clods on its outer face and its foot run out ragged (the earthworks' bank material, grown over
  toward its foot through its UVs as a trench's banks are), the liner rucked up the inside and over the crest under two staggered
  courses of sandbags (`BuildingAirfield._bag_mesh`: the game's bag shape with its seam's welt; their necks tied
  off in tufts, paler where the cloth bunches, all in one mesh, `_bag_necks`), a bag laid round each corner, each bag sized, slumped,
  turned and tied off its own way, in faded olive, hessian brown or coyote, the lower course dirtier; and a pump skid past its end bonded to
  a grounding rod (a militia's faded, rusting drums on a pallet over ground black with spilt fuel, a hand pump in one), the hose run onto the pad to the nozzle on
  its drip pan; a wheeled extinguisher (a militia's sand drum and extinguishers), chocks, and the flag, a draped cloth mesh
  (`BuildingAirfield.flag_mesh`) turned to the wind.

The windsock takes a wind direction in the pad's local space; placed pads use the shared weather wind, so the sock
stays downwind when the pad is rotated.

Render both sides' with `--building-kinds=helipad:0,helipad:1`; in a generated world with
`tools/showcase/helipad-world.gd`; and where each side's commander would put one in the seed 3 battle with
`tests/fixtures/environment-views.gd --capture-set=helipad`.

## The research post

A research post (Structure `research`) is a precast block: its walls are cast concrete panels a quarter of a metre
thick (`WALL_T`) with sealed joints (the `precast` surface, a weathered concrete's warm mid grey: `RESEARCH_WALL`),
built round the band of glazing rather than as one box, so the glazing stands back in a real reveal (`REVEAL`),
under a slab whose edge shows as a band below the parapet. Each panel's two lifting anchors near its top are
grouted over (round mortar patches a shade paler than the grimed wall), the plinth is muddied where the rain splashes it, and the post stands on a concrete apron half a metre wide. `Structure._research_dress` fits it out:
- **The roof:** a parapet with its coping, the coping's outer arris worn round and catching the light; the deck under a mineral felt membrane (the `felt` surface: dull,
  mottled, no aggregate flecks), lapped every metre and turned up the parapet's inside under a bar, with the ponding
  rings, patches and moss of a few winters (`BuildingRoofs.flat_wear` on the felt, its vents left out, its ponds
  with `tide`: broad, soft, ragged grey-brown silt bands where their edges stood, heavier on the low side, a faint
  film inside, rather than the algae of a concrete roof's); scuppers
  through the parapet at two corners to hoppers and downpipes; a hatch on its curb (the felt dressed up its foot, a matte painted lid with two ribs, hinges, a handle
  and hasp), mushroom vents, the air
  conditioner, the guyed mast with the side's flag on its halyard (`Structure._cloth`: a smooth cloth hanging from
  the hoist's top in light air, its folds running down it, faded further than other buildings' flags; the line
  runs from the mast head to its clips and down to a cleat); lightning protection (an air terminal at each corner, tape along the coping, the
  down conductor to a test clamp and an earth pit).
- **The satellite terminal:** a 2.4 m prime-focus dish (`BuildingFittings.dish` with `frame`) on a ballast frame of
  steel sections on rubber pads, weighed down with concrete blocks, and a smaller offset dish on a pole clamped to
  the parapet, aimed the same way. The cables from the big dish and the mast run in a galvanised ladder tray on
  stands (`_tray`) to the hooded entry where they go down through the roof (closed on its weather sides, open
  under its eaves on the two the trays come in from).
- **The walls:** ribbon glazing set a hand back in its reveal over a cast sill that throws the rain clear, laid out
  from the panels' joints (two panes a panel, a mullion at every joint), its grey frames proud of the glass; the
  glass the houses' reflective surface laid in five bands behind the frames (`ribbon` with no `glass`): what it
  mirrors, painted in, the sky lightest high up, the haze, and the dark line of trees across the way at its foot,
  since a mirror shows one flat colour where the sky it catches is even; a venetian blind let down part way
  behind every pane but at most one a side
  (the `glass_blind` surface: the glass's sheen over painted slats a couple of inches apart, each a shade off the
  next, a bottom rail), a pane or two
  left clear onto the dim room; the generator's cable to a switch on the side wall, and from it a conduit under the
  window and up to the gland where it goes in; the building's number stencilled front and back
  (`BuildingFittings.stencil`); grime gathered under the slab (`BuildingWeathering.grime`), never across the glass
  or the door.
- **At the door:** two twelve-foot precast T-walls on a slab (`BuildingDepot.t_wall`: a tapering stem on a foot
  whose top falls to its toes, wider for a tall wall, dull steel lifting loops, form-tie holes and the form's panel line, brown
  rust wandering and thinning down from the loops, mud splashed up the outer face and over the foot, its top
  corners chipped pale across the chamfer and down the face where the crane's chains caught them), darker than the building and set a little out of line; a hood and a lamp over the door, the leaf painted
  with its hinges, lever, kick plate and closer, the step cast with the panels; the post's plate beside it, a red
  band over white stencilled RESTRICTED / NO ENTRY.
- **The generator:** on a concrete pad, in its canopy on skids (its roof a sheet with rolled edges and a drip lip
  turned down, its corners folded, swage lines across its ends), with doors, louvres, the radiator's grille at its
  end, standing proud of the canopy with their dark throats behind the slats, the doors' seams, handles and locks,
  a data plate and its rating stencilled on a door, lifting rails and eyes and a fuel cap on top, its exhaust
  between the rails under a flap rain cap hinged on its mouth, the canopy's roof faded and dusty and blackened round and
  downwind of the stack.

Lettering on buildings (`BuildingFittings.stencil`) is a stencil type of its own (`_stencil_glyph`), not the vehicles'
blocky tactical numbers (`VehicleMarkings`): strokes a seventh of the height, round bowls (arcs) on the figures and
the round capitals, and every stroke that would close an island (0, 6, 8, 9, D, O, R) stopping short, leaving the
bridge that held the card's centre in. Given a `halo` (the colour it's sprayed on), two fainter, wider copies under
the paint are its overspray. One cached flat mesh a text and width.

A dish (`BuildingFittings.dish`, and `wall_dish` on houses) is a turned bowl (`BuildingKit.lathe`, smooth-shaded,
one cached mesh a size: `reflector`) in a matte light grey (`DISH`: a white dish would focus the sun on its feed),
its rim rolled into a bead and its back a shade lighter, its normals leaning out toward the rim as a rounder
shell's would (a dish tilted up shows its back to the roof below, and lit only from there it read near black), a big
one's back framed by four ribs out from the hub. One under half a metre is an offset dish, its LNB on an arm
up from its lower rim; a bigger one is prime focus, deeper, its flared feed horn (a dark mouth in a flange, toward the dish), LNB and finned transmitter held at the focus on
four 25 mm tubular struts, its elevation set by a jack from its pole. `frame` stands it on a ballast frame rather than
through a roof's membrane (flat house roofs' dishes have one too). The post's model is baked, as the concrete
bunker's is, so its stains merge with the rest rather than costing a draw call each. Render the post with
`--building-kinds=research:0,research:1` (`--building-rear` for the back), and in a seed-3 battle from the battle
camera with `--capture-set=research` of `tests/fixtures/environment-views.gd` (a post is put up behind each side's
first base, as its commander would).

## Utility poles

The overhead line's poles (Decor `pole`) are `BuildingUtility.pole`. The wires Decor strings at 7.66 m still meet
the cups of the three pin insulators.
- **The pole** is tapered and creosoted timber, darker where it stands in the ground, under a weather cap. Its
  crossarm sits on two galvanised braces.
- **Fittings**: staggered steps start out of a child's reach, the number plate and the yellow danger plate are at
  eye height, and a bare copper earth wire is stapled flat down the far side into the ground.
- **With its transformer** (Decor `ex` 1), the pole carries a finned tank on a platform of channels, with bushings
  on top, a fuse for each on the crossarm, and its cable clipped flat down the pole into the ground.
- **What comes down a pole** is one plain wire a centimetre or so across, lying on the wood along an edge of it
  (`on_pole`) and straight, as the pole's taper is, with no guard or conduit standing off it. The fixture keeps
  everything below the plates within a couple of centimetres of the pole.

Render them with `--building-kinds=poles`.

## At the kerb

The pieces at the kerb are `BuildingKerbside`'s:
- **A town's street lamp** (`column`): a steel column with its service door, an outreach arm and a cast lantern.
- **A village's lamp** (`pole_lamp`): an enamelled shade on a bracket off a wooden pole.
- **The square's lanterns** (`lantern_post`): a fluted cast post, its ladder bar, a glazed lantern with its roof
  and finial.
- **A pillar hydrant** (`hydrant`): flange, barrel, bonnet, and outlets with chained caps.
- **A stop sign** (`stop_sign`): a 750 mm octagon with die-cut rounded corners, its 25 mm white border and the red
  inside it meeting edge to edge on one plane (`_octagon_mesh`: the red's outline is the border's inner edge point
  for point), the aluminium blank behind them with its edge folded back 22 mm and turned in to a lip that catches
  the light behind it (`stop_blank`), clamped to a galvanised post on two rails across its back (`_rail_and_clamp`:
  one cached channel rail and one cached clamp, a saddle in the rail cradling the post and a strap curved round its
  back, their ears drawn together by a stud either side with its nut, shared by every sign); a sloped cap lipped
  over the post, a concrete collar at its foot. Each one stands a degree or so out of plumb and turned a little on
  its post, and about half are gouged below the word (the piece's generator): ragged cuts through the film to grey
  metal, the film lifted dark along one side, level with the word and clear of it. Its face is `sheeting` (the
  `SHEETING` pattern: a retroreflective film as light grey and deep red as the real film, its prism cells a faint
  lattice up close that fades out before it could shimmer, sun-bleached toward pink in patches, a film of road
  grime and faint rain streaks; no paint to wear through); the blank is `aluminium` and the post, rails and clamps
  `sign_post` (the `MILL` pattern: mottled oxide with chalky blooms and dried rain marks, the sheet's faint rolling
  marks or the zinc's spangle, no relief). The white border carries the road's dirt along its lower edges in two
  ragged bands, widest along the bottom (`_dirty_border`: the lower flats cut into quarters so the width can
  wander, the bands, the white and the red all level and meeting point for point). Both patterns take road spray by
  height over the ground (a dark brown-grey that darkens a red rather than pinking it), so a sign is dirtier toward
  its lower edge, and dust on whatever faces up. STOP is one cached part every sign shares (`stop_letters`, from
  `sign_word`): flat ribbons along each letter's centre line (lines and Bezier curves) in the highway sans road
  signs use, a third of the sign's height, 3 mm proud of the red. The fixture checks it lies in front of the face
  and inside the border, measured in the sign's own frame, that the red meets the border exactly, where the wear
  may lie, and that the post stands on the ground.
- **A parking sign** (`parking_sign`): the P (`sign_word`, the stop sign's type) on a blue panel in a white border,
  and under it the hours plate, two lines of the same type (`_glyph` also draws M, A, h, 1, 8 and a dash) inside a
  thin printed border; both blanks rounded and folded as the stop sign's (`panel_blank`, `_panel_mesh`), their
  white dirtied along the lower edges the same way, each clamped on one of the same rails. The pay stations' P is the same.
- **A mailbox on its post** (`mailbox`), with its flag up or down.
- **The electricity board's cabinet** (`cabinet`), with louvres, doors and a danger plate.

Decor's lenses glow where the lamps' heads hang. Render them with `--building-kinds=kerbside`.

## The vehicle works

The factory's walls are `BuildingFactory.walls`, over the shed the structure's part makes:
- a brick dado to knee height under a concrete coping, stopping either side of the shutter;
- sheeting above it with corner flashings, and a band of glazing high along the sides and back (`BuildingOpenings.ribbon`);
- gutters along the side eaves and a downpipe at each corner;
- at the front, the roller shutter between hazard-painted bollards, and a personnel door with a sheeted canopy;
- gas bottles chained to the back wall and drums down one side.

Its chimney is `BuildingFactory.chimney`: the boiler's flue, a steel stack (`BuildingFittings.steel_stack`) out
through the roof slab in the strip between the last north light and the side eaves, near the back. A sheeted
shed has no brick stack: nothing on a light roof could carry one. The stack stands on a kerb under a storm collar,
in flanged lengths, guyed three ways to blocks on the slab, under a rain cap. Its top is black with soot that runs
down it, and rust weeps from its joints; the smoke comes out of the mouth `chimney` returns. The extract cowls stand
on the north lights' slopes through flashings, and the pipes down the side come out of the wall and go back into it.

Render it with `--building-kinds=factory:0` (add `--building-rear` for the back).

## Pillbox

The Coalition's concrete bunker is `BuildingPillbox`: a pillbox cast in place. Its surface is `shuttered`, concrete
with the print of the plank formwork on its walls (a fine line every 15 cm, each board a shade of its own, rows of
form-tie holes; the `boards` value of the concrete pattern, faded out with distance).
- **`walls`** draws the structure's wall parts themselves, since they are what stops the bullets: as plain boxes that
  meet flush (one pour, no seam between them), the four at the outer corners cut back 0.3 m (`CHAMFER`). The fixture
  checks they fill every part but for that chamfer. Inside, the faces, floor and ceiling are dark, so a slit or the
  doorway looks into the gloom of the room.
- **`roof`**: the slab, half a metre thick at its edge and 0.66 m at the crown, 0.2 m over the walls, its corners cut back with theirs, its top edge
  chamfered and its top falling from the crown (`CROWN`, `SLAB_TOP`) to every edge. Moss grows in patches on the
  crown (one stain over all of it, so no patch's rim lies over another's). On the crown stand a cast steel
  observation cupola in a concrete collar, vision slits round its front and a periscope through it; the escape hatch
  on its kerb; and a mushroom vent cowl.
- **`embrasure`**, on each slit's outer face: a frame `EMBRASURE` deep whose mouth splays out from the slit (the
  hood's underside rises, the sill falls, the cheeks open out), and steel angle on the slit's lips.
- **`door`**: the steel doors at the back stand open, folded flat against the wall either side, so the way in is
  clear for the men who garrison it; **`step_irons`** go up the back wall to the roof.
- **`weather`**: the grime of a season under the slab and runs down from its edge, the splash and weeds at the foot of
  the back wall (earth is banked against the rest), and bullet strikes round the slits.

`solid` lofts the convex outlines the walls' corners, the slab and the cheeks are cut from, cached per shape. The
bunker bakes (`Structure.BAKED`'s path) so its stains merge with the rest of it rather than drawing one by one.
Render it with `--building-kinds=bunker` (add `--building-rear` for the door side).

## The water tower

A town's water tower is `BuildingLandmarks.water_tower`, standing where Decor's `water_tower` stands:
- **The legs:** four round columns splayed out to concrete piers, two tiers of struts with crossed tension rods and
  turnbuckles between them, the riser pipe up the middle.
- **The tank:** on its ring girder, with a catwalk and railing round its foot, its plates in riveted bands with rust
  weeping from the top seam, under a cone roof with a hatch, a vent and a finial.
- **The ladders:** one up a leg in its safety cage to the catwalk, another up the tank to the roof.

Render it with `--building-kinds=water_tower`.

## Crate stacks

The cover crate stacks (structure `crates`) are `BuildingCargo.stack`, drawn inside the boxes their parts give for
cover: variant 0 is one pallet load, variant 1 two loads side by side with a crate hoisted onto the left one.
- **A load** is a low crate with two ammunition boxes on it, three layers of ammunition boxes (the top one laid
  across to tie the stack), or a tall crate, each on its pallet; on the long stack a box is sometimes left on top
  of the right-hand load.
- **`shipping_crate`**: boards inside a frame of battens, a brace corner to corner across each long face, cleats
  over the lid, two steel bands, and the lot number and this-way-up arrows stencilled on the ends (black on bare
  pine; pale on the third painted olive drab).
- **`ammo_box`**: sharp-edged painted boards, the lid a shade lighter, hasps and hinges, rope handles through end
  cleats, the lot number and the yellow band of high explosive on the front.

Each crate's battens, bands, ironwork, rope and stencil are one cached mesh per size, so a stack is a few dozen
parts in its bake. Render them with `--building-kinds=crates:-1:0,crates:-1:1`.

## Who uses what

| Component | Users |
| --- | --- |
| `BuildingWalls.face` | House walls (rendered, brick, stone), barracks (weatherboard), factory (sheet), research post (precast) |
| `BuildingWalls.coping`, `plinth`, `joints` | Garden walls (field stone finished with stones on edge, brick-on-edge over a blue-brick base), compound walls, flat-roof parapets, bridge parapets |
| `BuildingOpenings.window` | House windows (louvred or boarded shutters, cracked panes), barracks windows |
| `BuildingOpenings.doorway`, `leaf` | House doors (panelled, now and then a hood), barracks (ledged double doors), research post and bunker (steel) |
| `BuildingOpenings.roller_door`, `ribbon` | Factory shutter; research post glazing |
| `BuildingRoofs.gable`, `hip` | House roofs (tile: about a third hipped), barracks (sheet) |
| `BuildingRoofs.flat`, `mono`, `canopy`, `sawtooth` | Flat house roofs; watchtower roof; barracks porch and house door hoods; factory north lights |
| `BuildingFittings` rainwater goods | Every pitched and flat house roof, the barracks, the boat shed |
| `BuildingFittings.chimney`, `flue`, `stack`, `steel_stack`, `pipe` | House chimneys; barracks stove, bunker vent, factory cowls, generator exhaust; the components sheet's brick works chimney; the factory's boiler stack and pipe runs |
| `BuildingFittings` plant | Flat roofs, barracks and research post (air conditioners, water tanks, dishes on poles, walls and ballast frames) |
| `BuildingFittings.mast`, `whip`, `flagpole`, `lamp` | FOB, research post and HQ command post masts; FOB, bunker and HQ signals aerials; town dump, barracks, HQ, Coalition dock flagpoles; bridge and quay lamps |
| `BuildingFittings.drum`, `crate`, `pallet` | FOB, HQ yard, town dumps, barracks, barricades, ammunition caches, the dock |
| `BuildingFittings.bollard` | The cast-iron bollards where the town square meets its streets (Decor `bollard`) |
| `BuildingDepot.t_wall` | The research post's blast wall |
| `BuildingUtility.pole` | The overhead line's poles and pole transformers (Decor) |
| `BuildingFactory.walls`, `chimney` | The factory (vehicle works) |
| `BuildingPillbox.walls`, `roof`, `embrasure`, `door`, `weather` | The Coalition's concrete bunker |
| `BuildingCargo.stack`, `shipping_crate`, `ammo_box`, `pallet_load`, `ammo_row` | Cover crate stacks, the town's supply dumps, the FOB's stores |
| `BuildingWire` | Mast guys, tent, tarp, camouflage-net and FOB net guy ropes, utility-pole insulators, power-line sag (Decor), barbed strands (also the concertina), compound-wall wire |

The FOB's command post is `WorksModels.command_post`, built over the block its part gives:
- twelve tall HESCO cells (`_hesco` with `h` 2.0) in a square four to a side, with one cell left out at the back
  as the way in (`skip`) behind a baffle of bags;
- a roof of sheets on timber bearers under a burst layer of bags.

Specialised construction stays with its builder: the dock's boat shed frame and jetty, trench kit, the
concertina's coils, sandbags, HESCO cells, the camouflage net itself, trees, cars and wrecks.

## Checking

`node --test tests/scenes-world.test.mjs` (from `tests/`, with `GODOT` set) runs
`tests/unit/building_components.gd`: every component builds finite geometry as nodes and into a bake, a
doorway's passage and a window's openings are clear of their dressing, shared shapes are shared, house walls and
garden walls stay batchable, and every building kind and scenery kind still builds its model.

To look at them, render the studio stage off-screen:

```
godot --path . tools/showcase/building-surfaces.tscn -- --building-out=/tmp/buildings --offscreen
godot --path . tools/showcase/building-surfaces.tscn -- --building-out=/tmp/parts --building-components --offscreen
```

`--building-single` gives one 1600×900 close-up per subject, `--building-rear` the back quarter, `--building-night`
the lamps lit with the sun down (`house_open` shows a house without its roof, as when men are inside, and
`house_ruin` a ruin with walls down), and
`--building-kinds=` a selection: the named subjects (`house_pitched`, `house_flat`, `house_window`, `barracks`,
...), any structure as `kind:side[:variant]`, or with `--building-components` the parts (`wall_brick`,
`roof_sheet`, `window_shutters`, `door_steel`, `gutter_downpipe`, `wire_topping`, ...). The stage builds the
same preview models as the Field Manual, so it renders the same subject on two revisions. For buildings in
place, `tests/fixtures/environment-views.gd` with `--capture-set=town` (see `tools/showcase/README.md`).
