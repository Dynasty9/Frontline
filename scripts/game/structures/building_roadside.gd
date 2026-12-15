class_name BuildingRoadside
extends RefCounted
## What stands beside a country road out of town: a filling station's
## forecourt canopy, its pump islands and the tall price sign that brings
## drivers in off the road. Built in a kit facing the road (the road toward
## -z), all three in one brand's colours (`brand`), so a station reads as one
## place from far off.

## The brands' colours: [main, second].
const BRANDS := [
	[Color(0.72, 0.12, 0.1), Color(0.95, 0.78, 0.15)],
	[Color(0.12, 0.42, 0.24), Color(0.92, 0.9, 0.84)],
	[Color(0.14, 0.3, 0.62), Color(0.92, 0.55, 0.12)],
	[Color(0.9, 0.62, 0.1), Color(0.2, 0.2, 0.22)],
]
const WHITE := Color(0.86, 0.86, 0.83)
## How far the station's apron's middle stands in from its verge line (the
## road's edge and a step): RoadsideStops lays the station out round it, and
## Decor marks the apron by it.
const APRON_Z := 10.25
const STEEL := Color(0.42, 0.43, 0.44)


static func colours(brand: int) -> Array:
	return BRANDS[absi(brand) % BRANDS.size()]


## The canopy over the pumps, `w` along the road by `d` deep: a flat roof on
## four square columns, the deep fascia round it in the brand's colours
## standing proud of the roof (so from above the roof reads as a tray of
## seamed sheet inside its rim), the brand's name along both long sides and
## its roundel at the ends, the light panels in its underside.
static func canopy(k: BuildingKit, brand: int, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	var h := 4.8
	var deep := 1.05
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * w * 0.3, 0, sz * d * 0.22)
			k.box(Vector3(0.4, h, 0.4), at + Vector3(0, h * 0.5, 0), "hdpe", Color(0.78, 0.79, 0.8))
			# (clad in the brand's colour to head height, a crash kerb at its foot)
			k.box(Vector3(0.48, 2.0, 0.48), at + Vector3(0, 1.2, 0), "hdpe", c[0], Vector3.ZERO, false)
			k.box(Vector3(0.48, 0.08, 0.5), at + Vector3(0, 2.2, 0), "hdpe", c[1], Vector3.ZERO, false)
			k.box(Vector3(0.75, 0.2, 0.75), at + Vector3(0, 0.1, 0), "concrete", Color(0.62, 0.62, 0.6))
			k.box(Vector3(0.77, 0.06, 0.77), at + Vector3(0, 0.17, 0), "paint", Color(0.85, 0.68, 0.12), Vector3.ZERO, false)
	# the roof: a tray of light grey sheet, its standing seams across it, sunk
	# a hand's breadth inside the fascia's rim
	var top := h + deep - 0.22
	k.box(Vector3(w - 0.1, 0.12, d - 0.1), Vector3(0, top - 0.06, 0), "galvanised", Color(0.5, 0.52, 0.54))
	var seams := int(w / 0.9)
	for i: int in seams:
		var x := -w * 0.5 + (i + 0.5) * w / seams
		k.box(Vector3(0.06, 0.06, d - 0.2), Vector3(x, top + 0.03, 0), "galvanised", Color(0.64, 0.66, 0.68), Vector3.ZERO, false)
	# the drainage gutter and a downpipe at one column
	k.box(Vector3(0.3, 0.3, 0.3), Vector3(w * 0.4, top + 0.05, -d * 0.36), "metal_dark", Color(0.25, 0.25, 0.26), Vector3.ZERO, false)
	# its soffit, white, under the fascia's foot
	k.box(Vector3(w - 0.12, 0.05, d - 0.12), Vector3(0, h + 0.03, 0), "hdpe", Color(0.9, 0.9, 0.88), Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		# the fascia: a deep band of the brand's main colour, a stripe of the
		# second along its foot, a white cap along its top edge
		k.box(Vector3(w + 0.1, deep, 0.1), Vector3(0, h + deep * 0.5, side * (d * 0.5)), "hdpe", c[0])
		k.box(Vector3(w + 0.14, 0.2, 0.12), Vector3(0, h + 0.12, side * (d * 0.5 + 0.02)), "hdpe", c[1], Vector3.ZERO, false)
		k.box(Vector3(w + 0.14, 0.05, 0.16), Vector3(0, h + deep + 0.02, side * (d * 0.5)), "hdpe", WHITE, Vector3.ZERO, false)
		k.box(Vector3(0.1, deep, d + 0.1), Vector3(side * (w * 0.5), h + deep * 0.5, 0), "hdpe", c[0])
		k.box(Vector3(0.12, 0.2, d + 0.14), Vector3(side * (w * 0.5 + 0.02), h + 0.12, 0), "hdpe", c[1], Vector3.ZERO, false)
		k.box(Vector3(0.16, 0.05, d + 0.14), Vector3(side * (w * 0.5), h + deep + 0.02, 0), "hdpe", WHITE, Vector3.ZERO, false)
		# the brand's name on the long sides, its roundel on the ends
		var face := k.at_point(Vector3(0, h + deep * 0.6, side * (d * 0.5 + 0.06)), Vector3(0, 0.0 if side < 0.0 else PI, 0))
		_name(face, w * 0.42, c[1], brand)
		var end := k.at_point(Vector3(side * (w * 0.5 + 0.06), h + deep * 0.58, 0), Vector3(0, -side * PI * 0.5, 0))
		_roundel(end, 0.36, c)
	# the light panels underneath, in rows (a few out)
	var rows := 2
	var per := maxi(2, int(w / 3.2))
	for r: int in rows:
		for i: int in per:
			if rng.randf() < 0.12:
				continue
			var x := -w * 0.5 + (i + 0.5) * w / per
			var z := (r - (rows - 1) * 0.5) * d * 0.4
			k.plate(Vector3(1.1, 0.02, 0.6), Vector3(x, h - 0.0, z), "window_lit", Color(0.9, 0.9, 0.84))


## The brands' names, spelt in the letters BuildingShops.GLYPHS can draw.
const NAMES := ["HELIO", "TOLCO", "FIOLE", "LUCET"]
const ALPHABET := "ILEHOUTACF"


## The brand's name in raised letters across `span`, in a kit on the face
## it's fixed to (seen from -z). (Seen from the front the kit's +x is on the
## left, so the letters run toward -x and each is drawn mirrored in x.)
static func _name(k: BuildingKit, span: float, col: Color, brand: int) -> void:
	var word: String = NAMES[absi(brand) % NAMES.size()]
	var gap := 0.3
	var total := word.length() + (word.length() - 1) * gap
	var s := span / total
	var h := minf(s * 1.5, 0.62)
	var x := -total * s * 0.5
	for ch: String in word.split(""):
		var gi := ALPHABET.find(ch)
		k.part(BuildingKit.shape("glyph|%d" % gi, func() -> Array:
			var out: Array = []
			for st: Array in BuildingShops.GLYPHS[gi]:
				out.append(BuildingKit.piece(Vector3(st[2] - st[0], st[3] - st[1], 1.0), Vector3(0.5 - (st[0] + st[2]) * 0.5, (st[1] + st[3]) * 0.5 - 0.5, 0)))
			return out), "paint", Transform3D(Basis.from_scale(Vector3(s, h, 0.02)), Vector3(-(x + s * 0.5), 0, -0.01)), col)
		x += s * (1.0 + gap)


## The brand's roundel, `r` across, on a face (seen from -z).
static func _roundel(k: BuildingKit, r: float, c: Array) -> void:
	k.cyl(r, r, 0.04, Vector3(0, 0, -0.02), "hdpe", c[1], Vector3(PI * 0.5, 0, 0), 20, false)
	k.cyl(r * 0.7, r * 0.7, 0.05, Vector3(0, 0, -0.03), "hdpe", c[0], Vector3(PI * 0.5, 0, 0), 18, false)
	k.box(Vector3(r * 1.5, r * 0.22, 0.02), Vector3(0, 0, -0.06), "hdpe", c[1], Vector3.ZERO, false)


## The shop's front, in a kit at the middle of its wall's foot (the
## forecourt toward -z): the brand's fascia band across it with the name,
## a flat canopy over the doors, a strip of the brand's colour at its ends.
static func shopfront(k: BuildingKit, brand: int, width: float) -> void:
	var c := colours(brand)
	const FACE := -0.2
	k.box(Vector3(width + 0.3, 0.8, 0.3), Vector3(0, 2.95, FACE - 0.15), "hdpe", c[0])
	k.box(Vector3(width + 0.34, 0.14, 0.34), Vector3(0, 2.55, FACE - 0.17), "hdpe", c[1], Vector3.ZERO, false)
	k.box(Vector3(width + 0.34, 0.05, 0.36), Vector3(0, 3.37, FACE - 0.17), "hdpe", WHITE, Vector3.ZERO, false)
	_name(k.at_point(Vector3(-width * 0.12, 3.0, FACE - 0.31)), width * 0.5, c[1], brand)
	_roundel(k.at_point(Vector3(width * 0.36, 2.98, FACE - 0.31)), 0.3, c)
	# the canopy over the way in: a thin flat slab on two tie rods
	k.box(Vector3(width * 0.5, 0.12, 1.4), Vector3(0, 2.44, FACE - 0.7), "hdpe", Color(0.82, 0.83, 0.84))
	k.plate(Vector3(width * 0.45, 0.01, 1.1), Vector3(0, 2.375, FACE - 0.7), "window_lit", Color(0.92, 0.92, 0.86))
	for sx: float in [-1.0, 1.0]:
		k.rod(Vector3(sx * width * 0.22, 3.2, FACE - 0.05), Vector3(sx * width * 0.22, 2.5, FACE - 1.35), 0.02, "stainless", Color(0.7, 0.7, 0.72))
	# (a doormat, and the opening hours by the door)
	k.plate(Vector3(1.6, 0.02, 0.9), Vector3(0, 0.01, FACE - 0.5), "rubber", Color(0.12, 0.12, 0.12))


## A forecourt's odds and ends, in a kit at its foot (the forecourt toward
## -z), by `kind`: 0 the air and water post, 1 the gas bottle cage, 2 the ice
## chest, 3 the tanks' vent stack, 4 a stack of tyres and the screenwash.
static func kit(k: BuildingKit, brand: int, kind: int, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	match kind:
		0:
			k.box(Vector3(0.9, 0.15, 0.9), Vector3(0, 0.075, 0), "concrete", Color(0.62, 0.62, 0.6))
			k.box(Vector3(0.36, 1.45, 0.3), Vector3(0, 0.875, 0), "hdpe", c[0])
			k.box(Vector3(0.38, 0.4, 0.32), Vector3(0, 1.4, 0), "hdpe", WHITE, Vector3.ZERO, false)
			k.plate(Vector3(0.22, 0.12, 0.01), Vector3(0, 1.42, -0.165), "window_lit", Color(0.35, 0.9, 0.4))
			for sx: float in [-1.0, 1.0]:
				# its two hoses coiled on the hooks either side
				k.cyl(0.17, 0.17, 0.06, Vector3(sx * 0.22, 0.95, 0), "rubber", Color(0.06, 0.06, 0.06), Vector3(0, 0, PI * 0.5), 12)
		1:
			# a galvanised mesh cage of gas bottles, padlocked
			k.box(Vector3(1.7, 0.05, 0.8), Vector3(0, 0.025, 0), "galvanised", STEEL)
			k.box(Vector3(1.7, 0.05, 0.8), Vector3(0, 1.55, 0), "galvanised", STEEL)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					k.box(Vector3(0.05, 1.55, 0.05), Vector3(sx * 0.83, 0.78, sz * 0.38), "galvanised", STEEL)
			k.box(Vector3(1.66, 1.45, 0.02), Vector3(0, 0.78, -0.39), "fence_metal", STEEL, Vector3.ZERO, false)
			k.box(Vector3(1.66, 1.45, 0.02), Vector3(0, 0.78, 0.39), "fence_metal", STEEL, Vector3.ZERO, false)
			for i: int in 6:
				if rng.randf() < 0.85:
					var bp := Vector3(-0.6 + (i % 3) * 0.6, 0.05, -0.17 + (i / 3) * 0.34)
					k.cyl(0.15, 0.15, 0.6, bp + Vector3(0, 0.3, 0), "paint", [Color(0.8, 0.12, 0.1), Color(0.2, 0.35, 0.7), Color(0.85, 0.55, 0.1)][i % 3], Vector3.ZERO, 10)
					k.cyl(0.07, 0.11, 0.12, bp + Vector3(0, 0.66, 0), "paint", STEEL, Vector3.ZERO, 8, false)
			k.box(Vector3(1.6, 0.3, 0.02), Vector3(0, 1.3, -0.41), "paint", c[0], Vector3.ZERO, false)
		2:
			# the ice chest: a white cabinet, its lid of glass, a blue front
			k.box(Vector3(1.3, 0.9, 0.75), Vector3(0, 0.45, 0), "hdpe", Color(0.88, 0.89, 0.9))
			k.box(Vector3(1.32, 0.42, 0.02), Vector3(0, 0.5, -0.385), "hdpe", Color(0.12, 0.35, 0.7), Vector3.ZERO, false)
			k.plate(Vector3(1.1, 0.01, 0.55), Vector3(0, 0.905, 0), "glass", Color(0.5, 0.6, 0.65))
		3:
			# the underground tanks' vent pipes, up the back fence, capped
			for i: int in 3:
				var x := (i - 1) * 0.28
				k.cyl(0.05, 0.05, 4.6, Vector3(x, 2.3, 0), "galvanised", STEEL, Vector3.ZERO, 8)
				k.cyl(0.09, 0.07, 0.16, Vector3(x, 4.66, 0), "metal_dark", Color(0.2, 0.2, 0.2), Vector3.ZERO, 8)
			for y: float in [1.2, 3.4]:
				k.box(Vector3(0.8, 0.06, 0.12), Vector3(0, y, 0.06), "galvanised", STEEL)
			k.box(Vector3(0.9, 0.3, 0.5), Vector3(0, 0.15, 0), "concrete", Color(0.6, 0.6, 0.58))
		_:
			# tyres stacked by the shop wall, the screenwash on its stand
			for i: int in rng.randi_range(3, 5):
				k.cyl(0.33, 0.33, 0.22, Vector3(-0.35, 0.11 + i * 0.22, 0), "rubber", Color(0.07, 0.07, 0.07), Vector3.ZERO, 14)
			k.box(Vector3(0.7, 0.7, 0.45), Vector3(0.45, 0.35, 0), "wood", Color(0.5, 0.4, 0.3))
			for i: int in 4:
				k.box(Vector3(0.12, 0.28, 0.1), Vector3(0.22 + (i % 2) * 0.2, 0.84, -0.1 + (i / 2) * 0.2), "hdpe", Color(0.2, 0.45, 0.85), Vector3.ZERO, false)


## The tank fill points, set into the apron in a kit at their middle: a row
## of round steel lids, each ringed in its grade's colour.
static func fills(k: BuildingKit, count: int) -> void:
	for i: int in count:
		var p := Vector3(0, 0.0, (i - (count - 1) * 0.5) * 1.1)
		k.cyl(0.36, 0.36, 0.02, p + Vector3(0, 0.045, 0), "concrete", Color(0.55, 0.55, 0.53), Vector3.ZERO, 16, false)
		k.cyl(0.3, 0.3, 0.025, p + Vector3(0, 0.05, 0), "steel", Color(0.32, 0.32, 0.32), Vector3.ZERO, 16, false)
		# (its grade in a dab of paint on the lid)
		k.box(Vector3(0.16, 0.01, 0.06), p + Vector3(0, 0.066, -0.18), "paint", [Color(0.1, 0.5, 0.2), Color(0.12, 0.12, 0.12), Color(0.8, 0.65, 0.1), Color(0.65, 0.15, 0.12)][i % 4], Vector3.ZERO, false)


## A pump island: the raised concrete island along the road with a pump at
## each end, their hoses hung on them, the steel guard posts at its ends.
static func island(k: BuildingKit, brand: int, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	var length := 5.2
	k.box(Vector3(length, 0.18, 1.2), Vector3(0, 0.09, 0), "concrete", Color(0.62, 0.61, 0.58))
	k.box(Vector3(length - 0.1, 0.03, 1.1), Vector3(0, 0.195, 0), "paint", c[1].darkened(0.1), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		var px := sx * 1.35
		# the pump: a white cabinet, its head in the brand's colour, the
		# display either side, the nozzles holstered both sides
		k.box(Vector3(0.95, 1.55, 0.52), Vector3(px, 0.18 + 0.78, 0), "hdpe", WHITE)
		k.box(Vector3(1.0, 0.42, 0.56), Vector3(px, 0.18 + 1.76, 0), "hdpe", c[0])
		k.box(Vector3(1.0, 0.06, 0.58), Vector3(px, 0.18 + 1.52, 0), "paint", c[1], Vector3.ZERO, false)
		for side: float in [-1.0, 1.0]:
			k.plate(Vector3(0.5, 0.3, 0.01), Vector3(px, 0.18 + 1.25, side * 0.265), "glass", Color(0.12, 0.14, 0.14))
			for j: int in 3:
				var hx := px - 0.3 + j * 0.3
				k.box(Vector3(0.08, 0.2, 0.1), Vector3(hx, 0.18 + 0.95, side * 0.3), "plain_dark", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
			# a hose looped down from the cabinet's side
			var hose := k.at_point(Vector3(px + 0.4, 0, side * 0.3))
			hose.rod(Vector3(0, 1.3, 0), Vector3(0.12, 0.45, side * 0.05), 0.025, "rubber", Color(0.06, 0.06, 0.06))
			hose.rod(Vector3(0.12, 0.45, side * 0.05), Vector3(0, 1.0, 0), 0.025, "rubber", Color(0.06, 0.06, 0.06))
		if rng.randf() < 0.2:
			# (its glass shot out)
			k.box(Vector3(0.4, 0.25, 0.02), Vector3(px, 0.18 + 1.25, 0.27), "plain_dark", Color(0.03, 0.03, 0.03), Vector3.ZERO, false)
	for sx: float in [-1.0, 1.0]:
		k.cyl(0.08, 0.08, 1.0, Vector3(sx * (length * 0.5 - 0.15), 0.68, 0), "paint", Color(0.85, 0.7, 0.12), Vector3.ZERO, 8)
	# a bin and the windscreen squeegee bucket
	k.cyl(0.2, 0.18, 0.7, Vector3(0.0, 0.53, 0.3), "paint", STEEL)
	k.cyl(0.16, 0.14, 0.32, Vector3(0.0, 0.34, -0.32), "paint", c[0], Vector3.ZERO, 10, false)


## The price sign at the road's edge: a tall slim board on a plinth, the
## brand's panel at its top (roundel and name), the lit prices under it, a
## grade to a row, seen down the road both ways.
static func pylon(k: BuildingKit, brand: int, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	var h := 6.6
	k.box(Vector3(1.9, 0.5, 0.6), Vector3(0, 0.25, 0), "concrete", Color(0.62, 0.62, 0.6))
	# the board, edged in brushed aluminium
	k.box(Vector3(1.7, h - 0.5, 0.36), Vector3(0, 0.5 + (h - 0.5) * 0.5, 0), "hdpe", Color(0.16, 0.17, 0.18))
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.08, h - 0.45, 0.4), Vector3(sx * 0.87, 0.5 + (h - 0.5) * 0.5, 0), "aluminium", Color(0.75, 0.76, 0.77))
	k.box(Vector3(1.82, 0.08, 0.42), Vector3(0, h + 0.04, 0), "aluminium", Color(0.75, 0.76, 0.77))
	k.box(Vector3(1.7, 1.9, 0.38), Vector3(0, h - 0.95, 0), "hdpe", c[0])
	k.box(Vector3(1.7, 0.12, 0.39), Vector3(0, h - 1.96, 0), "hdpe", c[1], Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		var face := k.at_point(Vector3(0, 0, side * 0.19), Vector3(0, 0.0 if side < 0.0 else PI, 0))
		_roundel(face.at_point(Vector3(0, h - 0.62, 0)), 0.38, c)
		_name(face.at_point(Vector3(0, h - 1.45, -0.01)), 1.3, c[1], brand)
		# the prices: a grade's colour tab, the figures lit in amber
		for i: int in 3:
			var y := h - 2.45 - i * 0.62
			face.plate(Vector3(1.5, 0.5, 0.01), Vector3(0, y, -0.005), "paint", Color(0.07, 0.07, 0.08))
			face.plate(Vector3(0.3, 0.42, 0.01), Vector3(0.55, y, -0.012), "paint", [Color(0.1, 0.55, 0.2), Color(0.85, 0.7, 0.1), Color(0.12, 0.12, 0.12)][i])
			# (seen from the road the kit's +x is on the left: the figures run
			# toward -x after the tab, a point after the first)
			for j: int in 4:
				var lit := rng.randf() < 0.96
				face.plate(Vector3(0.16, 0.3, 0.01), Vector3(0.24 - j * 0.21 - (0.06 if j > 0 else 0.0), y, -0.012), "window_lit" if lit else "paint", Color(1.0, 0.55, 0.12) if lit else Color(0.15, 0.08, 0.04))
			face.plate(Vector3(0.04, 0.04, 0.01), Vector3(0.115, y - 0.13, -0.012), "window_lit", Color(1.0, 0.55, 0.12))
		# the opening hours under it all
		face.plate(Vector3(1.3, 0.32, 0.01), Vector3(0, 1.0, -0.005), "paint", WHITE)
