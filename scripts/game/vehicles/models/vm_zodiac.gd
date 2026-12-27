class_name VmZodiac
extends RefCounted
## Zodiac F470: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## Zodiac F470 combat rubber raiding craft: a U of black Hypalon tube round a
## flat floor, the tube ends running on past a low plywood transom with a
## 55 hp tiller outboard; lifelines, paddles and a fuel tank aboard.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	# The tubes and the floor are Hypalon: nylon cloth coated in rubber, a
	# soft dull sheen with the weave just showing through, not moulded
	# plastic (a wreck's keep the old finish).
	var tm := "plain_dark" if k.wreck else "coated"
	# (charcoal Hypalon, a shade off black so its black strake and paler seam
	# tapes show on it)
	var tc := Color(0.12, 0.12, 0.125) if k.wreck else Color(0.16, 0.165, 0.16)
	var r := 0.25
	var zt := 1.95  # the transom
	# the tube's centreline: straight sides into a round bow that kicks up
	var right := [Vector3(0.7, 0.27, zt), Vector3(0.7, 0.27, -0.55)]
	for i in range(1, 9):
		var a := PI * 0.5 * i / 8.0
		right.append(Vector3(0.7 * cos(a), 0.27 + 0.15 * pow(sin(a), 2.0), -0.55 - 1.55 * sin(a)))
	var path := right.duplicate()
	for i in range(right.size() - 2, -1, -1):
		var q: Vector3 = right[i]
		path.append(Vector3(-q.x, q.y, q.z))
	VmBoat._tube(k, m, path, r, tm, tc)
	for s: float in [-1.0, 1.0]:
		# the tube ends: cones past the transom
		k._cyl(m, 0.16, r, 0.3, Vector3(s * 0.7, 0.27, zt + 0.15), Vector3(PI / 2, 0, 0), tm, tc, 16)
		k._add(m, Res.sphere(0.16, 14), tm, tc, Vector3(s * 0.7, 0.27, zt + 0.3))
		# compartment seams round the tube: the glued-on tapes over each
		# bulkhead, paler where the coating's worn on their edges (a wreck's
		# as they were)
		for z: float in [0.95, -0.35]:
			k._cyl(m, r + 0.007, r + 0.007, 0.035, Vector3(s * 0.7, 0.27, z), Vector3(PI / 2, 0, 0), tm, tc.darkened(0.35) if k.wreck else tc.lightened(0.12), 16, false)
		VmBoat._tube_kit(k, m, right, r, -0.6, tm, tc, s)
		# inflation valves on top
		for z: float in [1.45, 0.2]:
			k._cyl(m, 0.035, 0.035, 0.03, Vector3(s * 0.7, 0.27 + r, z), Vector3.ZERO, "plain", Color(0.3, 0.3, 0.29), 8, false)
	k._cyl(m, 0.035, 0.035, 0.03, Vector3(0.0, 0.42 + r, -2.1), Vector3.ZERO, "plain", Color(0.3, 0.3, 0.29), 8, false)
	# the hull: a shallow V of fabric under a flat floor, rising into the bow
	var rings := []
	for z: Variant in [zt, 1.0, 0.0, -0.55, -0.95, -1.3, -1.6, -1.82, -1.98]:
		var f := clampf((-0.55 - z) / 1.55, 0.0, 1.0)
		var hw := 0.7 * sqrt(1.0 - f * f) - 0.08
		var ky := 0.2 * f * f
		var top := 0.21 + 0.12 * f * f
		rings.append(VmCore.ring_z([0.05, ky, hw * 0.8, ky + 0.07, hw, top, -hw, top, -hw * 0.8, ky + 0.07, -0.05, ky], z))
	k._add(m, VehicleModels.solid(rings, "boat_crrc_floor"), tm, tc.lightened(0.04), Vector3.ZERO)
	# aluminium floorboards: bare treadplate, scuffed dull and grey with salt
	# and boots, a shade lighter than the black of the tubes (in the tubes'
	# grey they read as more fabric; at 0.4 the diamond plate shone pale
	# inside the dark boat from above; a wreck's as before)
	for zz: Variant in [[1.88, 0.94], [0.9, -0.06], [-0.1, -1.0]]:
		k._box(m, Vector3(0.84, 0.02, zz[0] - zz[1]), Vector3(0, 0.218, (zz[0] + zz[1]) * 0.5), "plain_dark" if k.wreck else "tread", Color(0.2, 0.2, 0.2) if k.wreck else Color(0.26, 0.27, 0.26))
	# the transom with its knees and the motor pad
	k._box(m, Vector3(1.02, 0.5, 0.07), Vector3(0, 0.38, zt + 0.02), "paint", Color(0.12, 0.12, 0.12), Vector3(0.1, 0, 0))
	k._box(m, Vector3(0.34, 0.05, 0.15), Vector3(0, 0.635, zt + 0.045), "wood_dark")
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.extrude_x("boat_crrc_knee", [zt - 0.01, 0.6, zt - 0.01, 0.22, zt - 0.36, 0.22], -0.022, 0.022), "paint", Color(0.12, 0.12, 0.12), Vector3(s * 0.3, 0, 0))
	# 55 hp outboard on a tiller, its fuel tank and hose
	var mo := VmBoat._outboard(k, m, Vector3(0, 0.62, zt + 0.1), 0.78, 0.5, "plain_dark", Color(0.14, 0.14, 0.145), "plain_dark", Color(0.12, 0.12, 0.125), "boat_crrc_ob")
	VmBoat._rod(k, mo, Vector3(0, 0.1, 0.0), Vector3(0, 0.2, -0.62), 0.024, "gunmetal_w", null, 8, true)
	k._cyl(mo, 0.032, 0.032, 0.16, Vector3(0, 0.215, -0.7), VmBoat._aim(Vector3(0, 0.1, -0.62)), "rubber", null, 8)
	VmBoat._bake(k, mo)
	k._box(m, Vector3(0.34, 0.25, 0.5), Vector3(0.24, 0.355, 1.45), "paint", Color(0.27, 0.29, 0.21))
	k._box(m, Vector3(0.04, 0.05, 0.3), Vector3(0.24, 0.5, 1.45), "gunmetal_w", null, Vector3.ZERO, false)
	k._cyl(m, 0.035, 0.035, 0.04, Vector3(0.32, 0.49, 1.27), Vector3.ZERO, "plain", Color(0.18, 0.18, 0.17), 8, false)
	VehicleFrames.cable(k, m, [Vector3(0.24, 0.42, 1.7), Vector3(0.08, 0.62, 2.05)], 0.012, 0.03)
	# two paddles along the tubes, a rucksack and a dry bag lashed amidships
	for s: float in [-1.0, 1.0]:
		var pz := 0.35 if s > 0 else -0.05
		VmBoat._rod(k, m, Vector3(s * 0.36, 0.25, pz + 0.75), Vector3(s * 0.36, 0.25, pz - 0.55), 0.016, "paint", Color(0.2, 0.21, 0.19), 6, true)
		k._box(m, Vector3(0.15, 0.02, 0.4), Vector3(s * 0.36, 0.25, pz - 0.75), "paint", Color(0.2, 0.21, 0.19))
	# (a soft pack slumped on the floorboards, its lid strapped over, not a
	# crate: a raider's pack is Cordura nylon, the dry bag PVC-coated cloth
	# with its top rolled down three times and buckled; a wreck's as before)
	VehicleCloth.bag(k, m, Vector3(0.42, 0.42, 0.52), Vector3(-0.12, 0.44, 0.35), "canvas" if k.wreck else "nylon", Color(0.33, 0.35, 0.25), Vector3(0, 0.18, 0))
	k._add(m, Res.capsule(0.13, 0.62, 12), "rubber" if k.wreck else "coated", Color(0.1, 0.1, 0.1), Vector3(0.15, 0.36, -0.45), Vector3(0, 0.35, PI / 2))
	if not k.wreck:
		# the rolled top: a flattened roll across the bag's end, its buckle
		var bag_axis := Basis.from_euler(Vector3(0, 0.35, PI / 2)) * Vector3.UP
		var roll_at := Vector3(0.15, 0.35, -0.45) + bag_axis * 0.3
		k._add(m, Res.capsule(0.05, 0.32, 8), "coated", Color(0.13, 0.13, 0.13), roll_at, Vector3(PI / 2, 0.35, 0.0), Vector3(1, 1, 0.75), false)
		k._box(m, Vector3(0.05, 0.03, 0.02), roll_at + Vector3(0, 0.04, 0), "plain_dark", Color(0.08, 0.08, 0.08), Vector3(0, 0.35, 0), false)
	# the bow's towing ring and grab handle
	k._add(m, Res.torus(0.025, 0.05), "gunmetal_w", null, Vector3(0, 0.33, -2.36), Vector3(0, 0, PI / 2))
	k._box(m, Vector3(0.24, 0.04, 0.05), Vector3(0, 0.45 + r - 0.01, -1.98), "rubber", null, Vector3.ZERO, false)
	k._team_mark(m, team, Vector3(0.32, 0.42, zt + 0.07), Vector3(0.2, 0.12, 0.012))
