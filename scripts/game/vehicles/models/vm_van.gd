class_name VmVan
extends RefCounted
## Van: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Van: a Mercedes-Benz Sprinter (NCV3) with the high roof - the short
## sloping bonnet with its three-slat grille and big swept headlights, a
## steep windscreen, the high roof rising behind it, a sliding side door and
## rear barn doors. "transport" a minibus with windows all round; "ambulance"
## white with red bands, crosses and a light bar; "services" a utility van in
## safety orange with a ladder on the roof rack.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var amb := v == "ambulance"
	var srv := v == "services"
	var col := Color(0.8, 0.79, 0.76) if amb else (Color(0.72, 0.44, 0.15) if srv else VmCiv._paint(rng_seed, 41, false))
	var hw := 0.99
	var zf := -1.98
	var zr := 1.69
	var wr := 0.35
	var ar := 0.43
	k._box(m, Vector3(1.1, 0.2, 5.3), Vector3(0, 0.42, 0.0), "gunmetal_w")
	for z: float in [zf, zr]:
		VehicleWheelArches.tub(k, m, Vector3(0, 0.55, z), Vector3(1.3, 0.42, 0.85))
	k._cyl(m, 0.06, 0.06, 1.4, Vector3(0, wr, zr), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
	k._add(m, Res.sphere(0.14, 10), "gunmetal_w", null, Vector3(0.0, wr, zr), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
	# the exhaust under the floor, its end open behind the rear axle
	VehicleFittings.exhaust_run(k, m, [Vector3(-0.5, 0.3, 0.9), Vector3(-0.5, 0.3, 2.9)], 0.035)
	# the bonnet, and the body with the windscreen and the high roof
	VmCiv._xbody(k, m, "civ_van_nose", [-2.92, 0.36, -2.05, 0.36, -2.05, 1.28, -2.62, 1.11, -2.86, 0.97, -2.96, 0.7], -hw, hw, 0.05, [[zf, wr, ar]], "car_paint", col, 8, [0.5, 0.17, 0.0, 0.0], VmCiv.ROLL)
	var inside := Vector3(0, 1.4, 0.0)
	var ws := [Vector3(-hw, 1.29, -2.08), Vector3(hw, 1.29, -2.08), Vector3(hw, 2.15, -1.42), Vector3(-hw, 2.15, -1.42)]
	var wins := [[-1.95, -1.3]]
	if k.wreck:
		# (a wreck keeps its solid body behind dark panes)
		VmCiv._xbody(k, m, "civ_van_body", [-2.1, 0.36, 2.95, 0.36, 2.95, 2.5, 2.88, 2.6, -0.6, 2.6, -1.0, 2.56, -1.42, 2.15, -2.08, 1.29, -2.1, 1.25],
			-hw, hw, 0.07, [[zf, wr, ar], [zr, wr, ar]], "car_paint", col, 8, [0.0, 0.0, 0.1, 0.04], VmCiv.ROLL)
		VmCiv._pane(k, m, "civ_van_ws", ws, inside, 0.05, 0.95, 0.05, 0.94, 0.0, 0.012, "glass")
	else:
		_van_cab(k, col, ws, zf, zr, wr, ar)
		wins = []
	# windows: the cab doors always; the rest on the minibus, rear doors on all.
	# Behind the cab a van's glass is factory privacy glass, near black, so
	# what shows on it is the sky's reflection, not a blue tile (a wreck's
	# stay as they were).
	var privacy: Variant = (null as Variant) if k.wreck else Color(0.045, 0.05, 0.055)
	if v == "transport":
		wins.append_array([[-1.05, 0.3], [0.5, 1.45], [1.65, 2.75]])
	for s: float in [-1.0, 1.0]:
		for w: Variant in wins:
			var za: float = w[0]
			var zb: float = w[1]
			var zt := za + (0.5 if za < -1.5 else 0.0)
			if s < 0.0 and za > -1.1 and za < 0.0:
				za = -1.15
			var c := [Vector3(s * hw, 1.38, za), Vector3(s * hw, 1.38, zb), Vector3(s * hw, 2.02, zb), Vector3(s * hw, 2.02, zt)]
			VmCiv._pane(k, m, "civ_van_w%d_%d" % [int(s), int(za * 10)], c, inside, 0.0, 1.0, 0.0, 1.0, 0.0, 0.012, "glass", privacy if za > -1.5 else null)
		# shut lines: cab door, and on the right the sliding door with its rail
		VehicleBody.seam(k, m, [Vector3(s * (hw + 0.004), 2.05, -1.2), Vector3(s * (hw + 0.004), 0.35, -1.2)])
		VehicleDoors.pull(k, m, Vector3(s * (hw + 0.001), 1.22, -1.36), Vector3(s, 0, 0), Vector3.BACK, 0.16, 0.0075, "plain_dark", VmCiv.TRIM)
		VmCiv._mirror(k, m, s, Vector3(s * 0.96, 1.45, -1.95), 0.12, Vector3(0.08, 0.32, 0.18), "plain_dark", VmCiv.TRIM)
		# a black rubbing strip, the flares' lips, the tall tail lights
		k._box(m, Vector3(0.02, 0.12, 4.8), Vector3(s * (hw + 0.006), 0.5, 0.05), "plain_dark", VmCiv.TRIM)
		for z: Variant in [zf, zr]:
			VmCiv._flare(k, m, "civ_van_fl%d%d" % [int(s), int(z)], z, wr, ar - 0.01, ar + 0.035, s * hw - 0.03, s * hw + 0.02, 0.4, PI - 0.4, "plain_dark", VmCiv.TRIM, 6)
			k._wheel(m, Vector3(s * 0.85, wr, z), wr, 0.235, "steel", Color(0.5, 0.51, 0.5))
		VmCiv._lamp(k, m, Vector3(0.1, 0.5, 0.05), Vector3(s * (hw - 0.06), 0.82, 2.955), VmCiv.TAIL)
		VmCiv._lamp(k, m, Vector3(0.1, 0.1, 0.05), Vector3(s * (hw - 0.06), 0.62, 2.96), VmCiv.AMBER)
		# rear doors: windows, hinges
		if not amb:
			VehicleGlazing.rectangle(k, m, Vector2(0.74, 0.62), Vector3(s * 0.44, 1.88, 2.952), Vector3.ZERO, false, privacy, 0.012)
		# (the left leaf's hinges are the mirror image of the right's)
		for y: float in [0.7, 2.2]:
			VehicleDoors.hinge(k, m, Vector3(s * 0.93, y, 2.95), Vector3.BACK, Vector3.UP, 0.02, "gunmetal_w", null, s < 0.0)
	for z: float in [-1.12, 0.38]:
		VehicleBody.seam(k, m, [Vector3(hw + 0.004, 2.095, z), Vector3(hw + 0.004, 0.345, z)])
	# (the rail run back from the door along the window line, 1 cm proud)
	VehicleDoors.slide_rail(k, m, VehicleSurface.plane(Vector3(hw, 1.355, 2.9), Vector3(0, 0, -2.5), Vector3(0, 0.03, 0)), 2.5, 0.01, 0.002, "plain_dark")
	VehicleDoors.pull(k, m, Vector3(hw + 0.001, 1.25, 0.25), Vector3.RIGHT, Vector3.BACK, 0.16, 0.0075, "plain_dark", VmCiv.TRIM)
	# the barn doors' meeting line and the handle on the right-hand leaf
	VehicleBody.seam(k, m, [Vector3(0, 2.45, 2.952), Vector3(0, 0.45, 2.952)])
	VehicleDoors.pull(k, m, Vector3(0.1, 1.28, 2.951), Vector3.BACK, Vector3.RIGHT, 0.14, 0.007, "plain_dark", VmCiv.TRIM)
	VmCiv._lamp(k, m, Vector3(0.3, 0.05, 0.04), Vector3(0, 2.56, 2.94), VmCiv.TAIL)
	# rear bumper with its step, plate
	VehicleMounts.bumper(k, m, Vector3(1.96, 0.2, 0.16), Vector3(0, 0.46, 2.98), "plain_dark", VmCiv.TRIM, Vector3.ZERO, true)
	VehicleFrames.step(k, m, Vector3(0, 0.57, 3.0), Vector2(0.8, 0.2), Vector3.ZERO, "plain", Color(0.18, 0.18, 0.18))
	VmCiv._plate(k, m, Vector3(0, 0.75, 2.96), true)
	# the face: the three-slat grille 3 cm proud of the leaning nose, the star
	# on its slats, big swept headlights, the bumper
	var slope := (2.86 - 2.96) / (0.97 - 0.7)
	var lean := Vector3(slope, PI, 0)
	var out := Basis.from_euler(lean).z
	var gc := Vector3(0, 0.83, -2.96 - 0.13 * slope) + out * 0.03
	VehicleFittings.grille(k, m, gc, Vector2(0.66, 0.24), lean, "steel", Color(0.48, 0.49, 0.49), 3)
	k._cyl(m, 0.06, 0.06, 0.03, gc + out * 0.035, Vector3(PI / 2 - slope, 0, 0), "steel", Color(0.6, 0.6, 0.6), 12, false)
	for s: float in [-1.0, 1.0]:
		# the big headlight: across the front corner and back along the wing
		var up := Vector3(0, 1, 0.37).normalized()
		VmCiv._slab(k, m, Vector3(s * 0.42, 0.9, -2.9), Vector3(s * 0.8, 0.92, -2.885), 0.21, 0.05, "gunmetal_w", null, up)
		VmCiv._slab(k, m, Vector3(s * 0.79, 0.92, -2.88), Vector3(s * 0.95, 0.98, -2.64), 0.21, 0.05, "gunmetal_w", null, up)
		VmCiv._slab(k, m, Vector3(s * 0.44, 0.9, -2.915), Vector3(s * 0.79, 0.92, -2.9), 0.17, 0.03, "signal_lens", VmCiv.LENS, up)
		VmCiv._slab(k, m, Vector3(s * 0.81, 0.925, -2.89), Vector3(s * 0.96, 0.98, -2.66), 0.17, 0.03, "signal_lens", VmCiv.LENS, up)
		VmCiv._slab(k, m, Vector3(s * 0.5, 0.91, -2.925), Vector3(s * 0.6, 0.91, -2.92), 0.09, 0.03, "signal_lens", VmCiv.HEAD, up)
		VmCiv._slab(k, m, Vector3(s * 0.64, 0.92, -2.92), Vector3(s * 0.74, 0.92, -2.915), 0.09, 0.03, "signal_lens", VmCiv.HEAD, up)
		VmCiv._slab(k, m, Vector3(s * 0.88, 0.96, -2.8), Vector3(s * 0.95, 0.98, -2.68), 0.06, 0.035, "signal_lens", VmCiv.AMBER, up)
		VehicleFittings.headlamp(k, m, Vector3(s * 0.7, 0.5, -3.0) + Vector3(0, 0, -0.015), 0.045)
	# the moulded bumper, the slatted intake low in its face (the bumper's black
	# face behind the slats), the plate; wipers parked under the windscreen
	VehicleMounts.bumper(k, m, Vector3(1.98, 0.34, 0.18), Vector3(0, 0.53, -2.92), "plain_dark", VmCiv.TRIM, Vector3.ZERO, true)
	VehicleFittings.grille(k, m, Vector3(0, 0.47, -3.025), Vector2(0.9, 0.12), Vector3(0, PI, 0), "gunmetal_w", null, 3)
	VmCiv._plate(k, m, Vector3(0, 0.62, -3.015), false)
	for x: float in [-0.3, 0.25]:
		VehicleFittings.parked_wiper(k, m, Vector3(x, 1.33, -2.07), 0.6, Vector3(-0.9, 0, 0.1))
	# the short bonnet's shut line, wing to wing over the headlights
	VmCiv._bonnet_line(k, m, [-2.92, 0.36, -2.05, 0.36, -2.05, 1.28, -2.62, 1.11, -2.86, 0.97, -2.96, 0.7], 0.8, -2.13, -2.66)
	# the high roof's two raised ribs, pressed along it to stiffen the long
	# panel (as a slab it was the biggest dead-flat face the battle camera
	# saw on a van); the ambulance's conversion roof is smooth under its cross.
	# (Low and broad, 1 cm proud, a shade darker in their shallow shadow: a
	# taller rolled rib flashed a white line down the roof from above.)
	if not amb and not k.wreck:
		for x: float in [-0.52, 0.52]:
			VmCiv._rolled(k, m, "civ_van_rib2", Vector3(x, 2.603, 1.1), Vector3(0.09, 0.012, 3.2), "car_paint", col.darkened(0.08))
	match v:
		"ambulance":
			_van_ambulance(k)
		"services":
			_van_services(k)
		_:
			# the minibus's roof: the saloon's air-conditioning pod and an
			# escape hatch, the only things on the long white roof
			# (both moulded, their tops rolled over and crowned)
			VmCiv._rolled(k, m, "civ_van_ac", Vector3(0, 2.65, 1.55), Vector3(0.8, 0.1, 0.62), "plain", Color(0.72, 0.72, 0.7))
			VehicleFittings.grille(k, m, Vector3(0, 2.7 + 0.03, 1.55), Vector2(0.56, 0.36), Vector3(-PI / 2, 0, 0), "plain", Color(0.3, 0.3, 0.3), 6)
			VmCiv._rolled(k, m, "civ_van_hatch", Vector3(0, 2.62, 0.2), Vector3(0.5, 0.04, 0.5), "plain", Color(0.62, 0.63, 0.62))
			VmCiv._gap(k, m, [Vector3(-0.22, 2.643, -0.02), Vector3(0.22, 2.643, -0.02), Vector3(0.22, 2.643, 0.42), Vector3(-0.22, 2.643, 0.42), Vector3(-0.22, 2.643, -0.02)], 0.004)
			k._team_mark(m, team, Vector3(hw + 0.01, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))
			k._team_mark(m, team, Vector3(-hw - 0.01, 1.0, 1.2), Vector3(0.02, 0.2, 0.5))


## The van's cab as a cab: its lower half up to the waist, then a hollow
## glasshouse whose steep windscreen and door windows open on the seats, dash
## and wheel inside (VehicleCab's, fitted as the FIA truck's are), the sloped
## front of the high roof over it. Behind the seats the bulkhead shuts off
## the body, its face lined in dark grey, and the body runs on from there.
## (A solid cab behind dark panes read as a box with stickers on a street
## where every other cab shows the people in it.) `ws` is the windscreen's
## face, its corners as _pane takes them.
static func _van_cab(k: VehicleModels, col: Color, ws: Array, zf: float, zr: float, wr: float, ar: float) -> void:
	var m := k.root
	var hw := 0.99
	var zb := -1.15
	var waist := 1.38
	# (where the windscreen's line crosses the waist)
	var zw := -2.08 + (waist - 1.29) / (2.15 - 1.29) * 0.66
	VmCiv._xbody(k, m, "civ_van_cab_lo", [-2.1, 0.36, zb, 0.36, zb, waist, zw + 0.06, waist, -2.08, 1.29, -2.1, 1.25], -hw, hw, 0.07, [[zf, wr, ar]], "car_paint", col, 8, [], VmCiv.ROLL)
	# (a high roof is a long, near-flat pressing stiffened by its ribs, not a
	# domed lid: crowned as a car's, its whole length gathered the sun into
	# one blown-white blob from above)
	VmCiv._xbody(k, m, "civ_van_rear", [zb, 0.36, 2.95, 0.36, 2.95, 2.5, 2.88, 2.6, -0.6, 2.6, -1.0, 2.56, zb, 2.414], -hw, hw, 0.07, [[zr, wr, ar]], "car_paint", col, 8, [0.0, 0.0, 0.1, 0.04], VmCiv.ROLL, 0.08)
	var inside := Vector3(0, 1.8, -1.5)
	var faces := [[ws, inside, [Rect2(0.04, 0.06, 0.92, 0.88)]],
		[[Vector3(-hw, 2.15, -1.42), Vector3(hw, 2.15, -1.42), Vector3(hw, 2.414, zb), Vector3(-hw, 2.414, zb)], inside, []]]
	for s: float in [-1.0, 1.0]:
		faces.append([[Vector3(s * hw, waist, zw), Vector3(s * hw, waist, zb), Vector3(s * hw, 2.414, zb), Vector3(s * hw, 2.15, -1.42)], inside, [Rect2(0.08, 0.06, 0.7, 0.58)]])
	VmCiv._clear_cab(k, m, faces, "car_paint", col)
	# the cab floor's dark mat and the bulkhead's lining, seen through the glass
	k._box(m, Vector3(hw * 2.0 - 0.12, 0.012, 0.76), Vector3(0, waist + 0.007, -1.56), "plain_dark", Color(0.07, 0.07, 0.07))
	k._box(m, Vector3(hw * 2.0 - 0.12, 0.98, 0.012), Vector3(0, waist + 0.5, zb - 0.008), "plain_dark", Color(0.17, 0.17, 0.18))
	# (the furniture fitted between the dash under the windscreen's foot and
	# the bulkhead; a van's seats in dark grey cloth)
	var fit := Vector3(hw / 1.17, 0.85, 0.62)
	# (mid grey, so through the windscreen they read as seats, not as a
	# black block)
	VehicleCab.interior(k, Vector3(0, waist - 1.95 * fit.y, 0.82), fit, Color(0.24, 0.24, 0.25), "fabric")


## Red bands and crosses, a light bar over the cab and beacons at the back.
static func _van_ambulance(k: VehicleModels) -> void:
	var m := k.root
	var red := Color(0.62, 0.1, 0.08)
	var hw := 0.99
	# The crosses are painted straight on the white body (the rear one on a
	# white panel across the doors' windows), and stay on a wreck.
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.18, 4.95), Vector3(s * (hw + 0.004), 1.06, 0.42), "paint", red, Vector3.ZERO, false)
		VehicleMarkings.cross(k, m, Vector3(s * (hw + 0.004), 1.78, 1.05), Vector2(0.42, 0.42), Vector3(0, s * PI / 2, 0), null, red, 1.0, 0.31, 0.012, "paint", false, false)
		# a red beacon on each back corner of the roof
		VehicleFittings.light_bar(k, m, Vector3(s * 0.85, 2.6, 2.82), Vector3.ZERO, [red], "beacon", Vector3(0.07, 0.1, 0.065))
		if k.wreck:
			k._box(m, Vector3(0.74, 0.62, 0.012), Vector3(s * 0.44, 1.88, 2.952), "glass", null, Vector3.ZERO, false)
		else:
			# The treatment room's rear windows are lined: a pale grey blind
			# drawn behind the glass for the patient's privacy, so each reads
			# as glass over cloth in its rubber seal (a bare dark pane read as
			# a navy tile painted on the doors). (Its seal stays under the
			# panel the rear cross is painted on across the two windows.)
			# The glass is dark, the room unlit behind it, and the blind is
			# drawn down over its upper two thirds: a paler band under the
			# same glass, the dark strip below it the room seen past its hem
			# (one grey all over read as a matt panel painted on the doors).
			VehicleGlazing.rectangle(k, m, Vector2(0.74, 0.62), Vector3(s * 0.44, 1.88, 2.946), Vector3.ZERO, false, Color(0.12, 0.125, 0.13), 0.012)
			k._box(m, Vector3(0.71, 0.4, 0.002), Vector3(s * 0.44, 1.977, 2.9525), "glass", Color(0.25, 0.255, 0.25), Vector3.ZERO, false)
	VehicleMarkings.cross(k, m, Vector3(0, 1.75, 2.958), Vector2(0.62, 0.42), Vector3.ZERO, Color(0.85, 0.84, 0.8), red, 0.857, 0.238, 0.012, "paint", false, false)
	k._box(m, Vector3(1.94, 0.15, 0.03), Vector3(0, 0.83, -2.98), "paint", red, Vector3(0.35, 0, 0), false)
	# the big cross on the roof
	VehicleMarkings.cross(k, m, Vector3(0, 2.605, 1.0), Vector2(1.0, 1.0), Vector3(-PI / 2, 0, 0), null, red, 1.0, 0.3, 0.012, "paint", false, false)
	# light bar: red lenses either side of white
	VehicleFittings.light_bar(k, m, Vector3(0, 2.66, -0.75), Vector3(1.5, 0.1, 0.28), [red, red, Color(0.9, 0.9, 0.86), red, red], "emergency", Vector3(0.26, 0.09, 0.24), -1.0, "plain", Color(0.22, 0.22, 0.22))


## Safety orange with a white band, a ladder on the roof rack, a beacon,
## chevrons on the rear doors.
static func _van_services(k: VehicleModels) -> void:
	var m := k.root
	var hw := 0.99
	var al := Color(0.55, 0.56, 0.55)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.012, 0.12, 4.95), Vector3(s * (hw + 0.004), 1.08, 0.42), "paint", Color(0.82, 0.82, 0.78), Vector3.ZERO, false)
	# the roof rack: rails on four feet a side, five cross bars clamped on them
	VehicleCargo.roof_rack(k, m, Vector3(0, 2.59, 1.0), Vector3(1.56, 0.155, 3.5), 4, 5, "paint", al)
	# the ladder
	for x: float in [-0.2, 0.2]:
		k._box(m, Vector3(0.05, 0.06, 3.2), Vector3(x, 2.81, 1.05), "steel", Color(0.7, 0.7, 0.68))
	for i in 10:
		k._box(m, Vector3(0.4, 0.025, 0.03), Vector3(0, 2.81, -0.4 + i * 0.32), "steel", Color(0.7, 0.7, 0.68), Vector3.ZERO, false)
	# amber beacon on its bar over the cab
	VehicleFittings.light_bar(k, m, Vector3(0, 2.63, -0.8), Vector3(0.6, 0.06, 0.2), [VmCiv.AMBER], "beacon", Vector3(0.09, 0.12, 0.08), -1.0, "plain_dark", VmCiv.TRIM)
	# red and white chevrons on the lower rear doors
	for i in 6:
		var x := -0.75 + i * 0.3
		var cc := Color(0.62, 0.1, 0.08) if i % 2 == 0 else Color(0.85, 0.85, 0.8)
		k._box(m, Vector3(0.16, 0.6, 0.012), Vector3(x, 1.0, 2.956), "paint", cc, Vector3(0, 0, 0.7 if x < 0.0 else -0.7), false)
