class_name VmLittleBird
extends RefCounted
## MD 500 / Little Bird: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## MD 500 "Little Bird": the glazed egg of a cabin on tall skids, the thin
## boom with its T-tail and endplates, a five-blade rotor on a short mast, the
## two-blade tail rotor on the left. v 0: MH-6 (benches outside for four),
## 1: AH-6 (two miniguns and two rocket pods on a cross-bar), 2: a civilian
## MD 500 with its doors on.
static func build(k: VehicleModels, team: int, rng_seed: int, v: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, VmHeli.NATO_BLACK)
	var mat: String = pc[0]
	var col: Variant = pc[1]
	if v == 2:
		mat = "car_paint"
		col = [Color(0.2, 0.3, 0.42), Color(0.75, 0.72, 0.65), Color(0.34, 0.17, 0.14), Color(0.55, 0.52, 0.45)][rng_seed % 4]
	var dark := Color(0.07, 0.07, 0.07)
	var h := VmHeli.Hull.new([
		[-2.2, 1.1, 0.04, 0.04, 0.04],
		[-2.08, 1.12, 0.36, 0.36, 0.33],
		[-1.85, 1.17, 0.56, 0.58, 0.52],
		[-1.45, 1.22, 0.67, 0.7, 0.64],
		[-0.95, 1.26, 0.7, 0.74, 0.7],
		[-0.25, 1.27, 0.69, 0.73, 0.7],
		[0.35, 1.32, 0.63, 0.67, 0.64],
		[0.8, 1.42, 0.47, 0.56, 0.46],
		[1.15, 1.55, 0.28, 0.36, 0.27],
		[1.38, 1.62, 0.17, 0.22, 0.16],
	], 16, 2.2)
	# The bubble: an MD 500's two crew sit side by side right up in it, the
	# pilot on the right, and from above a player looks down through its
	# upper panes onto their helmets and shoulders over the instrument
	# console (an opaque sheet read as a black egg, the aircraft unmanned).
	# The hull's roof comes down under the upper panes to the crew's sills;
	# the chin windows below the flanks stay tinted, under the upper panes'
	# seal as the real bubble's are framed. Wrecks keep the solid hull and
	# the old single sheet.
	var crew := not (k.wreck or k.burnt)
	if crew:
		var pit: VmHeli.Hull = VmHeli._sunk(h, -1.98, -0.97, 0.22, true)
		VmHeli._hull(k, m, pit, "heli_lb_pit_body", mat, col, 0.0, [-0.95, 0.35])
		# (the cockpit's floor under the bubble in the dark of the cockpit,
		# not the hull's paint lit as if outside)
		VmHeli._patch(k, m, pit, "heli_lb_floor", -1.97, -0.98, 0.0, 8.0, "plain_dark", Color(0.12, 0.125, 0.13), 0.004, 0.02, 1.0)
		var upper: Variant = VmHeli._pane(k, m, h, "heli_lb_wtop", -2.2, -0.97, 0.0, 8.0, null, 0.012, 0.05, 1.0)
		for t: Array in [[-1.55, 0.0, "heli_lb_wchr"], [8.0, 9.55, "heli_lb_wchl"]]:
			# (plain tinted glass on the skin: the upper panes' seal frames
			# them, and a seal of their own cost as much as a crewman)
			var chin := VehicleBody.skin(h.patch(String(t[2]), -2.2, -0.97, float(t[0]), float(t[1]), 0.012, 0.05, 1.0), String(t[2]))
			k._unshadow(k._add(m, chin, "glass", null, Vector3.ZERO))
		# (an Army crew in olive flight suits and grey helmets; a civil pilot
		# in a dark shirt under a black headset)
		var suit := Color(0.22, 0.25, 0.31) if v == 2 else Color(0.4, 0.42, 0.33)
		var helmet := Color(0.13, 0.135, 0.14) if v == 2 else Color(0.3, 0.31, 0.28)
		# (the pilot's station runs in toward the nose as the bubble narrows,
		# so the tub stays inside it; the left seat's is its mirror, so the
		# second crewman sits as the pilot does, in his harness, his own
		# consoles by his elbows and the glareshield ahead of him, where a bare
		# crewman read as a dummy propped beside a fitted-out seat)
		for s: float in [1.0, -1.0]:
			VmPlane.cockpit(k, m, "heli_lb_pit" + ("" if s > 0.0 else "l"), [[-1.95, 1.19, 0.16, 0.36, 0.24, 2.0, 2.0, s * 0.14],
				[-1.5, 1.23, 0.24, 0.56, 0.36, 2.0, 2.0, s * 0.27], [-0.98, 1.26, 0.26, 0.64, 0.4, 2.0, 2.0, s * 0.31]],
				upper, [-1.12], VmHeli.PIT_GLASS, 0.4, helmet, suit, false, false)
		VmHeli._pedestal(k, m, [[-1.95, 1.19, 0.16, 0.36, 0.24, 2.0, 2.0, 0.14], [-1.5, 1.23, 0.24, 0.56, 0.36, 2.0, 2.0, 0.27],
			[-0.98, 1.26, 0.26, 0.64, 0.4, 2.0, 2.0, 0.31]], -1.12)
	else:
		VmHeli._hull(k, m, h, "heli_lb_body", mat, col)
		# the bubble: windscreen and chin windows, one framed sheet
		VmHeli._patch(k, m, h, "heli_lb_wind", -2.2, -0.97, -1.55, 9.55, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._patch(k, m, h, "heli_lb_mull", -2.15, -0.97, 3.82, 4.18, mat, col, 0.024, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_lb_sill", -2.12, -0.97, -0.62, -0.3, mat, col, 0.024, 0.02)
	VmHeli._patch(k, m, h, "heli_lb_chin", -2.16, -1.5, 11.8, 12.2, mat, col, 0.024, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_lb_hoop", -1.06, -0.93, -2.6, 10.6, mat, col, 0.026, 0.03, 1.0)
	# doors: the pilots' (off on the military birds), the cabin's behind
	if v == 2:
		VmHeli._patch(k, m, h, "heli_lb_dwin", -0.88, -0.25, -0.1, 2.55, "glass", null, 0.012)
		VmHeli._patch(k, m, h, "heli_lb_rwin", -0.06, 0.48, 0.2, 2.3, "glass", null, 0.012)
		for z: float in [-0.2, 0.55]:
			VmHeli._patch(k, m, h, "heli_lb_seam%d" % int(z * 100), z - 0.012, z + 0.012, -2.6, 2.75, "gunmetal_w", null, 0.008)
		# a cheat line down the flank
		var stripe: Color = Color(0.82, 0.8, 0.74) if (col as Color).v < 0.6 else Color(0.18, 0.24, 0.36)
		VmHeli._patch(k, m, h, "heli_lb_stripe", -1.9, 1.3, -1.25, -0.95, "car_paint", stripe, 0.01)
	else:
		# (the doorways are the cabin's dark, as the open cabins' are, not a
		# grey panel: "plain" lifts so dark a tint to a mid grey; the seat
		# backs seen through them are nylon-covered. Wrecks are as they were.)
		var hole := "plain" if k.wreck or k.burnt else "plain_dark"
		var hole_col := dark if k.wreck or k.burnt else Color(0.05, 0.05, 0.055)
		VmHeli._patch(k, m, h, "heli_lb_door", -0.92, -0.2, -2.55, 2.7, hole, hole_col, 0.006)
		if v == 0:
			VmHeli._patch(k, m, h, "heli_lb_cabin", -0.12, 0.56, -2.4, 2.55, hole, hole_col, 0.006)
		else:
			VmHeli._patch(k, m, h, "heli_lb_rwin", -0.06, 0.48, 0.2, 2.3, "glass", null, 0.012)
			VmHeli._patch(k, m, h, "heli_lb_seam", 0.54, 0.57, -2.4, 2.6, "gunmetal_w", null, 0.008)
		# seat backs, seen through the openings
		for s: float in [-1.0, 1.0]:
			k._box(m, Vector3(0.4, 0.62, 0.08), Vector3(s * 0.33, 1.22, -0.3), "plain" if k.wreck or k.burnt else "fabric", Color(0.2, 0.2, 0.18) if k.wreck or k.burnt else Color(0.24, 0.25, 0.21))
	# roof fairing over the mast and the engine intake behind it (a pressed
	# cowling's top edge is rolled, so it catches the light from above)
	k._add(m, VehicleModels.loft("heli_lb_fair", [-0.3, -0.85, 0.3, -0.85, 0.36, 0.2, 0.2, 0.78, -0.2, 0.78, -0.36, 0.2],
		[-0.17, -0.55, 0.17, -0.55, 0.24, 0.1, 0.12, 0.6, -0.12, 0.6, -0.24, 0.1], 1.9, 2.2, 0.05), mat, col, Vector3.ZERO)
	# its top: the mast fairing's panel and the intake cover behind it
	VmHeli._cowl_top(k, m, [-0.17, -0.55, 0.17, -0.55, 0.24, 0.1, 0.12, 0.6, -0.12, 0.6, -0.24, 0.1], 2.2, 0.05, [0.12], VmHeli._patchwork(k, 2, 3), mat, col)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.14, 0.32), Vector3(s * 0.27, 2.08, 0.2), "plain", dark, Vector3(0, 0, s * 0.35), false)
	VehicleRotors.mast(k, m, Vector3(0, 2.36, -0.25), 0.1, 0.12, 0.38, [Vector2(2.38, 0.2)])
	# exhaust under the boom root, the boom, the tail
	VehicleAircraft.turbine_exhaust(k, m, Vector3(0, 1.4, 0.95), Vector3(0, 1.33, 1.36), 0.1, 0.085)
	# the exhaust's soot streaking back along the boom's underside and lower
	# flanks, as every MD 500's boom wears it
	VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(0, 1.5, 1.42), Vector3.DOWN, Vector3.BACK, VmHeli._tube_skin(Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.2, 0.1)), VehicleAircraft.soot(1.7, 0.34, mat, col), mat)
	VmHeli._tube(k, m, Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.2, mat, col, 12, 0.1)
	k._add(m, Res.sphere(0.1, 10), mat, col, Vector3(0, 1.76, 4.8))
	var boom := VmHeli._tube_skin(Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.2, 0.1)
	if v == 2:
		# a civil MD 500's registration down both sides of the boom, picked by
		# the seed from the letters the stencil can cut
		var letters := "ACEFHJLPSTU"
		var reg := "C-G"
		for i in 3:
			reg += letters[(absi(rng_seed) / int(pow(11.0, float(i))) + i * 4) % letters.length()]
		var ink: Color = Color(0.12, 0.13, 0.15) if (col as Color).v > 0.5 else Color(0.85, 0.84, 0.8)
		for sd: float in [-1.0, 1.0]:
			VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(sd * 0.2, 1.7, 2.75), Vector3(sd, 0, 0), Vector3(0, 0, -sd), boom), [[VehicleAircraft.lettering(reg, 0.16, "tail"), ink]])
	else:
		# the Army's serial small on the boom, a shade off the black
		for sd: float in [-1.0, 1.0]:
			VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(sd * 0.2, 1.7, 3.3), Vector3(sd, 0, 0), Vector3(0, 0, -sd), boom), [[VehicleAircraft.lettering(VmHeli._number(k, "23157", ["12", "0123456789", "0123456789", "0123456789", "0123456789"], 11), 0.1, "tail"), Color(0.36, 0.37, 0.37)]])
	k._add(m, VehicleModels.extrude_x("heli_lb_fin", [4.28, 1.78, 4.82, 1.78, 4.98, 2.56, 4.66, 2.57], -0.035, 0.035), mat, col, Vector3.ZERO)
	k._add(m, VehicleModels.extrude_x("heli_lb_vent", [4.42, 1.74, 4.88, 1.74, 5.0, 1.24, 4.84, 1.22], -0.03, 0.03), mat, col, Vector3.ZERO)
	VmHeli._tube(k, m, Vector3(0, 1.26, 4.92), Vector3(0, 1.12, 5.12), 0.018, "gunmetal_w", null, 6)
	VmHeli._tailplane(k, m, Vector3(0, 2.57, 4.65), 0.36, 0.34, 0.8, 0.045, mat, col, 0.01)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("heli_lb_endp", [4.68, 2.4, 4.98, 2.4, 5.04, 2.8, 4.84, 2.8], -0.018, 0.018), mat, col, Vector3(s * 0.8, 0, 0))
		VmPlane.nav_light(k, m, Vector3(s * 0.8, 2.56, 5.06), Vector3(0.03, 0.05, 0.05), s)
	VmHeli._tail_rotor(k, m, Vector3(-0.1, 1.76, 4.88), 2, 0.7, 0.11, -1.0)
	# beacon, antennas, pitot, the landing light
	VehicleFittings.dome_light(k, m, Vector3(0, 1.93, 3.2), 0.04, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 1.9, 2.3), 0, Vector3(0, 0.28, 0.18), 0.012, "gunmetal_w", null, "whip")
	VehicleFittings.antenna(k, m, Vector3(0, 0.58, 0.1), 0, Vector3(0, -0.28, 0.32), 0.01, "gunmetal_w", null, "whip")
	VehicleAircraft.pitot(k, m, Vector3(0.12, 0.9, -2.05), Vector3(0.12, 0.86, -2.42), 0.012, "steel", null)
	VehicleFittings.searchlight(k, m, Vector3(0, 0.6, -1.55), Vector3(0, -0.955, -0.296), 0.07, 0.04)
	VmHeli._skids(k, m, 0.98, -1.5, 1.05, [-0.85, 0.5], 0.5, 0.62, 0.042, "gunmetal_w")
	# a step on a stub post off each skid
	for s: float in [-1.0, 1.0]:
		VehicleFrames.step(k, m, Vector3(s * 0.98, 0.15, -0.55), Vector2(0.16, 0.3), Vector3.ZERO, "steel")
		VmHeli._tube(k, m, Vector3(s * 0.98, 0.1, -0.55), Vector3(s * 0.98, 0.14, -0.55), 0.03, "steel", null, 6)
	if v == 0:
		# the external personnel benches, two a side, facing out: the padded
		# seat on its tray with a lip along the outer edge (its pad covered in
		# nylon, like the crew seats, not the cotton duck of a truck's tilt)
		for s: float in [-1.0, 1.0]:
			k._box(m, Vector3(0.46, 0.05, 1.85), Vector3(s * 1.05, 0.78, -0.12), "gunmetal_w")
			VehicleCab.bench(k, m, Vector3(s * 1.05, 0.82, -0.12), Vector3(0.42, 0.04, 1.75), Vector3(s, 0, 0), Vector3.ZERO, "fabric", Color(0.18, 0.19, 0.16))
			k._box(m, Vector3(0.04, 0.08, 1.85), Vector3(s * 1.28, 0.8, -0.12), "gunmetal_w", null, Vector3.ZERO, false)
			for z: float in [-0.85, 0.5]:
				VmHeli._tube(k, m, Vector3(s * 0.95, 0.38, z), Vector3(s * 1.1, 0.76, z), 0.025, "gunmetal_w", null, 6)
				VmHeli._tube(k, m, Vector3(s * 0.66, 0.92, z), Vector3(s * 0.85, 0.77, z), 0.025, "gunmetal_w", null, 6)
			# a grab rail over the doorway
			VehicleDoors.pull(k, m, Vector3(s * 0.59, 1.87, -0.175), Vector3(s, 0, 0), Vector3.BACK, 1.25, 0.012)
	elif v == 1:
		# the weapons cross-bar under the cabin floor: minigun inboard, pod out
		VmHeli._tube(k, m, Vector3(-1.62, 0.92, 0.0), Vector3(1.62, 0.92, 0.0), 0.05, "gunmetal_w", null, 10)
		k._box(m, Vector3(3.0, 0.09, 0.16), Vector3(0, 0.88, 0.0), "gunmetal_w")
		for s: float in [-1.0, 1.0]:
			# the pylons hung under the bar, sway braces down onto the gun's
			# housing and the pod
			VehicleAircraft.hardpoint(k, m, Vector3(s * 1.0, 0.835, -0.1), 0.42, 0.09, null, 0.075, 0.08, "gunmetal_w", 0.0)
			VehicleAircraft.hardpoint(k, m, Vector3(s * 1.52, 0.835, -0.05), 0.6, 0.105, null, 0.13, 0.08, "gunmetal_w", 0.0)
			VmHeli._rocket_pod(k, m, Vector3(s * 1.52, 0.6, -0.12), 0.13, 1.6, "paint", Color(0.3, 0.32, 0.27), 7)
			# each gun feeds from inboard, its chute up out of the feeder,
			# under the cross-bar and in through the cabin floor to the
			# ammunition box behind the pilots' seats
			var feed: Array[Vector3] = [Vector3(-s * 0.1, 0.05, 0.1), Vector3(-s * 0.2, 0.1, 0.25), Vector3(-s * 0.32, 0.2, 0.42), Vector3(-s * 0.42, 0.28, 0.5)]
			if s > 0.0:
				k.turret = k._pivot(m, Vector3(1.0, 0.66, -0.25))
				k.mg_tip = k._tip(k.turret, VmHeli._minigun(k, k.turret, Vector3.ZERO, 0.72, false, -s, feed))
			else:
				VmHeli._minigun(k, m, Vector3(-1.0, 0.66, -0.25), 0.72, false, -s, feed)
	if v != 2:
		# the FLIR ball hanging on its neck under the nose
		VehicleEquipment.sensor(k, m, Vector3(0, 0.5, -1.8), Vector3.ONE * 0.13 * 2.0, "paint", Color(0.3, 0.31, 0.3), "ball", Vector3(0.05, 0.05, 0.18))
		# the side's chevron on top of the boom, between the whip antenna and
		# the beacon: painted round the boom's curve (a flat card stood 10 cm
		# over the round boom with its arms in the air), 5 mm proud of it
		k._team_mark(m, team, Vector3(0, 1.84, 2.82), Vector3(0.16, 0.02, 0.5), VmHeli._tube_skin(Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.205, 0.105))
	VmHeli._rotor(k, m, Vector3(0, 2.58, -0.25), 5, 4.03, 0.17, true, 0.3, 0.012, 0.2)
