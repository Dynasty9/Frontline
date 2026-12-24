class_name VmTractor
extends RefCounted
## Tractor: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Tractor: a Zetor 8011/8811-style farm tractor - the long red bonnet with a
## grille and weights in front, small front wheels on a beam axle, the big
## rear wheels with deep chevron treads under wide mudguards, the glazed
## safety cab with its white roof, the exhaust stack, the three-point hitch.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var red := Color(0.58, 0.14, 0.1).lerp(Color(0.55, 0.42, 0.34), float(absi(hash(rng_seed * 3 + 1)) % 4) * 0.06)
	var cream := Color(0.82, 0.8, 0.74)
	var grey := Color(0.18, 0.18, 0.18)
	var zf := -1.55
	var zr := 0.85
	var rr := 0.75
	var ry := 0.81
	var fr := 0.44
	var fy := 0.46
	# engine, gearbox and the rear axle housings, the front beam axle
	k._box(m, Vector3(0.56, 0.4, 2.1), Vector3(0, 0.66, -1.1), "metal_dark")
	k._box(m, Vector3(0.62, 0.62, 1.1), Vector3(0, 0.74, 0.45), "metal_dark")
	k._box(m, Vector3(0.7, 0.5, 0.5), Vector3(0, 0.82, zr), "metal_dark")
	k._cyl(m, 0.13, 0.17, 1.3, Vector3(0, ry, zr), Vector3(0, 0, PI / 2), "metal_dark", null, 12)
	k._box(m, Vector3(1.45, 0.14, 0.16), Vector3(0, fy + 0.02, zf), "paint", grey)
	k._cyl(m, 0.08, 0.08, 0.3, Vector3(0, fy + 0.08, zf), Vector3(PI / 2, 0, 0), "metal_dark", null, 8)
	# the bonnet, its grille and lamps, the weights hung on the front
	VmCiv._xbody(k, m, "civ_tr_bonnet", [-2.12, 0.86, -0.36, 0.86, -0.36, 1.64, -1.95, 1.58, -2.12, 1.46], -0.38, 0.38, 0.04, [], "paint", red, 8, [], VmCiv.ROLL_BOXY)
	VehicleFittings.grille(k, m, Vector3(0, 1.15, -2.15), Vector2(0.6, 0.5), Vector3(0, PI, 0), "paint", grey.lightened(0.15), 6)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lamp_unit(k, m, Vector3(s * 0.23, 1.4, -2.13), Vector3(0.14, 0.1, 0.05), -1.0, [Rect2(Vector2.ZERO, Vector2(0.11, 0.07))], Rect2(), "", Vector3.ZERO, "box", Vector3.ZERO, "paint", grey)
		# louvres along the bonnet sides
		for i in 5:
			k._box(m, Vector3(0.012, 0.03, 0.2), Vector3(s * 0.382, 1.3 - i * 0.07, -1.2), "plain", Color(0.07, 0.07, 0.07), Vector3.ZERO, false)
	k._box(m, Vector3(0.3, 0.1, 0.3), Vector3(0, 0.62, -2.2), "paint", grey)
	for i in 5:
		k._box(m, Vector3(0.82, 0.34, 0.045), Vector3(0, 0.78, -2.19 - i * 0.05), "paint", grey.lightened(0.05))
	k._box(m, Vector3(0.1, 0.12, 0.42), Vector3(0, 1.0, -2.3), "paint", grey)
	# wheels: small fronts under cycle wings, big rears with chevron lugs
	for s: float in [-1.0, 1.0]:
		k._wheel(m, Vector3(s * 0.72, fy, zf), fr, 0.2, "paint", red)
		VmCiv._flare(k, m, "civ_trc_fw%d" % int(s), zf, fy, fr + 0.05, fr + 0.08, s * 0.72 - 0.13, s * 0.72 + 0.13, 0.5, PI - 0.3, "paint", red, 5)
		VmCiv._rod(k, m, Vector3(s * 0.72, fy + 0.53, zf - 0.1), Vector3(s * 0.62, fy + 0.05, zf), 0.02, "paint", grey, 6)
		var w := k._wheel(m, Vector3(s * 0.84, ry, zr), rr, 0.44, "paint", red)
		for i in 22:
			var a := TAU * i / 22.0
			for side: float in [-1.0, 1.0]:
				var lug: Variant = k._add(w, Res.box(Vector3(0.24, 0.05, 0.07)), "rubber", null, Vector3(side * 0.11, sin(a) * (rr + 0.01), cos(a) * (rr + 0.01)))
				k._turn(lug, Basis(Vector3.RIGHT, -a) * Basis(Vector3.UP, side * 0.45))
		# the mudguards: a wide curved guard and its inner wall
		VmCiv._flare(k, m, "civ_trc_rw%d" % int(s), zr, ry, rr + 0.1, rr + 0.13, s * 0.84 - 0.27, s * 0.84 + 0.27, 0.12, PI - 0.12, "paint", red, 8)
		var x0 := 0.58 if s > 0 else -0.62
		var half := []
		for i in 9:
			var a := lerpf(0.12, PI - 0.12, i / 8.0)
			half.append_array([zr + (rr + 0.12) * cos(a), ry + (rr + 0.12) * sin(a)])
		VmCiv._xbody(k, m, "civ_trc_wall%d" % int(s), half, x0, x0 + 0.04, 0.012, [], "paint", red)
		VmCiv._lamp(k, m, Vector3(0.08, 0.12, 0.05), Vector3(s * 1.0, 1.15, zr + 0.88), VmCiv.TAIL)
		VmCiv._lamp(k, m, Vector3(0.08, 0.06, 0.05), Vector3(s * 1.0, 1.28, zr - 0.72), VmCiv.AMBER)
	# the cab: floor, posts, white roof, glass all round
	k._box(m, Vector3(1.3, 0.1, 1.6), Vector3(0, 1.2, 0.42), "paint", grey)
	var cx := 0.66
	var cz0 := -0.36
	var cz1 := 1.22
	var cy0 := 1.22
	var cy1 := 2.58
	for p: Vector2 in [Vector2(-cx, cz0), Vector2(cx, cz0), Vector2(-cx, cz1), Vector2(cx, cz1)]:
		k._box(m, Vector3(0.06, cy1 - cy0, 0.06), Vector3(p.x, (cy0 + cy1) * 0.5, p.y), "paint", grey)
	# The safety cab's big panes in their rubber glazing seals. On a working
	# tractor they're clear, one sheet of glass for the cab (see _clear_cab),
	# so the seat, the wheel and the console show through them as they do
	# across a field; the low panes by the feet and a wreck's stay dark.
	# (Opaque all round, under the white roof, the cab read as a fridge.)
	var sheet := []
	var big := [[Vector2(cx * 2.0 - 0.06, 0.92), Vector3(0, 2.12, cz0), Vector3.ZERO], [Vector2(cx * 2.0 - 0.06, 0.82), Vector3(0, 2.12, cz1), Vector3.ZERO]]
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.05, cz1 - cz0), Vector3(s * cx, 1.7, (cz0 + cz1) * 0.5), "paint", grey)
		big.append([Vector2(cz1 - cz0 - 0.08, cy1 - 1.72), Vector3(s * cx, (1.72 + cy1) * 0.5, (cz0 + cz1) * 0.5), Vector3(0, PI / 2, 0)])
		if k.wreck:
			VehicleGlazing.rectangle(k, m, Vector2(0.34, 0.44), Vector3(s * cx, 1.47, cz0 + 0.2), Vector3(0, PI / 2, 0), false, null, 0.012)
		else:
			# (the low pane by the feet is the same clear glass: dark, it
			# was the one pane that showed, a grey tile low on the cab)
			big.append([Vector2(0.34, 0.44), Vector3(s * cx, 1.47, cz0 + 0.2), Vector3(0, PI / 2, 0)])
		VehicleDoors.pull(k, m, Vector3(s * (cx + 0.006), 1.9, 0.3), Vector3(s, 0, 0), Vector3.BACK, 0.14, 0.008, "plain_dark", VmCiv.TRIM)
		VmCiv._mirror(k, m, s, Vector3(s * (cx + 0.02), 2.3, cz0), 0.22, Vector3(0.05, 0.22, 0.14), "plain_dark", VmCiv.TRIM)
		VmCiv._lamp(k, m, Vector3(0.12, 0.08, 0.06), Vector3(s * 0.45, 2.62, cz1 + 0.12), VmCiv.HEAD)
	for b: Array in big:
		var size: Vector2 = b[0]
		if k.wreck:
			VehicleGlazing.rectangle(k, m, size, b[1], b[2], false, null, 0.012)
			continue
		# (a tractor cab's glazing rubbers are broad, 4 cm of black round
		# every pane: with clear glass they're what tells the eye there's a
		# pane there at all, where a thin seal left an open roll frame)
		var border := minf(0.04, minf(size.x, size.y) * 0.1)
		k._add(m, VehicleGlazing._frame(size, border, 0.012 + 0.02), "rubber", null, b[1], b[2], Vector3.ONE, false)
		# The doors' big panes are glazed glass with the sky's sheen down
		# them, as a cab's side glass shows from across a field: clear on
		# every face, the cab read as a bare roll cage from the side. The
		# windscreen, the rear screen and the low panes stay clear, so the
		# seat, the wheel and the console still show through the cab.
		if absf((b[2] as Vector3).y) > 0.1 and size.y > 0.6:
			k._add(m, VehicleGlazing._pane(size, 0.012), "glass", null, b[1], b[2], Vector3.ONE, false)
			continue
		sheet.append([VehicleGlazing._pane(size, 0.0), Transform3D(Basis.from_euler(b[2]), b[1])])
	if not sheet.is_empty():
		VmCiv._clear_cab(k, m, [], "paint", grey, sheet)
		# The windscreen's and rear screen's tops are tinted against the sun,
		# a grey-green band under the roof that shows the glass's sheen, and
		# the windscreen's wiper is parked across its foot.
		for b: Array in [big[0], big[1]]:
			var size: Vector2 = b[0]
			var band := Vector2(size.x - 0.08, 0.2)
			# (a film on the inner face, just behind the clear sheet)
			var at: Vector3 = b[1] + Vector3(0, size.y * 0.5 - 0.04 - band.y * 0.5, 0.007 * signf((cz0 + cz1) * 0.5 - float((b[1] as Vector3).z)))
			k._box(m, Vector3(band.x, band.y, 0.006), at, "glass", Color(0.11, 0.15, 0.13), Vector3.ZERO, false)
		VehicleFittings.parked_wiper(k, m, Vector3(0.05, 1.76, cz0 - 0.014), 0.55, Vector3(0, 0, 0.12))
	k._box(m, Vector3(cx * 2.0, 0.05, 0.05), Vector3(0, 1.66, cz0), "paint", grey)
	k._box(m, Vector3(cx * 2.0, 0.42, 0.04), Vector3(0, 1.48, cz1), "paint", red)
	if k.wreck:
		k._add(m, VehicleModels.loft("civ_trc_roof", [-0.76, -0.5, 0.76, -0.5, 0.76, 1.34, -0.76, 1.34], [-0.7, -0.44, 0.7, -0.44, 0.7, 1.28, -0.7, 1.28], cy1, cy1 + 0.14, 0.03, 0.015), "paint", cream, Vector3.ZERO)
	else:
		# The roof is a moulded GRP canopy, its edge rolled down over the
		# cab and its top crowned, a shade off-white with sun and dust (a flat
		# white slab flared from the battle camera); its lining dark under it.
		VmCiv._yloft(k, m, "civ_trc_roof", [[-0.76, -0.5, 0.76, -0.5, 0.76, 1.34, -0.76, 1.34], [-0.72, -0.46, 0.72, -0.46, 0.72, 1.3, -0.72, 1.3]], [cy1, cy1 + 0.14], 0.07, "paint", cream.darkened(0.06), Vector3.ZERO, 0.35)
		k._box(m, Vector3(cx * 2.0 - 0.04, 0.012, cz1 - cz0 - 0.04), Vector3(0, cy1 - 0.004, (cz0 + cz1) * 0.5), "plain_dark", Color(0.14, 0.14, 0.14), Vector3.ZERO, false)
		# the instrument console on the steering column, the hand throttle and
		# the gear and range levers by the seat, the floor's rubber mat
		VehicleCab.dashboard(k, m, Vector3(0.34, 0.22, 0.16), Vector3(0, 1.66, -0.2), "plain_dark", VmCiv.TRIM, Vector3(-0.45, 0, 0))
		for l: Vector3 in [Vector3(0.3, 0.42, 0.46), Vector3(0.36, 0.36, 0.56)]:
			VmCiv._rod(k, m, Vector3(l.x, 1.26, l.z), Vector3(l.x + 0.02, 1.26 + l.y, l.z - 0.08), 0.01, "metal_dark", null, 5, false)
			k._add(m, Res.sphere(0.025, 6), "plain_dark", Color(0.6, 0.12, 0.08) if l.x < 0.33 else VmCiv.TRIM, Vector3(l.x + 0.02, 1.27 + l.y, l.z - 0.08), Vector3.ZERO, Vector3.ONE, false)
		k._box(m, Vector3(1.2, 0.01, 1.0), Vector3(0, 1.255, 0.2), "rubber", Color(0.07, 0.07, 0.07), Vector3.ZERO, false)
	k._box(m, Vector3(0.3, 0.03, 0.3), Vector3(0.2, cy1 + 0.15, 0.4), "paint", cream.darkened(0.1))
	VehicleFittings.light_bar(k, m, Vector3(-0.3, cy1 + 0.14, 0.0), Vector3.ZERO, [VmCiv.AMBER], "beacon", Vector3(0.05, 0.08, 0.05))
	# inside: the seat and the wheel
	VehicleCab.seat(k, m, Vector3(0, 1.62, 0.6), Vector3(0.45, 0.5, 0.42), Vector3.ZERO, Color(0.15, 0.15, 0.14), "plain")
	VehicleCab.steering_wheel(k, m, Vector3(0, 1.95, -0.05), 0.2, Vector3(0.5, 0, 0), "plain_dark", VmCiv.TRIM)
	VmCiv._rod(k, m, Vector3(0, 1.95, -0.05), Vector3(0, 1.62, -0.32), 0.03, "plain_dark", VmCiv.TRIM, 6)
	# exhaust stack with its silencer and rain cap, the air intake stack with
	# its pre-cleaner
	VehicleFittings.exhaust(k, m, Vector3(0.22, 1.575, -0.62), Vector3.UP, 1.25, 0.06)
	VehicleFittings.silencer(k, m, Vector3(0.22, 1.95, -0.62), Vector3(0.16, 0.45, 0.16), "metal_dark")
	k._box(m, Vector3(0.14, 0.012, 0.14), Vector3(0.22, 2.84, -0.6), "metal_dark", null, Vector3(0.4, 0, 0))
	VehicleFittings.air_cleaner(k, m, Vector3(-0.22, 1.88, -0.62), 0.05, 0.5, "paint", grey, Vector2(0.08, 0.1))
	# steps on the left, the three-point hitch and the PTO at the back
	for y: float in [0.62, 0.92]:
		VehicleFrames.step(k, m, Vector3(-0.52, y, -0.15), Vector2(0.24, 0.2), Vector3.ZERO, "paint", grey)
	# (both treads hung from the cab floor on a pair of flat straps down their
	# outer end, as a tractor's boarding steps are: alone they floated off the
	# gearbox)
	for z: float in [-0.23, -0.07]:
		VmCiv._strut(k, m, Vector3(-0.635, 0.6, z), Vector3(-0.635, 1.17, z), 0.03, 0.012, "paint", grey, false)
	for s: float in [-1.0, 1.0]:
		VmCiv._rod(k, m, Vector3(s * 0.3, 0.55, zr + 0.1), Vector3(s * 0.42, 0.48, zr + 0.95), 0.03, "paint", grey, 6)
		VmCiv._rod(k, m, Vector3(s * 0.32, 1.05, zr + 0.2), Vector3(s * 0.4, 0.55, zr + 0.6), 0.02, "paint", grey, 6)
	VmCiv._rod(k, m, Vector3(0, 1.06, zr + 0.25), Vector3(0, 0.95, zr + 0.9), 0.035, "paint", grey, 6)
	k._cyl(m, 0.035, 0.035, 0.18, Vector3(0, 0.62, zr + 0.35), Vector3(PI / 2, 0, 0), "steel", null, 8)
	k._box(m, Vector3(0.3, 0.06, 0.4), Vector3(0, 0.5, zr + 0.4), "paint", grey)
	VmCiv._plate(k, m, Vector3(0, 1.3, cz1 + 0.04), true, 0.34)
