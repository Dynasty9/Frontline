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
const STEEL := Color(0.42, 0.43, 0.44)


static func colours(brand: int) -> Array:
	return BRANDS[absi(brand) % BRANDS.size()]


## The canopy over the pumps, `w` along the road by `d` deep: a deep flat
## roof on four square columns, its fascia in the brand's colours all round,
## the light panels in its underside.
static func canopy(k: BuildingKit, brand: int, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	var h := 4.7
	var deep := 0.8
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var at := Vector3(sx * w * 0.3, 0, sz * d * 0.22)
			k.box(Vector3(0.42, h, 0.42), at + Vector3(0, h * 0.5, 0), "paint", WHITE.darkened(0.05))
			# (clad in the brand's colour to head height, a crash kerb at its foot)
			k.box(Vector3(0.46, 1.9, 0.46), at + Vector3(0, 1.15, 0), "paint", c[0], Vector3.ZERO, false)
			k.box(Vector3(0.7, 0.22, 0.7), at + Vector3(0, 0.11, 0), "concrete", Color(0.6, 0.6, 0.57))
	# the roof slab, its fascia: a band of the brand colour with a stripe of the
	# second along its foot
	k.box(Vector3(w, 0.18, d), Vector3(0, h + deep - 0.09, 0), "metal_dark", Color(0.34, 0.35, 0.36))
	k.box(Vector3(w - 0.2, 0.06, d - 0.2), Vector3(0, h + 0.03, 0), "paint", WHITE, Vector3.ZERO, false)
	for side: float in [-1.0, 1.0]:
		k.box(Vector3(w + 0.1, deep, 0.08), Vector3(0, h + deep * 0.5, side * (d * 0.5 + 0.02)), "paint", c[0], Vector3.ZERO, false)
		k.box(Vector3(w + 0.12, 0.14, 0.1), Vector3(0, h + 0.1, side * (d * 0.5 + 0.03)), "paint", c[1], Vector3.ZERO, false)
		k.box(Vector3(0.08, deep, d + 0.1), Vector3(side * (w * 0.5 + 0.02), h + deep * 0.5, 0), "paint", c[0], Vector3.ZERO, false)
		k.box(Vector3(0.1, 0.14, d + 0.12), Vector3(side * (w * 0.5 + 0.03), h + 0.1, 0), "paint", c[1], Vector3.ZERO, false)
	# the brand's roundel on the fascia over the way in, both faces
	for side: float in [-1.0, 1.0]:
		k.cyl(0.55, 0.55, 0.05, Vector3(0, h + deep * 0.5, side * (d * 0.5 + 0.07)), "paint", c[1], Vector3(PI * 0.5, 0, 0), 18, false)
		k.cyl(0.36, 0.36, 0.06, Vector3(0, h + deep * 0.5, side * (d * 0.5 + 0.08)), "paint", c[0], Vector3(PI * 0.5, 0, 0), 16, false)
	# the light panels underneath, in rows (a few out)
	var rows := 2
	var per := maxi(2, int(w / 3.2))
	for r: int in rows:
		for i: int in per:
			if rng.randf() < 0.15:
				continue
			var x := -w * 0.5 + (i + 0.5) * w / per
			var z := (r - (rows - 1) * 0.5) * d * 0.4
			k.plate(Vector3(1.1, 0.02, 0.6), Vector3(x, h - 0.0, z), "window_lit", Color(0.9, 0.9, 0.84))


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
		k.box(Vector3(0.95, 1.55, 0.52), Vector3(px, 0.18 + 0.78, 0), "paint", WHITE)
		k.box(Vector3(1.0, 0.42, 0.56), Vector3(px, 0.18 + 1.76, 0), "paint", c[0])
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


## The price sign at the road's edge: a tall board on its two legs, the
## brand's name panel at its top and the price boards under it, seen down the
## road both ways.
static func pylon(k: BuildingKit, brand: int, rng: RandomNumberGenerator) -> void:
	var c := colours(brand)
	var h := 6.4
	for sx: float in [-1.0, 1.0]:
		k.box(Vector3(0.22, h, 0.22), Vector3(sx * 0.75, h * 0.5, 0), "paint", STEEL)
	k.box(Vector3(1.8, 0.4, 0.5), Vector3(0, 0.2, 0), "concrete", Color(0.6, 0.6, 0.57))
	k.box(Vector3(1.8, 1.7, 0.34), Vector3(0, h - 0.85, 0), "paint", c[0])
	k.box(Vector3(1.86, 0.12, 0.38), Vector3(0, h + 0.02, 0), "paint", c[1])
	for side: float in [-1.0, 1.0]:
		k.cyl(0.55, 0.55, 0.04, Vector3(0, h - 0.85, side * 0.18), "paint", c[1], Vector3(PI * 0.5, 0, 0), 18, false)
		k.cyl(0.36, 0.36, 0.05, Vector3(0, h - 0.85, side * 0.19), "paint", c[0], Vector3(PI * 0.5, 0, 0), 16, false)
	# the prices: dark boards with their figures, one a grade
	for i: int in 3:
		var y := h - 2.1 - i * 0.62
		k.box(Vector3(1.7, 0.52, 0.3), Vector3(0, y, 0), "paint", WHITE if i == 0 else Color(0.14, 0.15, 0.16))
		for side: float in [-1.0, 1.0]:
			k.plate(Vector3(0.36, 0.3, 0.01), Vector3(0.55, y, side * 0.155), "paint", c[i % 2])
			for j: int in 4:
				if rng.randf() < 0.9:
					k.plate(Vector3(0.14, 0.3, 0.01), Vector3(-0.55 + j * 0.2, y, side * 0.156), "window_lit" if i > 0 else "paint", Color(0.95, 0.72, 0.2) if i > 0 else Color(0.12, 0.12, 0.12))
