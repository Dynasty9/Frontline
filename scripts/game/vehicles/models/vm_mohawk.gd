class_name VmMohawk
extends RefCounted
## CH-49 Mohawk: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## CH-49 Mohawk, the AW101 Merlin: a long, slab-sided cabin with the rear
## ramp under its upswept tail, three engines on the roof (two either side of
## the gearbox, one behind it), sponsons holding the twin-wheel main gear, a
## twin nosewheel, the five-blade rotor with BERP paddle tips, the four-blade
## tail rotor on the left of the pylon and the tailplane on its right. AAF
## two-tone: olive over grey-green.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var lo := ["aircraft", Color(0.42, 0.44, 0.39)]
	var hi := ["aircraft", Color(0.3, 0.33, 0.24)]
	if team == 1:
		lo = ["aircraft", VmHeli.CSAT_SAND]
		hi = ["aircraft", VmHeli.CSAT_SAND.darkened(0.12)]
	VehiclePhotoBody.add(k, "mohawk", hi[1])
	# (the body has the pipes in it: their mouths, for the heat over them)
	for s: float in [-1.0, 1.0]:
		k.exhaust_at(k.root, Vector3(s * 1.42, 3.3, -1.0), Vector3(s * 0.7, 0.1, 0.7))
	k.exhaust_at(k.root, Vector3(-0.6, 3.75, 2.3), Vector3(-0.4, 0.1, 0.9))
	VmHeli._aircrew(k, m, [Vector3(0.6, 2.35, -8.2), Vector3(-0.6, 2.35, -8.2)] as Array[Vector3])
	# the twin-wheel main gear under the sponsons, the twin nosewheel
	for s: float in [-1.0, 1.0]:
		VmHeli._gear(k, m, Vector3(s * 1.78, 0.72, 0.0), Vector3(s * 1.8, 0.38, 0.12), 0.38, 0.22, true)
		VmPlane.nav_light(k, m, Vector3(s * 2.15, 1.3, -0.5), Vector3(0.05, 0.06, 0.06), s)
		VehicleFrames.step(k, m, Vector3(s * 1.4, 0.66, -6.0), Vector2(0.14, 0.32))
		k._team_mark(m, team, Vector3(s * 0.4, 2.6, 7.4), Vector3(0.02, 0.26, 0.9))
	VmHeli._gear(k, m, Vector3(0, 0.72, -8.3), Vector3(0, 0.32, -8.45), 0.32, 0.18, true)
	# the hoist over the door, the radome, pitots
	k._box(m, Vector3(0.55, 0.2, 0.32), Vector3(1.35, 3.0, -6.1), "gunmetal_w", null, Vector3(0, 0, -0.45))
	# the cable hanging from the hoist's arm, its hook block at the bottom
	VehicleFrames.tube(k, m, Vector3(1.62, 2.95, -6.1), Vector3(1.62, 2.61, -6.1), 0.008, "metal_dark", null, 6, false)
	k._box(m, Vector3(0.06, 0.08, 0.045), Vector3(1.62, 2.58, -6.1), "gunmetal_w", null, Vector3.ZERO, false)
	VehicleMounts.radome(k, m, Vector3(0, 0.88, -8.95), Vector3(1.3, 0.55, 1.3) * 0.9, lo[0], (lo[1] as Color).darkened(0.1))
	for s: float in [-1.0, 1.0]:
		VehicleAircraft.pitot(k, m, Vector3(s * 0.55, 2.35, -9.45), Vector3(s * 0.55, 2.32, -10.0), 0.02, "steel", null)
	# mast, the IR jammer, antennas
	VehicleRotors.mast(k, m, Vector3(0, 4.1, -2.5), 0.2, 0.26, 0.6, [Vector2(3.95, 0.42)])
	VehicleFittings.antenna(k, m, Vector3(0, 2.95, 4.0), 0, Vector3(0, 0.4, 0.3), 0.014, "gunmetal_w", null, "whip")
	k._box(m, Vector3(0.03, 0.22, 0.32), Vector3(0, 3.05, 6.0), "gunmetal_w")
	VehicleFittings.antenna(k, m, Vector3(0, 0.64, -3.0), 0, Vector3(0, -0.32, 0.3), 0.012, "gunmetal_w", null, "whip")
	VehicleFittings.dome_light(k, m, Vector3(0, 5.5, 9.45), 0.07, VmHeli._beacon(k))
	VmHeli._tail_rotor(k, m, Vector3(-0.22, 4.68, 9.55), 4, 2.0, 0.3, -1.0, 0.2)
	k._cyl(k.tail_rotor, 0.14, 0.22, 0.14, Vector3(-0.12, 0, 0), Vector3(0, 0, PI / 2), "gunmetal_w", null, 10)
	# the rotor: five BERP blades under a domed hub cap
	VmHeli._rotor(k, m, Vector3(0, 4.45, -2.5), 5, 9.3, 0.62, true, 0.25, 0.026, 0.5, 2)
	VehicleRotors.hub_cap(k, k.rotor, Vector3(0, 0.2, 0), 0.36, 0.5, 0.18, 10)
