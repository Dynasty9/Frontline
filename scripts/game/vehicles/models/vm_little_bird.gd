class_name VmLittleBird
extends RefCounted
## MD 500 / Little Bird: one of VmHeli's models (VmHeli.build picks it by key).
## Conventions and shared parts as in VmHeli.


## MD 500 "Little Bird": the glazed egg of a cabin on tall skids, the thin
## boom with its T-tail and endplates, a five-blade rotor on a short mast, the
## two-blade tail rotor on the left. v 0: MH-6 (benches outside for four),
## 1: AH-6 (two miniguns and two rocket pods on a cross-bar), 2: a civilian
## MD 500 with its doors on.
static func build(k: VehicleModels, team: int, rng_seed: int, v: int) -> void:
	var m := k.root
	var pc := VmHeli._air(team, VmHeli.NATO_BLACK)
	var mat: String = pc[0]
	var col: Variant = pc[1]
	if v == 2:
		mat = "car_paint"
		col = [Color(0.2, 0.3, 0.42), Color(0.75, 0.72, 0.65), Color(0.34, 0.17, 0.14), Color(0.55, 0.52, 0.45)][rng_seed % 4]
	VehiclePhotoBody.add(k, "hummingbird", col if col is Color else Color.WHITE, {"camo": mat} if col == null else {})
	# (the body has the pipe in it: its mouth, for the heat over it)
	k.exhaust_at(k.root, Vector3(0, 1.33, 1.36), Vector3(0, -0.2, 1))
	VmHeli._aircrew(k, m, [Vector3(0.3, 1.6, -1.15), Vector3(-0.3, 1.6, -1.15)] as Array[Vector3], Color(0.13, 0.135, 0.14) if v == 2 else Color(0.3, 0.31, 0.28), Color(0.22, 0.25, 0.31) if v == 2 else Color(0.4, 0.42, 0.33))
	VehicleRotors.mast(k, m, Vector3(0, 2.36, -0.25), 0.1, 0.12, 0.38, [Vector2(2.38, 0.2)])
	var boom := VmHeli._tube_skin(Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.2, 0.1)
	if v == 2:
		# a civil MD 500's registration down both sides of the boom, picked by
		# the seed from the letters the stencil can cut
		var letters := "ACEFHJLPSTU"
		var reg := "C-G"
		for i in 3:
			reg += letters[(absi(rng_seed) / int(pow(11.0, float(i))) + i * 4) % letters.length()]
		var ink: Color = Color(0.12, 0.13, 0.15) if (col as Color).v > 0.5 else Color(0.85, 0.84, 0.8)
		for sd: float in [-1.0, 1.0]:
			VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(sd * 0.2, 1.7, 2.75), Vector3(sd, 0, 0), Vector3(0, 0, -sd), boom), [[VehicleAircraft.lettering(reg, 0.16, "tail"), ink]])
	else:
		# the Army's serial small on the boom, a shade off the black
		for sd: float in [-1.0, 1.0]:
			VehicleAircraft.paint(k, m, VehicleAircraft.face(Vector3(sd * 0.2, 1.7, 3.3), Vector3(sd, 0, 0), Vector3(0, 0, -sd), boom), [[VehicleAircraft.lettering(VmHeli._number(k, "23157", ["12", "0123456789", "0123456789", "0123456789", "0123456789"], 11), 0.1, "tail"), Color(0.36, 0.37, 0.37)]])
	for s: float in [-1.0, 1.0]:
		VmPlane.nav_light(k, m, Vector3(s * 0.8, 2.56, 5.06), Vector3(0.03, 0.05, 0.05), s)
	VmHeli._tail_rotor(k, m, Vector3(-0.1, 1.76, 4.88), 2, 0.7, 0.11, -1.0)
	# beacon, antennas, pitot, the landing light
	VehicleFittings.dome_light(k, m, Vector3(0, 1.83, 3.2), 0.04, VmHeli._beacon(k))
	VehicleFittings.antenna(k, m, Vector3(0, 1.81, 2.3), 0, Vector3(0, 0.28, 0.18), 0.012, "gunmetal_w", null, "whip")
	VehicleFittings.antenna(k, m, Vector3(0, 0.58, 0.1), 0, Vector3(0, -0.28, 0.32), 0.01, "gunmetal_w", null, "whip")
	VehicleAircraft.pitot(k, m, Vector3(0.12, 0.9, -2.05), Vector3(0.12, 0.86, -2.42), 0.012, "steel", null)
	VehicleFittings.searchlight(k, m, Vector3(0, 0.6, -1.55), Vector3(0, -0.955, -0.296), 0.07, 0.04)
	VmHeli._skids(k, m, 0.98, -1.5, 1.05, [-0.85, 0.5], 0.5, 0.62, 0.042, "gunmetal_w")
	# a step on a stub post off each skid
	for s: float in [-1.0, 1.0]:
		VehicleFrames.step(k, m, Vector3(s * 0.98, 0.15, -0.55), Vector2(0.16, 0.3), Vector3.ZERO, "steel")
		VmHeli._tube(k, m, Vector3(s * 0.98, 0.1, -0.55), Vector3(s * 0.98, 0.14, -0.55), 0.03, "steel", null, 6)
	if v == 0:
		# the external personnel benches, two a side, facing out: the padded
		# seat on its tray with a lip along the outer edge (its pad covered in
		# nylon, like the crew seats, not the cotton duck of a truck's tilt)
		for s: float in [-1.0, 1.0]:
			k._box(m, Vector3(0.46, 0.05, 1.85), Vector3(s * 1.05, 0.78, -0.12), "gunmetal_w")
			VehicleCab.bench(k, m, Vector3(s * 1.05, 0.82, -0.12), Vector3(0.42, 0.04, 1.75), Vector3(s, 0, 0), Vector3.ZERO, "fabric", Color(0.18, 0.19, 0.16))
			k._box(m, Vector3(0.04, 0.08, 1.85), Vector3(s * 1.28, 0.8, -0.12), "gunmetal_w", null, Vector3.ZERO, false)
			for z: float in [-0.85, 0.5]:
				VmHeli._tube(k, m, Vector3(s * 0.95, 0.38, z), Vector3(s * 1.1, 0.76, z), 0.025, "gunmetal_w", null, 6)
				VmHeli._tube(k, m, Vector3(s * 0.66, 0.92, z), Vector3(s * 0.85, 0.77, z), 0.025, "gunmetal_w", null, 6)
			for z: float in [-0.62, 0.36]:
				k.bench_seats.append(Transform3D(Basis(Vector3.UP, -s * PI * 0.5), Vector3(s * 1.12, 0.98, z)))
			# a grab rail over the doorway
			VehicleDoors.pull(k, m, Vector3(s * 0.59, 1.87, -0.175), Vector3(s, 0, 0), Vector3.BACK, 1.25, 0.012)
	elif v == 1:
		# the weapons cross-bar under the cabin floor: minigun inboard, pod out
		VmHeli._tube(k, m, Vector3(-1.62, 0.92, 0.0), Vector3(1.62, 0.92, 0.0), 0.05, "gunmetal_w", null, 10)
		k._box(m, Vector3(3.0, 0.09, 0.16), Vector3(0, 0.88, 0.0), "gunmetal_w")
		for s: float in [-1.0, 1.0]:
			# the pylons hung under the bar, sway braces down onto the gun's
			# housing and the pod
			VehicleAircraft.hardpoint(k, m, Vector3(s * 1.0, 0.835, -0.1), 0.42, 0.09, null, 0.075, 0.08, "gunmetal_w", 0.0)
			VehicleAircraft.hardpoint(k, m, Vector3(s * 1.52, 0.835, -0.05), 0.6, 0.105, null, 0.13, 0.08, "gunmetal_w", 0.0)
			VmHeli._rocket_pod(k, m, Vector3(s * 1.52, 0.6, -0.12), 0.13, 1.6, "paint", Color(0.3, 0.32, 0.27), 7)
			# each gun feeds from inboard, its chute up out of the feeder,
			# under the cross-bar and in through the cabin floor to the
			# ammunition box behind the pilots' seats
			var feed: Array[Vector3] = [Vector3(-s * 0.1, 0.05, 0.1), Vector3(-s * 0.2, 0.1, 0.25), Vector3(-s * 0.32, 0.2, 0.42), Vector3(-s * 0.42, 0.28, 0.5)]
			if s > 0.0:
				k.turret = k._pivot(m, Vector3(1.0, 0.66, -0.25))
				k.mg_tip = k._tip(k.turret, VmHeli._minigun(k, k.turret, Vector3.ZERO, 0.72, false, -s, feed))
			else:
				VmHeli._minigun(k, m, Vector3(-1.0, 0.66, -0.25), 0.72, false, -s, feed)
	if v != 2:
		# the FLIR ball hanging on its neck under the nose
		VehicleEquipment.sensor(k, m, Vector3(0, 0.5, -1.8), Vector3.ONE * 0.13 * 2.0, "paint", Color(0.3, 0.31, 0.3), "ball", Vector3(0.05, 0.05, 0.18))
		# the side's chevron on top of the boom, between the whip antenna and
		# the beacon: painted round the boom's curve (a flat card stood 10 cm
		# over the round boom with its arms in the air), 5 mm proud of it
		k._team_mark(m, team, Vector3(0, 1.84, 2.82), Vector3(0.16, 0.02, 0.5), VmHeli._tube_skin(Vector3(0, 1.64, 1.2), Vector3(0, 1.76, 4.8), 0.205, 0.105))
	VmHeli._rotor(k, m, Vector3(0, 2.58, -0.25), 5, 4.03, 0.17, true, 0.3, 0.012, 0.2)
