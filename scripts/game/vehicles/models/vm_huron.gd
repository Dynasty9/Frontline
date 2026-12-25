class_name VmHuron
extends RefCounted
## CH-67 Huron: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## CH-67 Huron, the stealth Chinook: a long faceted box of a fuselage on four
## fixed wheels, fuel sponsons down its flanks, the forward rotor on a low
## pylon over the cockpit and the aft one on the tall rear pylon with an
## engine either side, the shaft tunnel along the roof between them, two
## three-blade rotors turning against each other, the loading ramp under the
## tail. No tail rotor.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, Color(0.24, 0.25, 0.26))
	var mat: String = pc[0]
	var col: Variant = pc[1]
	VehiclePhotoBody.add(k, "huron", col if col is Color else Color.WHITE, {"camo": mat} if col == null else {})
	VmHeli._aircrew(k, m, [Vector3(0.55, 2.6, -6.85), Vector3(-0.55, 2.6, -6.85)] as Array[Vector3])
	for s: float in [-1.0, 1.0]:
		# the gear: two wheels forward of the sponsons, two under their tails
		VmHeli._gear(k, m, Vector3(s * 1.3, 0.95, -4.45), Vector3(s * 1.42, 0.45, -4.62), 0.45, 0.3)
		VmHeli._tube(k, m, Vector3(s * 0.8, 0.75, -4.75), Vector3(s * 1.36, 0.6, -4.62), 0.06, "gunmetal_w", null, 8)
		VmHeli._gear(k, m, Vector3(s * 1.55, 0.85, 3.55), Vector3(s * 1.6, 0.45, 3.72), 0.45, 0.3)
		# steps, lights, the rescue hoist over the door
		VehicleFrames.step(k, m, Vector3(s * 1.32, 0.62, -5.15), Vector2(0.14, 0.32))
		VmPlane.nav_light(k, m, Vector3(s * 1.8, 1.5, -3.0), Vector3(0.05, 0.06, 0.06), s)
	k._box(m, Vector3(0.5, 0.18, 0.3), Vector3(1.3, 3.02, -5.15), "gunmetal_w", null, Vector3(0, 0, -0.5))
	VmHeli._tube(k, m, Vector3(1.55, 3.0, -5.15), Vector3(1.55, 2.6, -5.15), 0.015, "steel", null, 4)
	# cargo hooks, the FLIR ball, pitots
	for z: float in [-1.5, 0.0, 1.5]:
		k._box(m, Vector3(0.2, 0.12, 0.3), Vector3(0, 0.66, z), "gunmetal_w")
	VehicleEquipment.sensor(k, m, Vector3(0, 0.7, -7.32), Vector3.ONE * 0.4, "paint", Color(0.28, 0.29, 0.28), "ball", Vector3(0.07, 0.07, 0.22))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.45, 2.3, -7.75), Vector3(s * 0.45, 2.28, -8.25), 0.02, "steel", null)
	for s: float in [-1.0, 1.0]:
		k._team_mark(m, team, Vector3(s * 0.64, 4.0, 6.6), Vector3(0.02, 0.4, 0.8))
	# masts, antennas, beacons
	VehicleRotors.mast(k, m, Vector3(0, 4.05, -5.95), 0.2, 0.24, 0.45)
	VehicleRotors.mast(k, m, Vector3(0, 5.2, 6.0), 0.2, 0.24, 0.45)
	VehicleFittings.antenna(k, m, Vector3(0, 3.5, -1.0), 0, Vector3(0, 0.4, 0.2), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.22, 0.32), Vector3(0, 3.6, 1.6), "gunmetal_w")
	VehicleFittings.dome_light(k, m, Vector3(0, 3.53, 2.6), 0.07, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 0.66, 2.8), 0, Vector3(0, -0.3, 0.3), 0.012, "gunmetal_w", null, "whip")
	# the rotors: three-blade, contra-rotating, the aft one higher, each under
	# a six-sided hub cap
	VmHeli._rotor(k, m, Vector3(0, 4.32, -5.95), 3, 9.15, 0.81, true, 0.0, 0.028, 0.5, 1)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.24, 0), 0.4, 0.78, 0.22, 6, mat, col, false)
	var rr := VmHeli._rotor(k, m, Vector3(0, 5.48, 6.0), 3, 9.15, 0.81, false, PI / 3, 0.028, 0.5, 1)
	VehicleRotors.hub_cap(k, rr, Vector3(0, 0.24, 0), 0.4, 0.78, 0.22, 6, mat, col, false)
