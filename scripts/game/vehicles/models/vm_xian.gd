class_name VmXian
extends RefCounted
## Y-32 Xi'an: one of VmPlane's models (VmPlane.build picks it by key).
## Conventions and shared parts as in VmPlane.


## A ducted lift fan set in a wing: the duct's lip ring on the upper surface,
## a k.rotors fan (spinning about y, with "Blades" and a hidden "Blur" disc)
## over a dark well, louvres on the underside.
static func lift_fan(k: VehicleModels, p: Node3D, _key: String, pos: Vector3, r: float, depth: float, col: Color) -> void:
	k._add(p, Res.torus(r * 0.98, r * 1.12), "aircraft", col.darkened(0.2), pos + Vector3(0, 0.01, 0), Vector3.ZERO, Vector3(1, 0.5, 1))
	k._cyl(p, r, r, depth, pos + Vector3(0, -depth * 0.5, 0), Vector3.ZERO, "plain_dark", null, 24, false)
	k._cyl(p, r * 0.98, r * 0.98, 0.02, pos + Vector3(0, -depth - 0.005, 0), Vector3.ZERO, "plain_dark", null, 24, false)
	for i in 6:
		k._box(p, Vector3(r * 1.9 * sqrt(1.0 - pow((i - 2.5) / 3.0, 2.0)), 0.03, 0.1), pos + Vector3(0, -depth - 0.03, (i - 2.5) * r * 0.32), "gunmetal_w", col.darkened(0.3), Vector3(0.5, 0, 0), false)
	var rt := k._pivot(p, pos + Vector3(0, -0.06, 0))
	k._add(rt, Res.sphere(r * 0.22, 12), "gunmetal_w", null, Vector3.ZERO, Vector3.ZERO, Vector3(1, 0.5, 1))
	var bl := k._pivot(rt, Vector3.ZERO)
	bl.name = "Blades"
	for i in 12:
		var a := TAU * float(i) / 12.0
		k._box(bl, Vector3(0.012, 0.05, r * 0.76), Vector3(sin(a) * r * 0.58, -0.02, cos(a) * r * 0.58), "gunmetal_w", null, Vector3(0, a, 0.6), false)
	if not k.burnt:
		VehiclePropellers.blur_disc(rt, Vector2(r, r) * 2.0, VehiclePropellers.disc_material(12, 0.22), PlaneMesh.FACE_Y, Vector3(0, 0.02, 0))
	k.rotors.append(rt)


## Y-32 Xi'an: CSAT's VTOL gunship, a Quinjet-like airframe. A stepped
## Mi-24-style cockpit (the gunner low in front, the pilot above and behind,
## each under his own framed bubble), a chin turret with a twin 23 mm, a deep
## troop cabin with side doors and a rear ramp, wings with big ducted lift
## fans, stub wings with rocket pods and missile racks below them, two
## turbofans with vectoring nozzles high on the back between twin canted
## tails. CSAT.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var c := VmPlane.CSAT
	var c2 := VmPlane.CSAT.darkened(0.16)
	# CSAT's hex camouflage, as the Y-32 wears it
	var camo_mat := "camo_tank_rebel"
	var st := [
		[-9.0, 1.55, 0.0, 0.0, 0.0],
		[-8.75, 1.56, 0.2, 0.2, 0.18],
		[-8.1, 1.6, 0.46, 0.44, 0.4, 2.1, 2.2],
		[-7.1, 1.66, 0.68, 0.62, 0.58, 2.3, 2.4],
		[-5.9, 1.78, 0.86, 0.82, 0.74, 2.5, 2.6],
		[-4.6, 1.92, 1.05, 1.05, 0.9, 2.6, 2.8],
		[-3.0, 2.0, 1.25, 1.22, 1.18, 2.8, 3.0],
		[1.0, 2.0, 1.3, 1.25, 1.22, 2.8, 3.0],
		[4.0, 2.15, 1.18, 1.12, 1.0, 2.7, 2.8],
		[6.5, 2.5, 0.88, 0.88, 0.6, 2.5, 2.5],
		[8.4, 2.85, 0.45, 0.5, 0.3],
		[9.0, 2.9, 0.14, 0.2, 0.1],
	]
	VmPlane.body(k, m, "xi_fus", st, camo_mat, c, 22)
	VmPlane.stripe(k, m, "xi_nose", st, -9.0, -7.9, -PI, PI, "aircraft", c2, 0.004, 20)
	VmPlane.joints(k, m, "xi", st, [-3.3, 1.2, 3.6, 6.2], camo_mat, c)
	# the stepped cockpit: the gunner's bubble low in front, the pilot's above
	var g := [[-7.75, 2.0, 0.3, 0.05, 0.05, 2.6], [-7.3, 2.02, 0.48, 0.32, 0.05, 2.6], [-6.6, 2.06, 0.55, 0.48, 0.05, 2.6], [-6.0, 2.1, 0.52, 0.42, 0.05, 2.6], [-5.6, 2.12, 0.35, 0.2, 0.05, 2.6]]
	var p := [[-5.6, 2.62, 0.35, 0.05, 0.05, 2.6], [-5.1, 2.64, 0.55, 0.36, 0.05, 2.6], [-4.4, 2.68, 0.6, 0.52, 0.05, 2.6], [-3.7, 2.72, 0.56, 0.45, 0.05, 2.6], [-3.2, 2.74, 0.36, 0.22, 0.05, 2.6]]
	# A Hind's two crew sit high in their bubbles, helmet and shoulders above
	# the fuselage's shoulder line, and from above a player looks down through
	# the glass at them: the bubbles stand half a metre clear of the skin, as
	# the real ones do (sunk to a hand's breadth they read as two dark
	# blisters, nobody aboard), and are clear over the gunner and the pilot.
	# Wrecks keep the low opaque bubbles.
	var crew := not (k.wreck or k.burnt)
	var ck := "_c" if crew else ""
	if crew:
		g = [[-7.75, 2.0, 0.3, 0.12, 0.05, 2.6], [-7.3, 2.02, 0.48, 0.5, 0.05, 2.6], [-6.6, 2.06, 0.55, 0.82, 0.05, 2.6], [-6.0, 2.1, 0.52, 0.78, 0.05, 2.6], [-5.6, 2.12, 0.35, 0.6, 0.05, 2.6]]
		p = [[-5.6, 2.62, 0.35, 0.3, 0.05, 2.6], [-5.1, 2.64, 0.55, 0.72, 0.05, 2.6], [-4.4, 2.68, 0.6, 0.82, 0.05, 2.6], [-3.7, 2.72, 0.56, 0.7, 0.05, 2.6], [-3.2, 2.74, 0.36, 0.5, 0.05, 2.6]]
	for cp: Variant in [[g, "g", -7.25, -6.0, -6.6], [p, "p", -5.05, -3.75, -4.4]]:
		var cs: Array = cp[0]
		var glass: Variant = VmPlane.body(k, m, "xi_can" + String(cp[1]) + ck, cs, "glass", null, 18, 30.0)
		VmPlane.band(k, m, "xi_bow0" + String(cp[1]) + ck, cs, float(cp[2]), 0.08, 0.02, camo_mat, c2, 18)
		VmPlane.band(k, m, "xi_bow1" + String(cp[1]) + ck, cs, float(cp[3]), 0.08, 0.02, camo_mat, c2, 18)
		VmPlane.stripe(k, m, "xi_rail" + String(cp[1]) + ck, cs, float(cs[0][0]), float(cs[cs.size() - 1][0]), PI / 2 - 0.04, PI / 2 + 0.04, camo_mat, c2, 0.02, 3)
		# (each in an armoured seat, as a Hind's crew sit, no ejection seat;
		# the gunner's sight and the pilot's collimator on their coamings;
		# CSAT's grey helmets, as the Kajman's)
		VmPlane.cockpit(k, m, "xi_pit" + String(cp[1]), cs, glass, [float(cp[4])], Color(0.33, 0.37, 0.41), 0.45, Color(0.52, 0.53, 0.5), Color(0.4, 0.42, 0.33), true, false)
	# the chin turret: a twin 23 mm that traverses
	k.turret = k._pivot(m, Vector3(0, 1.05, -7.2))
	VehicleAircraft.chin_turret(k, k.turret, Vector3(0, -0.05, 0), Vector2(0.36, 0.36), 0.54, Vector3(0, -0.15, -0.3), Vector3(0.36, 0.3, 0.5), camo_mat, c2, 0.0, Vector3.ZERO, true, 14)
	for x: float in [-0.09, 0.09]:
		VmPlane.rod(k, k.turret, Vector3(x, -0.15, -0.5), Vector3(x, -0.15, -1.75), 0.04, "gunmetal_w", null, 8, -1.0, false)
		k._cyl(k.turret, 0.055, 0.055, 0.14, Vector3(x, -0.15, -1.7), Vector3(PI / 2, 0, 0), "gunmetal_w", null, 8, false)
	k.mg_tip = k._tip(k.turret, Vector3(0, -0.15, -1.8))
	# troop doors on both sides, hinged at their front edges, a window in each
	# and another aft of it, all fitted to the curved flanks; the rear ramp
	var square := PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)])
	for s: float in [-1.0, 1.0]:
		VehicleDoors.closed(k, m, VmPlane._flank(st, -2.2, -0.2, 1.1, 2.8, s), square, [Vector2(0.08, 0.2), Vector2(0.08, 0.8)], Vector2(0.85, 0.55), camo_mat, c, "light", 2)
		VehicleGlazing.polygon(k, m, VmPlane._flank(st, -1.45, -0.95, 2.32, 2.68, s), square, false, null, 0.012, 1, 0.012)
		VehicleGlazing.polygon(k, m, VmPlane._flank(st, 1.55, 2.05, 2.32, 2.68, s), square, false, null, 0.012, 1)
	for a: Variant in [-PI / 2 - 0.75, -PI / 2 + 0.75]:
		VmPlane.stripe(k, m, "xi_ramp%.2f" % a, st, 4.2, 7.6, a - 0.02, a + 0.02, "gunmetal_w", null, 0.01, 3)
	VmPlane.stripe(k, m, "xi_rampx", st, 4.18, 4.26, -PI / 2 - 0.75, -PI / 2 + 0.75, "gunmetal_w", null, 0.01, 10)
	# the wings, a lift fan in each, ailerons outboard
	var ws := [[Vector3(1.2, 2.95, -1.6), 5.0, 0.55], [Vector3(5.6, 3.0, -0.2), 3.4, 0.42], [Vector3(8.0, 3.05, 0.5), 2.6, 0.26]]
	VmPlane.surf(k, m, "xi_wing", ws, camo_mat, c, [0.0, 0.74])
	# the wing's joints from above: the front spar ahead of the fan, the
	# crank, the aileron's split (none across the fan's ring)
	VmPlane.wing_lines(k, m, ws, [2.6, 5.6, 7.0], [0.12], 1.3, 7.9, 0.97, c.darkened(0.42), 0.024)
	for s: float in [-1.0, 1.0]:
		var w := VmPlane.surf_at(ws, 4.0)
		var le: Vector3 = w[0]
		var fz := le.z + float(w[1]) * 0.45
		lift_fan(k, m, "xi_fan" + ("L" if s < 0.0 else ""), Vector3(s * 4.0, le.y + float(w[2]) * 0.47, fz), 1.2, float(w[2]) * 0.9, c)
		# wingtip pod with the lights
		VmPlane.body(k, m, "xi_tip" + ("L" if s < 0.0 else ""), [[0.2, 3.05, 0.0, 0.0, 0.0, 2, 2, s * 8.05], [0.6, 3.05, 0.14, 0.14, 0.14, 2, 2, s * 8.05], [2.9, 3.05, 0.14, 0.14, 0.14, 2, 2, s * 8.05], [3.4, 3.05, 0.04, 0.04, 0.04, 2, 2, s * 8.05]], camo_mat, c2, 10)
	VmPlane.nav_lights(k, m, Vector3(8.06, 3.05, 0.25), 0.07)
	# stub wings below, with their stores
	var sw := [[Vector3(1.2, 1.55, -1.9), 2.0, 0.22], [Vector3(3.4, 1.5, -1.6), 1.5, 0.15]]
	VmPlane.surf(k, m, "xi_stub", sw, camo_mat, c, [])
	for sd: float in [-1.0, 1.0]:
		for x: float in [2.1, 3.05]:
			var w := VmPlane.surf_at(sw, x)
			var le: Vector3 = w[0]
			var at := Vector3(sd * x, le.y - float(w[2]) * 0.3, le.z + float(w[1]) * 0.45)
			if x < 2.5:
				VmPlane.rocket_pod(k, m, VmPlane.pylon(k, m, at, 1.0, 0.16, c, 0.26), 2.4, 0.26, Color(0.4, 0.4, 0.36))
			else:
				# four missile tubes packed two by two under the rack plate,
				# held up to it by two strap cradles
				var rc := VmPlane.pylon(k, m, at, 0.9, 0.12, c, 0.0)
				k._box(m, Vector3(0.42, 0.08, 1.4), rc + Vector3(0, -0.03, 0.1), "gunmetal_w")
				for o: Vector2 in [Vector2(-0.09, -0.16), Vector2(0.09, -0.16), Vector2(-0.09, -0.34), Vector2(0.09, -0.34)]:
					VehicleWeapons.launch_tube(k, m, rc + Vector3(o.x, o.y, 0.05), 0.09, 1.7, "paint", Color(0.36, 0.38, 0.3))
				for z: float in [-0.4, 0.5]:
					for side: float in [-0.19, 0.19]:
						k._box(m, Vector3(0.02, 0.37, 0.05), rc + Vector3(side, -0.255, z), "gunmetal_w", null, Vector3.ZERO, false)
					k._box(m, Vector3(0.4, 0.02, 0.05), rc + Vector3(0, -0.44, z), "gunmetal_w", null, Vector3.ZERO, false)
	# twin turbofans high on the back, vectoring nozzles, a fairing between them
	VmPlane.body(k, m, "xi_dorsal", [[0.6, 3.25, 0.0, 0.0, 0.0], [1.4, 3.3, 0.55, 0.3, 0.1], [5.5, 3.3, 0.6, 0.28, 0.1], [7.2, 3.15, 0.2, 0.1, 0.1]], camo_mat, c, 16)
	for s: float in [-1.0, 1.0]:
		var nx: float = s * 0.95
		var nst := [[1.2, 3.72, 0.55, 0.55, 0.55, 2.2, 2.2, nx, 0.3], [1.6, 3.72, 0.62, 0.62, 0.6, 2.2, 2.2, nx], [4.0, 3.72, 0.62, 0.62, 0.6, 2.3, 2.3, nx],
			[6.2, 3.7, 0.5, 0.48, 0.48, 2.6, 2.6, nx], [6.7, 3.68, 0.45, 0.42, 0.42, 3.0, 3.0, nx]]
		VmPlane.body(k, m, "xi_nac" + ("L" if s < 0.0 else ""), nst, camo_mat, c2, 20)
		# the fan face in the mouth, square to its lip (raked 0.3 aft per metre
		# up, so it looks a little upward), the spinner standing out ahead
		VehicleAircraft.intake_face(k, m, Vector3(nx, 3.72, 1.2), 0.45, Vector3(0, 0.3, -1.0), 0.16, 0.1, 16)
		var zst := [[6.65, 3.68, 0.44, 0.4, 0.4, 3.2, 3.2, nx], [7.2, 3.6, 0.42, 0.34, 0.34, 3.2, 3.2, nx], [7.55, 3.52, 0.4, 0.28, 0.28, 3.2, 3.2, nx]]
		VmPlane.body(k, m, "xi_noz" + ("L" if s < 0.0 else ""), zst, "gunmetal_w", c.darkened(0.45), 16, 30.0)
		VmPlane.mouth(k, m, "xi_pipe" + ("L" if s < 0.0 else ""), zst[2], 0.8, 1.0)
	VmPlane.glow(k, m, [Vector3(-0.95, 3.52, 7.85), Vector3(0.95, 3.52, 7.85)], 1.1)
	# twin tails canted outboard of the engines, rudders
	VmPlane.surf(k, m, "xi_fin", [[Vector3(1.5, 3.5, 4.6), 3.4, 0.24], [Vector3(2.29, 5.66, 6.9), 1.6, 0.12]], camo_mat, c2, [0.7])
	# probes, antennas, the sensor under the nose
	VehicleAircraft.pitot(k, m, Vector3(0.5, 1.7, -8.4), Vector3(0.5, 1.7, -9.3), 0.03, "gunmetal_w", null)
	VmPlane.antenna(k, m, Vector3(0, 3.25, -2.0), 0.3)
	VmPlane.antenna(k, m, Vector3(0, 0.8, 0.5), 0.26, true)
	k._add(m, Res.sphere(0.2, 12), "glass", null, Vector3(0, 1.62, -8.6), Vector3.ZERO, Vector3(1, 0.8, 1))
	k.gun_tip = k.mg_tip
	VmPlane.wing_marks(k, m, team, ws, 6.7, 0.8)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 1.28, 2.2, 2.9), Vector3(0.02, 0.6, 0.6))
	# red stars on the flanks aft, the wings' roots and the tails, the bort
	# number red edged white on the nose under the gunner
	VmPlane.side_insignia(k, m, st, 4.7, 2.25, 0.45, VehicleAircraft.INSIGNIA_STAR)
	VmPlane.wing_insignia(k, m, ws, 2.25, 0.22, 0.4, VehicleAircraft.INSIGNIA_STAR)
	VmPlane.fin_paint(k, m, [[Vector3(1.5, 3.5, 4.6), 3.4, 0.24], [Vector3(2.29, 5.66, 6.9), 1.6, 0.12]], VehicleAircraft.insignia(VehicleAircraft.INSIGNIA_STAR, 0.4), 6.62, 4.6, true)
	VmPlane.side_text(k, m, st, VmPlane.number(k, "35", 2, 1, 7), -6.9, 1.62, 0.42, VehicleAircraft.STAR_RED, 0.03, VehicleAircraft.STAR_WHITE)
