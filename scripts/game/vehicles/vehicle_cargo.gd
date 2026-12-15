class_name VehicleCargo
extends RefCounted
## Supports and restraints use declared load bounds; the load and any draped
## cover remain owned by the family and VehicleCloth.

const X90 := Vector3(PI / 2, 0, 0)

## What crews' own bags, bedrolls and tarps come in besides the issue colour a
## family gives them: olive drab, ranger green, coyote brown, khaki, foliage
## grey and black. A platoon's kit is never one colour.
const KIT_CLOTH: Array[Color] = [Color(0.30, 0.32, 0.22), Color(0.23, 0.26, 0.19), Color(0.43, 0.35, 0.24), Color(0.50, 0.45, 0.33), Color(0.34, 0.36, 0.28), Color(0.11, 0.11, 0.10)]
## Painted cans and boxes from other depots: olive, dark green, sand and a
## faded grey-green.
const KIT_PAINT: Array[Color] = [Color(0.30, 0.32, 0.22), Color(0.21, 0.25, 0.17), Color(0.46, 0.40, 0.28), Color(0.33, 0.35, 0.30)]
## Tarpaulins thrown over a load: olive, faded green, khaki and dark green.
const KIT_TARP: Array[Color] = [Color(0.30, 0.32, 0.23), Color(0.36, 0.38, 0.29), Color(0.44, 0.40, 0.30), Color(0.24, 0.27, 0.20)]
## PVC-coated tarpaulins as they're issued for lashing over pallets: olive
## drab, a darker olive, coyote tan and a brown khaki, each a little warmer
## than the kit's canvas, since the coating's sheen greys a colour toward the
## sky's.
const TARP_DRAB: Array[Color] = [Color(0.31, 0.32, 0.20), Color(0.24, 0.25, 0.16), Color(0.45, 0.41, 0.30), Color(0.37, 0.33, 0.23)]
## Canvas covers from the depot: the tarpaulins' shades and the two desert
## khakis duck is issued in (a sand duck and a yellower one), which no hull
## paint quite matches.
const KIT_CANVAS: Array[Color] = [Color(0.30, 0.32, 0.23), Color(0.36, 0.38, 0.29), Color(0.44, 0.40, 0.30), Color(0.24, 0.27, 0.20), Color(0.52, 0.46, 0.33), Color(0.47, 0.43, 0.28)]
## Cotton duck as it comes off the loom, proofed: a khaki a little yellower
## and greener than any paint, which every canvas cover leans toward.
const DUCK := Color(0.45, 0.42, 0.29)
## Ratchet-strap webbing: olive, tan and black.
const KIT_STRAP: Array[Color] = [Color(0.28, 0.26, 0.2), Color(0.47, 0.41, 0.29), Color(0.1, 0.1, 0.09)]
## 200-litre drums as a depot refills and swaps them: olive, a darker green,
## black, a lubricant blue and red oxide primer. A load of drums is never one
## paint.
const KIT_DRUM: Array[Color] = [Color(0.28, 0.31, 0.22), Color(0.18, 0.22, 0.16), Color(0.11, 0.11, 0.105), Color(0.19, 0.23, 0.29), Color(0.38, 0.20, 0.14)]


## The crew's own load. Every crew stows its kit its own way: whose rucksack
## went in which basket, which depot a tarp or a can came from, how many boxes
## are left. A generator drawn from the vehicle's kit seed
## (VehicleModels.kit_seed) and the item's place on the model, so a seed lays
## a vehicle's load out exactly, on every peer alike, and the next vehicle of
## its kind carries another; null where the model carries the builders' one
## load (scenery and wrecks, which are shared by kind). `salt` keeps two
## builders at one place apart. The place is rounded to 2 cm, so a peer's last
## bit of rounding can't pick another load.
static func kit(k: VehicleModels, parent: Node3D, at: Vector3, salt: int) -> RandomNumberGenerator:
	if k.kit_seed < 0:
		return null
	var p := at
	var n := parent
	while n != null and n != k.root:
		p = n.transform * p
		n = n.get_parent() as Node3D
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([k.kit_seed, salt, roundi(p.x * 50.0), roundi(p.y * 50.0), roundi(p.z * 50.0)])
	return rng


## A colour for one item of a crew's load: by `keep` the chance, the issue
## colour `col`, else one of `palette`; either a shade lighter or darker than
## the next item's (newer, or sun-faded toward a pale grey-khaki). A colour
## that isn't a drab (a red civilian can) only changes shade.
static func kit_colour(rng: RandomNumberGenerator, col: Color, palette: Array[Color], keep := 0.5) -> Color:
	var drab := col.s < 0.55 and (col.h > 0.06 and col.h < 0.36 or col.s < 0.12)
	var c := col if not drab or rng.randf() < keep else palette[rng.randi_range(0, palette.size() - 1)]
	var shade := rng.randf_range(-0.08, 0.08)
	c = c.lightened(shade) if shade > 0.0 else c.darkened(-shade)
	return c.lerp(Color(0.55, 0.53, 0.46), rng.randf_range(0.0, 0.12)) if drab else c


## A truck's canvas tilt: the same issue shade on most, but a tilt is replaced
## when it's torn, so some trucks in a column wear a newer or another depot's,
## and the old ones fade. One colour for the whole tilt (its cloth, its bows'
## lashing, its rolled flap), drawn once by the family; `col` where the model
## carries the builders' one load.
## Canvas is another stuff from the hull's paint, so even an issue tilt is
## cut from duck, not painted: it keeps only part of the paint's shade and
## leans toward the duck's khaki, so from above the tilt reads apart from the
## cab, and two trucks in three wear a canvas of another lot.
static func tilt_colour(k: VehicleModels, parent: Node3D, col: Color) -> Color:
	var rng := kit(k, parent, Vector3.ZERO, 9)
	if rng == null:
		return col
	# (a wreck's keeps the shade it always had)
	if k.wreck:
		return kit_colour(rng, col, KIT_TARP, 0.6)
	# (Proofed duck is wax-dressed and weathers darker, not chalkier: leaned
	# a third of the way to the raw duck and left at its value, the cover
	# read from above as a pale khaki sheet beside the cab, paler than the
	# drab tilts it replaced. A touch of the duck and a shade down keeps it
	# its own stuff at about the hull's value, the roof's sun-fading, see
	# VehicleCloth._tilt, lifting it from there.)
	return kit_colour(rng, col, KIT_CANVAS, 0.3).lerp(DUCK, 0.12).darkened(0.13)


static func pallet(k: VehicleModels, parent: Node3D, base: Vector3, size: Vector2, height := 0.1) -> void:
	for side: float in [-1.0, 0.0, 1.0]:
		for z: float in [-0.37, 0.0, 0.37]:
			k._box(parent, Vector3(size.x * 0.13, height * 0.50, size.y * 0.23), base + Vector3(side * size.x * 0.38, height * 0.40, z * size.y), "wood_dark")
		k._box(parent, Vector3(size.x * 0.13, height * 0.15, size.y), base + Vector3(side * size.x * 0.38, height * 0.075, 0), "wood")
	for i in 5:
		k._box(parent, Vector3(size.x, height * 0.35, size.y * 0.17), base + Vector3(0, height * 0.825, lerpf(-size.y * 0.4, size.y * 0.4, i / 4.0)), "wood")

## Laid rope as civilians and irregulars lash a load: natural manila, blue and
## yellow polypropylene, and old line gone grey.
const KIT_ROPE: Array[Color] = [Color(0.52, 0.45, 0.32), Color(0.17, 0.27, 0.45), Color(0.6, 0.5, 0.2), Color(0.5, 0.5, 0.46)]

## Ratchet straps over a load: `base` the middle of its foot, `size` the load,
## one strap at each z of `offsets`. Each is webbing (VehicleCloth.strap) that
## lies on the load: up one side from the anchor at its foot, folded over the
## top edges (`corner` the bevel they round, by default the one Res.box gives a
## box that size) and down the other, hooked at both feet, with one ratchet
## (VehicleCloth.ratchet) on one side, as a real strap has, and its loose tail
## hanging from it. A crew lashes with whatever straps it has: on a vehicle
## with a load of its own (VehicleCargo.kit) they may be olive, tan or black,
## and each strap's ratchet ends up on whichever side it was pulled from. A
## civilian's or an irregular's load (the automotive family) is roped down
## instead (VehicleCloth.rope), drawn tight with a trucker's hitch.
static func restraints(k: VehicleModels, parent: Node3D, base: Vector3, size: Vector3, offsets: Array, width := 0.045, col := Color(0.28, 0.26, 0.2), corner := -1.0) -> void:
	var rng := kit(k, parent, base, 5)
	var roped := k.surface_family == "automotive"
	if rng != null:
		col = kit_colour(rng, col, KIT_STRAP, 0.5)
	var line := KIT_ROPE[rng.randi_range(0, KIT_ROPE.size() - 1)] if roped and rng != null else KIT_ROPE[0]
	var c := corner if corner >= 0.0 else clampf(minf(size.x, size.y) * 0.16, 0.0025, 0.035)
	# (the webbing, or the rope's middle, lies this far off the load's faces)
	var t := 0.006 if roped else 0.004
	var hx := size.x * 0.5
	# Issue ratchets are blacked; a civilian's are bright zinc.
	var metal := Color(0.5, 0.5, 0.48) if roped else Color(0.27, 0.28, 0.26)
	for n in offsets.size():
		var at := base + Vector3(0, 0, float(offsets[n]))
		var side := (-1.0 if rng.randf() < 0.5 else 1.0) if rng != null else (1.0 if n % 2 == 0 else -1.0)
		# the ratchet (or the hitch) a third of the way up the side, in reach
		var lift := clampf(size.y * 0.4, 0.09, 0.32)
		var path := [at + Vector3(-hx - t, 0.03, 0), at + Vector3(-hx - t, size.y - c, 0), at + Vector3(-hx + c, size.y + t, 0), at + Vector3(hx - c, size.y + t, 0), at + Vector3(hx + t, size.y - c, 0), at + Vector3(hx + t, 0.03, 0)]
		if roped:
			# The hitch: a loop tied in the standing part, the running end down
			# through the anchor and back up through the loop, pulled tight and
			# tied off, so the line runs doubled below the knot.
			var knot := at + Vector3(side * (hx + t), lift, 0)
			path.insert(5 if side > 0.0 else 1, knot)
			VehicleCloth.rope(k, parent, path, t, line, [5 if side > 0.0 else 1])
			VehicleCloth.rope(k, parent, [knot + Vector3(side * 0.004, -0.012, 0.014), at + Vector3(side * (hx + t + 0.004), 0.03, 0.014)], t, line)
		else:
			# (a crew's straps come from more than one lot: now and then one
			# of another colour, or newer or more faded than the rest)
			var webbing := kit_colour(rng, col, KIT_STRAP, 0.0) if rng != null and rng.randf() < 0.3 else col
			VehicleCloth.strap(k, parent, path, width, webbing, Vector3.BACK, t)
			if size.y - c > lift + 0.08:
				var tail := clampf(lift - 0.06, 0.03, 0.18) * (rng.randf_range(0.6, 1.0) if rng != null else 0.85)
				VehicleCloth.ratchet(k, parent, at + Vector3(side * (hx + t + 0.002), lift, 0), Vector3(side, 0, 0), Vector3.UP, width, webbing, metal, tail)
			for e: float in [-1.0, 1.0]:
				# the flat hook at each end, over the anchor
				k._add(parent, VehicleEquipment._plate(Vector3(0.006, 0.05, snappedf(width + 0.006, 0.005))), "steel", metal, at + Vector3(e * (hx + t + 0.004), 0.05, 0), Vector3.ZERO, Vector3.ONE, false)
		for e: float in [-1.0, 1.0]:
			VehicleBody.fastener(k, parent, at + Vector3(e * (hx + t), 0.03, 0), Vector3(e, 0, 0), minf(0.012, width * 0.25))


static var _rings := {}

## A small forged tie-down ring, lying in the XZ plane (cached by size).
## `slices` round the ring and `sides` round its wire: a ring of centimetre wire
## a hand across reads as a ring with eight and three.
static func _ring(radius: float, wire: float, slices := 10, sides := 4) -> TorusMesh:
	var key := Vector4(radius, wire, slices, sides)
	if not _rings.has(key):
		var ring := TorusMesh.new()
		ring.inner_radius = radius - wire
		ring.outer_radius = radius + wire
		ring.rings = slices
		ring.ring_segments = sides
		_rings[key] = ring
	return _rings[key]


## Truck cargo bed (dropside or flatbed body) in the parent's coordinates: the
## deck from `z0` (its front edge, behind the cab) to `z1` (the tail), `width`
## across its outer edges, its load surface at `floor_y`, `deck` thick (plank
## joins on a wood deck, plate seams on a steel one); `deck_mat` / `deck_col`
## finish it in place of `mat` / `col` when given. `subframe` = (runner centre
## x, depth under the deck, runner width) adds the runners that seat the body
## on the chassis rails, cross bearers out to the edges and bolted shear plates
## (zero for none). Rub rails run under both deck edges, tie-down rings hung
## from them. `sides` > 0 hinges dropsides that tall (their folded top rails
## included) on the deck edges, with a tailgate between them, bottom hinges and
## top catches, `board` thick; `posts` stake posts a side stand in pockets on
## the rub rails, spread from front to tail (a flat deck keeps just the
## pockets). `headboard` > 0 stands a capped bulkhead that tall on the front
## edge, and `guard` > 0 a cab guard of bars that much higher over it. All of
## it stays within the deck's width plus 4 cm a side and z0..z1 but for 3 cm
## of tailgate hinges. Loads, benches, canopy and bows, lamps, bumper and
## mudguards stay with the caller.
static func flatbed(k: VehicleModels, parent: Node3D, z0: float, z1: float, width: float, floor_y: float, mat: String, col: Variant = null, sides := 0.0, posts := 0, headboard := 0.0, guard := 0.0, deck := 0.12, deck_mat := "", deck_col: Variant = null, subframe := Vector3.ZERO, board := 0.05) -> void:
	var length := z1 - z0
	var zc := (z0 + z1) * 0.5
	var hw := width * 0.5
	var dm := deck_mat if deck_mat != "" else mat
	var dc: Variant = deck_col if deck_mat != "" else col
	var dark: Variant = (col as Color).darkened(0.18) if col is Color else (null as Variant)
	k._box(parent, Vector3(width, deck, length), Vector3(0, floor_y - deck * 0.5, zc), dm, dc)
	if VehicleMaterials.profile(dm, k.surface_family) == "wood":
		# Hardwood planks laid lengthwise, their joins about 20 cm apart.
		var planks := maxi(3, roundi(width / 0.2))
		for i in range(1, planks):
			k._box(parent, Vector3(0.008, 0.004, length - 0.04), Vector3(lerpf(-hw, hw, float(i) / planks), floor_y + 0.001, zc), "plain_dark", null, Vector3.ZERO, false)
	else:
		# Welded plate seams across a steel deck (on a deck of its own finish,
		# a shade under the deck's: in the sides' paint they drew lines paler
		# than a floor darkened for the shade under a tilt).
		var plates := maxi(2, roundi(length / 1.25))
		var seam_mat := mat
		var seam_col: Variant = dark
		if deck_mat != "" and deck_col is Color and not k.wreck:
			seam_mat = dm
			seam_col = (deck_col as Color).darkened(0.2)
		for i in range(1, plates):
			k._box(parent, Vector3(width - 0.06, 0.004, 0.01), Vector3(0, floor_y + 0.001, lerpf(z0, z1, float(i) / plates)), seam_mat, seam_col, Vector3.ZERO, false)
	# The rub rails: pressed channels proud of both deck edges, a sill at the tail.
	for s: float in [-1.0, 1.0]:
		k._box(parent, Vector3(0.02, deck * 0.92, length), Vector3(s * (hw + 0.01), floor_y - deck * 0.5, zc), mat, col)
	k._add(parent, VehicleEquipment._plate(Vector3(width, deck * 0.7, 0.012)), mat, dark, Vector3(0, floor_y - deck * 0.55, z1 - 0.006), Vector3.ZERO, Vector3.ONE, false)
	if subframe.y > 0.0:
		var under := floor_y - deck
		for s: float in [-1.0, 1.0]:
			k._box(parent, Vector3(subframe.z, subframe.y, length - 0.1), Vector3(s * subframe.x, under - subframe.y * 0.5, zc), "gunmetal_w")
			# Shear plates bolting the runners to the chassis rails below.
			var plates := maxi(2, roundi(length / 2.0))
			for i in plates:
				var z := lerpf(z0 + length * 0.12, z1 - length * 0.12, float(i) / maxi(1, plates - 1))
				var x := s * (subframe.x + subframe.z * 0.5 + 0.004)
				k._box(parent, Vector3(0.008, subframe.y * 0.9, 0.14), Vector3(x, under - subframe.y * 0.5, z), "gunmetal_w", null, Vector3.ZERO, false)
				VehicleBody.fastener(k, parent, Vector3(x + s * 0.004, under - subframe.y * 0.5, z), Vector3(s, 0, 0), 0.012)
		# The cross bearers under the deck show only their undersides, between
		# the rub rails: plain bars.
		var bearers := maxi(2, ceili(length / 0.9)) + 1
		for i in bearers:
			var z := lerpf(z0 + 0.05, z1 - 0.05, float(i) / (bearers - 1))
			k._add(parent, VehicleEquipment._plate(Vector3(width - 0.04, subframe.y * 0.5, 0.06)), "gunmetal_w", null, Vector3(0, under - subframe.y * 0.25, z))
	# Tie-down rings hang from the rub rails between the stake posts, each from
	# a centimetre-thick plain bracket.
	var ring := _ring(0.026, 0.0045, 8, 3)
	var bracket := VehicleEquipment._plate(Vector3(0.012, 0.03, 0.05))
	var rings := maxi(2, roundi(length / 1.0))
	for s: float in [-1.0, 1.0]:
		for i in rings:
			var z := lerpf(z0, z1, (i + 0.5) / rings)
			var x := s * (hw + 0.021)
			k._add(parent, bracket, "steel", null, Vector3(x, floor_y - deck * 0.85, z), Vector3.ZERO, Vector3.ONE, false)
			k._add(parent, ring, "steel", null, Vector3(x + s * 0.004, floor_y - deck - 0.018, z), Vector3(0, 0, PI / 2), Vector3.ONE, false)
	var top := floor_y + sides
	var head := 0.0
	if headboard > 0.0:
		head = board + 0.01
		var hz := z0 + head * 0.5
		var panel := maxf(0.02, headboard - 0.035)
		VehicleCargo.sideboard(k, parent, Vector3(width - 0.02, panel, head), Vector3(0, floor_y + panel * 0.5, hz), mat, col, Vector3.ZERO, 2)
		k._box(parent, Vector3(width, 0.035, head + 0.02), Vector3(0, floor_y + headboard - 0.0175, hz), mat, dark)
		for s: float in [-1.0, 1.0]:
			k._box(parent, Vector3(0.06, headboard, head + 0.02), Vector3(s * (hw - 0.03), floor_y + headboard * 0.5, hz), mat, dark)
		if guard > 0.0:
			# The cab guard: bars welded between the headboard's top and a rail.
			var y0 := floor_y + headboard
			var bars := maxi(3, roundi(width / 0.5) + 1)
			for i in bars:
				var x := lerpf(-hw + 0.03, hw - 0.03, float(i) / (bars - 1))
				var post := 0.055 if i == 0 or i == bars - 1 else 0.04
				k._box(parent, Vector3(post, guard, post), Vector3(x, y0 + guard * 0.5, hz), mat, col)
			k._box(parent, Vector3(width, 0.05, 0.06), Vector3(0, y0 + guard - 0.025, hz), mat, col)
			k._box(parent, Vector3(width - 0.06, 0.035, 0.035), Vector3(0, y0 + guard * 0.45, hz), mat, col, Vector3.ZERO, false)
	# Stake pockets and catches are 2 cm plates welded on: plain.
	var pocket := VehicleEquipment._plate(Vector3(0.02, deck * 0.9, 0.09))
	if sides <= 0.0:
		# A flat deck keeps its stake pockets for removable stakes.
		for s: float in [-1.0, 1.0]:
			for i in maxi(0, posts):
				var z := lerpf(z0 + head + 0.035, z1 - 0.035, float(i) / maxi(1, posts - 1)) if posts > 1 else zc
				k._add(parent, pocket, "gunmetal_w", null, Vector3(s * (hw + 0.03), floor_y - deck * 0.5, z), Vector3.ZERO, Vector3.ONE, false)
		return
	# Dropsides: one leaf a side between the headboard and the tail, hinged on
	# the rub rail, latched to the stake posts at the top.
	var sz0 := z0 + head
	var sl := z1 - sz0
	var sc := (sz0 + z1) * 0.5
	var hinges := maxi(2, roundi(sl / 1.2))
	var leaf := maxf(0.02, sides - 0.035)
	for s: float in [-1.0, 1.0]:
		var x := s * (hw - board * 0.5)
		VehicleCargo.sideboard(k, parent, Vector3(board, leaf, sl), Vector3(x, floor_y + leaf * 0.5, sc), mat, col, Vector3.ZERO, 0)
		k._box(parent, Vector3(board + 0.02, 0.035, sl), Vector3(x, top - 0.0175, sc), mat, dark)
		for i in hinges:
			var z := lerpf(sz0 + 0.25, z1 - 0.25, float(i) / (hinges - 1))
			VehicleEquipment._cyl(k, parent, 0.016, 0.016, 0.1, Vector3(s * (hw + 0.012), floor_y + 0.012, z), X90, "steel", null, 6, false)
			k._box(parent, Vector3(0.006, 0.12, 0.05), Vector3(s * (hw + 0.003), floor_y + 0.07, z), "gunmetal_w", null, Vector3.ZERO, false)
		for i in maxi(0, posts):
			var z := lerpf(sz0 + 0.035, z1 - 0.035, float(i) / maxi(1, posts - 1)) if posts > 1 else sc
			k._box(parent, Vector3(0.04, sides + deck * 0.8, 0.06), Vector3(s * (hw + 0.018), floor_y + (sides - deck * 0.8) * 0.5, z), mat, dark)
			# The stake pocket on the rub rail, and the leaf's catch on the post.
			k._add(parent, pocket, "gunmetal_w", null, Vector3(s * (hw + 0.03), floor_y - deck * 0.5, z), Vector3.ZERO, Vector3.ONE, false)
			if i > 0 and i < posts - 1:
				for dz: float in [-1.0, 1.0]:
					k._add(parent, VehicleEquipment._plate(Vector3(0.02, 0.05, 0.05)), "gunmetal_w", null, Vector3(s * (hw + 0.008), top - 0.07, z + dz * 0.07), Vector3.ZERO, Vector3.ONE, false)
	# The tailgate between the dropsides: hinged along its foot, its two top
	# catches on the sides' ends.
	var tz := z1 - board * 0.5
	VehicleCargo.sideboard(k, parent, Vector3(width - board * 2.0, leaf, board), Vector3(0, floor_y + leaf * 0.5, tz), mat, col, Vector3.ZERO, 2)
	k._box(parent, Vector3(width - board * 2.0, 0.035, board + 0.02), Vector3(0, top - 0.0175, tz), mat, dark)
	for s: float in [-1.0, 1.0]:
		VehicleEquipment._cyl(k, parent, 0.016, 0.016, 0.12, Vector3(s * width * 0.3, floor_y + 0.006, z1 + 0.012), Vector3(0, 0, PI / 2), "steel", null, 6, false)
		k._box(parent, Vector3(0.05, 0.12, 0.006), Vector3(s * width * 0.3, floor_y + 0.07, z1 + 0.003), "gunmetal_w", null, Vector3.ZERO, false)
		k._add(parent, VehicleEquipment._plate(Vector3(0.07, 0.05, 0.02)), "gunmetal_w", null, Vector3(s * (hw - board - 0.04), top - 0.07, z1 + 0.01), Vector3.ZERO, Vector3.ONE, false)


## Box body on a truck bed (van box, workshop or ambulance shelter, kung):
## the box from `z0` (front) to `z1` (rear), `width` across, standing on
## `floor_y` with its roof at `roof_y`, in the parent's coordinates. `corner`
## chamfers its four upright edges and `roof` the roof's edge (zero for square
## ones). Corner extrusions, a bottom rail and a roof drip rail round it,
## `ribs` upright ribs a side (-1 spaces them about 95 cm apart, 0 leaves the
## sides plain for the caller's shutters and windows), `vents` low square
## vents along the roof (a wreck's mushroom caps) and clearance markers at the
## roof's corners (their lenses gone on a wreck); a body with a rounded roof
## edge is a military ISO shelter, with a corner casting at each of its eight
## corners. `door` is the rear door opening, its centre (x, y) on the
## rear face and its size (a zero size fills the face); `leaves` 2 hangs a pair
## of doors there, 1 or -1 one leaf hinged on its +X or -X edge, 0 none (see
## body_door). A nonzero `ladder` puts a rung ladder up the rear face at that
## x. Stays within the box but for 4 cm of markers and rails a side, 9 cm of
## ladder at the back, 2 cm of corner castings and 6 cm of vents on the roof
## (17 cm on a wreck). Windows, crosses, side
## doors (body_door), roller shutters (roller_shutter), crane, awning and roof
## plant stay with the caller.
static func shelter(k: VehicleModels, parent: Node3D, z0: float, z1: float, width: float, floor_y: float, roof_y: float, mat: String, col: Variant = null, door := Rect2(), leaves := 2, ribs := -1, corner := 0.05, roof := 0.0, ladder := 0.0, vents := 2) -> void:
	var hw := width * 0.5
	var height := roof_y - floor_y
	var length := z1 - z0
	var zc := (z0 + z1) * 0.5
	var c := clampf(corner, 0.0, minf(hw, length * 0.5) * 0.3)
	var rc := clampf(roof, 0.0, minf(height * 0.3, minf(hw, length * 0.5) * 0.3))
	var dark: Variant = (col as Color).darkened(0.12) if col is Color else (null as Variant)
	var rings := [_plan(hw, z0, z1, c, floor_y)]
	if rc > 0.0:
		rings.append(_plan(hw, z0, z1, c, roof_y - rc))
		rings.append(_plan(hw - rc, z0 + rc, z1 - rc, c, roof_y))
	else:
		rings.append(_plan(hw, z0, z1, c, roof_y))
	k._add(parent, VehicleModels.solid(rings, "cargo_shelter_%.3f_%.3f_%.3f_%.3f_%.3f_%.3f_%.3f" % [z0, z1, width, floor_y, roof_y, c, rc]), mat, col, Vector3.ZERO)
	var wall := height - rc
	# Corner extrusions: angle sections over the four upright edges.
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var z := zc + e * length * 0.5
			if c > 0.0:
				var at := Vector3(s * (hw - c * 0.5), floor_y + wall * 0.5, z - e * c * 0.5) + Vector3(s, 0, e).normalized() * 0.008
				k._box(parent, Vector3(c * 1.414 + 0.03, wall, 0.016), at, mat, dark, Vector3(0, s * e * PI / 4, 0))
			else:
				k._box(parent, Vector3(0.05, wall, 0.012), Vector3(s * (hw - 0.025), floor_y + wall * 0.5, z + e * 0.006), mat, dark)
				k._box(parent, Vector3(0.012, wall, 0.05), Vector3(s * (hw + 0.006), floor_y + wall * 0.5, z - e * 0.025), mat, dark)
	# The bottom rail and the roof's drip rail along both sides and the ends.
	# The bottom rail stands 2.8 cm proud, past the 2 cm of a door leaf, so a
	# door hung down to the floor sits behind it as behind a sill.
	for s: float in [-1.0, 1.0]:
		k._box(parent, Vector3(0.028, 0.07, length - c * 2.0), Vector3(s * (hw + 0.014), floor_y + 0.035, zc), "gunmetal_w")
		k._box(parent, Vector3(0.022, 0.025, length - c * 2.0), Vector3(s * (hw + 0.011), roof_y - rc - 0.02, zc), mat, dark)
		k._box(parent, Vector3(width - c * 2.0, 0.025, 0.022), Vector3(0, roof_y - rc - 0.02, zc + s * (length * 0.5 + 0.011)), mat, dark)
	k._box(parent, Vector3(width - c * 2.0, 0.07, 0.028), Vector3(0, floor_y + 0.035, z1 + 0.014), "gunmetal_w")
	if rc <= 0.0 and not k.wreck:
		# A square-roofed box body (a civilian van body's GRP panels) is
		# framed in aluminium: a capping rail over the roof's edges, catching
		# the light round its top, and a rub rail along each side at the
		# height a loading bay's dock or a passing branch would strike it,
		# standing clear of the panel ribs (a wreck's stays as it was).
		for s: float in [-1.0, 1.0]:
			k._box(parent, Vector3(0.032, 0.034, length - c * 2.0), Vector3(s * (hw - 0.004), roof_y + 0.007, zc), "gunmetal_w")
			k._box(parent, Vector3(width - c * 2.0, 0.034, 0.032), Vector3(0, roof_y + 0.007, zc + s * (length * 0.5 - 0.004)), "gunmetal_w")
			k._box(parent, Vector3(0.02, 0.06, length - c * 2.0 - 0.04), Vector3(s * (hw + 0.024), floor_y + 0.42, zc), "gunmetal_w")
	var count := ribs if ribs >= 0 else maxi(1, roundi(length / 0.95)) - 1
	for s: float in [-1.0, 1.0]:
		for i in count:
			var z := lerpf(z0, z1, (i + 1.0) / (count + 1.0))
			k._box(parent, Vector3(0.014, wall - 0.16, 0.05), Vector3(s * (hw + 0.007), floor_y + wall * 0.5 + 0.02, z), mat, dark)
	# Clearance markers: amber toward the front, red toward the back.
	for s: float in [-1.0, 1.0]:
		for e: float in [-1.0, 1.0]:
			var marker := Color(0.62, 0.36, 0.06) if e < 0.0 else Color(0.5, 0.05, 0.04)
			VehicleFittings.marker(k, parent, Vector3(s * (hw + 0.012), roof_y - rc - 0.09, zc + e * (length * 0.5 - c - 0.12)), Vector3(0.024, 0.045, 0.08), s, marker)
	for i in maxi(0, vents):
		var z := lerpf(z0 + length * 0.2, z1 - length * 0.2, float(i) / maxi(1, vents - 1)) if vents > 1 else zc
		var at := Vector3(-hw * 0.4, roof_y, z)
		if not k.wreck:
			# A body's roof vent is a low square box 25 cm across, its lid
			# held a finger's width over its dark throat, 6 cm high in all,
			# so it sits down on the roof (a wreck's keeps its old caps).
			k._box(parent, Vector3(0.25, 0.034, 0.25), at + Vector3(0, 0.017, 0), mat, col)
			k._box(parent, Vector3(0.21, 0.014, 0.21), at + Vector3(0, 0.04, 0), "plain_dark", null, Vector3.ZERO, false)
			k._box(parent, Vector3(0.27, 0.014, 0.27), at + Vector3(0, 0.053, 0), mat, dark)
			continue
		# The vent stands on the roof, its dark throat between body and cap.
		VehicleEquipment._cyl(k, parent, 0.11, 0.13, 0.12, at + Vector3(0, 0.06, 0), Vector3.ZERO, mat, col, 10, true, 2)
		VehicleEquipment._cyl(k, parent, 0.17, 0.17, 0.035, at + Vector3(0, 0.15, 0), Vector3.ZERO, mat, dark, 10)
		VehicleEquipment._cyl(k, parent, 0.1, 0.1, 0.03, at + Vector3(0, 0.12, 0), Vector3.ZERO, "plain_dark", null, 10, false, 0)
	if rc > 0.0 and not k.wreck:
		# A military shelter is an ISO body: a steel corner casting at each of
		# its eight corners, where it's lifted, stacked and locked down on the
		# bed, standing a little proud of the panels and the corner angles.
		for s: float in [-1.0, 1.0]:
			for e: float in [-1.0, 1.0]:
				for y: float in [floor_y + 0.05, roof_y - rc - 0.05]:
					k._box(parent, Vector3(0.12, 0.1, 0.12), Vector3(s * (hw - 0.04), y, zc + e * (length * 0.5 - 0.04)), "gunmetal_w", Color(0.17, 0.17, 0.16))
	if leaves != 0:
		var opening := door
		if opening.size.x <= 0.0 or opening.size.y <= 0.0:
			var h := height - rc - 0.2
			opening = Rect2(Vector2(0, floor_y + 0.08 + h * 0.5), Vector2(width - c * 2.0 - 0.2, h))
		body_door(k, parent, Vector3(opening.position.x, opening.position.y, z1), opening.size, Vector3.BACK, leaves, mat, col)
	if ladder != 0.0:
		rung_ladder(k, parent, Vector3(ladder, floor_y - 0.12, z1), roof_y + 0.25, Vector3.BACK)


## A ring of the shelter's plan, its corners chamfered by `c`, at height y.
static func _plan(hw: float, z0: float, z1: float, c: float, y: float) -> PackedVector3Array:
	if c <= 0.0:
		return PackedVector3Array([Vector3(-hw, y, z0), Vector3(hw, y, z0), Vector3(hw, y, z1), Vector3(-hw, y, z1)])
	return PackedVector3Array([Vector3(-hw + c, y, z0), Vector3(hw - c, y, z0), Vector3(hw, y, z0 + c), Vector3(hw, y, z1 - c),
		Vector3(hw - c, y, z1), Vector3(-hw + c, y, z1), Vector3(-hw, y, z1 - c), Vector3(-hw, y, z0 + c)])


## A wall's frame: `normal` outward, "along" to its right as seen from outside.
static func _wall(normal: Vector3) -> Basis:
	var n := Vector3(normal.x, 0, normal.z).normalized()
	return Basis(Vector3.UP.cross(n), Vector3.UP, n)


## Door in a body wall: `center` the opening's centre on the wall's outer face,
## `size` its width and height, `normal` the wall's outward direction (level).
## A pressed frame round the opening and a drip cap over it; `leaves` 2 hangs
## a pair of leaves on their outer edges with a locking bar on each, 1 or -1 a
## single leaf hinged on its edge toward +along or -along (along = the wall's
## right as seen from outside: +X on a rear wall, -Z on a right-hand side
## wall). Leaves stand 2 cm proud of the wall with VehicleDoors' hinges and
## handles. Windows in the leaves stay with the caller.
static func body_door(k: VehicleModels, parent: Node3D, center: Vector3, size: Vector2, normal: Vector3, leaves: int, mat: String, col: Variant = null) -> void:
	var basis := _wall(normal)
	var m := k._pivot(parent, center)
	m.basis = basis
	var dark: Variant = (col as Color).darkened(0.15) if col is Color else (null as Variant)
	var frame := 0.035
	for side: float in [-1.0, 1.0]:
		k._box(m, Vector3(frame, size.y + frame * 2.0, 0.012), Vector3(side * (size.x + frame) * 0.5, 0, 0.006), mat, dark, Vector3.ZERO, false)
		k._box(m, Vector3(size.x, frame, 0.012), Vector3(0, side * (size.y + frame) * 0.5, 0.006), mat, dark, Vector3.ZERO, false)
	k._box(m, Vector3(size.x + frame * 2.6, 0.02, 0.05), Vector3(0, size.y * 0.5 + frame + 0.012, 0.025), mat, dark, Vector3(-0.2, 0, 0))
	var pair := absi(leaves) >= 2
	var count := 2 if pair else 1
	var w := size.x / count
	for i in count:
		var x0 := -size.x * 0.5 + w * i
		var surface := VehicleSurface.plane(Vector3(x0 + 0.004, -size.y * 0.5 + 0.004, 0.0), Vector3.RIGHT * (w - 0.008), Vector3.UP * (size.y - 0.008))
		var hinge_u := 0.92
		if pair:
			hinge_u = 0.08 if i == 0 else 0.92
		elif leaves < 0:
			hinge_u = 0.08
		var hinges: Array[Vector2] = [Vector2(hinge_u, 0.16), Vector2(hinge_u, 0.84)]
		VehicleDoors.closed(k, m, surface, PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), hinges, Vector2(1.0 - hinge_u, 0.5), mat, col)
		if pair:
			# The cam locking bar down each leaf, in its top and bottom keepers.
			var x := x0 + w * (0.62 if i == 0 else 0.38)
			VehicleEquipment._rod(k, m, Vector3(x, -size.y * 0.5 + 0.06, 0.04), Vector3(x, size.y * 0.5 - 0.06, 0.04), 0.011, "steel", null, 6, false, 3)
			for e: float in [-1.0, 1.0]:
				k._box(m, Vector3(0.05, 0.04, 0.04), Vector3(x, e * (size.y * 0.5 - 0.05), 0.03), "gunmetal_w", null, Vector3.ZERO, false)
	k._fold(m)


## Rung ladder up a body wall: `foot` the bottom of its centre line on the
## wall's outer face, the rails rising to `top_y` (a grab loop above a roof
## edge), `normal` the wall's outward direction. Rungs every 28 cm on two
## rails held off the wall by bolted stand-off brackets.
static func rung_ladder(k: VehicleModels, parent: Node3D, foot: Vector3, top_y: float, normal: Vector3, width := 0.36) -> void:
	var basis := _wall(normal)
	var m := k._pivot(parent, foot)
	m.basis = basis
	var height := top_y - foot.y
	var off := 0.07
	for side: float in [-1.0, 1.0]:
		var x := side * width * 0.5
		VehicleFrames.beam(k, m, Vector3(x, 0, off), Vector3(x, height, off), 0.025, 0.035, "gunmetal_w")
		for y: float in [0.25, height - 0.35]:
			VehicleFrames.beam(k, m, Vector3(x, y, 0.0), Vector3(x, y, off), 0.02, 0.03, "gunmetal_w", null, false)
			VehicleBody.fastener(k, m, Vector3(x + side * 0.02, y, 0.012), Vector3.BACK, 0.009)
	var rungs := maxi(2, floori((height - 0.3) / 0.28))
	for i in rungs:
		var y := 0.15 + i * 0.28
		# Each rung's ends are in the rails.
		VehicleEquipment._rod(k, m, Vector3(-width * 0.5, y, off), Vector3(width * 0.5, y, off), 0.014, "steel", null, 6, false, 0)
	k._fold(m)


## Roller shutter over a locker or workshop opening: `center` the opening's
## centre on the wall's outer face, `size` its width and height, `normal` the
## wall's outward direction (level). A slatted curtain (`slats`
## joints, 0 for one about every 11 cm) between guide channels, the roll
## housing over the top and a bottom bar with a lift strap and lock. The
## default "steel" with no colour reads as bare aluminium; pass the body's
## material (and no colour) for a painted or camouflaged shutter. Stands at
## most 6 cm proud of the wall and 9 cm over the opening's top.
static func roller_shutter(k: VehicleModels, parent: Node3D, center: Vector3, size: Vector2, normal: Vector3, mat := "steel", col: Variant = null, slats := 0) -> void:
	var basis := _wall(normal)
	var m := k._pivot(parent, center)
	m.basis = basis
	# Without a colour the curtain keeps its material's own finish, so a shutter
	# painted in the body's camouflage stays camouflaged; the slat joints are
	# then plain dark metal rather than a darker tint of it.
	var tint: Variant = col
	var dark: Variant = (col as Color).darkened(0.35) if col is Color else (null as Variant)
	var joint_mat := mat if col is Color else "metal_dark"
	k._box(m, Vector3(size.x, size.y, 0.012), Vector3(0, 0, 0.006), mat, tint)
	var joints := slats if slats > 0 else clampi(roundi(size.y / 0.11), 3, 24)
	for i in range(1, joints):
		k._box(m, Vector3(size.x - 0.01, 0.008, 0.004), Vector3(0, lerpf(-size.y * 0.5, size.y * 0.5, float(i) / joints), 0.013), joint_mat, dark, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, size.y + 0.02, 0.028), Vector3(side * (size.x * 0.5 + 0.015), 0, 0.014), "gunmetal_w")
	k._box(m, Vector3(size.x + 0.06, 0.09, 0.06), Vector3(0, size.y * 0.5 + 0.045, 0.03), mat, tint)
	# The bottom bar, its lift strap and the lock in its middle.
	k._box(m, Vector3(size.x - 0.004, 0.035, 0.022), Vector3(0, -size.y * 0.5 + 0.0175, 0.011), "gunmetal_w")
	k._box(m, Vector3(0.03, 0.09, 0.006), Vector3(size.x * 0.3, -size.y * 0.5 - 0.02, 0.022), "webbing", Color(0.16, 0.16, 0.14), Vector3.ZERO, false)
	k._cyl(m, 0.014, 0.014, 0.012, Vector3(0, -size.y * 0.5 + 0.0175, 0.026), X90, "steel", null, 8, false)
	k._fold(m)


## Ribbed cargo leaf. Layout, opening angle and stake posts remain authored;
## folded edges and stiffeners are constructed once for all flat-sided beds.
static func sideboard(k: VehicleModels, parent: Node3D, size: Vector3, center: Vector3, mat: String, col: Variant = null, rotation := Vector3.ZERO, axis := 2) -> void:
	VehicleDoors.leaf(k, parent, size, center, mat, col, rotation, axis)
	var mount := k._pivot(parent, center)
	mount.rotation = rotation
	var length := size.z if axis == 0 else size.x
	var count := maxi(2, ceili(length / 0.65))
	for i in range(1, count):
		var at := Vector3(0, 0, lerpf(-length * 0.5, length * 0.5, float(i) / count)) if axis == 0 else Vector3(lerpf(-length * 0.5, length * 0.5, float(i) / count), 0, 0)
		var rib := Vector3(size.x + 0.012, size.y * 0.88, 0.025) if axis == 0 else Vector3(0.025, size.y * 0.88, size.z + 0.012)
		k._add(mount, BevelMesh.make(rib, 0.004), mat, col, at)
	k._fold(mount)


## Roof rails on their feet, and the cross bars of a roof rack clamped across
## them (vans, SUVs, MRAPs): `base` the middle of the pair on the roof, its y
## the roof's top; `size` = (the rails' spacing centre to centre, the rails'
## top above the roof, their length along Z); `rail` the rail's width and
## depth. A rail standing more than 1.5 cm clear of the roof stands on `feet`
## feet a side (-1: about one every 1.1 m, the end ones 8 to 15 cm in from the
## rail's ends), each a moulded block on a rubber pad with the cover of its
## roof bolt on the rail above; a lower rail lies on a rubber strip, bolted
## down through its top about every 45 cm. Black end caps close the rails.
## `bars` > 0 clamps that many cross bars, `bar` = (height, depth), on top of
## the rails, spread between the end feet, each gripping both rails in a clamp
## foot and closed by end caps. Stays within the rails' footprint but for
## 0.75 of a rail's width of pads and 0.8 cm of clamps a side, and 0.6 cm of
## bolt heads over the bars. Loads, ladders and baskets on it stay with the
## caller.
static func roof_rack(k: VehicleModels, parent: Node3D, base: Vector3, size: Vector3, feet := -1, bars := 0, mat := "gunmetal_w", col: Variant = null, rail := Vector2(0.05, 0.05), bar := Vector2(0.04, 0.05)) -> void:
	var length := size.z
	var z0 := base.z - length * 0.5
	var z1 := base.z + length * 0.5
	var inset := clampf(length * 0.06, 0.08, 0.15)
	var gap := size.y - rail.y
	var ry := base.y + size.y - rail.y * 0.5
	var standing := gap > 0.015
	var count := feet if feet >= 0 else (maxi(2, roundi(length / 1.1) + 1) if standing else 0)
	var cap_col := Color(0.08, 0.08, 0.08)
	var bolt := minf(0.01, rail.x * 0.22)
	for s: float in [-1.0, 1.0]:
		var x := base.x + s * size.x * 0.5
		k._box(parent, Vector3(rail.x, rail.y, length - 0.06), Vector3(x, ry, base.z), mat, col)
		for e: float in [-1.0, 1.0]:
			k._box(parent, Vector3(rail.x * 1.06, rail.y * 1.04, 0.03), Vector3(x, ry, base.z + e * (length * 0.5 - 0.015)), "plain_dark", cap_col)
		if standing:
			for i in count:
				var z := lerpf(z0 + inset, z1 - inset, float(i) / maxi(1, count - 1)) if count > 1 else base.z
				k._box(parent, Vector3(rail.x * 1.2, gap, 0.08), Vector3(x, base.y + gap * 0.5, z), "gunmetal_w")
				k._box(parent, Vector3(rail.x * 1.5, 0.008, 0.1), Vector3(x, base.y + 0.004, z), "rubber", null, Vector3.ZERO, false)
				VehicleBody.fastener(k, parent, Vector3(x, base.y + size.y + 0.003, z), Vector3.UP, bolt)
		else:
			# A flush rail: bedded on rubber and bolted straight through the roof.
			k._box(parent, Vector3(rail.x * 1.2, 0.008, length - 0.04), Vector3(x, base.y + 0.004, base.z), "rubber", null, Vector3.ZERO, false)
			var bolts := maxi(2, roundi(length / 0.45))
			for i in bolts:
				VehicleBody.fastener(k, parent, Vector3(x, base.y + size.y + 0.003, lerpf(z0 + inset, z1 - inset, float(i) / (bolts - 1))), Vector3.UP, bolt)
	var span := size.x + rail.x
	for i in maxi(0, bars):
		var z := lerpf(z0 + inset, z1 - inset, float(i) / maxi(1, bars - 1)) if bars > 1 else base.z
		k._box(parent, Vector3(span - 0.02, bar.x, bar.y), Vector3(base.x, base.y + size.y + bar.x * 0.5, z), mat, col)
		for s: float in [-1.0, 1.0]:
			k._box(parent, Vector3(0.01, bar.x * 1.05, bar.y * 1.05), Vector3(base.x + s * (span * 0.5 - 0.005), base.y + size.y + bar.x * 0.5, z), "plain_dark", cap_col, Vector3.ZERO, false)
			# The clamp foot closes over the rail's top and sides.
			k._box(parent, Vector3(rail.x + 0.016, rail.y * 0.5, bar.y + 0.016), Vector3(base.x + s * size.x * 0.5, base.y + size.y - rail.y * 0.25, z), "plain_dark", cap_col)


## A stack of boxes (ammunition, rations, stores) on a truck bed, strapped
## down: `base` the middle of its foot on the load surface, `size` the whole
## stack with its pallet (width along X, height, depth along Z), `grid` the
## boxes across, the layers and the boxes along. `pallet_height` > 0 builds a
## wooden pallet that tall under them (see pallet); the boxes share the rest,
## stacked straight up and standing 2 to 4 cm apart. Wooden boxes (by `mat`'s
## finish) are crates bound with two dark battens, their edges square, their
## lids three planks and a handle cleat on each short end (1.2 cm proud; a
## wreck's keep their old moulded look); painted or steel ones have a
## lid seam and a carrying handle on each short end. Every other box is
## darkened by `shade` (negative lightens) so the stack reads as boxes from
## above. `straps` are the z offsets of ratchet straps over the boxes (see
## restraints), `strap` their colour. `yaw` turns the whole stack about its
## base. Stays within `size` but for 1.1 cm of handles and 0.8 cm of battens
## at its sides, and the straps' 1 cm over the top and 3 cm of buckles at the
## sides.
## On a vehicle with a load of its own (kit) the stack is the crew's: a stack
## of layers may have had its top layer issued already (its straps cinched
## down onto the next), an unstrapped one some of its top boxes; boxes come
## from other lots (a shade apart, now and then another depot's colour), and
## a loose wooden crate stands a little out of line within its gaps.
static func crate_stack(k: VehicleModels, parent: Node3D, base: Vector3, size: Vector3, grid := Vector3i.ONE, mat := "paint", col: Variant = null, pallet_height := 0.0, straps: Array = [], shade := 0.12, strap := Color(0.28, 0.26, 0.2), yaw := 0.0) -> void:
	var rng := kit(k, parent, base, 6)
	var wood := VehicleMaterials.profile(mat, k.surface_family) == "wood"
	# Now and then a crew has thrown a PVC tarp over one strapped pallet of
	# painted boxes against the rain and lashed it down, so a bed of pallets
	# seen from above isn't rows of one lid (on the bed itself: the tarp is
	# laid in the model's space).
	# (It takes the boxes' shape, see VehicleCloth.load_cover's `boxes`, in
	# one of the issue tarpaulin drabs, TARP_DRAB: the kit's faded greens go
	# teal-grey under a PVC sheen.)
	if rng != null and not k.wreck and not straps.is_empty() and is_same(parent, k.root) and not wood and rng.randf() < 0.2:
		VehicleCloth.load_cover(k, base, size, kit_colour(rng, TARP_DRAB[0], TARP_DRAB, 0.0), false, "coated", grid, straps)
		return
	var m := k._pivot(parent, base)
	m.rotation.y = yaw
	var nx := maxi(1, grid.x)
	var ny := maxi(1, grid.y)
	var nz := maxi(1, grid.z)
	# A crew's strapped pallet of painted boxes is now and then another store
	# on the same footprint: long crates (rockets, mortar bombs) laid across
	# it two high, so a bed of pallets isn't one box repeated. (One pallet in
	# six: at one in three an ammunition truck's bed read from above as a few
	# broad flat green panels, not a load of boxes. The draw is hashed: the
	# second draws of the generators of one bed's pallets, seeded from places
	# a step apart, run alike, so a truck went nearly all long crates or
	# none.)
	if rng != null and not k.wreck and not straps.is_empty() and nx > 1 and nz > 1 and not wood and float(hash(rng.randi()) & 1023) / 1024.0 < 0.17:
		nx = 1
		ny = maxi(2, ny)
	var lift := maxf(0.0, pallet_height)
	if lift > 0.0:
		pallet(k, m, Vector3.ZERO, Vector2(size.x, size.z), lift)
	var px := size.x / nx
	var pz := size.z / nz
	var gx := minf(0.04, px * 0.06)
	var gz := minf(0.04, pz * 0.06)
	var bw := px - gx
	var bd := pz - gz
	var ph := (size.y - lift) / ny
	# Handles sit on the boxes' short ends, reaching half way across the gap.
	var ends_z := bd <= bw
	var reach := minf(0.011, (gz if ends_z else gx) * 0.45)
	var handle := Vector3(minf(0.08, bw * 0.4), 0.02, reach) if ends_z else Vector3(reach, 0.02, minf(0.08, bd * 0.4))
	var band := minf(0.06, ph * 0.18)
	# The crew's stack: the layers and top boxes still there, each box's lot.
	var layers := ny
	var taken := {}
	var wood_col := Color(1, 1, 1)
	# The lot's stencil (-1 the builders' one: two long lines on every lid).
	# A crew's stack is from one lot, its lids stencilled one way, or not on
	# top at all (one in five: the marking is on the ends): two short lines
	# of the lot's text, a painted lot band across one end, or a small block
	# of text; each box was set down either way round. (A wreck's keep theirs.)
	# (With half the lids blank, a bed of ammunition read from above as plain
	# green boxes; the stencilling is what says "ammunition".)
	var style := -1
	if rng != null and not k.wreck:
		var pick := rng.randf()
		style = 0 if pick < 0.2 else (1 if pick < 0.55 else (2 if pick < 0.72 else 3))
	# A wooden crate is boards nailed square, its lid three planks: the lot's
	# marking a small block of stencilled text, never two long bars (which
	# read as a chest's straps); a wreck's keep theirs.
	var planks := wood and not k.wreck
	if planks and style == -1:
		style = 3
	if rng != null:
		if ny > 1 and rng.randf() < 0.35:
			layers = ny - 1
		elif straps.is_empty() and nx * nz > 1:
			for c in nx * nz:
				if rng.randf() < 0.3:
					taken[c] = true
			if taken.size() == nx * nz:
				taken.erase(rng.randi_range(0, nx * nz - 1))
		if wood and not col is Color:
			wood_col = VehicleMaterials.preset(VehicleMaterials.key(mat, k.surface_family)).get("col_a", Color(0.5, 0.37, 0.23))
	for l in layers:
		for i in nx:
			for j in nz:
				if l == layers - 1 and taken.has(i * nz + j):
					continue
				var at := Vector3(-size.x * 0.5 + px * (i + 0.5), lift + ph * (l + 0.5), -size.z * 0.5 + pz * (j + 0.5))
				var tint: Variant = col
				if col is Color and ((i + j + l) & 1) == 1:
					tint = (col as Color).darkened(shade) if shade >= 0.0 else (col as Color).lightened(-shade)
				if rng != null:
					# Each box from its own lot: a shade apart, now and then
					# another depot's paint, or a fresher or greyer crate.
					var lot := rng.randf_range(-0.06, 0.06)
					if tint is Color:
						tint = kit_colour(rng, col, KIT_PAINT, 0.0) if rng.randf() < 0.12 else tint
						tint = (tint as Color).lightened(lot) if lot > 0.0 else (tint as Color).darkened(-lot)
					elif wood:
						tint = wood_col.lightened(lot * 2.0) if lot > 0.0 else wood_col.darkened(-lot * 2.0)
					if wood and straps.is_empty():
						# A loose crate is set down a little out of line, within
						# a fifth of its gaps (between two crates their battens
						# take 1.6 cm of the gap). Painted boxes stay squared up:
						# their handles reach across the gaps and families
						# stencil their outer faces.
						var sx := rng.randf_range(-0.2, 0.2) * (maxf(0.0, gx - 0.016) if nx > 1 else gx)
						var sz := rng.randf_range(-0.2, 0.2) * (maxf(0.0, gz - 0.016) if nz > 1 else gz)
						at += Vector3(sx, 0, sz)
				var stencil := l == layers - 1 and minf(bw, bd) >= 0.18 and style != 0
				# (a stencilled lid sits 2 mm down, so its paint stands clear of
				# the lid without lifting the stack's top)
				var sink := 0.002 if stencil or planks else 0.0
				if planks:
					_plank_crate(k, m, at, bw, ph, bd, sink, mat, tint)
				else:
					k._box(m, Vector3(bw, ph - sink, bd), at - Vector3(0, sink * 0.5, 0), mat, tint)
				if stencil:
					_lot_stencil(k, m, at, bw, ph, bd, style, wood, mat, rng)
				if wood:
					_crate_battens(k, m, at, bw, ph, bd, band, planks and (ends_z or straps.is_empty()), ends_z)
				else:
					k._box(m, Vector3(bw + 0.004, 0.008, bd + 0.004), at + Vector3(0, ph * 0.5 - minf(0.05, ph * 0.22), 0), "plain_dark", null, Vector3.ZERO, false)
					for e: float in [-1.0, 1.0]:
						var out := Vector3(0, 0, e * (bd + reach) * 0.5) if ends_z else Vector3(e * (bw + reach) * 0.5, 0, 0)
						var slide := 0.0
						# (a wreck's stay where they always were)
						if not ends_z and not straps.is_empty() and not k.wreck and ((i == 0 and e < 0.0) or (i == nx - 1 and e > 0.0)):
							slide = _handle_clear(at.z, handle.z, bd, straps)
							if is_nan(slide):
								continue
						k._box(m, handle, at + out + Vector3(0, ph * 0.2, slide), "gunmetal_w", null, Vector3.ZERO, false)
	if not straps.is_empty():
		# (folded over the top boxes' own bevelled edges, see Res.box; down a
		# crate's sides it bridges from batten to batten, which stand 8 mm
		# proud of its boards, rather than running through them)
		restraints(k, m, Vector3(0, lift, 0), Vector3(size.x - gx + (0.016 if wood else 0.0), ph * layers, size.z), straps, 0.045, strap, clampf(minf(bw, minf(ph, bd)) * 0.16, 0.0025, 0.035))
	k._fold(m)


## A wooden crate of sawn boards (`bw` wide, `ph` high, `bd` deep), its
## top `sink` down so the lid's paint stands clear, and the joints between
## the lid's three planks along its length.
static func _plank_crate(k: VehicleModels, m: Node3D, at: Vector3, bw: float, ph: float, bd: float, sink: float, mat: String, tint: Variant) -> void:
	# (sawn boards: their edges eased 7 mm, not moulded round)
	k._add(m, BevelMesh.make(Vector3(bw, ph - sink, bd), 0.007), mat, tint, at - Vector3(0, sink * 0.5, 0))
	var long := bd >= bw
	for f: float in [-1.0, 1.0]:
		var o := Vector3(f * bw / 6.0, ph * 0.5 - sink + 0.0005, 0) if long else Vector3(0, ph * 0.5 - sink + 0.0005, f * bd / 6.0)
		var seam := Vector3(0.004, 0.002, bd - 0.03) if long else Vector3(bw - 0.03, 0.002, 0.004)
		k._box(m, seam, at + o, "plain_dark", Color(0.1, 0.08, 0.06), Vector3.ZERO, false)


## The lot's stencil on a top box's lid (`bw` wide, `ph` high, `bd` deep),
## toward one end, in the stack's `style` (see crate_stack).
static func _lot_stencil(k: VehicleModels, m: Node3D, at: Vector3, bw: float, ph: float, bd: float, style: int, wood: bool, mat: String, rng: RandomNumberGenerator) -> void:
	# The lot's stencil on the lid, toward one end (black on a
	# wooden crate, pale on a painted box, a lot band in the
	# filling's yellow), so from above a box reads as a box of
	# stores: [across, along, width, length] as shares of the lid,
	# and a fifth for a lot band's yellow.
	# A crew's lots are stencilled as the depots do it: a lot
	# band across one end with the lot's number beside it, the
	# band alone, or two lines of text run in from one edge (the
	# store's name in two words over its lot number), ragged
	# where each line ends; never equal bars side by side, which
	# read from the battle camera as a "II" painted on the lid.
	var long_z := bd >= bw
	var length := bd if long_z else bw
	var across := bw if long_z else bd
	var marks: Array = [[-0.12, 0.12, 0.07, 0.42], [0.08, 0.12, 0.07, 0.42]]
	match style:
		1:
			marks = [[0.0, 0.36, 0.86, 0.05, 1], [-0.2, 0.14, 0.04, 0.3]]
		2:
			marks = [[0.0, 0.32, 0.86, 0.06]]
		3:
			marks = [[-0.04, 0.12, 0.035, 0.2], [-0.04, 0.345, 0.035, 0.13], [0.04, 0.16, 0.035, 0.28]]
	var flip := -1.0 if style > 0 and rng != null and rng.randf() < 0.5 else 1.0
	var ink: Variant = (null as Variant) if wood else (Color(0.6, 0.5, 0.2) if style == 2 else Color(0.72, 0.69, 0.58))
	# (a crew's lot text a duller white than the builders' bars:
	# small stencilled lettering, worn, not a painted sign)
	if not wood and (style == 1 or style == 3):
		ink = Color(0.6, 0.58, 0.5)
	for q: Array in marks:
		var o := Vector3(across * float(q[0]), ph * 0.5 - 0.001, length * float(q[1]) * flip)
		var mark := Vector3(across * float(q[2]), 0.002, length * float(q[3]))
		if not long_z:
			o = Vector3(o.z, o.y, o.x)
			mark = Vector3(mark.z, mark.y, mark.x)
		var mark_ink: Variant = Color(0.6, 0.5, 0.2) if q.size() > 4 and not wood else ink
		k._box(m, mark, at + o, "plain_dark" if wood else mat, mark_ink, Vector3.ZERO, false)


## A wooden crate's two battens round it (`band` high) and, where `cleats`,
## a cleat across each short end between them.
static func _crate_battens(k: VehicleModels, m: Node3D, at: Vector3, bw: float, ph: float, bd: float, band: float, cleats: bool, ends_z: bool) -> void:
	for e: float in [-1.0, 1.0]:
		k._box(m, Vector3(bw + 0.016, band, bd + 0.016), at + Vector3(0, e * (ph * 0.5 - band * 0.5 - minf(0.04, ph * 0.1)), 0), "wood_dark")
	if cleats and ph > band * 2.0 + 0.1:
		# A cleat across each short end between the battens, the
		# crate's handle: a board nailed on, held under its lip
		# (clear of the straps, which run down the long sides).
		for e: float in [-1.0, 1.0]:
			var o := Vector3(0, ph * 0.06, e * (bd * 0.5 + 0.006)) if ends_z else Vector3(e * (bw * 0.5 + 0.006), ph * 0.06, 0)
			var cleat := Vector3(minf(0.16, bw * 0.55), 0.035, 0.012) if ends_z else Vector3(0.012, 0.035, minf(0.16, bd * 0.55))
			k._box(m, cleat, at + o, "wood_dark")


## A box's carrying handle on the stack's strapped side (its middle at `z`,
## `length` long, on a face `depth` deep): a strap cinched down that side
## runs flat over the face, so the handle stands to one side of it, where
## the crew can still get a hand to it. How far it moves along the face (0
## where no strap crosses it), or NAN where the face is too short for it to
## clear any strap (a strap the 45 mm width the stack's restraints use).
static func _handle_clear(z: float, length: float, depth: float, straps: Array) -> float:
	var clear := length * 0.5 + 0.0225 + 0.008
	var room := depth * 0.5 - length * 0.5 - 0.01
	var crossed := false
	for s: float in straps:
		if absf(z - s) < clear:
			crossed = true
	if not crossed:
		return 0.0
	for s: float in straps:
		for side: float in [1.0, -1.0]:
			var to := s + side * clear - z
			if absf(to) > room:
				continue
			var free := true
			for o: float in straps:
				if absf(z + to - o) < clear - 0.0001:
					free = false
			if free:
				return to
	return NAN
