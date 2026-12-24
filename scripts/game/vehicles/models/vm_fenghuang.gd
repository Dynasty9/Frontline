class_name VmFenghuang
extends RefCounted
## KH-3A Fenghuang: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## KH-3A Fenghuang (CASC CH-3A Rainbow): a small canard drone, a rounded
## fuselage with the sensor ball under it, canards up front, the main wing
## at the back with fins at its tips (no central fin), the rear pusher
## propeller, fixed tricycle gear. Four small missiles. CSAT.
## It's a roster vehicle (vehicle.gd), so its propeller is a k.rotors rotor.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.CSAT.lightened(0.06)
	var ac_mat := "aircraft"
	var st := [
		[-2.75, 0.8, 0.0, 0.0, 0.0],
		[-2.62, 0.8, 0.15, 0.16, 0.15],
		[-2.3, 0.81, 0.25, 0.28, 0.25, 2.3, 2.3],
		[-1.6, 0.83, 0.29, 0.33, 0.3, 2.6, 2.6],
		[0.0, 0.85, 0.3, 0.34, 0.3, 2.7, 2.7],
		[1.4, 0.87, 0.27, 0.3, 0.27, 2.5, 2.5],
		[2.2, 0.88, 0.2, 0.22, 0.18],
		[2.5, 0.88, 0.13, 0.14, 0.12],
	]
	VmPlane.body(k, m, "fen_fus", st, ac_mat, c, 18)
	VmPlane.stripe(k, m, "fen_nose", st, -2.75, -2.1, -PI, PI, ac_mat, c.darkened(0.25), 0.004, 18)
	VmPlane.joints(k, m, "fen", st, [-1.3, 0.3, 1.7], ac_mat, c)
	# canards with elevators; the main wing with ailerons; fins at its tips
	VmPlane.surf(k, m, "fen_canard", [[Vector3(0.2, 0.93, -2.15), 0.56, 0.07], [Vector3(1.3, 0.96, -2.0), 0.36, 0.04]], ac_mat, c, [0.65])
	var ws := [[Vector3(0.2, 1.05, 0.55), 0.95, 0.12], [Vector3(4.0, 1.15, 0.85), 0.55, 0.06]]
	VmPlane.surf(k, m, "fen_wing", ws, ac_mat, c, [0.72])
	VmPlane.wing_lines(k, m, ws, [1.5, 2.8], [0.15, 0.7], 0.35, 3.9, 0.97, c.darkened(0.26), 0.016)
	VmPlane.surf(k, m, "fen_tipfin", [[Vector3(4.03, 0.8, 0.95), 0.48, 0.05], [Vector3(4.03, 1.15, 0.8), 0.62, 0.06], [Vector3(4.03, 1.62, 1.08), 0.4, 0.04]], ac_mat, c, [0.0, 0.62])
	# the engine's air scoop on top, the exhaust, the pusher propeller
	var sst := [[1.0, 1.13, 0.08, 0.06, 0.06, 2.5, 2.5, 0.0, -0.4], [1.4, 1.15, 0.1, 0.07, 0.07], [2.1, 1.1, 0.04, 0.03, 0.04]]
	VmPlane.body(k, m, "fen_scoop", sst, ac_mat, c, 12)
	VmPlane.mouth(k, m, "fen_scoopm", sst[0], 0.7)
	VmPlane.rod(k, m, Vector3(0.16, 0.75, 2.1), Vector3(0.24, 0.72, 2.45), 0.035, "gunmetal_w", null, 8)
	VmPlane.prop(k, m, "fen_prop", Vector3(0, 0.88, 2.62), 0.62, 3, 0.12, 0.1, Vector3.ZERO, true, Color(0.2, 0.2, 0.2), null, true)
	# the sensor ball on its neck, one window looking forward
	VehicleEquipment.sensor(k, m, Vector3(0, 0.38, -1.3), Vector3.ONE * 0.32, "paint", Color(0.5, 0.5, 0.48), "ball", Vector3(0.08, 0.07, 0.22), 1)
	# fixed tricycle gear
	VmPlane.rod(k, m, Vector3(0, 0.58, -1.95), Vector3(0, 0.12, -2.0), 0.022, "steel", Color(0.55, 0.55, 0.52), 6)
	k._cyl(m, 0.11, 0.11, 0.06, Vector3(0, 0.11, -2.0), Vector3(0, 0, PI / 2), "rubber", null, 12)
	for s: float in [-1.0, 1.0]:
		VmPlane.rod(k, m, Vector3(s * 0.18, 0.6, 0.5), Vector3(s * 0.72, 0.14, 0.55), 0.025, "steel", Color(0.55, 0.55, 0.52), 6)
		k._cyl(m, 0.13, 0.13, 0.07, Vector3(s * 0.74, 0.13, 0.55), Vector3(0, 0, PI / 2), "rubber", null, 12)
	# antennas: the satcom blade, a whip raked back under the belly
	VmPlane.antenna(k, m, Vector3(0, 1.18, -0.6), 0.14, false, c.darkened(0.4))
	VehicleFittings.antenna(k, m, Vector3(0, 0.55, 0.0), 0.0, Vector3(0, -0.25, 0.3), 0.008, "gunmetal_w", null, "whip")
	# four small missiles, two under each wing
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.3, 2.3]:
			var w := VmPlane.surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.45)
			VmPlane.agm(k, m, VmPlane.pylon(k, m, at, 0.55, 0.1, c, 0.08), 1.4, 0.08)
	k.gun_tip = k._tip(m, Vector3(0, 0.37, -1.48))
	VmPlane.wing_marks(k, m, team, ws, 3.2, 0.35)
	# red stars above and below the wings between the pylons, the airframe
	# number on the nose
	VmPlane.wing_insignia(k, m, ws, 1.8, 0.42, 0.26, VehicleAircraft.INSIGNIA_STAR)
	VmPlane.side_text(k, m, st, VmPlane.number(k, "03", 2, 1, 6), -1.6, 0.86, 0.2, c.darkened(0.6))
