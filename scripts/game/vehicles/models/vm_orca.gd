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
	var h := VmHeli.Hull.new([
		[-5.6, 1.25, 0.06, 0.06, 0.08],
		[-5.3, 1.27, 0.45, 0.4, 0.45],
		[-4.7, 1.32, 0.8, 0.7, 0.7],
		[-3.9, 1.4, 0.95, 0.85, 0.8],
		[0.2, 1.45, 0.98, 0.85, 0.82],
		[1.3, 1.65, 0.72, 0.66, 0.55],
		[2.6, 1.85, 0.36, 0.36, 0.3],
		[6.2, 1.92, 0.22, 0.24, 0.2],
	], 14, 2.3)
	# The windscreen, chin windows, cockpit door windows. A Kasatka's two
	# pilots sit side by side under the windscreen, and from above a player
	# sees their helmets through it: the hull's roof comes down under it and
	# it is clear (an opaque one read as a navy box, nobody flying); the
	# door and chin windows stay tinted. Wrecks keep the solid hull and the
	# old glass.
	var crew := not (k.wreck or k.burnt)
	# (the sunk hull's panel joints at the solid hull's, less the one under
	# the windscreen)
	if crew:
		VmHeli._hull(k, m, VmHeli._sunk(h, -5.05, -3.85, 0.3, true), "heli_or_pit_body", mat, col, 0.0, [0.2])
	else:
		VmHeli._hull(k, m, h, "heli_or_body", mat, col)
	if crew:
		var ws: Variant = VmHeli._pane(k, m, h, "heli_or_wind", -5.12, -3.85, 0.8, 6.2, null, 0.012, 0.05, 1.0)
		VmHeli._pilots(k, m, "heli_or_pit", ws, [[-4.95, 1.33, 0.18, 0.45, 0.3, 2.0, 2.0, 0.18], [-4.45, 1.36, 0.28, 0.62, 0.38, 2.0, 2.0, 0.36],
			[-3.88, 1.4, 0.3, 0.77, 0.4, 2.0, 2.0, 0.42]], -4.0)
	else:
		VmHeli._patch(k, m, h, "heli_or_wind", -5.12, -3.85, 0.8, 6.2, "glass", null, 0.012, 0.05, 1.0)
	VmHeli._wipers(k, m, h, -5.12, -3.85, 0.8, 6.2)
	VmHeli._patch(k, m, h, "heli_or_post", -5.12, -3.85, 3.45, 3.55, mat, col, 0.022, 0.02, 1.0)
	VmHeli._patch(k, m, h, "heli_or_chin", -5.05, -4.2, -2.5, -1.45, "glass", null, 0.012, 0.05)
	VmHeli._patch(k, m, h, "heli_or_side", -3.75, -2.75, -0.3, 2.2, "glass", null, 0.012, 0.05)
	# the sliding doors and a window behind them
	for z: float in [-3.8, -2.6, -0.65]:
		VmHeli._patch(k, m, h, "heli_or_seam%d" % int(-z * 100), z - 0.014, z + 0.014, -2.6, 2.4, "gunmetal_w", null, 0.008)
	# the transport flies with its doors slid back over the rear windows (a
	# crew shuts one about one side in four), the dark cabin and two troop
	# seats in each doorway; the armed one keeps them shut, its pylons
	# standing where an open door would ride
	for s: float in [1.0, -1.0]:
		var rng := VehicleCargo.kit(k, m, Vector3(s, 1.4, -2.0), 74)
		if not armed and not k.wreck and not k.burnt and not (rng != null and rng.randf() < 0.25):
			# (the Ka-60's cabin is lined in a grey that shows as a shaded room
			# through the door, not a black hole; its troop seats' backs reach
			# shoulder height, in a dark grey-green webbing: tall khaki seat
			# backs read as two panels stuck on the blue-grey airframe)
			VmHeli._cabin(k, m, h, "heli_or_cab", -2.58, -1.47, -2.55, 2.32, -1.7, Vector3(-0.6, -0.25, 0.8), 2, Color(0.25, 0.26, 0.23), s, Color(0.1, 0.11, 0.12))
			VmHeli._patch(k, m, h, "heli_or_door", -1.45, 0.5, -2.6, 2.33, mat, col, 0.03, 0.01, s)
			VmHeli._patch(k, m, h, "heli_or_dwino", -1.15, 0.15, 0.3, 1.85, "glass", null, 0.042, 0.03, s)
		else:
			VmHeli._patch(k, m, h, "heli_or_dwin", -2.3, -1.0, 0.3, 1.85, "glass", null, 0.012, 0.03, s)
			VmHeli._patch(k, m, h, "heli_or_rwin", -0.42, 0.15, 0.45, 1.7, "glass", null, 0.012, 0.03, s)
		VmHeli._door_rail(k, m, h, -2.65, 0.6, 2.35, 2.45, 0.014, 0.03, s)
	# the roof fairing with the engine intakes and exhausts
	k._add(m, VehicleModels.loft("heli_or_roof", [-0.62, -3.6, 0.62, -3.6, 0.85, -2.6, 0.85, 1.0, 0.5, 2.1, -0.5, 2.1, -0.85, 1.0, -0.85, -2.6],
		[-0.3, -3.0, 0.3, -3.0, 0.56, -2.2, 0.56, 0.7, 0.28, 1.6, -0.28, 1.6, -0.56, 0.7, -0.56, -2.2], 2.08, 2.86, 0.08), mat, col, Vector3.ZERO)
	VmHeli._skirt(k, m, h, "heli_or_rskirt", [-0.62, -3.6, 0.62, -3.6, 0.85, -2.6, 0.85, 1.0, 0.5, 2.1, -0.5, 2.1, -0.85, 1.0, -0.85, -2.6], 2.08, 0.28, mat, col)
	VmHeli._cowl_top(k, m, [-0.3, -3.0, 0.3, -3.0, 0.56, -2.2, 0.56, 0.7, 0.28, 1.6, -0.28, 1.6, -0.56, 0.7, -0.56, -2.2], 2.86, 0.08, [-2.1, -1.5, -0.45, 0.6], VmHeli._patchwork(k, 5, 1), mat, col)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_or_intk", [-0.17, 0.0, 0.17, 0.0, 0.17, 0.7, -0.17, 0.7], [-0.13, 0.08, 0.13, 0.08, 0.13, 0.7, -0.13, 0.7], 0.0, 0.32), mat, col, Vector3(s * 0.72, 2.4, -2.5))
		# the engine's intake: a dark mouth with a rolled lip in the housing's
		# raked face, where a black plate stood off it
		VehicleAircraft.intake_face(k, m, Vector3(s * 0.72, 2.56, -2.468), 0.115, Vector3(0, 0.24, -0.97), 0.04)
		VehicleAircraft.turbine_exhaust(k, m, Vector3(s * 0.5, 2.48, 1.2), Vector3(s * 0.85, 2.45, 1.6), 0.15, 0.13)
		VmPlane.nav_light(k, m, Vector3(s * 0.96, 1.3, -3.6), Vector3(0.05, 0.06, 0.06), s)
		k._team_mark(m, team, Vector3(s * 0.27, 1.9, 4.6), Vector3(0.02, 0.18, 0.7))
	VehicleRotors.mast(k, m, Vector3(0, 3.06, -1.0), 0.13, 0.17, 0.48, [Vector2(2.95, 0.3)])
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.28, 1.45, -5.2), Vector3(s * 0.28, 1.43, -5.75), 0.015, "steel", null)
	VehicleFittings.dome_light(k, m, Vector3(0, 2.88, 0.9), 0.06, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 2.15, 2.6), 0, Vector3(0, 0.3, 0.25), 0.012, "gunmetal_w", null, "whip")
	# the fenestron: shroud with its open duct, the fin, the tailplane
	VmHeli._ducted_fin(k, m, "heli_or_duct", [6.05, 1.45, 6.4, 1.15, 7.55, 1.15, 7.9, 1.5, 7.9, 2.3, 7.55, 2.65, 6.4, 2.65, 6.05, 2.35],
		Vector2(6.98, 1.9), 0.58, -0.17, 0.17, mat, col, 16)
	VmHeli._fan(k, m, Vector3(0, 1.9, 6.98), 11, 0.56, 0.11)
	for a: float in [0.6, 2.4, 4.2]:
		k._box(m, Vector3(0.03, 0.52, 0.07), Vector3(-0.09, 1.9 + sin(a) * 0.3, 6.98 + cos(a) * 0.3), "gunmetal_w", null, Vector3(-a + PI / 2, 0, 0), false)
	k._add(m, VehicleModels.extrude_x("heli_or_fin", [6.7, 2.6, 7.85, 2.6, 8.05, 3.6, 7.45, 3.62], -0.07, 0.07, 0.025), mat, col, Vector3.ZERO)
	# a Ka-60's paint: stars on the fin, the bort number under the cockpit,
	# the engines' soot streaking back along the boom
	var style := VmHeli._insignia_style(team)
	VmHeli._fin_paint(k, m, 0.07, 7.48, 3.1, VehicleAircraft.insignia(style, 0.26, (col as Color).darkened(0.45) if col is Color else Color(0.2, 0.2, 0.18), col if col is Color else VmHeli.CSAT_SAND))
	if team == 1:
		VmHeli._flank_paint(k, m, h, -3.3, 1.02, VmHeli._bort(VmHeli._number(k, "07", ["0123456789", "0123456789"], 16), 0.3), 0.0, 0)
	VmHeli._flank_soot(k, m, h, 1.7, 2.0, 2.2, 0.32, mat, col)
	VmHeli._weep(k, m, h, -3.2, 0.5, 1.98, 3, 0.9, mat, col)
	VmHeli._tailplane(k, m, Vector3(0, 1.98, 5.16), 0.58, 0.5, 1.25, 0.065, mat, col, 0.06)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("heli_or_endp", [5.15, 1.75, 5.72, 1.75, 5.85, 2.3, 5.42, 2.3], -0.02, 0.02), mat, col, Vector3(s * 1.25, 0, 0))
	# tricycle wheels: the nosewheel, mains in their fairings
	VmHeli._gear(k, m, Vector3(0, 0.7, -4.15), Vector3(0, 0.26, -4.3), 0.26, 0.16)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_or_spon%d" % int(s), VmHeli._mx([0.75, -0.3, 1.15, -0.1, 1.15, 1.0, 0.75, 1.2], s), VmHeli._mx([0.75, -0.1, 1.05, 0.0, 1.05, 0.85, 0.75, 1.0], s), 0.62, 1.08, 0.04), mat, col, Vector3.ZERO)
		VmHeli._gear(k, m, Vector3(s * 1.0, 0.7, 0.4), Vector3(s * 1.15, 0.3, 0.45), 0.3, 0.18)
		VehicleFrames.step(k, m, Vector3(s * 1.0, 0.55, -2.0), Vector2(0.14, 0.3))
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
