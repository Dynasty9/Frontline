class_name VmHuron
extends RefCounted
## CH-67 Huron: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## CH-67 Huron, the stealth Chinook: a long faceted box of a fuselage on four
## fixed wheels, fuel sponsons down its flanks, the forward rotor on a low
## pylon over the cockpit and the aft one on the tall rear pylon with an
## engine either side, the shaft tunnel along the roof between them, two
## three-blade rotors turning against each other, the loading ramp under the
## tail. No tail rotor.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, Color(0.24, 0.25, 0.26))
	var mat: String = pc[0]
	var col: Variant = pc[1]
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-7.95, 1.72, 0.32, 0.3, 0.42],
		[-7.6, 1.78, 0.95, 0.74, 0.98],
		[-7.0, 1.87, 1.2, 1.15, 1.15],
		[-6.2, 1.95, 1.28, 1.25, 1.25],
		[3.9, 1.95, 1.28, 1.25, 1.25],
		[4.6, 2.0, 1.28, 1.2, 1.25],
		[7.95, 2.35, 1.2, 0.85, 0.82],
	], 8, 5.0, PI / 8)
	# Cockpit glazing: windscreen, chin windows, side windows; the crew door.
	# A Chinook's two pilots sit side by side right behind the windscreen,
	# their helmets up under its top edge: the hull's roof comes down under
	# it and it is clear (an opaque one read as a navy box, nobody flying);
	# the side and chin windows stay tinted. Wrecks keep the solid hull and
	# the old glass.
	var crew := not (k.wreck or k.burnt)
	VmHeli._hull(k, m, VmHeli._sunk(h, -7.7, -6.98, 0.35, true) if crew else h, "heli_hu_body" + ("_pit" if crew else ""), mat, col)
	if crew:
		var ws: Variant = VmHeli._pane(k, m, h, "heli_hu_wind", -7.72, -6.98, 0.12, 2.88, null, 0.012, 0.05, 1.0)
		VmHeli._pilots(k, m, "heli_hu_pit", ws, [[-7.65, 1.85, 0.2, 0.6, 0.4, 2.0, 2.0, 0.3], [-7.3, 1.85, 0.3, 0.75, 0.45, 2.0, 2.0, 0.5],
			[-6.98, 1.9, 0.32, 0.75, 0.45, 2.0, 2.0, 0.55]], -7.0)
	else:
		VmHeli._patch(k, m, h, "heli_hu_wind", -7.72, -6.98, 0.12, 2.88, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._wipers(k, m, h, -7.72, -6.98, 0.12, 2.88)
	for t: float in [1.0, 1.5, 2.0]:
		VmHeli._patch(k, m, h, "heli_hu_post%d" % int(t * 10), -7.72, -6.98, t - 0.04, t + 0.04, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_hu_chin", -7.76, -7.08, -1.86, -1.14, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, h, "heli_hu_side", -6.88, -5.86, -0.55, 0.86, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, h, "heli_hu_sidep", -6.4, -6.33, -0.55, 0.86, mat, col, 0.022, 0.02)
	for z: float in [-5.58, -4.72]:
		VmHeli._patch(k, m, h, "heli_hu_dseam%d" % int(-z * 10), z - 0.014, z + 0.014, -1.85, 0.92, "gunmetal_w", null, 0.008, 0.03, 1.0)
	var hrng := VehicleCargo.kit(k, m, Vector3(1.3, 2.0, -5.15), 73)
	if k.wreck or k.burnt or (hrng != null and hrng.randf() < 0.25):
		VmHeli._patch(k, m, h, "heli_hu_dwin", -5.42, -4.88, -0.15, 0.6, "glass", null, 0.012, 0.05, 1.0)
	else:
		# the crew door's upper half slid away, as a Chinook's flies open (a
		# crew shuts it about one sortie in four): the dark cabin and the red
		# webbing troop bench along its far wall
		VmHeli._cabin(k, m, h, "heli_hu_cab", -5.54, -4.76, -0.7, 0.86, -0.7, Vector3(-0.68, -0.48, 0.32), 2, Color(0.44, 0.19, 0.15), 1.0)
	VmHeli._patch(k, m, h, "heli_hu_hatch", -5.42, -4.88, -0.15, 0.6, "glass", null, 0.012, 0.05, -1.0)
	# the row of small cabin windows
	for i in 6:
		var zc := -3.6 + i * 1.4
		VmHeli._patch(k, m, h, "heli_hu_cw%d" % i, zc - 0.2, zc + 0.2, -0.38, -0.12, "glass", null, 0.012)
	# oil weeping from both transmissions down the slab sides
	VmHeli._weep(k, m, h, -7.0, -4.4, 3.05, 2, 1.2, mat, col)
	VmHeli._weep(k, m, h, 3.3, 7.6, 3.05, 2, 1.2, mat, col)
	# the ramp: hinge line, its edges under the tail, the door in the back
	VmHeli._patch(k, m, h, "heli_hu_hinge", 4.56, 4.66, 4.8, 7.2, "gunmetal_w", null, 0.012, 0.03, 1.0)
	for t: float in [4.85, 6.15]:
		VmHeli._patch(k, m, h, "heli_hu_redge%d" % int(t * 10), 4.6, 7.95, t - 0.04, t + 0.04, "gunmetal_w", null, 0.01, 0.03, 1.0)
	k._box(m, Vector3(1.9, 0.05, 0.05), Vector3(0, 2.3, 7.96), "gunmetal_w", null, Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.05, 0.75, 0.05), Vector3(s * 0.95, 1.93, 7.96), "gunmetal_w", null, Vector3.ZERO, false)
	# fuel sponsons down the flanks
	for s: float in [-1.0, 1.0]:
		var base := [1.02, 0.78, 1.72, 0.82, 1.92, 1.05, 1.92, 1.42, 1.74, 1.66, 1.02, 1.7]
		var rings := []
		for zf: Array in [[-4.75, 0.3], [-4.25, 0.86], [-3.8, 1.0], [3.0, 1.0], [3.75, 0.86], [4.3, 0.35]]:
			var pts := []
			for i in range(0, base.size(), 2):
				pts.append(s * (1.02 + (float(base[i]) - 1.02) * float(zf[1])))
				pts.append(1.24 + (float(base[i + 1]) - 1.24) * float(zf[1]))
			rings.append(VmCore.ring_z(pts, float(zf[0])))
		k._add(m, VehicleModels.solid(rings, "heli_hu_spon%s" % ("r" if s > 0.0 else "l")), mat, col, Vector3.ZERO)
		for z: float in [-2.0, 0.6]:
			k._box(m, Vector3(0.03, 0.42, 0.03), Vector3(s * 1.935, 1.24, z), "gunmetal_w", null, Vector3.ZERO, false)
		k._cyl(m, 0.07, 0.07, 0.04, Vector3(s * 1.84, 1.6, -1.0), Vector3.ZERO, "gunmetal_w", null, 8, false)
		# the gear: two wheels forward of the sponsons, two under their tails
		VmHeli._gear(k, m, Vector3(s * 1.3, 0.95, -4.45), Vector3(s * 1.42, 0.45, -4.62), 0.45, 0.3)
		VmHeli._tube(k, m, Vector3(s * 0.8, 0.75, -4.75), Vector3(s * 1.36, 0.6, -4.62), 0.06, "gunmetal_w", null, 8)
		VmHeli._gear(k, m, Vector3(s * 1.55, 0.85, 3.55), Vector3(s * 1.6, 0.45, 3.72), 0.45, 0.3)
		# steps, lights, the rescue hoist over the door
		VehicleFrames.step(k, m, Vector3(s * 1.32, 0.62, -5.15), Vector2(0.14, 0.32))
		VmPlane.nav_light(k, m, Vector3(s * 1.95, 1.66, -3.0), Vector3(0.05, 0.06, 0.06), s)
	k._box(m, Vector3(0.5, 0.18, 0.3), Vector3(1.3, 3.02, -5.15), "gunmetal_w", null, Vector3(0, 0, -0.5))
	VmHeli._tube(k, m, Vector3(1.55, 3.0, -5.15), Vector3(1.55, 2.6, -5.15), 0.015, "steel", null, 4)
	# cargo hooks, the FLIR ball, pitots
	for z: float in [-1.5, 0.0, 1.5]:
		k._box(m, Vector3(0.2, 0.12, 0.3), Vector3(0, 0.66, z), "gunmetal_w")
	VehicleEquipment.sensor(k, m, Vector3(0, 0.7, -7.32), Vector3.ONE * 0.4, "paint", Color(0.28, 0.29, 0.28), "ball", Vector3(0.07, 0.07, 0.22))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.45, 2.3, -7.75), Vector3(s * 0.45, 2.28, -8.25), 0.02, "steel", null)
	# forward pylon, the shaft tunnel, the tall aft pylon with its engines
	# (their roof edges broken, as the fairings' formed panels are)
	k._add(m, VehicleModels.loft("heli_hu_fpyl", [-0.95, -7.35, 0.95, -7.35, 1.1, -6.6, 1.1, -4.55, -1.1, -4.55, -1.1, -6.6],
		[-0.42, -6.85, 0.42, -6.85, 0.58, -6.4, 0.58, -5.25, -0.58, -5.25, -0.58, -6.4], 3.1, 3.92, 0.08), mat, col, Vector3.ZERO)
	VmHeli._cowl_top(k, m, [-0.42, -6.85, 0.42, -6.85, 0.58, -6.4, 0.58, -5.25, -0.58, -5.25, -0.58, -6.4], 3.92, 0.08, [-6.4, -5.55], VmHeli._patchwork(k, 3, 1), mat, col)
	k._add(m, VehicleModels.loft("heli_hu_tun", [-0.6, -4.8, 0.6, -4.8, 0.6, 3.6, -0.6, 3.6], [-0.4, -4.75, 0.4, -4.75, 0.4, 3.6, -0.4, 3.6], 3.1, 3.5, 0.06), mat, col, Vector3.ZERO)
	# the tunnel's top is the crew's walkway between the pylons, as on a
	# Chinook: non-skid mats in three lengths, the gritty dark coating
	# reading apart from the paint from above
	for i in 3:
		k._box(m, Vector3(0.5, 0.01, 2.6), Vector3(0, 3.505, -3.25 + float(i) * 2.72), "nonslip", Color(0.15, 0.155, 0.15), Vector3.ZERO, false)
	k._add(m, VehicleModels.loft("heli_hu_apyl", [-0.9, 3.2, 0.9, 3.2, 1.02, 4.0, 1.02, 7.98, -1.02, 7.98, -1.02, 4.0],
		[-0.5, 5.0, 0.5, 5.0, 0.58, 5.4, 0.58, 6.9, -0.58, 6.9, -0.58, 5.4], 3.1, 5.02, 0.08), mat, col, Vector3.ZERO)
	VmHeli._cowl_top(k, m, [-0.5, 5.0, 0.5, 5.0, 0.58, 5.4, 0.58, 6.9, -0.58, 6.9, -0.58, 5.4], 5.02, 0.08, [5.55, 6.45], VmHeli._patchwork(k, 3, 2), mat, col)
	var eng := VmHeli.Hull.new([[3.3, 3.55, 0.32, 0.32, 0.32], [3.6, 3.55, 0.47, 0.47, 0.47], [6.25, 3.55, 0.47, 0.47, 0.47], [6.95, 3.55, 0.33, 0.33, 0.33]], 8, 2.2, PI / 8)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, m, eng.sections(), Vector3(s * 1.56, 0, 0), mat, col)
		VehicleAircraft.intake_face(k, m, Vector3(s * 1.56, 3.55, 3.29), 0.3, Vector3.FORWARD, 0.13)
		k._box(m, Vector3(0.32, 0.3, 0.12), Vector3(s * 1.56, 3.55, 6.98), "plain", dark, Vector3.ZERO, false)
		k._box(m, Vector3(0.5, 0.18, 1.6), Vector3(s * 1.12, 3.5, 4.9), mat, col)
		k._team_mark(m, team, Vector3(s * 0.97, 4.0, 6.6), Vector3(0.02, 0.4, 0.8))
	# masts, antennas, beacons
	VehicleRotors.mast(k, m, Vector3(0, 4.05, -5.95), 0.2, 0.24, 0.45)
	VehicleRotors.mast(k, m, Vector3(0, 5.2, 6.0), 0.2, 0.24, 0.45)
	VehicleFittings.antenna(k, m, Vector3(0, 3.5, -1.0), 0, Vector3(0, 0.4, 0.2), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.22, 0.32), Vector3(0, 3.6, 1.6), "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(0, 3.53, 2.6), 0.07, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 0.66, 2.8), 0, Vector3(0, -0.3, 0.3), 0.012, "gunmetal_w", null, "whip")
	# the rotors: three-blade, contra-rotating, the aft one higher, each under
	# a six-sided hub cap
	VmHeli._rotor(k, m, Vector3(0, 4.32, -5.95), 3, 9.15, 0.81, true, 0.0, 0.028, 0.5, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.24, 0), 0.4, 0.78, 0.22, 6, mat, col, false)
	var rr := VmHeli._rotor(k, m, Vector3(0, 5.48, 6.0), 3, 9.15, 0.81, false, PI / 3, 0.028, 0.5, 1)
	VehicleRotors.hub_cap(k, rr, Vector3(0, 0.24, 0), 0.4, 0.78, 0.22, 6, mat, col, false)
