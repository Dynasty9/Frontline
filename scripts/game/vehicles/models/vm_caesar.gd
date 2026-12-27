class_name VmCaesar
extends RefCounted
## Caesar BTT: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## Caesar BTT (Cessna TTx): a sleek four-seat composite single, cowled engine
## and three-blade tractor propeller, a big glazed cabin with gull-wing doors,
## a low tapered wing, swept fin, fixed tricycle gear in wheel spats (down,
## wheels on the ground). Civilian white with a stripe.
static func build(k: VehicleModels, _team: int, rng_seed: int) -> void:
	var m := k.root
	var paint_mat := "car_paint"
	var c := Color(0.86, 0.86, 0.83)
	var sc: Color = [Color(0.5, 0.12, 0.1), Color(0.16, 0.25, 0.42), Color(0.2, 0.32, 0.25)][absi(rng_seed) % 3]
	var st := [
		[-3.45, 1.32, 0.3, 0.3, 0.28],
		[-3.1, 1.33, 0.45, 0.43, 0.4, 2.2, 2.4],
		[-2.3, 1.35, 0.57, 0.5, 0.49, 2.3, 2.6],
		[-1.5, 1.36, 0.63, 0.55, 0.53, 2.4, 2.6],
		[-0.6, 1.38, 0.66, 0.58, 0.55, 2.4, 2.6],
		[0.6, 1.4, 0.62, 0.56, 0.52, 2.4, 2.5],
		[1.6, 1.47, 0.47, 0.46, 0.4],
		[2.8, 1.56, 0.25, 0.3, 0.22],
		[3.7, 1.62, 0.09, 0.14, 0.09],
		[3.86, 1.63, 0.03, 0.05, 0.03],
	]
	VmPlane.body(k, m, "cae_fus", st, paint_mat, c)
	# the livery: a stripe down each flank, a pinstripe above it
	for s: float in [-1.0, 1.0]:
		var a0 := -0.2 if s > 0.0 else PI + 0.02
		VmPlane.stripe(k, m, "cae_str" + ("L" if s < 0.0 else ""), st, -3.4, 3.7, a0, a0 + 0.18, paint_mat, sc, 0.005, 5)
		var a1 := 0.06 if s > 0.0 else PI - 0.1
		VmPlane.stripe(k, m, "cae_pin" + ("L" if s < 0.0 else ""), st, -3.0, 3.5, a1, a1 + 0.04, paint_mat, sc.lightened(0.15), 0.005, 3)
	# the cabin: a glass house, its pillars and a painted roof
	var cst := [[-1.75, 1.82, 0.4, 0.05, 0.1], [-1.2, 1.84, 0.58, 0.34, 0.1], [-0.4, 1.86, 0.62, 0.42, 0.1], [0.5, 1.86, 0.58, 0.4, 0.1],
		[1.3, 1.86, 0.45, 0.28, 0.1], [2.0, 1.86, 0.25, 0.1, 0.1]]
	VmPlane.body(k, m, "cae_cab", cst, "glass", null, 20, 60.0)
	for i in 3:
		VmPlane.band(k, m, "cae_pil%d" % i, cst, [-1.15, 0.15, 1.2][i], [0.08, 0.1, 0.12][i], 0.012, paint_mat, c, 20)
	VmPlane.body(k, m, "cae_roof", [[-1.2, 1.85, 0.32, 0.35, 0.05, 3.0, 2.0], [-0.4, 1.86, 0.46, 0.43, 0.05, 3.0, 2.0], [0.5, 1.86, 0.44, 0.41, 0.05, 3.0, 2.0],
		[1.3, 1.86, 0.34, 0.29, 0.05, 3.0, 2.0], [2.0, 1.86, 0.18, 0.11, 0.05, 3.0, 2.0]], paint_mat, c, 20)
	# door seams: the gull-wing doors' front and back edges, traced down the
	# flank as it curves in under the cabin rather than standing straight off it
	for s: float in [-1.0, 1.0]:
		for z: float in [-1.1, 0.9]:
			var flank := VmPlane._flank(st, z, z, 1.3, 1.8, s)
			var seam := []
			for i in 5:
				seam.append(flank.point(Vector2(0.0, i / 4.0), 0.004))
			VehicleFrames.path(k, m, seam, 0.006, "gunmetal_w", null, 4)
	# cowl inlets and exhaust stacks, the landing light
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.18, 0.1, 0.04), Vector3(s * 0.2, 1.42, -3.44), "plain_dark", null, Vector3.ZERO, false)
		VmPlane.rod(k, m, Vector3(s * 0.3, 0.92, -2.3), Vector3(s * 0.32, 0.86, -1.95), 0.04, "steel", null, 8)
	# the wing: low, tapered, dihedral, flaps and ailerons, upturned tips
	var ws := [[Vector3(0.55, 0.85, -1.0), 1.75, 0.26], [Vector3(2.7, 1.0, -0.88), 1.4, 0.2], [Vector3(5.3, 1.2, -0.72), 0.98, 0.12]]
	VmPlane.surf(k, m, "cae_wing", ws, paint_mat, c, [0.74, 0.74])
	VmPlane.surf(k, m, "cae_wtip", [[Vector3(5.28, 1.2, -0.71), 0.98, 0.12], [Vector3(5.48, 1.32, -0.6), 0.75, 0.06]], paint_mat, c, [])
	VmPlane.nav_lights(k, m, Vector3(5.5, 1.32, -0.42), 0.06)
	# tail: the swept fin and the stabiliser
	VmPlane.surf(k, m, "cae_fin", [[Vector3(0, 1.6, 2.0), 1.55, 0.14], [Vector3(0, 2.72, 3.05), 0.8, 0.07]], paint_mat, c, [0.66], false)
	VmPlane.surf(k, m, "cae_stab", [[Vector3(0.1, 1.62, 2.85), 1.0, 0.1], [Vector3(1.85, 1.66, 3.2), 0.6, 0.06]], paint_mat, c, [0.6])
	VmPlane.stripe(k, m, "cae_finstr", [[2.3, 2.25, 0.07, 0.05, 0.05], [3.4, 2.25, 0.05, 0.05, 0.05]], 2.3, 3.0, -PI, PI, paint_mat, sc, 0.0, 3)
	# fixed tricycle gear: a nose leg, spring-steel mains, wheels in spats
	var wr := 0.22
	VmPlane.rod(k, m, Vector3(0, 0.95, -2.45), Vector3(0, wr, -2.55), 0.045, "steel", Color(0.6, 0.6, 0.58), 8)
	for s: float in [-1.0, 1.0, 0.0]:
		var wp := Vector3(s * 1.32, wr, -0.05) if s != 0.0 else Vector3(0, wr, -2.6)
		if s != 0.0:
			VmPlane.rod(k, m, Vector3(s * 0.45, 0.85, -0.1), wp + Vector3(-s * 0.1, 0.05, 0), 0.05, "car_paint", c, 8, 0.04)
		VehicleWheels.pneumatic(k, m, wp, wr, 0.13, "steel", null, "aircraft", false)
		VmPlane.body(k, m, "cae_spat", [[-0.48, 0.0, 0.04, 0.05, 0.04], [-0.35, 0.0, 0.12, 0.17, 0.12], [-0.05, 0.0, 0.15, 0.2, 0.14], [0.25, 0.0, 0.13, 0.17, 0.1], [0.5, 0.02, 0.03, 0.05, 0.03]], paint_mat, c, 14, 50.0, wp + Vector3(0, 0.07, 0.02))
	# the propeller: three blades with painted tips, the spinner
	VmPlane.prop(k, m, "cae_prop", Vector3(0, 1.32, -3.55), 0.97, 3, 0.17, 0.17, Vector3.ZERO, false, Color(0.12, 0.12, 0.12), Color(0.75, 0.72, 0.6))
	# antennas on the roof and belly, the pitot under the left wing
	VmPlane.antenna(k, m, Vector3(0, 2.28, 0.6), 0.18, false, Color(0.25, 0.25, 0.25))
	VmPlane.antenna(k, m, Vector3(0, 0.84, 0.4), 0.14, true, Color(0.25, 0.25, 0.25))
	VehicleAircraft.pitot(k, m, Vector3(-3.6, 0.95, -0.6), Vector3(-3.6, 0.95, -1.1), 0.015, "steel", null)
	# the registration down both sides of the tail cone, in the stripe's
	# colour, picked by the seed from the letters the stencil can cut
	var letters := "ACEFHJLPSTU"
	var reg := "C-F"
	for i in 3:
		reg += letters[(absi(rng_seed) / int(pow(11.0, float(i))) + i * 5) % letters.length()]
	VmPlane.side_text(k, m, st, reg, 2.05, 1.5, 0.22, sc.darkened(0.25))
