class_name VmGryphon
extends RefCounted
## A-149 Gryphon: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## A-149 Gryphon (Saab JAS 39 Gripen): a slim fuselage with a long radome,
## a one-piece bubble canopy over a dorsal spine, D-shaped intakes with the
## close-coupled canards on their shoulders, a cranked delta wing with
## elevons, one tall fin, one afterburning engine. Sidewinders on the tips,
## laser-guided bombs and Mavericks under the wings, a centreline tank, the
## 27 mm gun low on the left. AAF green-grey.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.AAF
	var ac_mat := "aircraft"
	var st := [
		[-6.8, 0.96, 0.0, 0.0, 0.0],
		[-6.5, 0.96, 0.1, 0.1, 0.1],
		[-5.9, 0.97, 0.25, 0.26, 0.25],
		[-5.0, 0.99, 0.39, 0.41, 0.39],
		[-4.3, 1.0, 0.46, 0.5, 0.46, 2.1, 2.4],
		[-3.4, 1.0, 0.52, 0.56, 0.52, 2.2, 2.6],
		[-2.4, 1.0, 0.6, 0.6, 0.55, 2.4, 2.6],
		[-1.0, 1.0, 0.8, 0.62, 0.55, 2.8, 2.6],
		[1.0, 1.0, 0.82, 0.6, 0.52, 2.8, 2.6],
		[3.0, 1.02, 0.7, 0.56, 0.5, 2.6, 2.4],
		[5.0, 1.04, 0.56, 0.5, 0.48],
		[6.2, 1.05, 0.48, 0.47, 0.46],
		[6.6, 1.05, 0.46, 0.46, 0.45],
	]
	VmPlane.body(k, m, "gry_fus", st, ac_mat, c)
	VmPlane.stripe(k, m, "gry_rad", st, -6.8, -5.05, -PI, PI, ac_mat, c.darkened(0.18), 0.004, 20)
	VmPlane.band(k, m, "gry_tjoint", st, 4.4, 0.03, 0.005, ac_mat, c.darkened(0.2))
	VmPlane.joints(k, m, "gry", st, [-4.2, -2.3, 0.4, 2.5, 5.7], ac_mat, c)
	VmPlane.body(k, m, "gry_spine", [[-2.3, 1.42, 0.36, 0.36, 0.1], [-1.0, 1.44, 0.34, 0.34, 0.1], [1.5, 1.44, 0.28, 0.3, 0.1], [3.5, 1.44, 0.18, 0.22, 0.1], [5.2, 1.42, 0.08, 0.1, 0.1]], ac_mat, c, 16)
	var cst := [[-4.55, 1.42, 0.28, 0.06, 0.06], [-4.0, 1.42, 0.4, 0.33, 0.06], [-3.4, 1.43, 0.44, 0.49, 0.06], [-2.7, 1.44, 0.42, 0.47, 0.06],
		[-2.1, 1.45, 0.34, 0.33, 0.06], [-1.7, 1.45, 0.2, 0.17, 0.06]]
	# (the tub's floor low, so the pilot's shoulders show in the bubble, as a
	# Gripen's do)
	VmPlane.cockpit(k, m, "gry", cst, VmPlane.body(k, m, "gry_can", cst, "glass", null, 18, 60.0), [-2.95], Color(0.33, 0.37, 0.41), 0.19)
	VmPlane.band(k, m, "gry_bow0", cst, -3.95, 0.07, 0.018, ac_mat, c.darkened(0.2), 18)
	VmPlane.band(k, m, "gry_bow1", cst, -2.15, 0.07, 0.018, ac_mat, c.darkened(0.2), 18)
	VmPlane.canopy_frame(k, m, "gry_cf", cst, -3.95, -1.85, ac_mat, c.darkened(0.2))
	# D-shaped intakes on splitter plates, the canards on their shoulders
	var ist := [[-3.65, 0.95, 0.23, 0.4, 0.38, 2.5, 2.5, 0.78], [-3.2, 0.95, 0.27, 0.42, 0.4, 2.5, 2.5, 0.78], [-2.0, 0.97, 0.25, 0.42, 0.42, 2.5, 2.5, 0.73],
		[-0.6, 1.0, 0.14, 0.36, 0.38, 2.4, 2.4, 0.68], [0.6, 1.0, 0.05, 0.3, 0.3, 2.2, 2.2, 0.66]]
	VmPlane.body2(k, m, "gry_int", ist, ac_mat, c, 16)
	for s: float in [-1.0, 1.0]:
		var q := VmPlane._sp(ist[0])
		q[7] = s * 0.78
		VmPlane.mouth(k, m, "gry_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		k._box(m, Vector3(0.03, 0.76, 0.55), Vector3(s * 0.535, 0.95, -3.4), ac_mat, c.darkened(0.1))
	VmPlane.surf(k, m, "gry_can_w", [[Vector3(0.8, 1.36, -3.15), 1.75, 0.13], [Vector3(2.45, 1.36, -1.75), 0.72, 0.05]], ac_mat, c, [])
	# the cranked delta, elevons along its trailing edge
	var ws := [[Vector3(0.75, 0.88, -1.8), 6.4, 0.36], [Vector3(2.4, 0.9, -0.05), 4.45, 0.22], [Vector3(4.0, 0.92, 1.95), 2.3, 0.12]]
	VmPlane.surf(k, m, "gry_wing", ws, ac_mat, c, [0.86, 0.8])
	# the dogtooth: a small step in the leading edge
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.08, 0.35), Vector3(s * 2.42, 0.9, 0.08), ac_mat, c.darkened(0.2), Vector3.ZERO, false)
	# tip rails with Sidewinders, navigation lights
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.1, 2.3), Vector3(s * 4.06, 0.92, 2.95), ac_mat, c)
		VmPlane.missile(k, m, Vector3(s * 4.06, 0.8, 2.6), 2.85, 0.064, VmPlane.STORE_GREY, false)
	VmPlane.nav_lights(k, m, Vector3(4.1, 0.98, 2.0), 0.06)
	# the fin with its rudder, a fairing at the tip
	VmPlane.surf(k, m, "gry_fin", [[Vector3(0, 1.4, 2.1), 3.6, 0.22], [Vector3(0, 3.9, 5.0), 1.3, 0.1]], ac_mat, c, [0.72], false)
	VmPlane.beacon(k, m, Vector3(0, 3.9, 5.42))
	k._box(m, Vector3(0.1, 0.1, 0.5), Vector3(0, 3.9, 5.6), ac_mat, c.darkened(0.25))
	# the afterburner nozzle, airbrakes on the tail cone
	VmPlane.nozzle(k, m, Vector3(0, 1.05, 6.8), 0.45, 0.4, c, 0.9)
	VmPlane.glow(k, m, [Vector3(0, 1.05, 7.3)], 1.2)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.03, 0.42, 0.75), Vector3(s * 0.53, 1.12, 5.4), ac_mat, c.darkened(0.15), Vector3(0, s * 0.08, 0), false)
	# probes and antennas, the gun port low on the left
	VehicleAircraft.pitot(k, m, Vector3(0, 0.96, -6.75), Vector3(0, 0.96, -7.3), 0.03, "gunmetal_w", null)
	VmPlane.antenna(k, m, Vector3(0, 1.74, -0.6), 0.25)
	VmPlane.antenna(k, m, Vector3(0, 0.46, 0.2), 0.2, true)
	k._box(m, Vector3(0.06, 0.1, 0.4), Vector3(-0.62, 0.66, -2.2), "plain_dark", null, Vector3(0, 0, 0.5), false)
	k.mg_tip = k._tip(m, Vector3(-0.64, 0.64, -2.45))
	k.gun_tip = k.mg_tip
	# stores: a centreline tank, Paveways inboard, Mavericks outboard
	VmPlane.drop_tank(k, m, VmPlane.pylon(k, m, Vector3(0, 0.5, 0.6), 1.4, 0.16, c, 0.3), 3.6, 0.3, c)
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.55, 3.0]:
			var w := VmPlane.surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.4)
			if x < 2.0:
				VmPlane.bomb(k, m, VmPlane.pylon(k, m, at, 1.3, 0.22, c, 0.16), 2.4, 0.16, true)
			else:
				VmPlane.agm(k, m, VmPlane.pylon(k, m, at, 1.1, 0.16, c, 0.15), 2.4, 0.15)
	VmPlane.wing_marks(k, m, team, ws, 2.9, 0.55)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.082, 2.6, 4.15), Vector3(0.02, 0.4, 0.4))
	# roundels above and below the wings and on the fin, the big two-digit
	# number on the nose a Gripen wears, panel joints, the tail cone sooted
	VmPlane.wing_insignia(k, m, ws, 1.75, 0.6, 0.4, VehicleAircraft.INSIGNIA_ROUNDEL, VmPlane.AAF_DARK, VmPlane.AAF_LIGHT)
	VmPlane.fin_paint(k, m, [[Vector3(0, 1.4, 2.1), 3.6, 0.22], [Vector3(0, 3.9, 5.0), 1.3, 0.1]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_ROUNDEL, 0.27, VmPlane.AAF_DARK, VmPlane.AAF_LIGHT), 5.05, 3.25)
	VmPlane.side_text(k, m, st, VmPlane.number(k, "28", 2, 1, 2), -4.9, 0.97, 0.36, VmPlane.AAF_DARK)
	VmPlane.wing_lines(k, m, ws, [1.6, 2.4, 3.3], [0.12, 0.55], 0.85, 3.9, 0.8, c.darkened(0.24), 0.02)
	VmPlane.pipe_soot(k, m, "gry", st, 6.6, 1.2, ac_mat, c)
