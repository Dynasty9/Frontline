class_name VmOrca
extends RefCounted
## PO-30 Orca: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## PO-30 Orca, the Ka-60 Kasatka: a sleek, rounded fuselage with a pointed
## nose under a big windscreen, sliding doors both sides, the twin engines
## under a smooth roof fairing, the slim boom running into a fenestron with
## a fin over it and the tailplane ahead of it, a four-blade rotor, tricycle
## wheels. armed: a minigun on the left pylon, a rocket pod on the right.
static func build(k: VehicleModels, team: int, armed: bool) -> void:
	var m := k.root
	var mat := "aircraft"
	var col: Variant = VmHeli.CSAT_SAND
	if team == 1 and armed:
		mat = "camo_tank_rebel"
		col = null
	elif team != 1:
		col = VmHeli.NATO_GREY
	VehiclePhotoBody.add(k, "orca", col if col is Color else Color.WHITE, {"camo": mat} if col == null else {})
	# (the body has the pipes in it: their mouths, for the heat over them)
	for s: float in [-1.0, 1.0]:
		k.exhaust_at(k.root, Vector3(s * 0.85, 2.45, 1.6), Vector3(s * 0.7, -0.1, 0.8))
	VmHeli._aircrew(k, m, [Vector3(0.4, 1.95, -3.75), Vector3(-0.4, 1.95, -3.75)] as Array[Vector3])
	for s: float in [-1.0, 1.0]:
		VmPlane.nav_light(k, m, Vector3(s * 0.96, 1.3, -3.6), Vector3(0.05, 0.06, 0.06), s)
		k._team_mark(m, team, Vector3(s * 0.27, 1.9, 4.6), Vector3(0.02, 0.18, 0.7))
	VehicleRotors.mast(k, m, Vector3(0, 3.06, -1.0), 0.13, 0.17, 0.48, [Vector2(2.95, 0.3)])
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.28, 1.45, -5.2), Vector3(s * 0.28, 1.43, -5.75), 0.015, "steel", null)
	VehicleFittings.dome_light(k, m, Vector3(0, 2.88, 0.9), 0.06, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 2.15, 2.6), 0, Vector3(0, 0.3, 0.25), 0.012, "gunmetal_w", null, "whip")
	# the fenestron in its duct, on its stays
	VmHeli._fan(k, m, Vector3(0, 1.88, 6.98), 11, 0.5, 0.11)
	for a: float in [0.6, 2.4, 4.2]:
		k._box(m, Vector3(0.03, 0.52, 0.07), Vector3(-0.09, 1.9 + sin(a) * 0.3, 6.98 + cos(a) * 0.3), "gunmetal_w", null, Vector3(-a + PI / 2, 0, 0), false)
	# tricycle wheels: the nosewheel, mains in their fairings
	VmHeli._gear(k, m, Vector3(0, 0.7, -4.15), Vector3(0, 0.26, -4.3), 0.26, 0.16)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_or_spon%d" % int(s), VmHeli._mx([0.75, -0.3, 1.15, -0.1, 1.15, 1.0, 0.75, 1.2], s), VmHeli._mx([0.75, -0.1, 1.05, 0.0, 1.05, 0.85, 0.75, 1.0], s), 0.62, 1.08, 0.04), mat, col, Vector3.ZERO)
		VmHeli._gear(k, m, Vector3(s * 1.0, 0.7, 0.4), Vector3(s * 1.15, 0.3, 0.45), 0.3, 0.18)
	if armed:
		# side pylons: a minigun on the left, a rocket pod on the right
		for s: float in [-1.0, 1.0]:
			k._add(m, VehicleModels.loft("heli_or_pyl%d" % int(s), VmHeli._mx([0.0, -0.45, 0.85, -0.3, 0.85, 0.2, 0.0, 0.35], s), VmHeli._mx([0.0, -0.4, 0.85, -0.27, 0.85, 0.17, 0.0, 0.3], s), 0.0, 0.1),
				mat, col, Vector3(s * 0.8, 1.08, 0.0))
			VehicleAircraft.hardpoint(k, m, Vector3(s * 1.5, 1.08, -0.05), 0.62, 0.16, null, 0.2 if s > 0.0 else 0.16, 0.08, "gunmetal_w", 0.04)
		VmHeli._rocket_pod(k, m, Vector3(1.5, 0.74, -0.15), 0.2, 1.6, "paint", Color(0.3, 0.32, 0.27), 19)
		k.turret = k._pivot(m, Vector3(-1.5, 0.82, -0.1))
		# the minigun pod: its body (the gun's drive and 1,500 rounds inside),
		# the nose fairing tapering round the barrels, which stand out of it;
		# the band where the nose comes off for loading, the ejection port
		# underneath that throws the cases and links clear, the tail cone
		var pod := Color(0.3, 0.32, 0.27)
		k._cyl(k.turret, 0.16, 0.16, 0.9, Vector3(0, 0, 0.25), Vector3(PI / 2, 0, 0), "paint", pod, 12)
		VmHeli._tube(k, k.turret, Vector3(0, 0, -0.2), Vector3(0, 0, -0.42), 0.16, "paint", pod, 12, 0.075)
		k._cyl(k.turret, 0.072, 0.072, 0.012, Vector3(0, 0, -0.426), Vector3(PI / 2, 0, 0), "metal_dark", null, 12, false)
		k._cyl(k.turret, 0.163, 0.163, 0.02, Vector3(0, 0, -0.16), Vector3(PI / 2, 0, 0), "metal_dark", null, 12, false)
		k._box(k.turret, Vector3(0.06, 0.012, 0.2), Vector3(0, -0.156, 0.08), "plain_dark", Color(0.04, 0.04, 0.04), Vector3.ZERO, false)
		k._add(k.turret, Res.sphere(0.16, 12), "paint", pod, Vector3(0, 0, 0.7), Vector3.ZERO, Vector3(1, 1, 0.8))
		k.mg_tip = k._tip(k.turret, VmHeli._minigun(k, k.turret, Vector3(0, 0, -0.2), 0.6))
	# the rotor: four blades with swept tips under a domed hub cap
	VmHeli._rotor(k, m, Vector3(0, 3.36, -1.0), 4, 6.75, 0.4, true, PI / 4, 0.018, 0.32, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.2, 0), 0.2, 0.36, 0.2, 10, mat, col)
