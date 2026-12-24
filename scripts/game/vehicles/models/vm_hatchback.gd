class_name VmHatchback
extends RefCounted
## Hatchback: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Hatchback: a compact five-door after the Hyundai i-Blue concept - a low
## pointed nose, a long raked windscreen, a rising beltline and a short,
## steep hatch. The Sport sits lower on dark wheels, with a roof spoiler, a
## splitter and skirts and a two-tone racing livery.
static func build(k: VehicleModels, rng_seed: int, sport: bool, team := -1) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 53, false)
	var acc := Color(0.82, 0.81, 0.77)
	if sport:
		var liv := [[Color(0.12, 0.2, 0.42), Color(0.82, 0.81, 0.77)], [Color(0.6, 0.12, 0.09), Color(0.82, 0.81, 0.77)],
			[Color(0.78, 0.77, 0.73), Color(0.14, 0.14, 0.15)], [Color(0.13, 0.13, 0.14), Color(0.75, 0.55, 0.12)],
			[Color(0.7, 0.55, 0.14), Color(0.13, 0.13, 0.14)]]
		var lv: Array = liv[absi(hash(rng_seed * 13 + 3)) % liv.size()]
		col = lv[0]
		acc = lv[1]
	var dy := -0.045 if sport else 0.0
	var key := "civ_hbs" if sport else "civ_hb"
	var hw := 0.88
	var zf := -1.31
	var zr := 1.34
	var wr := 0.31
	k._box(m, Vector3(1.2, 0.16, 3.6), Vector3(0, 0.3 + dy, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.48 + dy, z), Vector3(1.24, 0.36, 0.72))
	var prof := [-2.1, 0.28, 2.1, 0.28, 2.18, 0.55, 2.15, 1.02, 1.6, 1.06, -0.75, 0.96, -1.95, 0.78, -2.15, 0.62, -2.17, 0.45]
	for i in range(1, prof.size(), 2):
		prof[i] = float(prof[i]) + dy
	# The i-Blue's nose is one smooth curve round into the wings: the body is
	# cut into strips across its length, and the plan's rounded corners took
	# only the few where the corners start, leaving four flat facets at each
	# front corner that flashed in turn. An arch far below the body adds a
	# strip at each of its chords without cutting anything, so one laid over
	# the nose's rounding gives it twice the strips there (bunched toward the
	# tip, where the curve is tightest). A wreck keeps the old body.
	var arches := [[zf, wr, 0.37], [zr, wr, 0.37]]
	if not k.wreck:
		# (one only: two more, over the nose's tip and the tail's corners,
		# cut strips so narrow at the body's rounded ends that each dropped a
		# spike under its corner)
		arches.append([-2.17 + 0.275, -5.0, 0.275])
	VmCiv._xbody(k, m, key + ("_body" if k.wreck else "_body_nose"), prof, -hw, hw, 0.06, arches, "car_paint", col, 8, [0.55, 0.2, 0.45, 0.16], VmCiv.ROLL)
	# glasshouse
	var lo := PackedVector3Array([Vector3(-0.8, 0.965 + dy, -0.75), Vector3(0.8, 0.965 + dy, -0.75), Vector3(0.76, 1.035 + dy, 1.98), Vector3(-0.76, 1.035 + dy, 1.98)])
	var hi := PackedVector3Array([Vector3(-0.67, 1.47 + dy, -0.08), Vector3(0.67, 1.47 + dy, -0.08), Vector3(0.62, 1.42 + dy, 1.45), Vector3(-0.62, 1.42 + dy, 1.45)])
	VmCiv._glasshouse(k, m, key, lo, hi, 0.03, col)
	var inside := Vector3(0, 1.2 + dy, 0.6)
	VmCiv._pane(k, m, key + "_ws", VmCiv._face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# (only in a parked car: see _suv)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, VmCiv._face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	VmCiv._pane(k, m, key + "_rw", VmCiv._face(lo, hi, 2), inside, 0.08, 0.92, 0.12, 0.9, 0.0, 0.012, "glass")
	if not sport:
		# The roof is the body's own pressing on most: the concept's
		# panoramic glass on some (chosen with the paint, as a parked car
		# is keyed by it), a small tilting sunroof over the front seats on
		# others. (Every one under a dark glass lid read from above as a
		# black hole in the street.) A wreck keeps its glass.
		# (Two in three now keep the plain painted roof, one in six the
		# sunroof, one in six the glass, and that glass is the concept's
		# framed panel inside a broad band of the roof's paint, not a lid to
		# its edges: from above, a dark slab the size of the roof read as a
		# black hole in the street on any paint.)
		var roof_kind: int = 0 if k.wreck else [3, 1, 2, 2, 2, 2][absi(hash([col, 57])) % 6]
		if roof_kind == 0:
			VmCiv._pane(k, m, key + "_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.1, 0.9, 0.06, 0.9, 0.0, 0.006, "glass")
		elif roof_kind == 1:
			VmCiv._pane(k, m, key + "_sun_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.24, 0.76, 0.1, 0.42, 0.0, 0.006, "glass")
		elif roof_kind == 3:
			# (opaque, as every roof's glass is: the lining is behind it)
			VmCiv._pane(k, m, key + "_pano_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.2, 0.8, 0.12, 0.74, 0.0, 0.006, "glass")
	# the shoulder: a crease pressed along the flank under the beltline, its
	# shadowed underside a fine dark line from wing to tail (the door's top
	# half leans in above it on the real car; a slab side read as cut sheet)
	if not k.wreck:
		for s: float in [-1.0, 1.0]:
			VmCiv._slab(k, m, Vector3(s * (hw + 0.002), 0.78 + dy, -1.4), Vector3(s * (hw + 0.002), 0.92 + dy, 1.9), 0.014, 0.008, "car_paint", col.darkened(0.3), Vector3.UP)
	for f: int in [1, 3]:
		var a: bool = f == 1
		for w: Variant in [[0.04, 0.42], [0.47, 0.75], [0.79, 0.9]]:
			var u0: float = w[0] if a else 1.0 - float(w[1])
			var u1: float = w[1] if a else 1.0 - float(w[0])
			VmCiv._pane(k, m, "%s_sw%d_%d" % [key, f, int(u0 * 100)], VmCiv._face(lo, hi, f), inside, u0, u1, 0.07, 0.9, 0.0, 0.012, "glass")
	VmCiv._car_details(k, m, dy, zr, 0.97 + dy)
	# the bonnet's shut line; the tailgate's down the back to the bumper's
	# parting line across the tail, and the black diffuser under it
	VmCiv._bonnet_line(k, m, prof, 0.66, -0.8, -1.88)
	# one ordinary hatchback in five on a bonnet from the breaker's yard
	var odd := absi(hash(rng_seed * 31 + 7))
	if not sport and not k.wreck and odd % 5 == 0:
		VmCiv._odd_bonnet(k, m, prof, 0.66, -0.84, -1.84, col, odd >> 4)
	var tz := func(y: float) -> float: return 2.18 - (y - 0.55 - dy) * 0.03 / 0.47 + 0.004
	VmCiv._gap(k, m, [Vector3(-0.6, 1.0 + dy, tz.call(1.0 + dy)), Vector3(-0.6, 0.6 + dy, tz.call(0.6 + dy)), Vector3(0.6, 0.6 + dy, tz.call(0.6 + dy)), Vector3(0.6, 1.0 + dy, tz.call(1.0 + dy))])
	VehicleBody.seam(k, m, [Vector3(-0.66, 0.555 + dy, 2.184), Vector3(0.66, 0.555 + dy, 2.184)], 0.004)
	k._box(m, Vector3(1.24, 0.12, 0.024), Vector3(0, 0.367 + dy, 2.138), "plain_dark", VmCiv.TRIM, Vector3(0.29, 0, 0))
	for s: float in [-1.0, 1.0]:
		# red reflectors in the bumper's corners
		VmCiv._lamp(k, m, Vector3(0.1, 0.03, 0.012), Vector3(s * 0.56, 0.5 + dy, 2.17), VmCiv.TAIL)
		if not sport:
			# black sill mouldings between the arches (the Sport has skirts)
			k._box(m, Vector3(0.03, 0.09, 1.86), Vector3(s * (hw + 0.002), 0.355 + dy, 0.015), "plain_dark", VmCiv.TRIM)
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			if sport:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.215, "gunmetal_w", Color(0.18, 0.18, 0.18))
			else:
				k._wheel(m, Vector3(s * 0.765, wr, z), wr, 0.205, "steel", Color(0.6, 0.61, 0.6))
		# door shut lines (z, foot): front door, rear door, the rear one
		# stopping on the wheel arch; the body-coloured handles
		for e: Vector2 in [Vector2(-0.72, 0.34), Vector2(0.44, 0.34), Vector2(1.26, 0.68)]:
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), 0.94 + dy, e.x), Vector3(s * (hw + 0.002), e.y + dy, e.x)])
		for z: float in [0.2, 1.1]:
			VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 0.88 + dy, z), Vector3(s, 0, 0), Vector3.BACK, 0.12, 0.005, "car_paint", col.darkened(0.15))
		VmCiv._mirror(k, m, s, Vector3(s * 0.8, 1.02 + dy, -0.62), 0.1, Vector3(0.1, 0.09, 0.15), "car_paint", col)
	# the face: swept lamps, a slim upper grille, the wide lower intake
	for s: float in [-1.0, 1.0]:
		var up := Vector3(0, 1, 0.5).normalized()
		VmCiv._slab(k, m, Vector3(s * 0.4, 0.68 + dy, -2.14), Vector3(s * 0.8, 0.735 + dy, -1.88), 0.1, 0.05, "gunmetal_w", null, up)
		VmCiv._slab(k, m, Vector3(s * 0.42, 0.685 + dy, -2.155), Vector3(s * 0.79, 0.74 + dy, -1.9), 0.075, 0.03, "signal_lens", VmCiv.LENS, up)
		VmCiv._slab(k, m, Vector3(s * 0.48, 0.69 + dy, -2.16), Vector3(s * 0.6, 0.71 + dy, -2.1), 0.05, 0.03, "signal_lens", VmCiv.HEAD, up)
		# the tail clusters wrapping round the corners: a black housing, the
		# red lens with the clear reversing lamp inboard of it, the amber
		# indicator at the tip on the wing
		var wrapped := Vector3(s * 0.76, 0, 0.65) * 0.007
		VmCiv._slab(k, m, Vector3(s * 0.38, 0.88 + dy, 2.166), Vector3(s * 0.69, 0.885 + dy, 2.159), 0.13, 0.03, "plain_dark", VmCiv.TRIM, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.68, 0.885 + dy, 2.154), Vector3(s * 0.85, 0.9 + dy, 1.954), 0.13, 0.03, "plain_dark", VmCiv.TRIM, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.47, 0.882 + dy, 2.173), Vector3(s * 0.69, 0.885 + dy, 2.166), 0.1, 0.03, "signal_lens", VmCiv.TAIL, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.4, 0.88 + dy, 2.174), Vector3(s * 0.47, 0.882 + dy, 2.173), 0.1, 0.03, "signal_lens", VmCiv.HEAD, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.68, 0.885 + dy, 2.16) + wrapped, Vector3(s * 0.8, 0.895 + dy, 2.02) + wrapped, 0.1, 0.03, "signal_lens", VmCiv.TAIL, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.8, 0.895 + dy, 2.02) + wrapped, Vector3(s * 0.85, 0.9 + dy, 1.96) + wrapped, 0.1, 0.03, "signal_lens", VmCiv.AMBER, Vector3.UP)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.62, 0.42 + dy, -2.15) + Vector3(0, 0, -0.015), 0.035)
	k._box(m, Vector3(0.5, 0.05, 0.03), Vector3(0, 0.66 + dy, -2.155), "plain", Color(0.06, 0.06, 0.06), Vector3(0.6, 0, 0), false)
	k._box(m, Vector3(0.9, 0.16, 0.03), Vector3(0, 0.44 + dy, -2.175), "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
	VmCiv._plate(k, m, Vector3(0, 0.5 + dy, -2.19), false, 0.46)
	VmCiv._plate(k, m, Vector3(0, 0.7 + dy, 2.165), true, 0.46)
	VmCiv._rod(k, m, Vector3(0, 1.08 + dy, 2.02), Vector3(0, 1.0 + dy, 2.12), 0.006, "plain_dark", VmCiv.TRIM, 4, false)
	k._box(m, Vector3(0.05, 0.05, 0.14), Vector3(0, 1.45 + dy, 1.2), "plain_dark", VmCiv.TRIM)
	if sport:
		_hatch_sport(k, acc, dy)


## Racing stripes over bonnet, roof and tail, the roof spoiler, a splitter
## and side skirts.
static func _hatch_sport(k: VehicleModels, acc: Color, dy: float) -> void:
	var m := k.root
	for x: float in [-0.14, 0.14]:
		VmCiv._slab(k, m, Vector3(x, 0.965 + dy + 0.004, -0.78), Vector3(x, 0.785 + dy + 0.004, -1.93), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		VmCiv._slab(k, m, Vector3(x, 0.785 + dy + 0.004, -1.93), Vector3(x, 0.63 + dy, -2.13), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		VmCiv._slab(k, m, Vector3(x, 1.474 + dy, -0.05), Vector3(x, 1.424 + dy, 1.42), 0.18, 0.006, "car_paint", acc, Vector3(1, 0, 0))
		VmCiv._slab(k, m, Vector3(x, 1.0 + dy, 2.163), Vector3(x, 0.8 + dy, 2.175), 0.006, 0.18, "car_paint", acc, Vector3(0, 0, 1))
	# spoiler over the hatch on two stays, its end plates
	var sp := Vector3(0, 1.44 + dy, 1.5)
	k._add(m, VehicleModels.loft("civ_hbs_wing", [-0.62, -0.06, 0.62, -0.06, 0.62, 0.16, -0.62, 0.16], [-0.62, -0.06, 0.62, -0.06, 0.62, 0.12, -0.62, 0.12], 0.0, 0.035, 0.012), "car_paint", acc, sp)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.025, 0.08, 0.24), sp + Vector3(s * 0.62, 0.0, 0.05), "car_paint", acc)
		k._box(m, Vector3(0.02, 0.06, 0.04), sp + Vector3(s * 0.3, -0.03, 0.02), "plain_dark", VmCiv.TRIM)
		k._box(m, Vector3(0.05, 0.07, 2.45), Vector3(s * 0.875, 0.3 + dy, 0.0), "plain_dark", VmCiv.TRIM)
		k._box(m, Vector3(0.012, 0.08, 2.45), Vector3(s * 0.9, 0.44 + dy, 0.0), "car_paint", acc, Vector3.ZERO, false)
	k._box(m, Vector3(1.7, 0.03, 0.12), Vector3(0, 0.27 + dy, -2.14), "plain_dark", VmCiv.TRIM)
	k._box(m, Vector3(1.4, 0.06, 0.1), Vector3(0, 0.3 + dy, 2.14), "plain_dark", VmCiv.TRIM)
	# twin tailpipes out of the diffuser
	for x: float in [0.35, 0.47]:
		VehicleFittings.exhaust(k, m, Vector3(x, 0.3 + dy, 2.11), Vector3.BACK, 0.1, 0.035, false)
