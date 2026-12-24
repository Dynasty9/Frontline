class_name VmBuzzard
extends RefCounted
## A-143 Buzzard: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## A-143 Buzzard (Aero L-159 ALCA): a long sharp nose, a single bubble canopy,
## semicircular intakes on the fuselage sides behind it, a tapered low wing
## with tip tanks, a tall swept fin with a dorsal fillet, one jet pipe. Seven
## pylons: the 20 mm gun pod on the centreline, bombs, rocket pods and
## Sidewinders under the wings. AAF green-grey.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.AAF
	var ac_mat := "aircraft"
	var st := [
		[-6.36, 1.0, 0.0, 0.0, 0.0],
		[-6.15, 1.0, 0.07, 0.07, 0.07],
		[-5.7, 1.0, 0.19, 0.19, 0.19],
		[-5.0, 1.0, 0.32, 0.33, 0.32],
		[-4.2, 1.0, 0.43, 0.45, 0.43, 2.1, 2.3],
		[-3.4, 1.0, 0.51, 0.55, 0.51, 2.2, 2.5],
		[-2.4, 1.0, 0.58, 0.62, 0.57, 2.3, 2.6],
		[-1.2, 1.0, 0.68, 0.69, 0.61, 2.5, 2.6],
		[0.4, 1.0, 0.7, 0.7, 0.61, 2.5, 2.6],
		[2.0, 1.03, 0.6, 0.62, 0.55, 2.3, 2.4],
		[3.6, 1.07, 0.46, 0.52, 0.44],
		[5.0, 1.1, 0.38, 0.42, 0.36],
		[6.0, 1.12, 0.33, 0.35, 0.32],
		[6.36, 1.12, 0.3, 0.31, 0.29],
	]
	VmPlane.body(k, m, "buz_fus", st, ac_mat, c)
	# the radome a shade darker, a joint band behind it
	VmPlane.band(k, m, "buz_rjoint", st, -4.6, 0.03, 0.006, ac_mat, c.darkened(0.25))
	VmPlane.band(k, m, "buz_tjoint", st, 3.0, 0.03, 0.005, ac_mat, c.darkened(0.2))
	VmPlane.joints(k, m, "buz", st, [-3.6, -1.0, 0.9, 2.1, 4.7], ac_mat, c)
	# dorsal spine from the canopy to the fin
	VmPlane.body(k, m, "buz_spine", [[-1.3, 1.42, 0.34, 0.4, 0.1], [-0.4, 1.44, 0.33, 0.37, 0.1], [1.6, 1.45, 0.25, 0.3, 0.1], [3.6, 1.45, 0.14, 0.19, 0.1]], ac_mat, c, 16)
	# the canopy: windscreen and bubble, its bows
	var cst := [[-3.45, 1.45, 0.3, 0.08, 0.08], [-3.0, 1.45, 0.43, 0.36, 0.08], [-2.4, 1.46, 0.47, 0.54, 0.08], [-1.7, 1.47, 0.46, 0.57, 0.08],
		[-1.0, 1.48, 0.4, 0.46, 0.08], [-0.5, 1.48, 0.27, 0.28, 0.08]]
	# (the tub's floor low, so the pilot sits up in the bubble with his
	# shoulders over the sill, as an L-159's does)
	VmPlane.cockpit(k, m, "buz", cst, VmPlane.body(k, m, "buz_can", cst, "glass", null, 18, 60.0), [-1.98], Color(0.33, 0.37, 0.41), 0.19)
	VmPlane.band(k, m, "buz_bow0", cst, -2.92, 0.07, 0.02, ac_mat, c.darkened(0.2), 18)
	VmPlane.band(k, m, "buz_bow1", cst, -1.05, 0.08, 0.02, ac_mat, c.darkened(0.2), 18)
	VmPlane.canopy_frame(k, m, "buz_cf", cst, -2.95, -0.75, ac_mat, c.darkened(0.2))
	# the intakes: D-shaped mouths standing off the fuselage on splitter plates
	var ist := [[-2.3, 1.06, 0.24, 0.33, 0.33, 2.4, 2.4, 0.84], [-1.9, 1.05, 0.27, 0.36, 0.36, 2.4, 2.4, 0.83], [-1.2, 1.03, 0.24, 0.35, 0.36, 2.4, 2.4, 0.78],
		[-0.2, 1.01, 0.16, 0.32, 0.34, 2.3, 2.3, 0.68], [1.2, 1.0, 0.06, 0.24, 0.26, 2.0, 2.0, 0.6]]
	VmPlane.body2(k, m, "buz_int", ist, ac_mat, c, 16)
	for s: float in [-1.0, 1.0]:
		var q := VmPlane._sp(ist[0])
		q[7] = s * 0.85
		VmPlane.mouth(k, m, "buz_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		k._box(m, Vector3(0.03, 0.66, 0.6), Vector3(s * 0.6, 1.05, -2.05), ac_mat, c.darkened(0.1))
	# the wing: tapered, a little dihedral, flaps and ailerons
	var ws := [[Vector3(0.45, 0.6, -0.7), 3.0, 0.36], [Vector3(2.55, 0.68, -0.3), 2.4, 0.28], [Vector3(4.42, 0.75, 0.02), 1.8, 0.2]]
	VmPlane.surf(k, m, "buz_wing", ws, ac_mat, c, [0.74, 0.74])
	# tip tanks with their navigation lights
	var tt := [[-1.3, 0.75, 0, 0, 0, 2, 2, 4.64], [-1.05, 0.75, 0.12, 0.12, 0.12, 2, 2, 4.64], [-0.55, 0.75, 0.22, 0.22, 0.22, 2, 2, 4.64],
		[0.2, 0.75, 0.26, 0.26, 0.26, 2, 2, 4.64], [0.9, 0.75, 0.25, 0.25, 0.25, 2, 2, 4.64], [1.5, 0.75, 0.17, 0.17, 0.17, 2, 2, 4.64], [1.78, 0.75, 0.05, 0.05, 0.05, 2, 2, 4.64]]
	VmPlane.body2(k, m, "buz_tip", tt, ac_mat, c, 16)
	VmPlane.nav_lights(k, m, Vector3(4.9, 0.75, -0.3), 0.07)
	# tailplane and fin (rudder, elevators), the dorsal fillet
	VmPlane.surf(k, m, "buz_tail", [[Vector3(0.25, 1.3, 4.35), 1.5, 0.14], [Vector3(2.3, 1.42, 5.0), 0.8, 0.08]], ac_mat, c, [0.66])
	VmPlane.surf(k, m, "buz_fin", [[Vector3(0, 1.45, 3.2), 2.5, 0.2], [Vector3(0, 3.6, 5.3), 1.05, 0.1]], ac_mat, c, [0.66], false)
	VmPlane.beacon(k, m, Vector3(0, 3.6, 5.62))
	VmPlane.surf(k, m, "buz_fillet", [[Vector3(0, 1.55, 2.0), 1.6, 0.12], [Vector3(0, 1.95, 3.4), 0.5, 0.08]], ac_mat, c, [], false)
	k._box(m, Vector3(0.12, 0.08, 0.3), Vector3(0, 3.62, 6.05), ac_mat, c.darkened(0.3))
	# the jet pipe
	VmPlane.nozzle(k, m, Vector3(0, 1.12, 6.4), 0.29, 0.22, c, 0.92)
	VmPlane.glow(k, m, [Vector3(0, 1.12, 6.75)], 1.0, Color(0.7, 0.4, 0.22))
	# probes, antennas, the airbrakes under the belly
	VehicleAircraft.pitot(k, m, Vector3(0, 1.0, -6.3), Vector3(0, 1.0, -6.95), 0.03, "gunmetal_w", null)
	VmPlane.antenna(k, m, Vector3(0, 1.74, 0.9), 0.28)
	VmPlane.antenna(k, m, Vector3(0, 0.38, -1.4), 0.22, true)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.36, 0.02, 0.9), Vector3(s * 0.32, 0.42, 1.0), ac_mat, c.darkened(0.15), Vector3(0, 0, s * 0.2), false)
	# stores: gun pod on the centreline; bombs, rocket pods, Sidewinders
	var gc := VmPlane.pylon(k, m, Vector3(0, 0.45, 0.2), 1.4, 0.12, c, 0.2)
	var mz := VmPlane.gun_pod(k, m, gc, 2.5, 0.2, c.darkened(0.1))
	k.mg_tip = k._tip(m, mz + Vector3(0, 0, -0.05))
	k.gun_tip = k.mg_tip
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.5, 2.5, 3.45]:
			var w := VmPlane.surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 2.0:
				VmPlane.bomb(k, m, VmPlane.pylon(k, m, at, 1.2, 0.22, c, 0.14), 2.2, 0.14)
			elif x < 3.0:
				VmPlane.rocket_pod(k, m, VmPlane.pylon(k, m, at, 1.2, 0.2, c, 0.2), 2.0, 0.2)
			else:
				VmPlane.missile(k, m, VmPlane.pylon(k, m, at, 0.9, 0.12, c, 0.1), 2.85, 0.064)
	# national markings
	VmPlane.wing_marks(k, m, team, ws, 3.3, 0.6)
	for s: float in [-1.0, 1.0]:
		# (on the tail cone's upper flank, laid on the skin 6 mm proud: a flat
		# mark at mid-flank stood off the narrowing cone and lay on its shaded
		# lower half, which from above merged with the ground beside the
		# fuselage and left the mark floating outside its outline)
		var fl := VmPlane.side_skin(st, s)
		var sd: float = s
		k._team_mark(m, team, Vector3(s * 0.47, 1.28, 3.35), Vector3(0.02, 0.3, 0.3), func(q: Vector3) -> Vector3: return (fl.call(q) as Vector3) + Vector3(sd * 0.006, 0, 0))
	# the AAF's paint: roundels above and below the wings and on the fin, the
	# serial on the nose, panel joints over the wings, the tail cone sooted
	# ahead of the jet pipe
	VmPlane.wing_insignia(k, m, ws, 2.0, 0.45, 0.42, VehicleAircraft.INSIGNIA_ROUNDEL, VmPlane.AAF_DARK, VmPlane.AAF_LIGHT)
	VmPlane.fin_paint(k, m, [[Vector3(0, 1.45, 3.2), 2.5, 0.2], [Vector3(0, 3.6, 5.3), 1.05, 0.1]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_ROUNDEL, 0.3, VmPlane.AAF_DARK, VmPlane.AAF_LIGHT), 5.05, 2.75)
	VmPlane.side_text(k, m, st, "60" + VmPlane.number(k, "64", 2, 10, 1), -4.3, 0.98, 0.24, VmPlane.AAF_DARK)
	VmPlane.wing_lines(k, m, ws, [1.35, 2.55, 3.6], [0.14, 0.6], 0.62, 4.3, 0.72, c.darkened(0.24), 0.02)
	VmPlane.pipe_soot(k, m, "buz", st, 6.36, 1.3, ac_mat, c)
