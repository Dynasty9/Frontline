class_name VmGhostHawk
extends RefCounted
## UH-80 Ghost Hawk: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## UH-80 Ghost Hawk, the stealth Black Hawk: faceted panels over a UH-60's
## lines - the angular nose and windscreens, a tumblehome cabin with its
## sliding doors, engines under a faceted top fairing, a hub cap on the
## four-blade rotor, the canted tail rotor high on the pylon over a
## stabilator, fixed main gear and a tailwheel, miniguns in the gunners'
## windows. stub: the ESSS stub wings with four rocket pods.
static func build(k: VehicleModels, team: int, stub: bool) -> void:
	var m := k.root
	var pc := VmHeli._air(team, VmHeli.NATO_BLACK)
	var mat: String = pc[0]
	var col: Variant = pc[1]
	VehiclePhotoBody.add(k, "ghosthawk", col)
	VmHeli._aircrew(k, m, [Vector3(0.45, 2.02, -4.62), Vector3(-0.45, 2.02, -4.62)])
	# mast, swashplate, the IR jammer behind, wire cutters, pitots
	VehicleRotors.mast(k, m, Vector3(0, 3.3, -2.0), 0.16, 0.2, 0.55, [Vector2(3.28, 0.34)])
	k._cyl(m, 0.13, 0.15, 0.3, Vector3(0, 3.24, 1.05), Vector3.ZERO, "gunmetal_w", null, 8)
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.42, 0.08), Vector3(0, 2.75, -4.62), Vector3(0.5, 0, 0))
	VehicleAircraft.wire_cutter(k, m, Vector3(0.04, 0.3, 0.08), Vector3(0, 0.9, -6.2), Vector3(-0.6, 0, 0))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.32, 1.72, -6.2), Vector3(s * 0.32, 1.7, -6.95), 0.018, "steel", null)
		# steps, the navigation lights
		VehicleFrames.step(k, m, Vector3(s * 1.2, 0.7, -4.6), Vector2(0.12, 0.3))
		VmPlane.nav_light(k, m, Vector3(s * 1.12, 2.3, -4.2), Vector3(0.05, 0.05, 0.06), s)
	# the Army serial on the pylon, low-visibility grey on the black
	var ink: Color = (col as Color).lightened(0.22) if col is Color else Color(0.36, 0.34, 0.28)
	VmHeli._fin_paint(k, m, 0.14, 7.2, 3.1, [[VehicleAircraft.lettering(VmHeli._number(k, "20316", ["12", "0123456789", "0123456789", "0123456789", "0123456789"], 12), 0.2, "tail"), ink]])
	# the canted tail rotor high on the pylon's right
	var cant := k._pivot(m, Vector3(0.36, 3.48, 7.95))
	cant.rotation.z = 0.35
	VmHeli._tail_rotor(k, cant, Vector3.ZERO, 4, 1.68, 0.25, 1.0, 0.3)
	k._cyl(k.tail_rotor, 0.16, 0.24, 0.12, Vector3(0.14, 0, 0), Vector3(0, 0, -PI / 2), mat, col, 8)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.4, 2.06, 4.6), Vector3(0.02, 0.24, 0.8))
	VehicleFittings.antenna(k, m, Vector3(0, 2.4, 3.6), 0, Vector3(0, 0.32, 0.3), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.2, 0.3), Vector3(0, 2.48, 5.6), "gunmetal_w", null, Vector3(0, 0, 0))
	VehicleFittings.dome_light(k, m, Vector3(0, 4.45, 7.65), 0.06, VmHeli._beacon(k))
	# the tailwheel on its leg and drag brace
	VehicleAircraft.tailwheel(k, m, Vector3(0, 1.88, 6.05), Vector3(0, 0.24, 6.48), Vector2(0.24, 0.16), 0.06, Vector3(0, 1.84, 5.55), 0.04)
	k._wheel(m, Vector3(0, 0.24, 6.48), 0.24, 0.16)
	# main gear: drag beams and shock struts under faceted fairings, faceted
	# hub covers
	for s: float in [-1.0, 1.0]:
		var wp := k._wheel(m, Vector3(s * 1.48, 0.38, -3.95), 0.38, 0.26)
		VehicleAircraft.trailing_gear(k, m, Vector3(s * 0.78, 0.68, -4.35), Vector3(s * 1.08, 1.3, -3.8), Vector3(s * 1.48, 0.38, -3.95), Vector2(0.38, 0.26), 0.07, 0.08, "gunmetal_w", null, Vector3(0.22, 0.62, 0.3), mat, col, wp, 0.3, 8, Vector2(0.61, 0.977))
	# door guns: miniguns on swing-out mounts in the gunners' windows. The
	# mount's arm is hinged on the window's forward frame and swung out, its
	# pintle socket at the end under the gun, a strut down to the skin taking
	# the recoil; each gun feeds from inboard (the feeder turned to the
	# cabin's side), its chute running back in through the window to the
	# ammunition box on the floor
	for s: float in [-1.0, 1.0]:
		var gp := Vector3(s * 1.34, 1.62, -3.05)
		var hinge := Vector3(s * 1.1, 1.36, -3.42)
		var socket := gp + Vector3(0, -0.215, 0)
		k._cyl(m, 0.026, 0.026, 0.16, hinge, Vector3.ZERO, "gunmetal_w", null, 8)
		VmHeli._tube(k, m, hinge, socket + Vector3(0, -0.05, 0), 0.024, "gunmetal_w", null, 8)
		VmHeli._tube(k, m, socket + Vector3(0, -0.07, 0), Vector3(s * 1.17, 1.08, -3.0), 0.016, "gunmetal_w", null, 6)
		k._cyl(m, 0.03, 0.028, 0.12, socket + Vector3(0, -0.04, 0), Vector3.ZERO, "gunmetal_w", null, 10)
		k._cyl(m, 0.034, 0.034, 0.016, socket + Vector3(0, 0.028, 0), Vector3.ZERO, "metal_dark", null, 10, false)
		var chute: Array[Vector3] = [Vector3(-s * 0.1, -0.07, 0.1), Vector3(-s * 0.17, -0.14, 0.06), Vector3(-s * 0.27, -0.2, 0.0)]
		var tip := VmHeli._minigun(k, m, gp, 0.7, true, -s, chute)
		if s > 0.0:
			k.mg_tip = k._tip(m, tip)
	if stub:
		# the External Stores Support System: anhedral stub wings over the
		# cabin's rear, braced to the floor, two pylons and two pods a side;
		# each wing a thick aerofoil drooping 6 degrees, its tip rounded off
		VehicleAirfoils.surface(k, m, [[Vector3(0.93, 2.275, -0.54), 0.88, 0.18], [Vector3(3.07, 2.06, -0.54), 0.88, 0.18], [Vector3(3.11, 2.056, -0.48), 0.76, 0.11]], mat, col)
		for s: float in [-1.0, 1.0]:
			k._box(m, Vector3(0.3, 0.24, 1.0), Vector3(s * 1.05, 2.3, -0.1), mat, col)
			VmHeli._tube(k, m, Vector3(s * 2.3, 2.08, -0.1), Vector3(s * 1.1, 0.95, -0.1), 0.045, "gunmetal_w", null, 6)
			for j in 2:
				var px: float = s * (1.7 + j * 0.95)
				var py: float = 2.16 - (absf(px) - 2.0) * 0.1
				VehicleAircraft.hardpoint(k, m, Vector3(px, py - 0.06, -0.1), 0.62, 0.24, null, 0.2, 0.1, "gunmetal_w", 0.04)
				VmHeli._rocket_pod(k, m, Vector3(px, py - 0.5, -0.2), 0.2, 1.7, "paint", Color(0.3, 0.32, 0.27), 7 if j == 0 else 19)
	# the rotor: four blades with swept tips under a faceted hub cap
	VmHeli._rotor(k, m, Vector3(0, 3.62, -2.0), 4, 8.18, 0.53, true, PI / 4, 0.02, 0.42, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.22, 0), 0.5, 0.84, 0.2, 8, mat, col, false, Vector3(0.2, 0.5, 0.1))
