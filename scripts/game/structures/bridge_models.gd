class_name BridgeModels
extends RefCounted
## The bridges a river is crossed by, each built the way it really is. Every
## kind carries the same road (a deck whose top is at the banks' level, half a
## metre over the water): what tells them apart is what holds the deck up and
## what stands on it, which is what a commander sees from above and a man on
## the bank sees from the side.
##
##   GIRDER     - (build_for) a concrete road bridge on piers
##   QUAY       - (build_for) a harbour quay out into the sea
##   ARCH       - an old masonry bridge: segmental arches, cutwaters on the
##                piers with refuges over them, thick rubble parapets under a
##                coping, setts between kerbs, wing walls into the banks
##   TRUSS      - a riveted steel through truss (a Pratt): two trusses as tall
##                as a house either side of the road, braced overhead, on
##                bearings on concrete abutments
##   TIMBER     - a farm's timber trestle: pile bents braced under it, a plank
##                deck with running strips for the wheels, wheel guards and a
##                post and rail fence each side
##   BAILEY     - the army's prefabricated panel bridge, launched across in a
##                single span: lattice panels pinned end to end (two trusses a
##                side, two storeys on a long span), rakers out to the
##                transoms, a timber chess deck, ramps and load class signs
##   PONTOON    - a floating bridge: open pontoons moored to anchors up and
##                down stream, balks and a chess deck over them, rope rails,
##                landing bays on the banks
##   FOOT       - a steel footbridge for men only: plate girders on slender
##                columns, a grated deck between galvanised railings
##   SUSPENSION - a rope-and-plank footbridge: timber towers on each bank, the
##                main cables sagging between them, hangers down to the deck
##
## Footbridges are too narrow for a vehicle (Structure keeps them off), so
## they are crossings for infantry alone.

const GIRDER := 0
const QUAY := 1
const ARCH := 2
const TRUSS := 3
const TIMBER := 4
const BAILEY := 5
const PONTOON := 6
const FOOT := 7
const SUSPENSION := 8

## The kind names WaterMap.bridges carries (their fourth field), by variant.
const KINDS := ["bridge", "quay", "arch", "truss", "timber", "bailey", "pontoon", "foot", "suspension"]

## Half the deck's width each kind is built to: a road bridge takes two lanes
## (a Bailey or a pontoon one wide lane), a footbridge three men abreast.
const HALF_WIDTH := [3.9, 4.5, 3.6, 3.9, 3.4, 3.3, 3.5, 1.4, 1.2]


## The variant a kind name is built as (GIRDER for one it doesn't know).
static func variant_of(kind: String) -> int:
	var v := KINDS.find(kind)
	return v if v >= 0 else GIRDER


static func is_foot(variant: int) -> bool:
	return variant == FOOT or variant == SUSPENSION


## What each kind is called (the HUD's name for it).
const TITLES := ["Road Bridge", "Quay", "Stone Bridge", "Truss Bridge", "Timber Bridge", "Bailey Bridge", "Pontoon Bridge", "Footbridge", "Rope Bridge"]


static func title(variant: int) -> String:
	return TITLES[clampi(variant, 0, TITLES.size() - 1)]


## How much a bridge takes before its middle spans drop into the river (in
## damage, as a blast does it to a building: a 155 mm shell does a few
## hundred, a 500 lb bomb near a thousand). Masonry a yard thick soaks up
## the most; a rope bridge goes to the first shell on it.
const HP := [5000.0, 99999.0, 6000.0, 4000.0, 1800.0, 2800.0, 1500.0, 700.0, 400.0]


static func hp_of(variant: int) -> float:
	return HP[clampi(variant, 0, HP.size() - 1)]


## How much of a bridge falls when it's brought down: its middle, this far
## either side of the centre (as a share of its length). The stubs out from
## the banks still stand.
const GAP := 0.32


## Engineer-seconds to mend a fallen bridge `length` long: the spans to
## clear and the gap to close with what's to hand (a panel bridge or the
## pontoons go back quicker than stone).
static func repair_time(variant: int, length: float) -> float:
	var k: float = [1.0, 1.0, 1.4, 1.1, 0.7, 0.6, 0.6, 0.45, 0.35][clampi(variant, 0, 8)]
	return (40.0 + 2.0 * length) * k


## Engineer-seconds to lay the charges that bring a bridge down: the more it
## takes to knock down, the more explosive to place, and the more holes to
## bore for it in stone.
static func charge_time(variant: int) -> float:
	return (60.0 + hp_of(variant) / 50.0) * (1.4 if variant == ARCH else 1.0)


## The colour of what a fallen bridge throws up (its debris and its dust).
static func color_of(variant: int) -> Color:
	match variant:
		ARCH:
			return Color(0.56, 0.53, 0.48)
		TIMBER, PONTOON, SUSPENSION:
			return Color(0.42, 0.33, 0.22)
		TRUSS, BAILEY, FOOT:
			return Color(0.3, 0.31, 0.3)
	return Color(0.58, 0.56, 0.52)


static func half_width(kind: String) -> float:
	return HALF_WIDTH[variant_of(kind)]


## Builds a bridge of `variant`, W wide and L long (the deck's top at y 0, its
## length along z), into the kit.
static func build(k: BuildingKit, variant: int, width: float, length: float, rng: RandomNumberGenerator) -> void:
	match variant:
		ARCH:
			_arch(k, width, length, rng)
		TRUSS:
			_truss(k, width, length, rng)
		TIMBER:
			_timber(k, width, length, rng)
		BAILEY:
			_bailey(k, width, length, rng)
		PONTOON:
			_pontoon(k, width, length, rng)
		FOOT:
			_foot(k, width, length, rng)
		SUSPENSION:
			_suspension(k, width, length, rng)


## A vertical prism - a cutwater's or a pontoon's bow in plan - its point `out`
## along x (±1), `base` wide along z, reaching `reach` out and `h` tall.
static func _nose(k: BuildingKit, c: Vector3, out: float, base: float, reach: float, h: float, kind: String, col: Color) -> void:
	var b := Basis(Vector3(0, 0, out), Vector3(out, 0, 0), Vector3(0, 1, 0))
	k.part(Res.prism(Vector3(base, reach, h)), kind, Transform3D(b, c), col)


# --- the stone arch -----------------------------------------------------------------

static func _arch(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	# (each old bridge was built of its own quarry's stone)
	var stone := Color(0.56, 0.52, 0.45).lerp(Color(0.5, 0.5, 0.49), rng.randf())
	var dark := stone.darkened(0.28)
	var cap := stone.lightened(0.1)
	# the body from the arches' crowns to the road, setts between kerbstones
	k.box(Vector3(width, 0.7, length), Vector3(0, -0.35, 0), "stone", stone)
	k.plate(Vector3(width - 1.4, 0.03, length), Vector3(0, 0.02, 0), "square_paving", Color(0.43, 0.42, 0.4))
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.22, 0.12, length - 0.6), Vector3(sx * (width * 0.5 - 0.6), 0.06, 0), "curbstone", stone.lightened(0.04))
	# the spans: one arch every seven metres or so across the water, the piers
	# between them standing on the bed
	var water := maxf(length - 8.0, 6.0)
	var n := clampi(roundi(water / 7.0), 2, 6)
	var span := water / n
	var piers: Array[float] = []
	for i in range(1, n):
		piers.append(-water * 0.5 + i * span)
	var rise := 1.5
	var a := span * 0.5 - 0.6  # (half the arch: the span less the pier)
	var crown := -0.16
	var spring := crown - rise
	for sx: float in [-1.0, 1.0]:
		var fx: float = sx * (width * 0.5 + 0.005)
		# the face wall down into the water, a string course along under the parapet
		k.box(Vector3(0.4, 1.2, water + 2.0), Vector3(sx * (width * 0.5 - 0.2), -1.3, 0), "stone", dark)
		k.block(Vector3(0.14, 0.12, length - 0.2), Vector3(sx * (width * 0.5 + 0.05), -0.04, 0), "stone", cap)
		for i in n:
			var cz := -water * 0.5 + (i + 0.5) * span
			# the dark under the arch, and its ring of voussoirs round it, the
			# keystone proud at the crown
			k.part(Res.cyl(a, a, 0.04, 24), "plain_dark", Mats.place(Vector3(fx, spring, cz), Vector3(0, 0, PI * 0.5), Vector3(rise / a, 1.0, 1.0)), Color(0.05, 0.05, 0.05), false)
			var stones := 15
			for j in stones:
				var t := PI * (j + 0.5) / stones
				var y := spring + (rise + 0.2) * sin(t)
				if y < -0.62:
					continue  # (under the water)
				var nrm := Vector2(cos(t) / a, sin(t) / rise).normalized()
				var key := j == 7  # (the middle one of the fifteen)
				var sz := Vector3(0.12 if not key else 0.18, 0.44 if not key else 0.56, 0.3 if not key else 0.36)
				k.block(sz, Vector3(fx + sx * sz.x * 0.4, y, cz + (a + 0.2) * cos(t)), "stone", stone.lightened(rng.randf_range(-0.05, 0.08)), Vector3(atan2(nrm.x, nrm.y), 0, 0))
	# the piers, with a cutwater upstream and down, and a refuge over each for a
	# man on foot to step into out of the way of a cart
	for z: float in piers:
		k.box(Vector3(width, 2.9, 1.2), Vector3(0, -2.05, z), "stone", dark)
		for sx: float in [-1.0, 1.0]:
			_nose(k, Vector3(sx * (width * 0.5 + 0.6), -1.75, z), sx, 1.2, 1.2, 2.5, "stone", dark)
			_nose(k, Vector3(sx * (width * 0.5 + 0.62), -0.44, z), sx, 1.36, 1.3, 0.14, "fieldstone_cap", cap)
			k.box(Vector3(1.2, 0.7, 2.2), Vector3(sx * (width * 0.5 + 0.55), -0.36, z), "stone", stone)
			k.box(Vector3(0.5, 0.95, 2.6), Vector3(sx * (width * 0.5 + 0.9), 0.475, z), "fieldstone", stone)
			k.box(Vector3(0.62, 0.14, 2.7), Vector3(sx * (width * 0.5 + 0.9), 1.0, z), "fieldstone_cap", cap)
			for sz: float in [-1.0, 1.0]:
				k.box(Vector3(1.15, 0.95, 0.5), Vector3(sx * (width * 0.5 + 0.4), 0.475, z + sz * 1.05), "fieldstone", stone)
	# the parapets, broken where they step out round a refuge
	var cuts: Array[float] = [-length * 0.5 + 0.2]
	for z: float in piers:
		cuts.append(z - 0.8)
		cuts.append(z + 0.8)
	cuts.append(length * 0.5 - 0.2)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (width * 0.5 - 0.25)
		for i in range(0, cuts.size(), 2):
			var z0: float = cuts[i]
			var z1: float = cuts[i + 1]
			k.box(Vector3(0.5, 0.95, z1 - z0), Vector3(x, 0.475, (z0 + z1) * 0.5), "fieldstone", stone)
			k.box(Vector3(0.62, 0.14, z1 - z0 + 0.06), Vector3(x, 1.0, (z0 + z1) * 0.5), "fieldstone_cap", cap)
		# the wing walls splayed out into the banks, a squat pier at each end
		for sz: float in [-1.0, 1.0]:
			var start := Vector3(x, 0, sz * (length * 0.5 - 0.2))
			var dir := Vector3(sx * 0.5, 0, sz * 0.866)
			var c := start + dir * 1.6
			var yaw := atan2(dir.x, dir.z)
			k.box(Vector3(0.5, 0.8, 3.2), c + Vector3(0, 0.4, 0), "fieldstone", stone, Vector3(0, yaw, 0))
			k.box(Vector3(0.62, 0.12, 3.3), c + Vector3(0, 0.86, 0), "fieldstone_cap", cap, Vector3(0, yaw, 0))
			k.box(Vector3(0.8, 1.25, 0.8), Vector3(x, 0.62, sz * (length * 0.5 - 0.4)), "fieldstone", stone)
			k.box(Vector3(0.9, 0.16, 0.9), Vector3(x, 1.3, sz * (length * 0.5 - 0.4)), "fieldstone_cap", cap)


# --- the steel truss ----------------------------------------------------------------

static func _truss(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var paint: Color = [Color(0.29, 0.35, 0.31), Color(0.36, 0.37, 0.38), Color(0.42, 0.24, 0.17)][rng.randi_range(0, 2)]
	var conc := Color(0.6, 0.58, 0.54)
	var dark := Color(0.42, 0.41, 0.39)
	# the deck, a concrete slab on the cross girders, asphalt between kerbs
	k.box(Vector3(width, 0.45, length), Vector3(0, -0.22, 0), "concrete", conc)
	k.plate(Vector3(width - 2.0, 0.02, length), Vector3(0, 0.035, 0), "asphalt", null)
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.5, 0.25, length), Vector3(sx * (width * 0.5 - 0.75), 0.12, 0), "concrete", conc.lightened(0.05))
		k.block(Vector3(0.12, 0.01, length), Vector3(sx * (width * 0.5 - 1.15), 0.048, 0), "road_paint", Color(0.8, 0.79, 0.74))
	# one span, or two over a pier in the middle where the river is wide
	var spans: Array = [[-length * 0.5 + 1.0, length * 0.5 - 1.0]]
	if length > 44.0:
		spans = [[-length * 0.5 + 1.0, -0.4], [0.4, length * 0.5 - 1.0]]
		k.box(Vector3(width * 0.9, 3.0, 1.6), Vector3(0, -1.9, 0), "concrete", dark)
		for sx: float in [-1.0, 1.0]:
			_nose(k, Vector3(sx * (width * 0.45 + 0.6), -1.9, 0), sx, 1.6, 1.2, 3.0, "concrete", dark)
	for sp: Array in spans:
		var z0: float = sp[0]
		var z1: float = sp[1]
		var n := maxi(4, roundi((z1 - z0) / 4.6))
		var p := (z1 - z0) / n
		var height := clampf(p * 1.15, 4.6, 5.8)
		var at := func(i: int) -> float: return z0 + i * p
		for sx: float in [-1.0, 1.0]:
			var x: float = sx * (width * 0.5 - 0.15)
			# the chords, the inclined end posts, the verticals and the
			# diagonals (a Pratt's lean down towards the middle), a gusset at
			# each joint of the top chord
			k.beam(Vector3(x, 0.3, z0), Vector3(x, 0.3, z1), 0.34, 0.62, "paint", paint)
			k.beam(Vector3(x, height, at.call(1)), Vector3(x, height, at.call(n - 1)), 0.36, 0.42, "paint", paint)
			k.beam(Vector3(x, 0.3, z0), Vector3(x, height, at.call(1)), 0.36, 0.42, "paint", paint)
			k.beam(Vector3(x, 0.3, z1), Vector3(x, height, at.call(n - 1)), 0.36, 0.42, "paint", paint)
			for i in range(1, n):
				var zi: float = at.call(i)
				k.beam(Vector3(x, 0.6, zi), Vector3(x, height - 0.2, zi), 0.26, 0.2, "paint", paint)
				k.block(Vector3(0.4, 0.7, 0.8), Vector3(x, height - 0.1, zi), "paint", paint.darkened(0.08))
				k.block(Vector3(0.38, 0.8, 0.9), Vector3(x, 0.45, zi), "paint", paint.darkened(0.08))
			for j in range(1, n - 1):
				var down_mid := (j + 0.5) < n * 0.5
				var top_z: float = at.call(j) if down_mid else at.call(j + 1)
				var bot_z: float = at.call(j + 1) if down_mid else at.call(j)
				k.beam(Vector3(x, height - 0.2, top_z), Vector3(x, 0.55, bot_z), 0.2, 0.14, "paint", paint)
			# the bearings on the abutment
			for zz: float in [z0, z1]:
				k.block(Vector3(0.6, 0.25, 0.7), Vector3(x, -0.1, zz), "metal_dark", Color(0.18, 0.18, 0.17))
		# overhead: a strut across at each panel point, crossed rods between
		# them, and the portals deeper at the ends, knee braced
		for i in range(1, n):
			var zi: float = at.call(i)
			var x0: float = width * 0.5 - 0.15
			var deep := 0.6 if i == 1 or i == n - 1 else 0.28
			k.beam(Vector3(-x0, height - deep * 0.5, zi), Vector3(x0, height - deep * 0.5, zi), 0.22, deep, "paint", paint)
			if i == 1 or i == n - 1:
				for sx: float in [-1.0, 1.0]:
					k.beam(Vector3(sx * x0, height - 1.6, zi), Vector3(sx * (x0 - 1.3), height - 0.6, zi), 0.14, 0.14, "paint", paint)
			if i < n - 1:
				var zn: float = at.call(i + 1)
				k.rod(Vector3(-x0, height, zi), Vector3(x0, height, zn), 0.04, "paint", paint.darkened(0.1))
				k.rod(Vector3(x0, height, zi), Vector3(-x0, height, zn), 0.04, "paint", paint.darkened(0.1))
		# the cross girders under the deck
		for i in n + 1:
			k.block(Vector3(width + 0.1, 0.55, 0.32), Vector3(0, -0.66, at.call(i)), "paint", paint.darkened(0.15))
	# the abutments
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(width + 0.8, 1.6, 1.6), Vector3(0, -0.85, sz * (length * 0.5 - 0.7)), "concrete", dark)
		k.block(Vector3(width - 2.0, 0.008, 0.06), Vector3(0, 0.048, sz * (length * 0.5 - 1.2)), "metal_dark", null, Vector3.ZERO, false)


# --- the timber trestle -------------------------------------------------------------

static func _timber(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var wood := Color(0.52, 0.47, 0.4).lerp(Color(0.45, 0.38, 0.3), rng.randf())
	var old := wood.darkened(0.3)
	# the stringers, then the planks across them (no two laid quite alike), the
	# running strips for the wheels along the top
	for j in 5:
		k.block(Vector3(0.24, 0.42, length), Vector3(lerpf(-width * 0.5 + 0.4, width * 0.5 - 0.4, j / 4.0), -0.33, 0), "wood_dark", old)
	var planks := int(length / 0.3)
	for i in planks:
		var z := -length * 0.5 + (i + 0.5) * length / planks
		k.block(Vector3(width - rng.randf_range(0.0, 0.25), 0.08, 0.27), Vector3(rng.randf_range(-0.06, 0.06), -0.03, z), "wood", wood.lightened(rng.randf_range(-0.08, 0.06)), Vector3(0, rng.randf_range(-0.012, 0.012), 0), false)
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.9, 0.05, length - 0.4), Vector3(sx * 0.95, 0.03, 0), "wood", wood.lightened(0.08), Vector3.ZERO, false)
		# the wheel guards and the fence: posts, a top and a middle rail, a
		# brace out from each post to the end of the bent under it
		var gx: float = sx * (width * 0.5 - 0.35)
		k.block(Vector3(0.24, 0.22, length - 0.2), Vector3(gx, 0.09, 0), "wood_dark", old)
		var px: float = sx * (width * 0.5 - 0.1)
		var posts := maxi(2, roundi(length / 2.4))
		for i in posts + 1:
			var z := -length * 0.5 + 0.2 + i * (length - 0.4) / posts
			k.block(Vector3(0.15, 1.15, 0.15), Vector3(px, 0.5, z), "wood_dark", old)
			k.beam(Vector3(px + sx * 0.02, 0.4, z), Vector3(sx * (width * 0.5 + 0.42), -0.6, z), 0.1, 0.1, "wood_dark", old)
		k.block(Vector3(0.1, 0.14, length - 0.3), Vector3(px, 1.02, 0), "wood", wood)
		k.block(Vector3(0.07, 0.12, length - 0.3), Vector3(px, 0.58, 0), "wood", wood)
	# the pile bents, one every four and a half metres: a cap beam on four piles,
	# crossed braces bolted to them
	var bents := maxi(2, roundi((length - 3.0) / 4.5))
	for i in bents + 1:
		var z := -length * 0.5 + 1.5 + i * (length - 3.0) / bents
		k.block(Vector3(width + 1.0, 0.34, 0.36), Vector3(0, -0.72, z), "wood_dark", old)
		var xs: Array[float] = [-width * 0.5 + 0.3, -width / 6.0, width / 6.0, width * 0.5 - 0.3]
		for x: float in xs:
			k.cyl(0.15, 0.18, 3.3, Vector3(x, -2.45, z), "wood_dark", old.darkened(0.1))
		k.beam(Vector3(xs[0], -0.95, z + 0.2), Vector3(xs[3], -2.4, z + 0.2), 0.22, 0.07, "wood_dark", old)
		k.beam(Vector3(xs[3], -0.95, z - 0.2), Vector3(xs[0], -2.4, z - 0.2), 0.22, 0.07, "wood_dark", old)


# --- the Bailey bridge --------------------------------------------------------------

## One Bailey panel, 3.05 m long and 1.45 m deep, at `x`, its foot at `y0`,
## its middle at `z`: chords, a vertical at each end and in the middle, the
## diagonals braced from the foot of each end to the head of the middle.
static func _panel(k: BuildingKit, x: float, y0: float, z: float, col: Color) -> void:
	var h := 1.45
	var hl := 1.5
	k.block(Vector3(0.1, 0.12, 3.05), Vector3(x, y0 + h - 0.06, z), "paint", col)
	k.block(Vector3(0.1, 0.12, 3.05), Vector3(x, y0 + 0.06, z), "paint", col)
	for dz: float in [-hl, 0.0, hl]:
		k.block(Vector3(0.09, h - 0.2, 0.08), Vector3(x, y0 + h * 0.5, z + dz), "paint", col)
	for dz: float in [-hl, hl]:
		k.bar(Vector3(x, y0 + 0.12, z + dz * 0.95), Vector3(x, y0 + h - 0.12, z + dz * 0.08), 0.07, 0.06, "paint", col)
	k.cyl(0.05, 0.05, 0.16, Vector3(x, y0 + h - 0.06, z - hl), "metal_dark", Color(0.15, 0.15, 0.14), Vector3(0, 0, PI * 0.5), 6, false)
	k.cyl(0.05, 0.05, 0.16, Vector3(x, y0 + 0.06, z - hl), "metal_dark", Color(0.15, 0.15, 0.14), Vector3(0, 0, PI * 0.5), 6, false)


static func _bailey(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var olive := Color(0.3, 0.32, 0.21).lerp(Color(0.35, 0.33, 0.25), rng.randf())
	var wood := Color(0.47, 0.4, 0.31)
	var n := maxi(2, int((length - 1.0) / 3.05))
	var length_p := n * 3.05
	var z0 := -length_p * 0.5
	# a long span takes a second storey of panels to carry a tank across
	var storeys := 2 if length_p > 27.0 else 1
	# the transoms across under the deck, the stringers on them, and the chess
	# (the deck planks) laid across between the ribands
	for i in n * 2 + 1:
		k.block(Vector3(width + 0.7, 0.26, 0.18), Vector3(0, -0.36, z0 + i * 1.525), "paint", olive.darkened(0.2))
	for j in 6:
		k.block(Vector3(0.12, 0.14, length_p), Vector3(lerpf(-width * 0.5 + 1.0, width * 0.5 - 1.0, j / 5.0), -0.16, 0), "paint", olive.darkened(0.25))
	var chess := int(length_p / 0.55)
	for i in chess:
		k.block(Vector3(width - 1.5, 0.07, 0.5), Vector3(0, -0.04, z0 + (i + 0.5) * length_p / chess), "wood", wood.lightened(rng.randf_range(-0.06, 0.05)), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.22, 0.2, length_p), Vector3(sx * (width * 0.5 - 0.82), 0.08, 0), "wood_dark", wood.darkened(0.3))
		# two trusses of panels a side (and a storey of them over those on a
		# long span), the rakers out from their heads to the transoms' ends
		for i in n:
			var zc := z0 + (i + 0.5) * 3.05
			for s in storeys:
				for off: float in [0.45, 0.15]:
					_panel(k, sx * (width * 0.5 - off), -0.3 + s * 1.45, zc, olive)
			k.bar(Vector3(sx * (width * 0.5 - 0.15), 1.05, zc - 1.5), Vector3(sx * (width * 0.5 + 0.3), -0.3, zc - 1.5), 0.08, 0.08, "paint", olive.darkened(0.1))
		# the end posts, the bearings and base plates, the ramps down off it
		for sz: float in [-1.0, 1.0]:
			k.block(Vector3(0.4, 1.7 * storeys, 0.2), Vector3(sx * (width * 0.5 - 0.3), -0.35 + 0.85 * storeys, sz * (length_p * 0.5 + 0.1)), "paint", olive.darkened(0.1))
			k.block(Vector3(0.7, 0.2, 0.9), Vector3(sx * (width * 0.5 - 0.3), -0.5, sz * length_p * 0.5), "metal_dark", Color(0.17, 0.17, 0.16))
	for sz: float in [-1.0, 1.0]:
		var rl := maxf(0.5, (length - length_p) * 0.5)
		k.block(Vector3(width - 1.7, 0.1, rl), Vector3(0, -0.04, sz * (length_p + rl) * 0.5), "paint", olive.darkened(0.12), Vector3.ZERO, false)
		k.block(Vector3(width + 0.6, 0.3, 1.1), Vector3(0, -0.62, sz * length_p * 0.5), "wood_dark", Color(0.3, 0.26, 0.2))
		# the military load class, a yellow disc on a post at each end
		var sp := Vector3(-width * 0.5 - 0.3, 0, sz * (length_p * 0.5 + 0.8))
		k.rod(sp + Vector3(0, -0.1, 0), sp + Vector3(0, 1.75, 0), 0.03, "metal_dark", Color(0.2, 0.2, 0.2))
		k.cyl(0.3, 0.3, 0.025, sp + Vector3(0, 1.7, sz * 0.04), "paint", Color(0.85, 0.66, 0.12), Vector3(PI * 0.5, 0, 0), 16, false)
		k.cyl(0.18, 0.18, 0.03, sp + Vector3(0, 1.7, sz * 0.045), "paint", Color(0.08, 0.08, 0.08), Vector3(PI * 0.5, 0, 0), 12, false)
		k.cyl(0.14, 0.14, 0.035, sp + Vector3(0, 1.7, sz * 0.05), "paint", Color(0.85, 0.66, 0.12), Vector3(PI * 0.5, 0, 0), 12, false)


# --- the pontoon bridge -------------------------------------------------------------

static func _pontoon(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var grey := Color(0.31, 0.34, 0.3).lerp(Color(0.36, 0.36, 0.33), rng.randf())
	var wood := Color(0.46, 0.4, 0.32)
	var old := wood.darkened(0.32)
	# the pontoons, riding the water a few metres apart, each moored to an
	# anchor upstream and (every other one) downstream
	var reach := length * 0.5 - 5.0
	var n := maxi(2, roundi(reach * 2.0 / 4.0) + 1)
	for i in n:
		var z := -reach + i * reach * 2.0 / (n - 1)
		k.box(Vector3(width + 1.4, 0.8, 1.8), Vector3(0, -0.6, z), "paint", grey)
		k.block(Vector3(width + 1.5, 0.06, 1.9), Vector3(0, -0.18, z), "paint", grey.darkened(0.2))
		for sx: float in [-1.0, 1.0]:
			_nose(k, Vector3(sx * (width * 0.5 + 0.7 + 0.45), -0.6, z), sx, 1.8, 0.9, 0.8, "paint", grey)
			if sx > 0.0 or i % 2 == 0:
				k.rod(Vector3(sx * (width * 0.5 + 1.3), -0.25, z), Vector3(sx * (width * 0.5 + 11.0), -1.8, z + rng.randf_range(-1.0, 1.0)), 0.018, "metal_dark", Color(0.12, 0.12, 0.11), 4, false)
	# the balks along over them, the chess across, the curbs
	for j in 5:
		k.block(Vector3(0.15, 0.16, length - 6.0), Vector3(lerpf(-width * 0.5 + 0.5, width * 0.5 - 0.5, j / 4.0), -0.2, 0), "wood_dark", old)
	var chess := int((length - 1.0) / 0.34)
	for i in chess:
		k.block(Vector3(width - 0.3, 0.06, 0.31), Vector3(0, -0.06, -length * 0.5 + 0.5 + (i + 0.5) * (length - 1.0) / chess), "wood", wood.lightened(rng.randf_range(-0.07, 0.05)), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		var cx: float = sx * (width * 0.5 - 0.3)
		k.block(Vector3(0.2, 0.2, length - 1.0), Vector3(cx, 0.08, 0), "wood_dark", old)
		# rope rails on posts
		var posts := maxi(2, roundi(length / 3.0))
		for i in posts + 1:
			var z := -length * 0.5 + 0.6 + i * (length - 1.2) / posts
			k.block(Vector3(0.09, 1.0, 0.09), Vector3(sx * (width * 0.5 - 0.1), 0.5, z), "wood_dark", old)
		for y: float in [0.95, 0.55]:
			k.rod(Vector3(sx * (width * 0.5 - 0.1), y, -length * 0.5 + 0.6), Vector3(sx * (width * 0.5 - 0.1), y, length * 0.5 - 0.6), 0.02, "fabric", Color(0.55, 0.5, 0.4), 4, false)
	# the landing bays: a trestle by each bank, a ramp off onto it
	for sz: float in [-1.0, 1.0]:
		var tz: float = sz * (length * 0.5 - 4.0)
		k.block(Vector3(width + 0.6, 0.3, 0.3), Vector3(0, -0.32, tz), "paint", grey.darkened(0.15))
		for sx: float in [-1.0, 1.0]:
			k.block(Vector3(0.22, 2.4, 0.22), Vector3(sx * (width * 0.5 + 0.1), -1.5, tz), "paint", grey.darkened(0.15))
		k.block(Vector3(width - 0.4, 0.1, 2.6), Vector3(0, -0.03, sz * (length * 0.5 - 1.3)), "paint", grey.darkened(0.05), Vector3(sz * 0.02, 0, 0), false)


# --- footbridges --------------------------------------------------------------------

static func _foot(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var paint: Color = [Color(0.26, 0.34, 0.4), Color(0.3, 0.36, 0.3), Color(0.55, 0.53, 0.5)][rng.randi_range(0, 2)]
	var galv := Color(0.6, 0.61, 0.6)
	var conc := Color(0.58, 0.57, 0.54)
	# the plate girders either side, the grating between them
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.14, 0.7, length), Vector3(sx * (width * 0.5 - 0.07), -0.3, 0), "paint", paint)
		k.block(Vector3(0.3, 0.04, length), Vector3(sx * (width * 0.5 - 0.15), 0.05, 0), "paint", paint)
		k.block(Vector3(0.3, 0.04, length), Vector3(sx * (width * 0.5 - 0.15), -0.63, 0), "paint", paint)
	k.block(Vector3(width - 0.2, 0.06, length), Vector3(0, -0.02, 0), "galvanised", galv)
	var bars := int(length / 0.5)
	for i in bars:
		k.block(Vector3(width - 0.25, 0.01, 0.04), Vector3(0, 0.015, -length * 0.5 + (i + 0.5) * length / bars), "metal_dark", Color(0.3, 0.3, 0.3), Vector3.ZERO, false)
	# the railings: posts, a handrail, two rails under it, a kick plate
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (width * 0.5 - 0.06)
		var posts := maxi(2, roundi(length / 1.6))
		for i in posts + 1:
			var z := -length * 0.5 + 0.1 + i * (length - 0.2) / posts
			k.block(Vector3(0.06, 1.1, 0.06), Vector3(x, 0.6, z), "galvanised", galv)
		k.rod(Vector3(x, 1.15, -length * 0.5 + 0.1), Vector3(x, 1.15, length * 0.5 - 0.1), 0.03, "galvanised", galv, 6, false)
		for y: float in [0.75, 0.4]:
			k.rod(Vector3(x, y, -length * 0.5 + 0.1), Vector3(x, y, length * 0.5 - 0.1), 0.015, "galvanised", galv, 4, false)
		k.block(Vector3(0.02, 0.15, length - 0.2), Vector3(x, 0.12, 0), "galvanised", galv)
	# the columns standing in the river, a cross head on each; the bank seats
	var cols := maxi(1, roundi((length - 8.0) / 10.0))
	for i in range(1, cols + 1):
		var z := -length * 0.5 + i * length / (cols + 1)
		k.block(Vector3(width + 0.2, 0.3, 0.5), Vector3(0, -0.8, z), "concrete", conc)
		for sx: float in [-1.0, 1.0]:
			k.cyl(0.25, 0.25, 3.0, Vector3(sx * (width * 0.5 - 0.35), -2.4, z), "concrete", conc.darkened(0.12), Vector3.ZERO, 12)
	for sz: float in [-1.0, 1.0]:
		k.box(Vector3(width + 0.6, 0.8, 1.2), Vector3(0, -0.6, sz * (length * 0.5 - 0.6)), "concrete", conc.darkened(0.15))


static func _suspension(k: BuildingKit, width: float, length: float, rng: RandomNumberGenerator) -> void:
	var wood := Color(0.5, 0.44, 0.36).lerp(Color(0.42, 0.36, 0.28), rng.randf())
	var old := wood.darkened(0.3)
	var steel := Color(0.22, 0.22, 0.21)
	var conc := Color(0.56, 0.55, 0.52)
	var tz := length * 0.5 - 3.4  # the towers, on the banks
	var top := 4.6
	var low := 1.1  # where the cables sag to, mid stream
	# the planks across on their bearers, a kick board along each edge
	var planks := int(length / 0.26)
	for i in planks:
		var z := -length * 0.5 + (i + 0.5) * length / planks
		k.block(Vector3(width - rng.randf_range(0.0, 0.12), 0.06, 0.22), Vector3(0, -0.04, z), "wood", wood.lightened(rng.randf_range(-0.08, 0.06)), Vector3(0, rng.randf_range(-0.02, 0.02), 0), false)
	for sx: float in [-1.0, 1.0]:
		k.block(Vector3(0.12, 0.2, length), Vector3(sx * (width * 0.5 - 0.06), -0.17, 0), "wood_dark", old)
		k.block(Vector3(0.05, 0.14, length - 0.2), Vector3(sx * (width * 0.5 - 0.03), 0.06, 0), "wood_dark", old)
	var bearers := int(length / 1.5)
	for i in bearers + 1:
		k.block(Vector3(width + 0.3, 0.12, 0.12), Vector3(0, -0.28, -length * 0.5 + i * length / bearers), "wood_dark", old)
	for sx: float in [-1.0, 1.0]:
		var x: float = sx * (width * 0.5 + 0.12)
		# the main cable over the towers, its backstays down to the anchor blocks
		var prev := Vector3(x, top, -tz)
		var segs := 16
		for s in range(1, segs + 1):
			var t := float(s) / segs
			var z := lerpf(-tz, tz, t)
			var y := low + (top - low) * pow(2.0 * t - 1.0, 2.0)
			var cur := Vector3(x, y, z)
			k.rod(prev, cur, 0.035, "metal_dark", steel, 6, false)
			prev = cur
		# the hangers down to the bearers, and a hand wire along them
		var hangers := int(tz * 2.0 / 1.5)
		for h in range(1, hangers):
			var t := float(h) / hangers
			var z := lerpf(-tz, tz, t)
			var y := low + (top - low) * pow(2.0 * t - 1.0, 2.0)
			k.rod(Vector3(x, y, z), Vector3(x, -0.25, z), 0.012, "metal_dark", steel, 4, false)
		k.rod(Vector3(x, 1.0, -tz), Vector3(x, 1.0, tz), 0.02, "metal_dark", steel, 4, false)
		for sz: float in [-1.0, 1.0]:
			k.rod(Vector3(x, top, sz * tz), Vector3(x, 0.35, sz * (length * 0.5 - 0.4)), 0.035, "metal_dark", steel, 6, false)
			k.box(Vector3(0.7, 0.5, 0.8), Vector3(x, 0.1, sz * (length * 0.5 - 0.4)), "concrete", conc)
			# the tower: a squared post on a footing, braced back
			k.block(Vector3(0.3, top + 0.4, 0.3), Vector3(x, (top + 0.4) * 0.5 - 0.2, sz * tz), "wood_dark", old)
			k.box(Vector3(0.6, 0.4, 0.6), Vector3(x, -0.1, sz * tz), "concrete", conc)
	for sz: float in [-1.0, 1.0]:
		k.block(Vector3(width + 0.9, 0.3, 0.32), Vector3(0, top + 0.05, sz * tz), "wood_dark", old)
		k.beam(Vector3(-(width * 0.5 + 0.12), top - 1.2, sz * tz), Vector3(0, top - 0.1, sz * tz), 0.14, 0.12, "wood_dark", old)
		k.beam(Vector3(width * 0.5 + 0.12, top - 1.2, sz * tz), Vector3(0, top - 0.1, sz * tz), 0.14, 0.12, "wood_dark", old)


# --- a bridge structure's own model (Structure, kind "bridge") ----------------------------

## A concrete road bridge on piers - deck, kerbed footways, parapet walls,
## the girders and pier heads under it, abutments into the banks, a lamp at
## each end - or (variant 1) a harbour quay: a massive concrete wall down to
## the seabed with bollards, fenders and a ladder.
static func build_for(bridge: Structure, rng: RandomNumberGenerator) -> void:
	var width := bridge.size.x
	var length := bridge.size.z
	if bridge.variant >= ARCH:
		build(BuildingKit.nodes(bridge.model, rng), bridge.variant, width, length, rng)
		return
	var conc := Color(0.6, 0.58, 0.54)
	var dark_v := Color(0.42, 0.41, 0.39)
	if bridge.variant == 1:
		# the quay: a block of concrete from the seabed up, a lip round the top
		bridge._mk(Res.box(Vector3(width, 3.5, length)), "concrete", Vector3(0, -1.72, 0), Vector3.ZERO, conc)
		bridge._mk(Res.box(Vector3(width + 0.3, 0.25, length + 0.3)), "concrete", Vector3(0, -0.02, 0), Vector3.ZERO, conc.lightened(0.06))
		bridge._mk(Res.box(Vector3(width - 1.2, 0.02, length - 1.2)), "concrete_floor", Vector3(0, 0.115, 0), Vector3.ZERO, Color(0.5, 0.49, 0.46), false)
		for sx: float in [-1.0, 1.0]:
			var n := int(length / 5.0)
			for i in n:
				var z := -length * 0.5 + (i + 0.5) * length / n
				# bollards on the edge, tyre fenders on the wall
				bridge._mk(Res.cyl(0.16, 0.2, 0.42, 10), "metal_dark", Vector3(sx * (width * 0.5 - 0.45), 0.31, z), Vector3.ZERO, Color(0.12, 0.12, 0.12))
				bridge._mk(Res.cyl(0.22, 0.22, 0.06, 10), "metal_dark", Vector3(sx * (width * 0.5 - 0.45), 0.53, z), Vector3.ZERO, Color(0.12, 0.12, 0.12))
				var ty := Res.mi(bridge.model, Res.torus(0.18, 0.42), Res.mat(Color(0.05, 0.05, 0.05)), Vector3(sx * (width * 0.5 + 0.22), -0.55, z + 1.2), Vector3(0, 0, PI * 0.5), false)
				ty.scale = Vector3(1.0, 1.0, 1.0)
		# a ladder down the far end, a lamp and a mooring post at the head
		for i in 9:
			bridge._mk(Res.box(Vector3(0.5, 0.04, 0.05)), "metal", Vector3(0, -0.2 - i * 0.32, -length * 0.5 - 0.06), Vector3.ZERO, Color(0.3, 0.3, 0.3), false)
		for sx: float in [-0.28, 0.28]:
			bridge._mk(Res.box(Vector3(0.05, 3.0, 0.05)), "metal", Vector3(sx, -1.4, -length * 0.5 - 0.06), Vector3.ZERO, Color(0.3, 0.3, 0.3), false)
		lamp(bridge, Vector3(width * 0.5 - 0.6, 0.1, length * 0.5 - 2.0))
		return
	# the deck: a thick slab, asphalt down the middle between kerbed footways
	bridge._mk(Res.box(Vector3(width, 0.55, length)), "concrete", Vector3(0, -0.25, 0), Vector3.ZERO, conc)
	bridge._mk(Res.box(Vector3(width - 2.0, 0.02, length)), "asphalt", Vector3(0, 0.035, 0), Vector3.ZERO, null, false)
	for sx: float in [-1.0, 1.0]:
		bridge._mk(Res.box(Vector3(0.62, 0.16, length)), "concrete", Vector3(sx * (width * 0.5 - 0.67), 0.08, 0), Vector3.ZERO, conc.lightened(0.05), false)
		# parapet wall with its coping, drain holes along the foot
		bridge._mk(Res.box(Vector3(0.36, 0.9, length - 1.0)), "concrete", Vector3(sx * (width * 0.5 - 0.18), 0.45, 0), Vector3.ZERO, conc)
		BuildingWalls.coping(BuildingKit.nodes(bridge.model, rng).at_point(Vector3(sx * (width * 0.5 - 0.18), 0, 0), Vector3(0, PI * 0.5, 0)), length - 0.96, 0.36, 0.9, "concrete", conc.lightened(0.04))
		# the girder under the edge, stained by the weather
		bridge._mk(Res.box(Vector3(0.5, 0.75, length)), "concrete", Vector3(sx * (width * 0.5 - 0.9), -0.88, 0), Vector3.ZERO, dark_v)
		# a white line along the edge of the carriageway
		bridge._mk(Res.box(Vector3(0.12, 0.01, length)), "road_paint", Vector3(sx * (width * 0.5 - 1.15), 0.048, 0), Vector3.ZERO, Color(0.8, 0.79, 0.74), false)
	# the piers: a wall of concrete under the deck, a cutwater upstream and down
	var spans := maxi(2, int(round(length / 9.0)))
	for i in range(1, spans):
		var z := -length * 0.5 + i * length / spans
		bridge._mk(Res.box(Vector3(width * 0.82, 2.6, 1.1)), "concrete", Vector3(0, -2.0, z), Vector3.ZERO, dark_v)
		bridge._mk(Res.box(Vector3(width * 0.9, 0.35, 1.4)), "concrete", Vector3(0, -0.68, z), Vector3.ZERO, conc)
		for sx: float in [-1.0, 1.0]:
			bridge._mk(Res.cyl(0.55, 0.55, 2.6, 8), "concrete", Vector3(sx * width * 0.41, -2.0, z), Vector3.ZERO, dark_v)
	# the abutments, into the banks at either end
	for sz: float in [-1.0, 1.0]:
		bridge._mk(Res.box(Vector3(width - 2.0, 0.008, 0.06)), "metal_dark", Vector3(0, 0.048, sz * (length * 0.5 - 0.4)), Vector3.ZERO, null, false)
		bridge._mk(Res.box(Vector3(width + 0.8, 1.6, 1.4)), "concrete", Vector3(0, -0.85, sz * (length * 0.5 - 0.6)), Vector3.ZERO, dark_v)
		for sx: float in [-1.0, 1.0]:
			bridge._mk(Res.box(Vector3(0.5, 1.1, 0.5)), "concrete", Vector3(sx * (width * 0.5 - 0.18), 0.55, sz * (length * 0.5 - 0.25)), Vector3.ZERO, conc.lightened(0.04))
	lamp(bridge, Vector3(width * 0.5 - 0.2, 0.95, length * 0.5 - 1.2))
	lamp(bridge, Vector3(-(width * 0.5 - 0.2), 0.95, -(length * 0.5 - 1.2)))


## (view) A bridge that isn't whole: built as if it were, then cut. Brought
## down, its middle (GAP of its length either side of the
## centre) is gone, and the spans that held it lie broken in the river, their
## ends still on the stubs they fell from. Going up, it's out from the near
## bank (-z) as far as the work has got. A member that runs the bridge's
## way (a deck slab, a girder, a truss's chord, a cable, a stretch of
## railing) is cut where the gap is and what's left of it kept, each piece its
## own, drawn in to fit; a short one is kept or not by where it stands.


## (view) A bridge that isn't whole: built as if it were, then cut. Brought
## down, its middle (GAP of its length either side of the
## centre) is gone, and the spans that held it lie broken in the river, their
## ends still on the stubs they fell from. Going up, it's out from the near
## bank (-z) as far as the work has got. A member that runs the bridge's
## way (a deck slab, a girder, a truss's chord, a cable, a stretch of
## railing) is cut where the gap is and what's left of it kept, each piece its
## own, drawn in to fit; a short one is kept or not by where it stands.
static func cut(bridge: Structure, rng: RandomNumberGenerator) -> void:
	var length := bridge.size.z
	var width := bridge.size.x
	var lo: float
	var hi: float
	if not bridge.built:
		lo = -length * 0.5 + 2.0 + clampf(bridge.progress, 0.0, 1.0) * (length - 2.0)
		hi = INF
	else:
		lo = -length * GAP
		hi = length * GAP
	for c in bridge.model.get_children():
		var n3 := c as Node3D
		if n3 == null:
			continue
		var mi := c as MeshInstance3D
		if mi == null or mi.mesh == null:
			# (a lamp and its light: kept or not by where it stands)
			if n3.position.z > lo and n3.position.z < hi:
				bridge.model.remove_child(n3)
				n3.queue_free()
			continue
		var bb: AABB = mi.transform * mi.mesh.get_aabb()
		var z0 := bb.position.z
		var z1 := bb.end.z
		if z1 <= lo or z0 >= hi:
			continue
		if z1 - z0 < 3.0:
			var zc := (z0 + z1) * 0.5
			if zc > lo and zc < hi:
				bridge.model.remove_child(mi)
				mi.queue_free()
			continue
		# the long member: drawn in to what's left of it each side
		var right: MeshInstance3D = null
		if z1 > hi + 0.3:
			right = mi.duplicate() as MeshInstance3D
			bridge.model.add_child(right)
			var k := (z1 - hi) / (z1 - z0)
			right.transform = Transform3D(Basis.from_scale(Vector3(1, 1, k)), Vector3(0, 0, hi - z0 * k)) * mi.transform
			var tint: Variant = Mats.get_inst(mi, &"tint")
			if tint != null:
				Mats.set_inst(right, &"tint", tint)
		if z0 < lo - 0.3:
			var k := (lo - z0) / (z1 - z0)
			mi.transform = Transform3D(Basis.from_scale(Vector3(1, 1, k)), Vector3(0, 0, z0 * (1.0 - k))) * mi.transform
		else:
			bridge.model.remove_child(mi)
			mi.queue_free()
	if not bridge.built:
		return
	# the fallen spans: a slab broken off each stub, its end still up on the
	# stub and the rest down in the river, and the wreckage between
	var col := color_of(bridge.variant)
	var kind := "wood" if bridge.variant in [TIMBER, PONTOON, SUSPENSION] else ("metal_dark" if bridge.variant in [TRUSS, BAILEY, FOOT] else "concrete")
	var thick := 0.25 if is_foot(bridge.variant) else 0.5
	var drop := 2.2
	for sz: float in [-1.0, 1.0]:
		var span := hi * rng.randf_range(0.75, 0.95)
		var pitch: float = -atan2(drop, span) * sz
		var roll := rng.randf_range(-0.12, 0.12)
		bridge._mk(Res.box(Vector3(width * rng.randf_range(0.8, 0.95), thick, span)), kind, Vector3(rng.randf_range(-0.3, 0.3), -drop * 0.5 - thick * 0.5, sz * (hi - span * 0.5 + 0.3)), Vector3(pitch, 0, roll), col.darkened(0.08))
	for i in rng.randi_range(3, 5):
		var at := Vector3(rng.randf_range(-0.4, 0.4) * width, -LEVEL_UNDER, rng.randf_range(-0.8, 0.8) * hi)
		var e := Vector3(rng.randf_range(0.6, 1.8), rng.randf_range(0.3, 0.7), rng.randf_range(0.6, 2.2))
		bridge._mk(Res.box(e), kind, at, Vector3(rng.randf_range(-0.3, 0.3), rng.randf() * TAU, rng.randf_range(-0.3, 0.3)), col.darkened(rng.randf_range(0.05, 0.25)))


## (a fallen bridge's wreckage) How far under the deck it lies: in the river
## (whose surface is half a metre down), only its tops showing.


## (a fallen bridge's wreckage) How far under the deck it lies: in the river
## (whose surface is half a metre down), only its tops showing.
const LEVEL_UNDER := 1.0


static func lamp(bridge: Structure, p: Vector3) -> void:
	BuildingFittings.lamp(BuildingKit.nodes(bridge.model), p, Vector3(-signf(p.x), 0, 0), 4.6)


## Where the doors hang in a doorway wall (local z: just inside its outer face).


## A bridge structure's model: built whole, then cut where it's down or not
## across yet (a quay is never either).
static func build_bridge(job: StructureModelJob) -> void:
	var st := job.st
	build_for(st, job.rng)
	st._bridge_shown = st._bridge_look()
	if st.variant != QUAY and (st.wrecked or not st.built):
		cut(st, job.rng)
