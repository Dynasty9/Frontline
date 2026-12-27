class_name VmNeophron
extends RefCounted
## To-199 Neophron: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## To-199 Neophron (Yak-130, single-seat Yak-131): a slender nose, a bubble
## canopy, the shoulder wing fed by long wing-root extensions, the two engines
## in nacelles under them with raked intakes, a tall swept fin, low
## stabilators. R-73s on the tips; bombs, rocket pods and missiles underwing,
## the twin-cannon pod on the centreline. CSAT.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.CSAT
	# CSAT's hex camouflage over the airframe, as on the Shikra
	var camo_mat := "camo_tank_rebel"
	var st := [
		[-5.75, 1.08, 0.0, 0.0, 0.0],
		[-5.5, 1.08, 0.08, 0.08, 0.08],
		[-4.9, 1.1, 0.24, 0.25, 0.23],
		[-4.0, 1.13, 0.38, 0.4, 0.36],
		[-3.0, 1.15, 0.46, 0.5, 0.45, 2.2, 2.4],
		[-1.8, 1.15, 0.5, 0.56, 0.48, 2.3, 2.5],
		[-0.4, 1.17, 0.5, 0.58, 0.46, 2.4, 2.5],
		[1.4, 1.2, 0.46, 0.54, 0.42, 2.4, 2.4],
		[3.2, 1.25, 0.38, 0.45, 0.32],
		[4.6, 1.3, 0.26, 0.32, 0.2],
		[5.6, 1.32, 0.14, 0.18, 0.1],
		[5.75, 1.32, 0.06, 0.08, 0.05],
	]
	VmPlane.body(k, m, "neo_fus", st, camo_mat, c)
	VmPlane.stripe(k, m, "neo_rad", st, -5.75, -4.3, -PI, PI, "aircraft", c.darkened(0.2), 0.004, 20)
	VmPlane.band(k, m, "neo_tjoint", st, 3.4, 0.03, 0.005, camo_mat, c.darkened(0.2))
	VmPlane.joints(k, m, "neo", st, [-3.4, -0.5, 1.5, 4.6], camo_mat, c)
	VmPlane.body(k, m, "neo_spine", [[-1.4, 1.6, 0.3, 0.32, 0.1], [0.0, 1.6, 0.3, 0.28, 0.1], [2.0, 1.6, 0.2, 0.18, 0.1], [3.2, 1.58, 0.1, 0.1, 0.1]], camo_mat, c, 14)
	var cst := [[-3.75, 1.6, 0.26, 0.05, 0.05], [-3.3, 1.6, 0.38, 0.32, 0.05], [-2.6, 1.62, 0.42, 0.5, 0.05], [-1.9, 1.63, 0.4, 0.48, 0.05],
		[-1.3, 1.64, 0.32, 0.32, 0.05], [-0.9, 1.64, 0.18, 0.15, 0.05]]
	VmPlane.cockpit(k, m, "neo", cst, VmPlane.body(k, m, "neo_can", cst, "glass", null, 18, 60.0), [-2.55, -1.6], Color(0.33, 0.37, 0.41), 0.3, Color(0.52, 0.53, 0.5))
	VmPlane.band(k, m, "neo_bow0", cst, -3.25, 0.07, 0.018, camo_mat, c.darkened(0.2), 18)
	VmPlane.band(k, m, "neo_bow1", cst, -1.35, 0.07, 0.018, camo_mat, c.darkened(0.2), 18)
	# (the Yak-130's two cockpits under separate transparencies, a fixed
	# arch between them)
	VmPlane.canopy_frame(k, m, "neo_cf", cst, -3.25, -1.05, camo_mat, c.darkened(0.2), [-2.25])
	# engine nacelles under the wing-root extensions, intakes raked back
	var nst := [[-1.7, 0.74, 0.32, 0.35, 0.35, 2.8, 2.8, 0.7, -0.4, 0.0], [-1.2, 0.74, 0.36, 0.38, 0.38, 2.8, 2.8, 0.7], [1.0, 0.74, 0.37, 0.4, 0.4, 2.6, 2.6, 0.68],
		[3.0, 0.76, 0.34, 0.36, 0.36, 2.4, 2.4, 0.64], [3.95, 0.78, 0.3, 0.3, 0.3, 2.2, 2.2, 0.62]]
	VmPlane.body2(k, m, "neo_nac", nst, camo_mat, c, 18)
	for s: float in [-1.0, 1.0]:
		var q: Array = VmPlane._sp(nst[0]) if s > 0.0 else VmPlane._mx(nst[0])
		VmPlane.mouth(k, m, "neo_mouth" + ("L" if s < 0.0 else ""), q, 0.8)
		VmPlane.nozzle(k, m, Vector3(s * 0.62, 0.78, 4.08), 0.28, 0.26, c, 0.92)
	VmPlane.glow(k, m, [Vector3(-0.62, 0.78, 4.4), Vector3(0.62, 0.78, 4.4)], 0.9, Color(0.7, 0.4, 0.22))
	# LERX into the shoulder wing, the fin and the stabilators
	VmPlane.surf(k, m, "neo_lerx", [[Vector3(0.42, 1.38, -3.3), 3.3, 0.12], [Vector3(1.2, 1.42, -0.75), 0.9, 0.06]], camo_mat, c, [])
	var ws := [[Vector3(0.4, 1.5, -0.35), 2.75, 0.3], [Vector3(2.6, 1.44, 0.45), 1.95, 0.2], [Vector3(4.92, 1.36, 1.3), 1.15, 0.12]]
	VmPlane.surf(k, m, "neo_wing", ws, camo_mat, c, [0.75, 0.75])
	VmPlane.surf(k, m, "neo_fin", [[Vector3(0, 1.55, 1.9), 2.8, 0.2], [Vector3(0, 3.55, 4.1), 1.05, 0.09]], camo_mat, c, [0.7], false)
	VmPlane.beacon(k, m, Vector3(0, 3.55, 4.42))
	VmPlane.surf(k, m, "neo_stab", [[Vector3(0.3, 1.2, 3.55), 1.6, 0.12], [Vector3(2.25, 1.15, 4.35), 0.75, 0.06]], camo_mat, c, [])
	# tip rails with R-73s, lights, probes, antennas
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.08, 0.1, 1.6), Vector3(s * 4.98, 1.36, 1.9), camo_mat, c)
		VmPlane.missile(k, m, Vector3(s * 4.98, 1.25, 1.6), 2.9, 0.08, VmPlane.STORE_GREY, false)
	VmPlane.nav_lights(k, m, Vector3(5.0, 1.42, 1.3), 0.06)
	VehicleAircraft.pitot(k, m, Vector3(0, 1.08, -5.7), Vector3(0, 1.08, -6.2), 0.028, "gunmetal_w", null)
	VmPlane.antenna(k, m, Vector3(0, 1.88, 0.4), 0.24)
	VmPlane.antenna(k, m, Vector3(0, 0.72, -2.4), 0.18, true)
	# stores: the gun pod; bombs, B-8 rocket pods and R-73s underwing
	var gc := VmPlane.pylon(k, m, Vector3(0, 0.72, 0.6), 1.3, 0.12, c, 0.2)
	var mz := VmPlane.gun_pod(k, m, gc, 2.4, 0.2, c.darkened(0.1))
	k.mg_tip = k._tip(m, mz + Vector3(0, 0, -0.05))
	k.gun_tip = k.mg_tip
	for sd: float in [-1.0, 1.0]:
		for x: float in [1.7, 2.8, 3.85]:
			var w := VmPlane.surf_at(ws, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.42)
			if x < 2.0:
				VmPlane.bomb(k, m, VmPlane.pylon(k, m, at, 1.2, 0.24, c, 0.16), 2.1, 0.16)
			elif x < 3.0:
				VmPlane.rocket_pod(k, m, VmPlane.pylon(k, m, at, 1.2, 0.2, c, 0.26), 2.5, 0.26, Color(0.4, 0.42, 0.38))
			else:
				VmPlane.missile(k, m, VmPlane.pylon(k, m, at, 0.9, 0.14, c, 0.08), 2.9, 0.08)
	VmPlane.wing_marks(k, m, team, ws, 3.6, 0.5)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.068, 2.9, 3.8), Vector3(0.02, 0.36, 0.36))
	# a Yak-130's paint: red stars above and below the wings and on the fin,
	# the bort number under the cockpit, panel joints, the nacelles sooted
	VmPlane.wing_insignia(k, m, ws, 2.2, 0.45, 0.4, VehicleAircraft.INSIGNIA_STAR)
	VmPlane.fin_paint(k, m, [[Vector3(0, 1.55, 1.9), 2.8, 0.2], [Vector3(0, 3.55, 4.1), 1.05, 0.09]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.3), 3.55, 2.3)
	VmPlane.side_text(k, m, st, VmPlane.number(k, "12", 2, 1, 4), -3.55, 1.1, 0.34, VehicleAircraft.STAR_RED, 0.025, VehicleAircraft.STAR_WHITE)
	VmPlane.wing_lines(k, m, ws, [1.3, 2.6, 3.8], [0.15, 0.6], 0.5, 4.7, 0.75, c.darkened(0.24), 0.02)
	var nst_l: Array = []
	for q: Array in nst:
		nst_l.append(VmPlane._mx(q))
	VmPlane.pipe_soot(k, m, "neo_nr", nst, 3.95, 1.1, camo_mat, c)
	VmPlane.pipe_soot(k, m, "neo_nl", nst_l, 3.95, 1.1, camo_mat, c)
