class_name VmFalcon
extends RefCounted
## MQ-12 Falcon: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## MQ-12 Falcon, the MQ-8 Fire Scout: an unmanned Schweizer - a windowless
## teardrop of a pod on skids, the sensor ball under its nose, the engine
## fairing and exhaust on its back, a thin boom with fins, a two-blade tail
## rotor, the four-blade rotor, stub wings with four small missiles.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, VmHeli.NATO_GREY)
	var mat: String = pc[0]
	var col: Variant = pc[1]
	var dark := Color(0.06, 0.06, 0.06)
	# (the Fire Scout's nose is a smooth blunt dome over its avionics bay: a
	# quarter ellipse in six stations, where three made a faceted golf ball)
	var h := VmHeli.Hull.new([
		[-2.9, 1.26, 0.068, 0.065, 0.062],
		[-2.875, 1.262, 0.164, 0.155, 0.149],
		[-2.83, 1.265, 0.267, 0.252, 0.243],
		[-2.75, 1.275, 0.377, 0.356, 0.343],
		[-2.63, 1.29, 0.476, 0.45, 0.433],
		[-2.45, 1.31, 0.55, 0.52, 0.5],
		[-1.6, 1.36, 0.64, 0.62, 0.6],
		[-0.6, 1.38, 0.65, 0.64, 0.6],
		[0.3, 1.42, 0.58, 0.6, 0.52],
		[1.0, 1.5, 0.38, 0.42, 0.32],
		[1.5, 1.58, 0.18, 0.2, 0.16],
	], 14, 2.1)
	if k.wreck:
		# (a wreck keeps the old nose: wrecks are drawn as they were)
		h = VmHeli.Hull.new([[-2.9, 1.26, 0.16, 0.15, 0.15], [-2.78, 1.27, 0.4, 0.37, 0.36]] + h.st.slice(5), 14, 2.1)
	VmHeli._hull(k, m, h, "heli_fa_body" if k.wreck else "heli_fa_round_body", mat, col, 0.0, [-2.45, -0.6])
	# panel seams and access hatches (no windows: nobody aboard)
	for z: float in [-2.2, -1.05, 0.25]:
		VmHeli._patch(k, m, h, "heli_fa_seam%d" % int(z * 100 + 300), z - 0.012, z + 0.012, -3.4, 10.4, "gunmetal_w", null, 0.006, 0.03, 1.0)
	VmHeli._patch(k, m, h, "heli_fa_hatch", -0.9, -0.2, -0.6, 1.4, mat, (col as Color).darkened(0.08) if col is Color else (null as Variant), 0.008)
	VmHeli._patch(k, m, h, "heli_fa_nose" if k.wreck else "heli_fa_rnose", -2.9, -2.45, -3.4, 10.4, mat, (col as Color).darkened(0.12) if col is Color else (null as Variant), 0.006, 0.03, 1.0)
	# the engine fairing on the back, its intake and exhaust; the mast
	k._add(m, VehicleModels.loft("heli_fa_eng", [-0.32, -1.2, 0.32, -1.2, 0.36, 0.7, 0.2, 1.15, -0.2, 1.15, -0.36, 0.7],
		[-0.18, -0.9, 0.18, -0.9, 0.22, 0.5, 0.1, 0.9, -0.1, 0.9, -0.22, 0.5], 1.9, 2.3, 0.04), mat, col, Vector3.ZERO)
	# the engine bay's access panels on top of the fairing
	VmHeli._cowl_top(k, m, [-0.18, -0.9, 0.18, -0.9, 0.22, 0.5, 0.1, 0.9, -0.1, 0.9, -0.22, 0.5], 2.3, 0.04, [-0.2, 0.45], VmHeli._patchwork(k, 3, 3), mat, col)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.12, 0.3), Vector3(s * 0.27, 2.1, -0.15), "plain", dark, Vector3(0, 0, s * 0.3), false)
	VehicleAircraft.turbine_exhaust(k, m, Vector3(0, 2.12, 0.85), Vector3(0, 2.2, 1.25), 0.09, 0.08)
	# its soot laid back along the top of the boom behind the outlet
	VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(0, 1.8, 1.38), Vector3.UP, Vector3.BACK, VmHeli._tube_skin(Vector3(0, 1.58, 1.3), Vector3(0, 1.7, 4.35), 0.13, 0.07)), VehicleAircraft.soot(1.9, 0.2, mat, col), mat)
	VehicleRotors.mast(k, m, Vector3(0, 2.42, -0.5), 0.08, 0.1, 0.36, [Vector2(2.35, 0.17)])
	# the boom, fins, stabiliser, the tail rotor on the left
	VmHeli._tube(k, m, Vector3(0, 1.58, 1.3), Vector3(0, 1.7, 4.35), 0.13, mat, col, 10, 0.07)
	k._add(m, Res.sphere(0.07, 8), mat, col, Vector3(0, 1.7, 4.35))
	k._add(m, VehicleModels.extrude_x("heli_fa_fin", [3.8, 1.72, 4.3, 1.72, 4.48, 2.35, 4.2, 2.36], -0.025, 0.025), mat, col, Vector3.ZERO)
	k._add(m, VehicleModels.extrude_x("heli_fa_vent", [3.9, 1.66, 4.3, 1.66, 4.45, 1.2, 4.28, 1.18], -0.025, 0.025), mat, col, Vector3.ZERO)
	VmHeli._tailplane(k, m, Vector3(0, 1.7, 3.39), 0.32, 0.22, 0.56, 0.04, mat, col, 0.07, true)
	VmHeli._tail_rotor(k, m, Vector3(-0.08, 1.72, 4.3), 2, 0.62, 0.09, -1.0)
	# the sensor ball hanging on its neck under the nose, antennas, the
	# datalink dome
	VehicleEquipment.sensor(k, m, Vector3(0, 0.66, -2.15), Vector3.ONE * 0.18 * 2.0, "paint", Color(0.28, 0.29, 0.3), "ball", Vector3(0.06, 0.06, 0.23))
	k._add(m, Res.dome(0.16, 10), mat, col, Vector3(0, 1.98, -1.6))
	k._box(m, Vector3(0.025, 0.18, 0.18), Vector3(0, 0.66, 0.0), "gunmetal_w")
	VehicleFittings.antenna(k, m, Vector3(0, 1.82, 2.4), 0, Vector3(0, 0.23, 0.15), 0.01, "gunmetal_w", null, "whip")
	VehicleFittings.dome_light(k, m, Vector3(0, 2.38, 4.22), 0.035, VmHeli._beacon(k))
	# skids
	VmHeli._skids(k, m, 0.82, -1.55, 0.85, [-1.1, 0.4], 0.42, 0.8, 0.035, "gunmetal_w")
	# stub wings with two pylons a side, a small missile on each
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.75, 0.05, 0.42), Vector3(s * 0.95, 1.12, -0.7), mat, col, Vector3(0, 0, -s * 0.05))
		for j in 2:
			var px: float = s * (0.82 + j * 0.36)
			VehicleAircraft.hardpoint(k, m, Vector3(px, 1.1, -0.7), 0.3, 0.1, null, 0.055, 0.04, "gunmetal_w", 0.0)
			VmHeli._missile(k, m, Vector3(px, 0.94, -0.75), 0.055, 1.1, Color(0.32, 0.34, 0.29))
		k._team_mark(m, team, Vector3(s * 0.11, 1.62, 2.5), Vector3(0.02, 0.1, 0.5))
	# the national insignia on the flanks aft of the hatch, low-visibility
	VmHeli._flank_paint(k, m, h, 0.15, 1.5, VehicleAircraft.insignia(VmHeli._insignia_style(team), 0.16, (col as Color).darkened(0.45) if col is Color else Color(0.2, 0.2, 0.18), col if col is Color else VmHeli.CSAT_SAND), 0.0, 0)
	# the rotor: four blades
	VmHeli._rotor(k, m, Vector3(0, 2.64, -0.5), 4, 4.2, 0.2, true, PI / 4, 0.012, 0.18, 0)
