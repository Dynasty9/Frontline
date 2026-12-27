class_name VmKajman
extends RefCounted
## Mi-48 Kajman: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## Mi-48 Kajman: the Mi-28's stepped tandem cockpit of flat armoured panes
## on a Mi-24-style fuselage with its troop cabin and split doors, the
## Ka-50/52's coaxial rotors (three blades each, turning against each other,
## no tail rotor), twin engines with exhaust deflectors, stub wings with six
## pylons (rocket pods and Ataka tubes) and countermeasure pods at the tips,
## the 30 mm cannon in a chin turret, fixed tailwheel gear.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var mat := "camo_tank_rebel"
	var col: Variant = null
	if team != 1:
		mat = "aircraft"
		col = VmHeli.NATO_GREY
	var h := VmHeli.Hull.new([
		[-8.35, 1.35, 0.12, 0.12, 0.12],
		[-8.0, 1.38, 0.5, 0.45, 0.48],
		[-7.2, 1.42, 0.62, 0.6, 0.6],
		[-6.2, 1.45, 0.68, 0.68, 0.62],
		[-5.3, 1.5, 0.74, 0.82, 0.66],
		[-4.4, 1.55, 0.84, 0.95, 0.72],
		[-3.6, 1.6, 0.96, 1.0, 0.8],
		[0.6, 1.65, 0.98, 1.0, 0.82],
		[1.6, 1.85, 0.7, 0.78, 0.6],
		[3.0, 2.05, 0.4, 0.42, 0.34],
		[7.6, 2.25, 0.24, 0.26, 0.2],
		[8.4, 2.3, 0.16, 0.2, 0.16],
	], 12, 2.6)
	VmHeli._hull(k, m, h, "heli_kj_body", mat, col)
	# the stepped cockpits: the gunner low in front, the pilot high behind
	var can1: Variant = VmHeli._canopy(k, m, "heli_kj_can1", [-0.6, -7.25, 0.6, -7.25, 0.7, -5.45, -0.7, -5.45], [-0.34, -6.75, 0.34, -6.75, 0.42, -5.5, -0.42, -5.5], 1.95, 2.55, mat, col, 0.035)
	var can2: Variant = VmHeli._canopy(k, m, "heli_kj_can2", [-0.72, -5.55, 0.72, -5.55, 0.84, -3.75, -0.84, -3.75], [-0.4, -5.1, 0.4, -5.1, 0.5, -3.8, -0.5, -3.8], 2.3, 3.05, mat, col, 0.035)
	# the crew under the flat panes, as a Mi-28's are seen from above: the
	# gunner (sight on his coaming) low in front, the pilot high behind (the
	# rows are the panes' outlines as ellipses inside them, for the tubs)
	# (armoured seats, not ejection seats; the gunner's sight is the one
	# combiner glass aboard, the pilot reading his off the helmet)
	VmPlane.cockpit(k, m, "heli_kj1", [[-7.15, 1.95, 0.6, 0.12, 0.02], [-6.75, 1.95, 0.62, 0.6, 0.02], [-5.55, 1.95, 0.69, 0.6, 0.02]], can1, [-6.3], VmHeli.PIT_GLASS, 0.4, Color(0.52, 0.53, 0.5), Color(0.4, 0.42, 0.33), true, false)
	VmPlane.cockpit(k, m, "heli_kj2", [[-5.45, 2.3, 0.72, 0.15, 0.02], [-5.1, 2.3, 0.75, 0.75, 0.02], [-3.85, 2.3, 0.83, 0.75, 0.02]], can2, [-4.4], VmHeli.PIT_GLASS, 0.4, Color(0.52, 0.53, 0.5), Color(0.4, 0.42, 0.33), false, false)
	k._add(m, VehicleModels.loft("heli_kj_spine", [-0.84, -3.8, 0.84, -3.8, 0.75, -2.9, -0.75, -2.9], [-0.5, -3.8, 0.5, -3.8, 0.45, -3.0, -0.45, -3.0], 2.5, 3.05, 0.06), mat, col, Vector3.ZERO)
	# the cabin: split doors with a window in the upper half, side windows
	for z: float in [-3.25, -1.95]:
		VmHeli._patch(k, m, h, "heli_kj_dseam%d" % int(-z * 100), z - 0.014, z + 0.014, -2.4, 1.85, "gunmetal_w", null, 0.008)
	VmHeli._patch(k, m, h, "heli_kj_dsplit", -3.25, -1.95, -0.32, -0.26, "gunmetal_w", null, 0.008)
	VmHeli._patch(k, m, h, "heli_kj_dwin", -2.95, -2.25, 0.15, 1.0, "glass", null, 0.012)
	for i in 3:
		var zc := -1.35 + i * 0.75
		VmHeli._patch(k, m, h, "heli_kj_cw%d" % i, zc - 0.2, zc + 0.2, 0.35, 0.95, "glass", null, 0.012)
	# the nose sensors
	VehicleEquipment.sensor(k, m, Vector3(0, 1.05, -7.85), Vector3.ONE * 0.6, "paint", Color(0.3, 0.31, 0.29), "ball")
	k._add(m, Res.sphere(0.17, 10), "paint", Color(0.3, 0.31, 0.29), Vector3(0, 1.75, -8.05))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.3, 1.6, -7.9), Vector3(s * 0.3, 1.58, -8.55), 0.018, "steel", null)
	# top fairing, the engines with their dust filters and exhaust deflectors
	k._add(m, VehicleModels.loft("heli_kj_top", [-0.6, -3.0, 0.6, -3.0, 0.75, -2.3, 0.75, 0.8, 0.45, 1.4, -0.45, 1.4, -0.75, 0.8, -0.75, -2.3],
		[-0.35, -2.6, 0.35, -2.6, 0.48, -2.0, 0.48, 0.4, 0.25, 1.0, -0.25, 1.0, -0.48, 0.4, -0.48, -2.0], 2.5, 3.32, 0.08), mat, col, Vector3.ZERO)
	VmHeli._cowl_top(k, m, [-0.35, -2.6, 0.35, -2.6, 0.48, -2.0, 0.48, 0.4, 0.25, 1.0, -0.25, 1.0, -0.48, 0.4, -0.48, -2.0], 3.32, 0.08, [-1.95, -0.85, 0.3], VmHeli._patchwork(k, 4, 1), mat, col)
	var eng := VmHeli.Hull.new([[-3.1, 2.95, 0.3, 0.3, 0.3], [-2.85, 2.95, 0.42, 0.42, 0.42], [0.3, 2.95, 0.42, 0.42, 0.4], [0.75, 2.95, 0.34, 0.34, 0.32]], 10, 2.2)
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.cowling(k, m, eng.sections(), Vector3(s * 1.0, 0, 0), mat, col)
		# the dust protector: a cone ahead of a dark annular intake
		VehicleAircraft.intake_face(k, m, Vector3(s * 1.0, 2.95, -3.08), 0.4, Vector3.FORWARD, 0.0, 0.0, 0, 0, Vector2(0.42, 0.36), mat, col)
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 1.0, 2.95, 0.7), Vector3(s * 1.3, 2.75, 1.5), 0.3, 0.26, mat, col)
		VmHeli._tube(k, m, Vector3(s * 0.62, 2.6, -1.0), Vector3(s * 0.7, 2.55, 0.2), 0.04, "gunmetal_w", null, 6)
	# the coaxial mast: the swashplate guide at its foot, the separator
	# between the two rotors
	VehicleRotors.mast(k, m, Vector3(0, 4.13, -1.4), 0.17, 0.2, 1.65, [Vector2(3.5, 0.36), Vector2(4.45, 0.3)])
	# stub wings: anhedral, three pylons a side, flare pods at the tips
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_kj_wing%d" % int(s), VmHeli._mx([0.0, -2.45, 2.6, -2.15, 2.6, -1.25, 0.0, -0.95], s), VmHeli._mx([0.0, -2.42, 2.6, -2.12, 2.6, -1.28, 0.0, -0.98], s), -0.07, 0.07, 0.03, 0.03),
			mat, col, Vector3(s * 0.85, 2.12, 0), Vector3(0, 0, -s * 0.1))
		VehicleAircraft.dispenser(k, m, Vector3(s * 3.5, 1.86, -1.7), Vector3(0.22, 0.26, 1.1), Vector3.ZERO, Vector3(s, 0, 0), 2, 7, "gunmetal_w", null, Vector2(0.5, 0.16))
		for j in 3:
			var px: float = s * (1.6 + j * 0.72)
			var py: float = 2.12 - (absf(px) - 0.85) * 0.1
			VehicleAircraft.hardpoint(k, m, Vector3(px, py - 0.04, -1.7), 0.7, 0.2, null, 0.26 if j < 2 else 0.0, 0.09, "gunmetal_w", 0.04)
			if j < 2:
				VmHeli._rocket_pod(k, m, Vector3(px, py - 0.5, -1.85), 0.26, 2.0, "paint", Color(0.3, 0.32, 0.27), 19 if j == 0 else 7)
			else:
				VmHeli._atgm_tubes(k, m, Vector3(px, py - 0.22, -1.75))
		# main gear on trailing legs
		VehicleAircraft.trailing_gear(k, m, Vector3(s * 0.8, 1.0, -3.65), Vector3(s * 0.85, 1.55, -3.4), Vector3(s * 1.38, 0.42, -3.2), Vector2(0.42, 0.28), 0.07, 0.06, "gunmetal_w", null, Vector3.ZERO, "paint", null, null, 0.0, 8, Vector2(0.697, 0.772))
		k._wheel(m, Vector3(s * 1.38, 0.42, -3.2), 0.42, 0.28)
		VmPlane.nav_light(k, m, Vector3(s * 3.62, 2.02, -1.3), Vector3(0.05, 0.06, 0.06), s)
		k._team_mark(m, team, Vector3(s * 0.33, 2.15, 4.6), Vector3(0.02, 0.2, 0.8))
	# the tail: a swept fin, the stabiliser with endplate fins, the tailwheel
	k._add(m, VehicleModels.extrude_x("heli_kj_fin", [6.6, 2.3, 8.3, 2.25, 8.75, 4.0, 8.15, 4.05], -0.08, 0.08, 0.03), mat, col, Vector3.ZERO)
	# a Mi-28's paint: stars on the boom and the fin, the bort number under
	# the gunner, soot streaking back from the exhaust deflectors
	var style := VmHeli._insignia_style(team)
	VmHeli._flank_paint(k, m, h, 6.25, 2.21, VehicleAircraft.insignia(style, 0.2, (col as Color).darkened(0.45) if col is Color else Color(0.2, 0.2, 0.18), col if col is Color else VmHeli.CSAT_SAND))
	VmHeli._fin_paint(k, m, 0.08, 7.75, 3.15, VehicleAircraft.insignia(style, 0.34, (col as Color).darkened(0.45) if col is Color else Color(0.2, 0.2, 0.18), col if col is Color else VmHeli.CSAT_SAND))
	if team == 1:
		VmHeli._flank_paint(k, m, h, -6.35, 1.36, VmHeli._bort(VmHeli._number(k, "35", ["123456789", "0123456789"], 15), 0.4), 0.0, 0)
	VmHeli._flank_soot(k, m, h, 1.55, 2.3, 3.0, 0.42, mat, col)
	VmHeli._weep(k, m, h, -2.8, 0.5, 2.4, 3, 1.0, mat, col)
	VmHeli._tailplane(k, m, Vector3(0, 2.42, 7.13), 0.84, 0.7, 1.65, 0.08, mat, col, 0.09)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("heli_kj_endp", [7.05, 1.95, 7.95, 1.95, 8.2, 2.95, 7.5, 2.95], -0.03, 0.03), mat, col, Vector3(s * 1.65, 0, 0))
	VehicleFittings.dome_light(k, m, Vector3(0, 4.07, 8.4), 0.05, VmHeli._beacon(k))
	VehicleAircraft.tailwheel(k, m, Vector3(0, 1.95, 6.8), Vector3(0, 0.25, 7.16), Vector2(0.25, 0.16), 0.05)
	k._wheel(m, Vector3(0, 0.25, 7.16), 0.25, 0.16)
	VehicleFittings.antenna(k, m, Vector3(0, 2.5, 2.4), 0, Vector3(0, 0.35, 0.3), 0.014, "gunmetal_w", null, "whip")
	# the chin turret: 2A42 30 mm with its ammunition boxes either side
	k.turret = k._pivot(m, Vector3(0, 0.9, -6.75))
	VehicleAircraft.chin_turret(k, k.turret, Vector3.ZERO, Vector2(0.26, 0.3), 0.16, Vector3(0, -0.36, -0.2), Vector3(0.24, 0.24, 0.9), mat, col, 0.0, Vector3(0.2, 0.3, 0.7))
	# the cannon: its recoil sleeve out of the gun box, the barrel, the brake
	VehicleWeapons.autocannon(k, k.turret, Vector3(0, -0.36, -0.62), Vector3(0, -0.36, -2.41), Vector2(0.07, 0.4), Vector2(0.05, 0.05), Vector2(0.075, 0.18))
	k.mg_tip = k._tip(k.turret, Vector3(0, -0.36, -2.45))
	# the coaxial rotors: three blades each, the upper one turning the other way
	VmHeli._rotor(k, m, Vector3(0, 3.92, -1.4), 3, 7.25, 0.5, true, 0.0, 0.016, 0.36, 1)
	var up := VmHeli._rotor(k, m, Vector3(0, 4.95, -1.4), 3, 7.25, 0.5, false, PI / 3, 0.01, 0.36, 1)
	VehicleRotors.hub_cap(k, up, Vector3(0, 0.22, 0), 0.18, 0.34, 0.24, 10, mat, col)
