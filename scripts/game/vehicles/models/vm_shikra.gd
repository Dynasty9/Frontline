class_name VmShikra
extends RefCounted
## To-201 Shikra: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## To-201 Shikra (Su-57 with Su-35 touches): a long chined nose with the IRST
## ball ahead of the bubble canopy, a flat lifting body between two widely
## spaced engine nacelles (the tunnel under it), raked intakes under the
## LEVCONs, a big trapezoid wing, all-moving canted fins and tailplanes on
## tail booms, the sting between the round nozzles. Two-tone CSAT.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.CSAT
	var c2 := Color(0.37, 0.37, 0.34)
	# CSAT's hex camouflage over the airframe, as its armour wears it; the
	# radome, stores and fittings stay in plain paint
	var camo_mat := "camo_tank_rebel"
	var st := [
		[-10.05, 1.3, 0.0, 0.0, 0.0],
		[-9.7, 1.31, 0.13, 0.1, 0.09, 1.7, 1.5],
		[-8.7, 1.34, 0.34, 0.28, 0.24, 1.8, 1.5],
		[-7.4, 1.38, 0.52, 0.46, 0.38, 1.9, 1.5],
		[-6.0, 1.4, 0.66, 0.56, 0.46, 2.0, 1.6],
		[-4.6, 1.42, 0.78, 0.56, 0.46, 2.2, 1.8],
		[-3.0, 1.45, 0.95, 0.48, 0.38, 2.4, 2.0],
		[-0.5, 1.5, 1.15, 0.4, 0.3, 2.8, 2.4],
		[3.0, 1.5, 1.15, 0.36, 0.28, 3.0, 2.6],
		[6.0, 1.48, 0.95, 0.3, 0.25, 3.0, 2.6],
		[7.8, 1.45, 0.6, 0.25, 0.22],
		[8.6, 1.42, 0.3, 0.18, 0.15],
	]
	VmPlane.body(k, m, "shk_fus", st, camo_mat, c)
	VmPlane.stripe(k, m, "shk_rad", st, -10.05, -8.0, -PI, PI, "aircraft", c2, 0.004, 20)
	VmPlane.joints(k, m, "shk", st, [-6.2, -3.4, 3.4, 6.6], camo_mat, c)
	VmPlane.body(k, m, "shk_spine", [[-4.6, 1.85, 0.42, 0.38, 0.1], [-2.5, 1.86, 0.6, 0.26, 0.1, 2.8], [1.0, 1.86, 0.65, 0.2, 0.1, 3.2], [4.0, 1.82, 0.5, 0.14, 0.1, 3.2], [6.0, 1.75, 0.25, 0.08, 0.1]], camo_mat, c, 18)
	var cst := [[-7.6, 1.8, 0.3, 0.05, 0.05], [-7.1, 1.82, 0.44, 0.34, 0.05], [-6.3, 1.84, 0.5, 0.55, 0.05], [-5.4, 1.86, 0.48, 0.55, 0.05],
		[-4.6, 1.88, 0.38, 0.38, 0.05], [-4.1, 1.88, 0.22, 0.18, 0.05]]
	# (the Su-57's canopy carries a faint gold coating, as stealthy ones do)
	VmPlane.cockpit(k, m, "shk", cst, VmPlane.body(k, m, "shk_can", cst, "glass", null, 18, 60.0), [-5.7], Color(0.36, 0.3, 0.18), 0.3, Color(0.52, 0.53, 0.5))
	VmPlane.band(k, m, "shk_bow0", cst, -7.05, 0.08, 0.02, camo_mat, c2, 18)
	VmPlane.band(k, m, "shk_bow1", cst, -4.75, 0.08, 0.02, camo_mat, c2, 18)
	VmPlane.canopy_frame(k, m, "shk_cf", cst, -7.05, -4.35, camo_mat, c2)
	k._add(m, Res.sphere(0.14, 12), "glass", null, Vector3(0.22, 1.76, -7.85))
	# the nacelles, raked intakes under the LEVCONs, round Su-35 nozzles
	var nst := [[-3.7, 1.0, 0.5, 0.45, 0.45, 3.0, 3.0, 1.38, 0.5, 0.0], [-3.0, 1.02, 0.54, 0.48, 0.48, 3.0, 3.0, 1.38], [0.0, 1.05, 0.56, 0.5, 0.5, 2.8, 2.8, 1.38],
		[4.0, 1.07, 0.55, 0.5, 0.5, 2.6, 2.6, 1.38], [7.0, 1.08, 0.5, 0.48, 0.48, 2.3, 2.3, 1.38], [8.2, 1.08, 0.48, 0.48, 0.48, 2.0, 2.0, 1.38]]
	VmPlane.body2(k, m, "shk_nac", nst, camo_mat, c, 20)
	for s: float in [-1.0, 1.0]:
		var q: Array = VmPlane._sp(nst[0]) if s > 0.0 else VmPlane._mx(nst[0])
		VmPlane.mouth(k, m, "shk_mouth" + ("L" if s < 0.0 else ""), q, 0.82)
		VmPlane.nozzle(k, m, Vector3(s * 1.38, 1.08, 8.55), 0.47, 0.7, c, 0.86)
	VmPlane.glow(k, m, [Vector3(-1.38, 1.08, 9.3), Vector3(1.38, 1.08, 9.3)], 1.3)
	# LEVCONs, the wing with ailerons and flaperons
	VmPlane.surf(k, m, "shk_levcon", [[Vector3(0.85, 1.5, -4.9), 2.9, 0.1], [Vector3(2.4, 1.48, -2.3), 0.9, 0.05]], camo_mat, c2, [])
	var ws := [[Vector3(1.3, 1.52, -2.4), 7.2, 0.3], [Vector3(3.8, 1.5, 0.25), 4.6, 0.2], [Vector3(7.05, 1.45, 3.65), 1.6, 0.1]]
	VmPlane.surf(k, m, "shk_wing", ws, camo_mat, c, [0.8, 0.78])
	# tail booms carrying the all-moving tailplanes; all-moving canted fins
	VmPlane.body2(k, m, "shk_boom", [[3.0, 1.2, 0.0, 0.0, 0.0, 2, 2, 2.05], [3.8, 1.2, 0.15, 0.14, 0.14, 2, 2, 2.05], [8.2, 1.2, 0.15, 0.14, 0.14, 2, 2, 2.05], [9.4, 1.2, 0.04, 0.05, 0.04, 2, 2, 2.05]], camo_mat, c, 12)
	VmPlane.surf(k, m, "shk_stab", [[Vector3(2.22, 1.2, 6.0), 3.0, 0.14], [Vector3(4.85, 1.18, 8.0), 1.15, 0.06]], camo_mat, c, [])
	VmPlane.surf(k, m, "shk_fin", [[Vector3(1.42, 1.6, 3.9), 2.9, 0.16], [Vector3(2.42, 3.67, 6.0), 1.2, 0.07]], camo_mat, c2, [])
	for s: float in [-1.0, 1.0]:
		k._cyl(m, 0.07, 0.07, 0.16, Vector3(s * 1.5, 1.62, 5.2), Vector3(0, 0, s * 0.45), "gunmetal_w", null, 8, false)
	# the sting between the nozzles
	VmPlane.body(k, m, "shk_sting", [[6.5, 1.42, 0.0, 0.0, 0.0], [7.0, 1.42, 0.28, 0.22, 0.22], [9.0, 1.4, 0.26, 0.2, 0.2], [10.0, 1.4, 0.1, 0.09, 0.09]], camo_mat, c, 14)
	# the gun at the right wing root, antennas, navigation lights
	k._box(m, Vector3(0.12, 0.05, 0.5), Vector3(1.0, 1.58, -3.3), "plain_dark", null, Vector3.ZERO, false)
	k.mg_tip = k._tip(m, Vector3(1.0, 1.6, -3.6))
	k.gun_tip = k.mg_tip
	VmPlane.antenna(k, m, Vector3(0, 2.07, -2.0), 0.26)
	VmPlane.antenna(k, m, Vector3(0, 1.2, 3.5), 0.2, true)
	VmPlane.nav_lights(k, m, Vector3(7.08, 1.47, 4.4), 0.06)
	# stores: Kh-38s under the nacelles, KAB bombs and R-73s under the wings
	for sd: float in [-1.0, 1.0]:
		VmPlane.agm(k, m, VmPlane.pylon(k, m, Vector3(sd * 1.38, 0.6, 0.6), 1.6, 0.14, c, 0.17), 3.6, 0.17)
		for x: float in [3.4, 5.4]:
			var w := VmPlane.surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 4.0:
				VmPlane.bomb(k, m, VmPlane.pylon(k, m, at, 1.6, 0.26, c, 0.2), 3.0, 0.2, true)
			else:
				VmPlane.missile(k, m, VmPlane.pylon(k, m, at, 1.0, 0.14, c, 0.08), 2.9, 0.08)
	VmPlane.wing_marks(k, m, team, ws, 5.9, 0.65)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 1.95, 1.08, 2.5), Vector3(0.02, 0.36, 0.36))
	# the paint a Su-57 wears: red stars above and below the wings and on the
	# fins, the bort number red edged white on the nose, panel joints over
	# the wings, the nacelles sooted ahead of the nozzles
	VmPlane.wing_insignia(k, m, ws, 4.3, 0.42, 0.68, VehicleAircraft.INSIGNIA_STAR)
	VmPlane.fin_paint(k, m, [[Vector3(1.42, 1.6, 3.9), 2.9, 0.16], [Vector3(2.42, 3.67, 6.0), 1.2, 0.07]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.4), 5.6, 2.85, true)
	VmPlane.side_text(k, m, st, VmPlane.number(k, "51", 2, 1, 3), -6.6, 1.3, 0.48, VehicleAircraft.STAR_RED, 0.03, VehicleAircraft.STAR_WHITE)
	VmPlane.wing_lines(k, m, ws, [2.4, 3.8, 5.3], [0.14, 0.56], 1.45, 6.9, 0.78, c.darkened(0.24))
	VmPlane.pipe_soot(k, m, "shk_nr", nst, 8.2, 1.7, camo_mat, c)
	var nst_l: Array = []
	for q: Array in nst:
		nst_l.append(VmPlane._mx(q))
	VmPlane.pipe_soot(k, m, "shk_nl", nst_l, 8.2, 1.7, camo_mat, c)
