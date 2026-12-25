class_name VmMora
extends RefCounted
## Mora: BAE FV510 Warrior: one of VmIndep's models (VmIndep.build picks it by key).
## Conventions and shared parts as in VmIndep.


## FV510 Warrior: a big slab-sided box on six road wheels a side under deep
## skirts, the long glacis with the driver front-left and the engine louvres
## front-right, the two-man turret in the middle with the long thin 30 mm
## RARDEN and its four-barrel smoke dischargers, the big rear door between
## two stowage bins.
static func build(k: VehicleModels, team: int, rng_seed := 0) -> void:
	var pc := VmIndep._paint(team)
	var cam: String = pc[0]
	var col: Variant = pc[1]
	var m := k.root
	# running gear: front sprocket, six road wheels, rear idler, three rollers
	var rw := []
	for i in 6:
		rw.append(-2.0 + i * 0.78)
	for s: float in [-1.0, 1.0]:
		VmIndep._running_gear(k, s, 1.2, 0.46, rw, 0.31, Vector3(-2.74, 0.66, 0.27), Vector3(2.62, 0.6, 0.26), [-1.6, -0.1, 1.4], 0.86, 0.08, cam, col)
	# the hull: belly between the tracks, the upper hull out over them with
	# the long glacis
	k._add(m, VmIndep._block("indep_mora_low", VmIndep._oct(-0.9, 0.9, -2.72, 2.95, 0.1), VmIndep._oct(-0.96, 0.96, -3.15, 3.15, 0.1), 0.42, 1.02, 0.04), cam, col, Vector3.ZERO)
	k._add(m, VmIndep._armour([VmIndep._ring(VmIndep._oct(-1.45, 1.45, -3.17, 3.17, 0.06), 1.0), VmIndep._ring(VmIndep._oct(-1.45, 1.45, -3.0, 3.17, 0.06), 1.12), VmIndep._ring(VmIndep._oct(-1.43, 1.43, -2.05, 3.15, 0.05), 1.93)], "indep_mora_up", 0.05), cam, col, Vector3.ZERO)
	# skirts: five bolted panels a side, the front one raked
	for s: float in [-1.0, 1.0]:
		for i in 5:
			VehicleEquipment.skirt(k, m, Vector3(s * 1.49, 0.8, -1.9 + i * 1.1), Vector3(0.05, 0.44, 1.08), s, cam, col)
			k._box(m, Vector3(0.02, 0.03, 1.0), Vector3(s * 1.52, 0.98, -1.9 + i * 1.1), "gunmetal_w", null, Vector3.ZERO, false)
		VehicleEquipment.skirt_bow(k, m, Vector3(s * 1.49, 0.86, -2.78), Vector3(0.05, 0.36, 0.6), s, cam, col, Vector3(-0.45, 0, 0))
		# the hull's side seam at the deck line, a stowage box aft
		k._box(m, Vector3(0.04, 0.05, 6.1), Vector3(s * 1.45, 1.5, 0.05), cam, col)
		VehicleEquipment.storage(k, m, Vector3(s * 1.52, 1.45, 2.2), Vector3(0.22, 0.38, 1.1), cam, col)
		# headlight clusters in guards on the glacis corners, tow hooks
		VmIndep._light(k, m, Vector3(s * 1.16, 1.22, -3.08), 0.26, 0.12)
		VehicleFittings.tow_shackle(k, m, Vector3(s * 0.62, 0.92, -3.18), -1.0, Vector3(0.12, 0.16, 0.18), 0.05)
	# glacis: the driver's hatch and vision blocks front-left, the engine
	# louvres front-right, lifting eyes
	var ga := Vector2(-3.0, 1.12)
	var gb := Vector2(-2.05, 1.93)
	VehicleFittings.panel_hatch(k, m, Vector3(-0.72, 1.95, -1.68), Vector3(0.62, 0.06, 0.66), cam, col)
	for i in 3:
		VehicleFittings.periscope(k, m, Vector3(-0.9 + i * 0.18, 1.94, -2.06), Vector3(0.15, 0.08, 0.06), Vector3(-0.4, 0, 0))
	VmIndep._glacis_grille(k, m, 0.62, 1.3, ga, gb, 0.3, 0.95, cam, col, 6)
	VehicleFittings.grille(k, m, Vector3(0.62, 1.96, -1.6), Vector2(1.0, 0.7), Vector3(-PI / 2, 0, 0), cam, col, 4)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.lifting_eye(k, m, Vector3(s * 1.2, 1.92, -1.95), 0.0, 0.045)
	# exhaust: the louvred outlet on the right flank, forward, and the soot
	# it streaks back along the side plate (which leans in 2 cm up its height)
	VehicleFittings.grille(k, m, Vector3(1.53, 1.62, -1.85), Vector2(0.6, 0.36), Vector3(0, PI / 2, 0), cam, col, 3)
	VehicleBody.soot(k, m, Vector3(1.4377, 1.62, -1.55), Vector3.BACK, Vector3(-0.0247, 1, 0), Vector3(1, 0.0247, 0), 1.1, 0.34)
	# roof: the troop compartment's long hatch, a vent, antennas at the back
	VehicleFittings.panel_hatch(k, m, Vector3(0, 1.96, 2.15), Vector3(1.5, 0.06, 1.2), cam, col)
	k._box(m, Vector3(0.04, 0.04, 1.1), Vector3(0, 2.0, 2.15), "gunmetal_w", null, Vector3.ZERO, false)
	k._cyl(m, 0.12, 0.14, 0.12, Vector3(-0.95, 1.99, 1.35), Vector3.ZERO, "gunmetal_w", null, 10)
	# the section's camouflage net rolled and strapped across the roof's back edge
	VehicleCloth.roll(k, m, Vector3(0, 2.05, 2.93), 0.12, 2.0, VmIndep.Z90, Color(0.33, 0.35, 0.24))
	# rear: the big door with its vision block, hinges and handle, a stowage
	# bin either side of it, tail lights, the tow pintle
	VehicleDoors.leaf(k, m, Vector3(1.0, 1.15, 0.08), Vector3(0.12, 1.4, 3.2), cam, col, Vector3.ZERO, 2)
	VehicleGlazing.rectangle(k, m, Vector2(0.18, 0.1), Vector3(0.12, 1.75, 3.25), Vector3.ZERO, false, null, 0.04)
	for hy: float in [1.05, 1.75]:
		VehicleDoors.hinge(k, m, Vector3(-0.4, hy, 3.24), Vector3.BACK, Vector3.UP, 0.028, cam, col)
	VehicleDoors.lever(k, m, Vector3(0.52, 1.35, 3.24), Vector3.BACK, Vector3.DOWN, 0.14, 0.14, 0.025)
	for s: float in [-1.0, 1.0]:
		# the bins' lids hinge on the hull side, their catches face aft
		var bx: float = s * 1.08 + (0.0 if s < 0.0 else 0.06)
		VehicleEquipment.storage(k, m, Vector3(bx, 1.36, 3.38), Vector3(0.62 if s < 0.0 else 0.5, 0.78, 0.42), cam, col, Vector3(0, PI, 0))
		VmIndep._light(k, m, Vector3(s * 1.1, 0.88, 3.24), 0.22, 0.1, 1.0, false, true)
	VehicleMounts.hitch(k, m, Vector3(0, 0.82, 3.22), Vector3(0.16, 0.14, 0.2))
	k._team_mark(m, team, Vector3(1.46, 1.3, 0.9), Vector3(0.03, 0.26, 0.7))
	k._team_mark(m, team, Vector3(-1.46, 1.3, 0.9), Vector3(0.03, 0.26, 0.7))
	# the turret: faceted, the RARDEN in its narrow mantlet, the chain gun
	# beside it, sights and hatches on the roof
	var t := k._pivot(m, Vector3(0, 1.93, -0.25))
	k.turret = t
	VehicleMounts.turret_ring(k, t, Vector3(0, 0.04, 0.1), 1.0, 1.02, 0.08, "gunmetal_w", null, 20)
	var tb := [-0.55, -1.22, 0.55, -1.22, 1.05, -0.72, 1.1, 0.95, 0.85, 1.18, -0.85, 1.18, -1.1, 0.95, -1.05, -0.72]
	var tt := [-0.42, -0.88, 0.42, -0.88, 0.86, -0.5, 0.93, 0.85, 0.72, 1.04, -0.72, 1.04, -0.93, 0.85, -0.86, -0.5]
	k._add(t, VmIndep._armour([VmIndep._ring(tb, 0.06), VmIndep._ring(tt, 0.74)], "indep_mora_tur", 0.06), cam, col, Vector3.ZERO)
	VehicleMarkings.side_number(k, t, VehicleMarkings.tactical_number(rng_seed, VmIndep.TAC), 0.38, Vector3(1.1, 0.06, 0.95), Vector3(1.05, 0.06, -0.72), Vector3(0.86, 0.74, -0.5), Vector3(0.93, 0.74, 0.85), Vector2(0.39, 0.43), VehicleMarkings.STENCIL_AAF)
	# one gun mask carries the RARDEN and, on its left, the coaxial chain
	# gun, whose barrel leaves the mask's face through an armoured port
	VehicleMounts.mantlet(k, t, Vector3(0.66, 0.42, 0.4), Vector3(-0.15, 0.37, -1.18), cam, col)
	VehicleWeapons.autocannon(k, t, Vector3(0, 0.4, -1.3), Vector3(0, 0.4, -4.11), Vector2(0.075, 0.5), Vector2(0.045, 0.045), Vector2(0.065, 0.22))
	k.mg_tip = k._tip(t, Vector3(0, 0.4, -4.14))
	VehicleWeapons.coax(k, t, Vector3(-0.3, 0.3, -1.45), 0.5, 0.02)
	VmIndep._coax_port(k, t, Vector3(-0.3, 0.3, -1.38), 0.02)
	# gunner's sight left, the commander's sight right, two hatches
	VehicleMounts.sight(k, t, Vector3(-0.45, 0.8, -0.42), Vector3(0.32, 0.2, 0.4), [Rect2(Vector2(0, 0.02), Vector2(0.24, 0.11))], cam, col)
	VehicleMounts.sight(k, t, Vector3(0.48, 0.92, -0.22), Vector3(0.26, 0.15, 0.28), [Rect2(Vector2(0, 0.01), Vector2(0.18, 0.09))], cam, col, Vector3(0.14, 0.16, 0.19))
	for s: float in [-1.0, 1.0]:
		# the round hatch lids, hinged at the back
		VehicleFittings.hatch(k, t, Vector3(s * 0.42, 0.77, 0.45), 0.3, cam, col, 1.0, 0.07)
		# four-barrel smoke dischargers on the front corners
		VmIndep._smoke(k, t, Vector3(s * 0.98, 0.52, -0.68), 4, s * -0.55, 0.5, 0.05)
		VmIndep._antenna(k, t, Vector3(s * 0.7, 0.74, 0.9), 1.9)
	# the bustle: a stowage basket with a rolled tarp and kit in it
	VehicleMounts.basket(k, t, Vector3(0, 0.3, 1.42), Vector3(1.6, 0.4, 0.55))
	VehicleCloth.roll(k, t, Vector3(0, 0.5, 1.45), 0.16, 1.3, VmIndep.Z90, Color(0.33, 0.35, 0.24))
	k._bag(t, Vector3(0.42, 0.3, 0.3), Vector3(0.55, 0.55, 1.5), "canvas", Color(0.38, 0.37, 0.27))
