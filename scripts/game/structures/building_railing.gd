class_name BuildingRailing
extends RefCounted
## Steelwork for getting up high and staying up there. The railing of an old
## radio mast: angle-iron posts, a flat top rail and a knee rail, each panel
## laced with flat bar in a zigzag (top rail to knee rail, knee rail to the toe
## plate), the way a lattice girder is. And a caged steel ladder fixed to a
## wall, its rails carried over the parapet at the top so a man has something
## to hold as he steps across. Both in a kit's frame, like the other building
## components; plain bars, since they're thin (BuildingKit.bar).

const GALV := Color(0.56, 0.58, 0.57)


## A lattice railing standing on the line from `a` to `b`, `h` high, a post
## at least every `post_every` metres.
static func lattice(k: BuildingKit, a: Vector3, b: Vector3, h: float, col: Color, post_every := 1.2) -> void:
	var run := b - a
	var span := run.length()
	if span < 0.05:
		return
	var along := run / span
	var bays := maxi(1, ceili(span / post_every))
	var knee := h * 0.52
	var up := Vector3.UP
	for i in bays + 1:
		var p := a + along * (span * i / bays)
		k.bar(p, p + up * h, 0.05, 0.05, "steel", col)
	k.bar(a + up * h, b + up * h, 0.065, 0.03, "steel", col)
	k.bar(a + up * knee, b + up * knee, 0.05, 0.012, "steel", col)
	k.bar(a + up * 0.06, b + up * 0.06, 0.012, 0.12, "steel", col.darkened(0.1), false)
	# the lacing: a zigzag in each band of each bay, the bays' zigzags meeting at the posts
	for i in bays:
		var p0 := a + along * (span * i / bays)
		var bl := span / bays
		var n := maxi(2, int(round(bl / 0.32)))
		for band: Array in [[0.12, knee], [knee, h]]:
			var lo: float = band[0]
			var hi: float = band[1]
			for j in n:
				var x0 := bl * j / n
				var x1 := bl * (j + 1) / n
				var y0 := lo if j % 2 == 0 else hi
				var y1 := hi if j % 2 == 0 else lo
				k.bar(p0 + along * x0 + up * y0, p0 + along * x1 + up * y1, 0.03, 0.006, "steel", col, false)


## A lattice railing round a circle of radius `r` at height `y` (a catwalk
## round a tank), in `segs` straight panels.
static func lattice_ring(k: BuildingKit, r: float, y: float, h: float, col: Color, segs := 16) -> void:
	for i in segs:
		var a0 := TAU * i / segs
		var a1 := TAU * (i + 1) / segs
		lattice(k, Vector3(cos(a0) * r, y, sin(a0) * r), Vector3(cos(a1) * r, y, sin(a1) * r), h, col, 10.0)


## A steel ladder up a wall from the ground to `top` (the deck it serves),
## carried `over` higher and back over the parapet; in a kit whose +z is out
## of the wall at its foot. A safety cage of hoops from head height up.
static func wall_ladder(k: BuildingKit, top: float, over: float, rng: RandomNumberGenerator) -> void:
	var col := GALV.darkened(rng.randf_range(0.0, 0.15))
	var off := 0.18  # (the rails stand this far out on their brackets)
	var head := top + over + 0.35
	for sx: float in [-0.22, 0.22]:
		k.bar(Vector3(sx, 0.0, off), Vector3(sx, head, off), 0.06, 0.016, "steel", col)
		# (the goose-neck: up, over the coping, down onto the roof)
		k.bar(Vector3(sx, head, off), Vector3(sx, head + 0.2, -0.15), 0.06, 0.016, "steel", col)
		k.bar(Vector3(sx, head + 0.2, -0.15), Vector3(sx, top + 0.15, -0.55), 0.06, 0.016, "steel", col)
		var y := 1.0
		while y < top:
			k.bar(Vector3(sx, y, off), Vector3(sx, y, 0.0), 0.04, 0.04, "steel", col, false)
			y += 1.8
	var rungs := int(head / Vantage.ROOF_RUNG)  # (Vantage.rungs says where they are)
	for i in rungs:
		var y := Vantage.ROOF_RUNG * (i + 1)
		k.rod(Vector3(-0.22, y, off), Vector3(0.22, y, off), 0.014, "steel", col, 5, false)
	# the cage: hoops and the straps that tie them, out from the rails
	var c0 := 2.4
	if head - c0 > 0.9:
		var hy := c0
		while hy <= head:
			k.part(BuildingKit.ring(0.36, 0.385), "steel", Transform3D(Basis.IDENTITY, Vector3(0, hy, off + 0.36)), col, false)
			hy += 0.9
		for s in 5:
			var a := PI * (0.15 + 0.7 * s / 4.0)
			var p := Vector3(cos(a) * 0.37, 0, off + 0.36 + sin(a) * 0.37)
			k.bar(p + Vector3(0, c0, 0), p + Vector3(0, head, 0), 0.03, 0.008, "steel", col, false)
