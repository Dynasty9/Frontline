class_name VmHellcat
extends RefCounted
## WY-55 Hellcat: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## WY-55 Hellcat, the AW159 Wildcat (on skids): the compact Lynx cabin with
## the Wildcat's angular nose and its sensor turret on top, sliding doors,
## twin engines under the roof fairing exhausting out the sides, the slim
## boom up to the swept pylon with the four-blade tail rotor on the left and
## the tailplane on the right, four BERP blades, weapon pylons either side
## with a minigun and a rocket pod.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var mat := "camo_tank"
	var col: Variant = VmHeli.AAF_GREEN
	if team == 1:
		mat = "camo_tank_rebel"
		col = null
	VehiclePhotoBody.add(k, "hellcat", col if col is Color else Color.WHITE, {"camo": mat} if col == null else {})
	# (the body has the pipes in it: their mouths, for the heat over them)
	for s: float in [-1.0, 1.0]:
		k.exhaust_at(k.root, Vector3(s * 0.98, 2.62, 1.1), Vector3(s * 0.7, 0, 0.7))
	VmHeli._aircrew(k, m, [Vector3(0.4, 2.05, -3.75), Vector3(-0.4, 2.05, -3.75)] as Array[Vector3])
	VehicleRotors.mast(k, m, Vector3(0, 3.12, -0.7), 0.14, 0.18, 0.45, [Vector2(3.02, 0.3)])
	# the sensor turret standing on its neck on the nose, pitots, wire cutters
	VehicleEquipment.sensor(k, m, Vector3(0, 2.28, -4.85), Vector3.ONE * 0.21 * 2.0, "paint", Color(0.3, 0.31, 0.3), "ball", Vector3(0.12, 0.15, -0.3))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.35, 1.6, -5.1), Vector3(s * 0.35, 1.58, -5.65), 0.015, "steel", null)
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.34, 0.08), Vector3(0, 2.62, -3.7), Vector3(0.5, 0, 0))
	# the tail rotor on the pylon's left
	VmHeli._tail_rotor(k, m, Vector3(-0.18, 2.9, 6.65), 4, 1.1, 0.18, -1.0, 0.2)
	VehicleFittings.dome_light(k, m, Vector3(0, 3.88, 6.8), 0.05, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 2.36, 3.0), 0, Vector3(0, 0.3, 0.25), 0.012, "gunmetal_w", null, "whip")
	# skids and their steps
	VmHeli._skids(k, m, 1.15, -3.3, 0.95, [-2.55, 0.25], 0.7, 0.8, 0.05, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleFrames.step(k, m, Vector3(s * 1.15, 0.18, -3.0), Vector2(0.16, 0.34), Vector3.ZERO, "steel")
		VmPlane.nav_light(k, m, Vector3(s * 1.0, 1.2, -4.0), Vector3(0.05, 0.06, 0.06), s)
		k._team_mark(m, team, Vector3(s * 0.29, 2.14, 4.4), Vector3(0.02, 0.18, 0.7))
	# weapon pylons: a minigun inboard, a rocket pod out
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.loft("heli_hc_pyl%d" % int(s), VmHeli._mx([0.0, -0.45, 1.0, -0.3, 1.0, 0.15, 0.0, 0.3], s), VmHeli._mx([0.0, -0.4, 1.0, -0.27, 1.0, 0.12, 0.0, 0.25], s), 0.0, 0.1),
			mat, col, Vector3(s * 0.85, 1.05, -1.25))
		VehicleAircraft.hardpoint(k, m, Vector3(s * 1.3, 1.05, -1.3), 0.5, 0.16, null, 0.09, 0.08, "gunmetal_w", 0.04)
		# The outer pylon runs past the wing's trailing edge, so it hangs flush
		# under the skin rather than standing on a fairing.
		VehicleAircraft.hardpoint(k, m, Vector3(s * 1.78, 1.05, -1.25), 0.7, 0.16, null, 0.17, 0.08, "gunmetal_w", 0.0)
		VmHeli._rocket_pod(k, m, Vector3(s * 1.78, 0.72, -1.3), 0.17, 1.6, "paint", Color(0.3, 0.32, 0.27), 7)
		# the minigun feeds from inboard, its chute rising from the feeder
		# into the stub wing, where its ammunition rides
		var feed: Array[Vector3] = [Vector3(-s * 0.1, 0.05, 0.1), Vector3(-s * 0.15, 0.13, 0.2), Vector3(-s * 0.2, 0.26, 0.3)]
		if s > 0.0:
			k.turret = k._pivot(m, Vector3(1.3, 0.8, -1.4))
			k.mg_tip = k._tip(k.turret, VmHeli._minigun(k, k.turret, Vector3.ZERO, 0.72, false, -s, feed))
		else:
			VmHeli._minigun(k, m, Vector3(-1.3, 0.8, -1.4), 0.72, false, -s, feed)
	# the rotor: four BERP blades on the compact hub, under its domed cap
	VmHeli._rotor(k, m, Vector3(0, 3.4, -0.7), 4, 6.4, 0.39, true, PI / 4, 0.018, 0.32, 2)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.18, 0), 0.22, 0.32, 0.14, 10)
