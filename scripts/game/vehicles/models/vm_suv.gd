class_name VmSuv
extends RefCounted
## SUV: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## SUV: a BMW X6 (E71) - a big high-shouldered body on large wheels under a
## coupe roofline sloping all the way to the boot lip, the twin kidney grille,
## twin ring headlights, L-shaped tail lights and quad exhausts.
static func build(k: VehicleModels, rng_seed: int, team := -1) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 61, false)
	var hw := 0.97
	var zf := -1.5
	var zr := 1.43
	var wr := 0.37
	# An X6 stands on 21 cm of clearance, its sills a hand higher off the road
	# than a saloon's: everything above the springs sits `lift` higher on the
	# same wheels (a body as low as the hatchback's read as a coupe). The
	# wheels, their arch mouldings and the tailpipes stay where they were;
	# the arches are cut round the wheels where they stand. A wreck keeps
	# its old ride height.
	var lift := 0.0 if k.wreck else 0.07
	var up := Vector3(0, lift, 0)
	k._box(m, Vector3(1.3, 0.16, 4.2), Vector3(0, 0.4, 0.0) + up, "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.6, z) + up, Vector3(1.35, 0.42, 0.82))
	var prof := [-2.36, 0.41, 2.36, 0.41, 2.45, 0.67, 2.44, 1.17, 2.3, 1.28, 1.6, 1.3, -0.62, 1.21, -2.2, 1.05, -2.42, 0.93, -2.45, 0.67]
	if not k.wreck:
		# The X6's shoulder climbs steeply from the A-pillar to the tail, so
		# its body side stands tall and its side glass is a short slot at the
		# back: the beltline here rises 6 cm more toward the C-pillar, over
		# the foot of the rear glass (a low level waist read as a saloon's).
		# (and the tail is the tailgate's top, a lip at the end of the
		# sloping glass: no boot deck behind it)
		prof = [-2.36, 0.41, 2.36, 0.41, 2.45, 0.67, 2.44, 1.17, 2.43, 1.29, 2.3, 1.33, 1.6, 1.36, -0.62, 1.21, -2.2, 1.05, -2.42, 0.93, -2.45, 0.67]
		for i in range(1, prof.size(), 2):
			prof[i] = float(prof[i]) + lift
	# (the arches cut close round the big wheels, 3 cm of gap over the tyre
	# under their cladding, as an X6's are filled by its 19-inch wheels: a
	# hand's gap over small-looking alloys read as a saloon's. A wreck keeps
	# its old arches.)
	var arch := 0.43 if k.wreck else 0.4
	# (In plan the tail's corners turn in round a broad radius into the
	# tailgate, as the X6's bumper and quarters wrap round: cut off over half
	# a metre they read as one flat slab across the back. A wreck keeps its
	# old corners.)
	var rnd := [0.6, 0.22, 0.5, 0.16] if k.wreck else [0.6, 0.22, 0.58, 0.22]
	VmCiv._xbody(k, m, "civ_suv_body" if k.wreck else "civ_suv_body_tall", prof, -hw, hw, 0.07, [[zf, wr, arch], [zr, wr, arch]], "car_paint", col, 8, rnd, VmCiv.ROLL)
	# (where the body's side stands at z, for the lamps wrapped round the tail)
	var side_at := func(z: float) -> float: return hw - VehicleWheelArches._taper(z, [-2.45, 2.45, rnd[0], rnd[1], rnd[2], rnd[3]])
	var lo := PackedVector3Array([Vector3(-0.88, 1.21, -0.62), Vector3(0.88, 1.21, -0.62), Vector3(0.8, 1.285, 2.05), Vector3(-0.8, 1.285, 2.05)])
	if not k.wreck:
		# The X6 is a fastback: its rear glass runs on down the roof's slope
		# to the tailgate's lip at the very tail, with no boot behind it
		# (ending on a deck 40 cm short of the tail, the glass made the
		# three-box saloon's stepped rear window).
		lo = PackedVector3Array([Vector3(-0.88, 1.21, -0.62), Vector3(0.88, 1.21, -0.62), Vector3(0.77, 1.31, 2.36), Vector3(-0.77, 1.31, 2.36)])
	# (the roof runs on over the rear seats before it falls to the boot lip,
	# so the cabin stands as tall and long as an SUV's: a short roof on a long
	# deck read as a saloon's). A wreck keeps its old, shorter roof.
	var hi := PackedVector3Array([Vector3(-0.7, 1.72, 0.06), Vector3(0.7, 1.72, 0.06), Vector3(0.66, 1.69, 1.08), Vector3(-0.66, 1.69, 1.08)])
	if k.wreck:
		hi = PackedVector3Array([Vector3(-0.69, 1.7, 0.12), Vector3(0.69, 1.7, 0.12), Vector3(0.64, 1.66, 0.85), Vector3(-0.64, 1.66, 0.85)])
	for i in 4:
		lo[i] = lo[i] + up
		hi[i] = hi[i] + up
	# (the live SUV's longer, higher roof and its glass under keys of their
	# own: a wreck keeps the old roof under the old ones, and the mesh cache
	# is by key)
	var gk := "civ_suv" if k.wreck else "civ_suv_hi"
	VmCiv._glasshouse(k, m, gk, lo, hi, 0.04, col)
	var inside := Vector3(0, 1.4, 0.5) + up
	VmCiv._pane(k, m, gk + "_ws", VmCiv._face(lo, hi, 0), inside, 0.03, 0.97, 0.04, 0.95, 0.0, 0.012, "glass")
	# (a shade is put up only in a parked car: one being driven shows its
	# dash through the glass, where a shade turned the windscreen to a pale
	# opaque card)
	if team < 0 and absi(hash([col, 43])) % 4 == 0:
		VehicleEquipment.sunshade(k, m, VmCiv._face(lo, hi, 0), inside, VehicleEquipment.SHADES[absi(hash([col, 44])) % VehicleEquipment.SHADES.size()])
	VmCiv._pane(k, m, gk + "_rw", VmCiv._face(lo, hi, 2), inside, 0.1, 0.9, 0.16, 0.88, 0.0, 0.012, "glass")
	# the sliding sunroof over the front seats (opaque: the roof lining is
	# behind it)
	VmCiv._pane(k, m, gk + "_roof", [hi[0], hi[1], hi[2], hi[3]], inside, 0.18, 0.82, 0.1, 0.7, 0.0, 0.006, "glass")
	for f: int in [1, 3]:
		var a: bool = f == 1
		for w: Variant in [[0.03, 0.43], [0.47, 0.8]]:
			var u0: float = w[0] if a else 1.0 - float(w[1])
			var u1: float = w[1] if a else 1.0 - float(w[0])
			VmCiv._pane(k, m, (gk + "_sw%d_%d") % [f, int(u0 * 100)], VmCiv._face(lo, hi, f), inside, u0, u1, 0.1, 0.88, 0.0, 0.012, "glass")
	VmCiv._car_details(k, m, 0.05 + lift, zr, 1.19 + lift)
	# the alloys: silver, but one owner in three ordered them in anthracite (a
	# street of these on one wheel read as stamped from one mould; a wreck's
	# stay silver; chosen by the paint, which is the parked car's look, so
	# every SUV of a paint is the same model)
	var rim := Color(0.55, 0.56, 0.56)
	if not k.wreck and absi(hash(VmCiv._paint(rng_seed, 61, false))) % 3 == 0:
		rim = Color(0.17, 0.17, 0.18)
	# the long bonnet's shut line, the tailgate's down the tail to above the
	# bumper (its glass is the rear window above)
	VmCiv._bonnet_line(k, m, prof, 0.72, -0.66, -2.16)
	var tz := func(y: float) -> float: return 2.45 - (y - lift - 0.67) * 0.01 / 0.5 + 0.004
	var lip := 1.22 if k.wreck else VmCiv._prof_top(prof, 2.39) + 0.003
	VmCiv._gap(k, m, [Vector3(-0.58, lip, 2.39), Vector3(-0.58, 1.15 + lift, tz.call(1.15 + lift)), Vector3(-0.58, 0.76 + lift, tz.call(0.76 + lift)), Vector3(0.58, 0.76 + lift, tz.call(0.76 + lift)), Vector3(0.58, 1.15 + lift, tz.call(1.15 + lift)), Vector3(0.58, lip, 2.39)])
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.835, wr, z), wr, 0.26, "steel", rim)
			# (an SUV's arches carry a broad black moulding, standing out
			# from the body, that a saloon's lack)
			if k.wreck:
				VmCiv._flare(k, m, "civ_suv_fl%d%d" % [int(s), int(z)], z, wr, 0.42, 0.46, s * hw - 0.03, s * hw + 0.025, 0.42, PI - 0.42, "plain_dark", VmCiv.TRIM, 7)
			else:
				VmCiv._flare(k, m, "civ_suv_mf%d%d" % [int(s), int(z)], z, wr, 0.39, 0.47, minf(s * (hw - 0.03), s * (hw + 0.035)), maxf(s * (hw - 0.03), s * (hw + 0.035)), 0.36, PI - 0.36, "plain_dark", VmCiv.TRIM, 7)
		# doors, chrome handles, the shoulder crease, black skirts, mirrors
		# (each shut line as (z, its foot): the rear one stops on the arch)
		for e: Vector2 in [Vector2(-0.6, 0.51 + lift), Vector2(0.46, 0.51 + lift), Vector2(1.36, 0.8)]:
			# (up to the rising shoulder, under its rolled edge)
			var top := 1.21 if k.wreck else maxf(1.21 + lift, VmCiv._prof_top(prof, e.x) - 0.015)
			VehicleBody.seam(k, m, [Vector3(s * (hw + 0.002), top, e.x), Vector3(s * (hw + 0.002), e.y, e.x)])
		for z: float in [0.22, 1.18]:
			VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.1 + lift, z), Vector3(s, 0, 0), Vector3.BACK, 0.15, 0.006, "steel", Color(0.65, 0.66, 0.66))
		k._box(m, Vector3(0.012, 0.02, 3.4), Vector3(s * (hw + 0.002), 1.06 + lift, 0.1), "car_paint", col.darkened(0.25), Vector3.ZERO, false)
		# (the sills' black cladding a hand deep, up to the arches' mouldings;
		# on the raised body it runs 25 cm up from the sill's foot, the
		# unpainted band round an SUV's lower body the eye reads it by)
		if k.wreck:
			k._box(m, Vector3(0.03, 0.12, 2.0), Vector3(s * (hw + 0.004), 0.48, -0.04), "plain_dark", VmCiv.TRIM)
		else:
			k._box(m, Vector3(0.035, 0.25, 1.98), Vector3(s * (hw + 0.006), 0.595, -0.04), "plain_dark", VmCiv.TRIM)
		VmCiv._mirror(k, m, s, Vector3(s * 0.88, 1.27, -0.5) + up, 0.1, Vector3(0.12, 0.11, 0.17), "car_paint", col)
		# headlights flanking the kidneys, two rings in each, wrapping round
		var lean_up := Vector3(0, 1, 0.1).normalized()
		VmCiv._slab(k, m, Vector3(s * 0.31, 0.87, -2.445) + up, Vector3(s * 0.67, 0.875, -2.445) + up, 0.12, 0.04, "gunmetal_w", null, lean_up)
		VmCiv._slab(k, m, Vector3(s * 0.66, 0.875, -2.44) + up, Vector3(s * 0.88, 0.9, -2.23) + up, 0.11, 0.04, "gunmetal_w", null, lean_up)
		VmCiv._slab(k, m, Vector3(s * 0.32, 0.87, -2.465) + up, Vector3(s * 0.66, 0.875, -2.465) + up, 0.09, 0.02, "signal_lens", VmCiv.LENS, lean_up)
		VmCiv._slab(k, m, Vector3(s * 0.67, 0.877, -2.455) + up, Vector3(s * 0.885, 0.9, -2.25) + up, 0.08, 0.02, "signal_lens", VmCiv.LENS, lean_up)
		for j in 2:
			k._add(m, Res.torus(0.03, 0.042), "signal_lens", VmCiv.HEAD, Vector3(s * (0.42 + j * 0.15), 0.872, -2.478) + up, Vector3(PI / 2, 0, 0))
		# the L-shaped tail lights across the corners in their black housings,
		# the clear reversing lamp in the inboard end, a reflector under them
		# (the corner's run from the tail's face to the quarter where the body
		# stands there, so it lies on the corner however round it turns)
		var wrapped := Vector3(s * 0.83, 0, 0.56) * 0.007
		var c0 := Vector3(s * 0.74, 1.1 + lift, 2.444)
		var c1 := Vector3(s * 0.93, 1.1 + lift, 2.164)
		if not k.wreck:
			c0 = Vector3(s * (float(side_at.call(2.444)) - 0.005), 1.1 + lift, 2.444)
			c1 = Vector3(s * (float(side_at.call(2.2)) - 0.005), 1.1 + lift, 2.2)
		VmCiv._slab(k, m, Vector3(s * 0.38, 1.1, 2.449) + up, Vector3(s * 0.75, 1.1, 2.449) + up, 0.13, 0.03, "plain_dark", VmCiv.TRIM, Vector3.UP)
		VmCiv._slab(k, m, c0, c1, 0.13, 0.03, "plain_dark", VmCiv.TRIM, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.48, 1.1, 2.457) + up, Vector3(s * 0.75, 1.1, 2.457) + up, 0.1, 0.03, "signal_lens", VmCiv.TAIL, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.4, 1.1, 2.458) + up, Vector3(s * 0.48, 1.1, 2.458) + up, 0.1, 0.03, "signal_lens", VmCiv.HEAD, Vector3.UP)
		VmCiv._slab(k, m, c0 + Vector3(0, 0, 0.006) + wrapped, c1 + Vector3(0, 0, 0.006) + wrapped, 0.1, 0.03, "signal_lens", VmCiv.TAIL, Vector3.UP)
		VmCiv._slab(k, m, Vector3(s * 0.55, 0.62, 2.455) + up, Vector3(s * 0.75, 0.62, 2.455) + up, 0.03, 0.02, "signal_lens", VmCiv.TAIL, Vector3.UP)
		# lower intakes and fog lights, exhausts
		k._box(m, Vector3(0.32, 0.17, 0.03), Vector3(s * 0.52, 0.6, -2.455) + up, "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.52, 0.6, -2.47) + Vector3(0, 0, -0.015) + up, 0.04)
		for x: float in [0.5, 0.62]:
			VehicleFittings.exhaust(k, m, Vector3(s * x, 0.47, 2.37), Vector3.BACK, 0.1, 0.04, false)
	# the twin kidneys: chrome-rimmed grilles of upright slats, 3 cm proud of
	# the nose
	for s: float in [-1.0, 1.0]:
		var lean := Vector3(-0.1, PI, 0)
		VehicleFittings.grille(k, m, Vector3(s * 0.15, 0.83, -2.432) + up + Basis.from_euler(lean).z * 0.03, Vector2(0.24, 0.18), lean, "steel", Color(0.7, 0.71, 0.7), 5, true)
	k._box(m, Vector3(0.5, 0.12, 0.03), Vector3(0, 0.55, -2.455) + up, "plain", Color(0.06, 0.06, 0.06), Vector3.ZERO, false)
	# (on the raised body the front bumper's black splitter closes the gap
	# under its nose, the cladding's band carried round the front)
	if not k.wreck:
		k._box(m, Vector3(1.3, 0.08, 0.07), Vector3(0, 0.52, -2.39), "plain_dark", VmCiv.TRIM)
	# (the rear bumper's black lower valance; on the raised body it runs down
	# to the sill line, the tailpipes through its foot)
	if k.wreck:
		k._box(m, Vector3(1.4, 0.12, 0.06), Vector3(0, 0.45, 2.42), "plain_dark", VmCiv.TRIM)
	else:
		k._box(m, Vector3(1.36, 0.14, 0.06), Vector3(0, 0.51, 2.41), "plain_dark", VmCiv.TRIM)
	VmCiv._plate(k, m, Vector3(0, 0.7, -2.47) + up, false, 0.5)
	VmCiv._plate(k, m, Vector3(0, 0.93, 2.455) + up, true, 0.5)
	k._box(m, Vector3(0.05, 0.05, 0.14), Vector3(0, 1.69 if k.wreck else 1.715 + lift, 0.72), "plain_dark", VmCiv.TRIM)
