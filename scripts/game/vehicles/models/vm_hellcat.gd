class_name VmHellcat
extends RefCounted
## WY-55 Hellcat: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## WY-55 Hellcat, the AW159 Wildcat (on skids): the compact Lynx cabin with
## the Wildcat's angular nose and its sensor turret on top, sliding doors,
## twin engines under the roof fairing exhausting out the sides, the slim
## boom up to the swept pylon with the four-blade tail rotor on the left and
## the tailplane on the right, four BERP blades, weapon pylons either side
## with a minigun and a rocket pod.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var mat := "camo_tank"
	var col: Variant = VmHeli.AAF_GREEN
	if team == 1:
		mat = "camo_tank_rebel"
		col = null
	var dark := Color(0.06, 0.06, 0.06)
	var h := VmHeli.Hull.new([
		[-5.5, 1.35, 0.18, 0.18, 0.24],
		[-5.15, 1.38, 0.62, 0.5, 0.58],
		[-4.5, 1.48, 0.92, 0.76, 0.72],
		[-3.6, 1.6, 1.0, 0.86, 0.85],
		[0.4, 1.62, 1.02, 0.85, 0.85],
		[1.3, 1.8, 0.78, 0.66, 0.6],
		[2.4, 2.0, 0.42, 0.38, 0.32],
		[6.0, 2.18, 0.26, 0.26, 0.22],
		[6.6, 2.22, 0.22, 0.24, 0.2],
	], 12, 2.6)
	# Glazing: windscreen, chin windows, cockpit doors; the sliding doors.
	# A Wildcat's two pilots sit side by side up under the windscreen, and
	# from above a player sees their helmets through it: the hull's roof
	# comes down under the windscreen and it is clear (an opaque one read as
	# a navy box, nobody flying); the door and chin windows stay tinted.
	# Wrecks keep the solid hull and the old glass.
	var crew := not (k.wreck or k.burnt)
	# (the sunk hull's panel joints at the solid hull's, less the one under
	# the windscreen)
	if crew:
		VmHeli._hull(k, m, VmHeli._sunk(h, -4.7, -3.62, 0.3, true), "heli_hc_pit_body", mat, col, 0.0, [0.4, 2.4])
	else:
		VmHeli._hull(k, m, h, "heli_hc_body", mat, col)
	if crew:
		var ws: Variant = VmHeli._pane(k, m, h, "heli_hc_wind", -4.75, -3.62, 0.55, 5.45, null, 0.012, 0.05, 1.0)
		VmHeli._pilots(k, m, "heli_hc_pit", ws, [[-4.6, 1.5, 0.2, 0.6, 0.35, 2.0, 2.0, 0.25], [-4.1, 1.5, 0.3, 0.75, 0.38, 2.0, 2.0, 0.42],
			[-3.66, 1.55, 0.32, 0.77, 0.4, 2.0, 2.0, 0.45]], -3.8)
	else:
		VmHeli._patch(k, m, h, "heli_hc_wind", -4.75, -3.62, 0.55, 5.45, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._wipers(k, m, h, -4.75, -3.62, 0.55, 5.45)
	VmHeli._patch(k, m, h, "heli_hc_post", -4.75, -3.62, 2.95, 3.05, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_hc_chin", -5.1, -4.3, -2.1, -1.2, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, h, "heli_hc_side", -3.5, -2.45, -0.35, 1.6, "glass", null, 0.012, 0.05)
	for z: float in [-3.58, -2.35, -0.55]:
		VmHeli._patch(k, m, h, "heli_hc_seam%d" % int(-z * 100), z - 0.014, z + 0.014, -2.2, 1.75, "gunmetal_w", null, 0.008)
	VmHeli._patch(k, m, h, "heli_hc_dwin", -2.05, -0.95, 0.15, 1.35, "glass", null, 0.012)
	VmHeli._door_rail(k, m, h, -2.4, 0.5, 1.75, 1.85, 0.016)
	# the roof fairing, engines with side exhausts, mast
	k._add(m, VehicleModels.loft("heli_hc_roof", [-0.72, -3.3, 0.72, -3.3, 0.9, -2.5, 0.9, 1.2, 0.5, 2.3, -0.5, 2.3, -0.9, 1.2, -0.9, -2.5],
		[-0.42, -2.9, 0.42, -2.9, 0.6, -2.2, 0.6, 0.9, 0.3, 1.8, -0.3, 1.8, -0.6, 0.9, -0.6, -2.2], 2.3, 2.95, 0.08), mat, col, Vector3.ZERO)
	VmHeli._skirt(k, m, h, "heli_hc_rskirt", [-0.72, -3.3, 0.72, -3.3, 0.9, -2.5, 0.9, 1.2, 0.5, 2.3, -0.5, 2.3, -0.9, 1.2, -0.9, -2.5], 2.3, 0.26, mat, col)
	VmHeli._cowl_top(k, m, [-0.42, -2.9, 0.42, -2.9, 0.6, -2.2, 0.6, 0.9, 0.3, 1.8, -0.3, 1.8, -0.6, 0.9, -0.6, -2.2], 2.95, 0.08, [-2.1, -1.25, -0.15, 0.9], VmHeli._patchwork(k, 5, 1), mat, col)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.04, 0.3, 0.5), Vector3(s * 0.8, 2.62, -1.9), "plain", dark, Vector3(0, 0, s * 0.3), false)
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 0.6, 2.62, 0.75), Vector3(s * 0.98, 2.62, 1.1), 0.17, 0.15)
	VehicleRotors.mast(k, m, Vector3(0, 3.12, -0.7), 0.14, 0.18, 0.45, [Vector2(3.02, 0.3)])
	# the sensor turret standing on its neck on the nose, pitots, wire cutters
	VehicleEquipment.sensor(k, m, Vector3(0, 2.28, -4.85), Vector3.ONE * 0.21 * 2.0, "paint", Color(0.3, 0.31, 0.3), "ball", Vector3(0.12, 0.15, -0.3))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.35, 1.6, -5.1), Vector3(s * 0.35, 1.58, -5.65), 0.015, "steel", null)
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.34, 0.08), Vector3(0, 2.62, -3.7), Vector3(0.5, 0, 0))
	# the tail: pylon, tail rotor on its left, tailplane on its right
	k._add(m, VehicleModels.extrude_x("heli_hc_pylon", [5.55, 2.1, 6.95, 2.05, 7.32, 3.75, 6.75, 3.85], -0.12, 0.12, 0.04), mat, col, Vector3.ZERO)
	# the national insignia on the flanks behind the doors, the serial on
	# the pylon, the engines' soot streaking back along the boom
	VmHeli._flank_paint(k, m, h, 0.95, 1.74, VehicleAircraft.insignia(VmHeli._insignia_style(team, true), 0.3, Color(0.17, 0.22, 0.15), Color(0.62, 0.63, 0.55)), 0.0, 0 if team != 1 else 2)
	VmHeli._fin_paint(k, m, 0.12, 6.45, 2.75, [[VehicleAircraft.lettering(VmHeli._number(k, "502", ["5", "0123", "0123456789"], 14), 0.24, "tail"), Color(0.12, 0.13, 0.1)]])
	VmHeli._flank_soot(k, m, h, 1.25, 2.12, 2.4, 0.36, mat, col)
	VmHeli._weep(k, m, h, -3.0, 0.6, 2.15, 3, 0.9, mat, col)
	VmHeli._tailplane(k, m, Vector3(0.08, 2.74, 5.95), 0.75, 0.45, 1.47, 0.08, mat, col, 0.2, false, false)
	k._add(m, VehicleModels.extrude_x("heli_hc_tendp", [6.05, 2.5, 6.62, 2.5, 6.72, 3.0, 6.28, 3.0], -0.02, 0.02), mat, col, Vector3(1.55, 0, 0))
	k._add(m, VehicleModels.extrude_x("heli_hc_vent", [5.9, 2.0, 6.5, 2.0, 6.75, 1.55, 6.5, 1.5], -0.04, 0.04), mat, col, Vector3.ZERO)
	VmHeli._tail_rotor(k, m, Vector3(-0.18, 3.28, 6.95), 4, 1.1, 0.18, -1.0, 0.2)
	VehicleFittings.dome_light(k, m, Vector3(0, 3.88, 6.8), 0.05, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 2.36, 3.0), 0, Vector3(0, 0.3, 0.25), 0.012, "gunmetal_w", null, "whip")
	# skids and their steps
	VmHeli._skids(k, m, 1.15, -3.3, 0.95, [-2.55, 0.25], 0.7, 0.8, 0.05, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleFrames.step(k, m, Vector3(s * 1.15, 0.18, -3.0), Vector2(0.16, 0.34), Vector3.ZERO, "steel")
		VmPlane.nav_light(k, m, Vector3(s * 1.0, 1.2, -4.0), Vector3(0.05, 0.06, 0.06), s)
		k._team_mark(m, team, Vector3(s * 0.29, 2.14, 4.4), Vector3(0.02, 0.18, 0.7))
	# weapon pylons: a minigun inboard, a rocket pod out
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_hc_pyl%d" % int(s), VmHeli._mx([0.0, -0.45, 1.0, -0.3, 1.0, 0.15, 0.0, 0.3], s), VmHeli._mx([0.0, -0.4, 1.0, -0.27, 1.0, 0.12, 0.0, 0.25], s), 0.0, 0.1),
			mat, col, Vector3(s * 0.85, 1.05, -1.25))
		VehicleAircraft.hardpoint(k, m, Vector3(s * 1.3, 1.05, -1.3), 0.5, 0.16, null, 0.09, 0.08, "gunmetal_w", 0.04)
		# The outer pylon runs past the wing's trailing edge, so it hangs flush
		# under the skin rather than standing on a fairing.
		VehicleAircraft.hardpoint(k, m, Vector3(s * 1.78, 1.05, -1.25), 0.7, 0.16, null, 0.17, 0.08, "gunmetal_w", 0.0)
		VmHeli._rocket_pod(k, m, Vector3(s * 1.78, 0.72, -1.3), 0.17, 1.6, "paint", Color(0.3, 0.32, 0.27), 7)
		# the minigun feeds from inboard, its chute rising from the feeder
		# into the stub wing, where its ammunition rides
		var feed: Array[Vector3] = [Vector3(-s * 0.1, 0.05, 0.1), Vector3(-s * 0.15, 0.13, 0.2), Vector3(-s * 0.2, 0.26, 0.3)]
		if s > 0.0:
			k.turret = k._pivot(m, Vector3(1.3, 0.8, -1.4))
			k.mg_tip = k._tip(k.turret, VmHeli._minigun(k, k.turret, Vector3.ZERO, 0.72, false, -s, feed))
		else:
			VmHeli._minigun(k, m, Vector3(-1.3, 0.8, -1.4), 0.72, false, -s, feed)
	# the rotor: four BERP blades on the compact hub, under its domed cap
	VmHeli._rotor(k, m, Vector3(0, 3.4, -0.7), 4, 6.4, 0.39, true, PI / 4, 0.018, 0.32, 2)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.18, 0), 0.22, 0.32, 0.14, 10)
