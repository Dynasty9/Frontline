class_name VmCivTruck
extends RefCounted
## Truck: one of VmCiv's models (VmCiv.build picks it by key).
## Conventions and shared parts as in VmCiv.


## Truck: an Iveco Daily 4x4 - a tall, narrow forward-control cab perched over
## the front axle behind a short sloping nose, a heavy bumper, big single
## tyres all round. "" a dropside bed with benches for a fighter cell, "box"
## a box body.
static func build(k: VehicleModels, team: int, rng_seed: int, v: String) -> void:
	var m := k.root
	var col := VmCiv._paint(rng_seed, 37 + v.length(), true)
	var zf := -1.75
	var zr := 1.65
	var wr := 0.46
	# ladder frame, beam axles with their diffs, fuel tank, battery box (the
	# frame's channel rails and cross members, where one slab read as a
	# grey beam under the bed)
	VehicleRunningGear.frame(k, m, Vector3(0, 0.88, 0.05), 0.45, 5.3, Vector2(0.09, 0.22), [-2.45, -0.95, 0.6, 2.55])
	for z: Variant in [zf, zr]:
		k._cyl(m, 0.07, 0.07, 1.5, Vector3(0, wr, z), Vector3(0, 0, PI / 2), "gunmetal_w", null, 8)
		k._add(m, Res.sphere(0.17, 10), "gunmetal_w", null, Vector3(0.12, wr, z), Vector3.ZERO, Vector3(1.0, 1.0, 0.8))
		VmCiv._rod(k, m, Vector3(-0.42, wr + 0.05, z), Vector3(-0.42, 0.85, z), 0.05, "gunmetal_w", null, 6)
		VmCiv._rod(k, m, Vector3(0.42, wr + 0.05, z), Vector3(0.42, 0.85, z), 0.05, "gunmetal_w", null, 6)
	VehicleRunningGear.fuel_tank(k, m, Vector3(-0.7, 0.82, -0.35), Vector3(0.42, 0.42, 0.95), -1.0, "steel", Color(0.45, 0.45, 0.44))
	# (the battery box a lidded bin on the right rail, its catches outboard)
	VehicleEquipment.storage(k, m, Vector3(0.72, 0.82, -0.35), Vector3(0.55, 0.32, 0.3), "gunmetal_w", null, Vector3(0, -PI / 2, 0))
	# the exhaust outboard of the right rail, its end open under the bed
	VehicleFittings.exhaust_run(k, m, [Vector3(0.55, 0.62, -0.1), Vector3(0.55, 0.62, 1.3)], 0.05)
	# the cab over the front wheels with its short nose and steel bumper,
	# modelled whole
	VehiclePhotoBody.add(k, "lorry", col)
	for s: float in [-1.0, 1.0]:
		# the steps behind the wheel
		for y: float in [0.5, 0.78]:
			VehicleFrames.step(k, m, Vector3(s * 0.86, y, -1.12), Vector2(0.3, 0.2), Vector3.ZERO, "steel", Color(0.4, 0.4, 0.4))
		k._box(m, Vector3(0.04, 0.45, 0.04), Vector3(s * 0.99, 0.66, -1.04), "gunmetal_w")
		VehicleFittings.mudflap(k, m, Vector3(s * 0.86, 0.42, zr + 0.62), Vector2(0.3, 0.4))
		for z: Variant in [zf, zr]:
			k._wheel(m, Vector3(s * 0.86, wr, z), wr, 0.32, "paint", Color(0.42, 0.43, 0.42))
		# the rear wheel's mudguard under the bed
		VmCiv._flare(k, m, "civ_tr_fr%d" % int(s), zr, wr, wr + 0.06, wr + 0.1, s * 0.86 - 0.19, s * 0.86 + 0.19, 0.15, PI - 0.15, "plain_dark", VmCiv.TRIM, 6)
	VmCiv._plate(k, m, Vector3(0, 1.16, -3.0), false)
	# the radio whip on the cab roof's left back corner
	VehicleFittings.antenna(k, m, Vector3(-0.9, 2.667, -1.4), 0.0, Vector3(-0.05, 0.733, 0.1), 0.007, "gunmetal_w", null, "whip")
	if v == "box":
		_truck_box(k, team)
	else:
		_truck_bed(k, team)


## The dropside bed: an aluminium-sided deck of hardwood on its runners, a
## headboard with a cab guard, dropsides on three stake posts a side and the
## tailgate; benches down both sides for the fighters.
static func _truck_bed(k: VehicleModels, team: int) -> void:
	var m := k.root
	var al := Color(0.62, 0.63, 0.62)
	VehicleCargo.flatbed(k, m, -1.0, 2.8, 2.1, 1.25, "paint", al, 0.42, 3, 0.5, 0.76, 0.1, "wood_dark", null, Vector3(0.4, 0.14, 0.15), 0.05)
	for s: float in [-1.0, 1.0]:
		# a bench facing inboard along each side on its folding legs, hinged to
		# the dropside, its back board high on the side above it
		VehicleCab.bench(k, m, Vector3(s * 0.8, 1.6, 0.95), Vector3(0.32, 0.05, 3.3), Vector3(-s, 0, 0), Vector3(0.145, 0.14, 0.04), "wood", null, 0.325, true)
	_truck_rear(k, 2.82)
	k._team_mark(m, team, Vector3(1.06, 1.46, 0.9), Vector3(0.02, 0.24, 0.6))
	k._team_mark(m, team, Vector3(-1.06, 1.46, 0.9), Vector3(0.02, 0.24, 0.6))


## The box body: a plain van box on the chassis, ribbed, its rails and
## clearance markers, barn doors at the back; side marker lamps low down.
static func _truck_box(k: VehicleModels, team: int) -> void:
	var m := k.root
	var bc := Color(0.74, 0.73, 0.69)
	k._box(m, Vector3(0.95, 0.14, 3.8), Vector3(0, 1.08, 0.9), "gunmetal_w")
	VehicleCargo.shelter(k, m, -0.98, 2.82, 2.1, 1.16, 2.8, "paint", bc, Rect2(), 2, -1, 0.04)
	for s: float in [-1.0, 1.0]:
		for z: float in [0.4, 1.9]:
			VehicleFittings.marker(k, m, Vector3(s * 1.07, 1.3, z), Vector3(0.03, 0.05, 0.08), s, VmCiv.AMBER)
		# the red clearance lamps high on the back corners
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.95, 2.74, 2.825), Vector2(0.06, 0.06), VmCiv.TAIL)
	# the wind deflector over the cab
	k._box(m, Vector3(1.9, 0.12, 0.3), Vector3(0, 2.74, -1.2), "plain_dark", VmCiv.TRIM, Vector3(-0.3, 0, 0))
	_truck_rear(k, 2.84)
	k._team_mark(m, team, Vector3(1.072, 2.0, 0.4), Vector3(0.02, 0.3, 0.7))
	k._team_mark(m, team, Vector3(-1.072, 2.0, 0.4), Vector3(0.02, 0.3, 0.7))


## Tail lights, plate and the underrun bar at the back of the truck. Each
## cluster's housing carries, outboard to inboard, the red tail lens, the
## amber indicator and the clear reversing lamp.
static func _truck_rear(k: VehicleModels, z: float) -> void:
	var m := k.root
	k._box(m, Vector3(1.9, 0.12, 0.1), Vector3(0, 0.98, z - 0.05), "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.36, 0.14, 0.06), Vector3(s * 0.75, 0.98, z + 0.0), "plain_dark", VmCiv.TRIM)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.84, 0.98, z + 0.035), Vector2(0.14, 0.1), VmCiv.TAIL)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.7, 0.98, z + 0.035), Vector2(0.08, 0.1), VmCiv.AMBER)
		VehicleFittings.signal_lens(k, m, Vector3(s * 0.61, 0.98, z + 0.035), Vector2(0.06, 0.1), VmCiv.HEAD)
		k._box(m, Vector3(0.06, 0.4, 0.06), Vector3(s * 0.7, 0.68, z - 0.2), "gunmetal_w")
	VehicleMounts.bumper(k, m, Vector3(1.8, 0.1, 0.08), Vector3(0, 0.5, z - 0.18), "steel", Color(0.4, 0.4, 0.4))
	VmCiv._plate(k, m, Vector3(0, 0.8, z - 0.1), true)
	k._box(m, Vector3(0.15, 0.1, 0.18), Vector3(0, 0.78, z - 0.2), "gunmetal_w")
