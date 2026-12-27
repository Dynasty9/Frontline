class_name VmScooter
extends RefCounted
## water scooter: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## A three-seat jet ski: a white V-hull with a bumper strake, the coloured
## deck with its rounded hood, the handlebar pod with mirrors and a smoked
## visor, a long stepped saddle between two footwells, the boarding platform,
## grab handle and the jet nozzle at the stern.
static func build(k: VehicleModels, rng_seed: int) -> void:
	var m := k.root
	var p := VmBoat.SCOOTER
	var liv: Color = [Color(0.58, 0.17, 0.13), Color(0.15, 0.38, 0.42), Color(0.17, 0.27, 0.46), Color(0.85, 0.47, 0.1)][rng_seed % 4]
	var hm := "plain"
	var white := Color(0.84, 0.84, 0.82)
	var dark := Color(0.13, 0.13, 0.14)
	var all := VmBoat._hull(p)
	k._add(m, VmBoat._band_mesh(all, -9.0, 9.0, 0.0), hm, white, Vector3.ZERO)
	# the bumper strake round the sheer and a livery band along each side
	for s: float in [-1.0, 1.0]:
		var rail := []
		var band := []
		for st: Variant in all:
			rail.append(Vector3(s * (VmBoat._beam(st) + 0.01), VmBoat._top(st) - 0.015, st[0]))
			band.append(VmBoat._skin(st, VmBoat._top(st) - 0.12, VmBoat._top(st) - 0.075, 0.004, 0.02, s))
		k._add(m, VmBoat._strip("boat_pwc_rail%d" % int(s), rail, 0.018, 0.022), "plain_dark", dark, Vector3.ZERO)
		k._add(m, VmBoat._faired(band), hm, liv, Vector3.ZERO)
		# low gunwale lips round the footwells
		var lip := []
		for st: Variant in VmBoat._hull(p, VmBoat._u(p, 1.2), VmBoat._u(p, -0.45)):
			var ys := VmBoat._top(st)
			var x := VmBoat._beam(st)
			lip.append(VmCore.ring_z([s * (x + 0.002), ys - 0.01, s * (x - 0.01), ys + 0.05, s * (x - 0.05), ys + 0.05, s * (x - 0.05), ys - 0.01], st[0]))
		k._add(m, VehicleModels.solid(lip, "boat_pwc_lip%d" % int(s)), "plain_dark", Color(0.2, 0.2, 0.21), Vector3.ZERO)
		# sponsons near the stern
		var sst := VmBoat._station(p, 0.12)
		var side: Array = sst[1]
		k._box(m, Vector3(0.035, 0.045, 0.4), Vector3(s * (float(side[2]) + 0.018), float(side[3]) + 0.03, float(sst[0])), "plain_dark", dark)
	# the hood: a rounded dome rising from the bow to the handlebar pod
	var hood := []
	for zq: Variant in [[-0.42, 0.9], [-0.55, 0.92], [-0.75, 0.905], [-0.98, 0.85], [-1.2, 0.775], [-1.38, 0.705], [-1.52, 0.645], [-1.62, 0.6], [-1.67, 0.572], [-1.695, 0.555]]:
		var st := VmBoat._station(p, VmBoat._u(p, zq[0]))
		var by := VmBoat._top(st) - 0.01
		var hw := VmBoat._beam(st) + 0.012 - 0.05 * clampf((float(zq[0]) + 1.6) / 0.6, 0.0, 1.0)
		hood.append(_dome(hw, by, maxf(float(zq[1]) - by, 0.01), st[0], 2.2, 14))
	# (a moulded shell: shaded round over its dome and along it, where flat
	# facets read as a cut gemstone; the joint to the deck stays crisp)
	k._add(m, _moulded(hood, "boat_pwc_hood", 40.0), hm, liv, Vector3.ZERO)
	# the pedestal and the stepped three-place saddle on it
	var ped := []
	for q: Variant in [[-0.5, 0.26, 0.66], [-0.2, 0.27, 0.68], [0.6, 0.27, 0.68], [0.98, 0.24, 0.64], [1.1, 0.18, 0.56]]:
		var w: float = q[1]
		ped.append(VmCore.ring_z([w, 0.36, w + 0.01, 0.5, w - 0.04, q[2], -w + 0.04, q[2], -w - 0.01, 0.5, -w, 0.36], q[0]))
	k._add(m, _moulded(ped, "boat_pwc_ped", 40.0), hm, liv, Vector3.ZERO)
	var seat1 := []
	for q: Variant in [[-0.47, 0.15, 0.74], [-0.39, 0.215, 0.785], [0.12, 0.225, 0.795], [0.24, 0.2, 0.775]]:
		seat1.append(_cushion(q[1], 0.63, q[2], q[0]))
	# (the saddles are padded vinyl: shaded round across their crowns and
	# ends, the coated cloth's soft sheen, not the hull's hard plastic; a
	# wreck's keep the old finish)
	var saddle := "plain_dark" if k.wreck else "coated"
	k._add(m, _moulded(seat1, "boat_pwc_seat1", 50.0), saddle, dark, Vector3.ZERO)
	var seat2 := []
	for q: Variant in [[0.16, 0.2, 0.815], [0.28, 0.23, 0.85], [0.86, 0.23, 0.85], [0.99, 0.17, 0.805]]:
		seat2.append(_cushion(q[1], 0.63, q[2], q[0]))
	k._add(m, _moulded(seat2, "boat_pwc_seat2", 50.0), saddle, dark, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# footwell mats
		k._box(m, Vector3(0.2, 0.012, 1.45), Vector3(s * 0.4, VmBoat._sheer(p, 0.25) + 0.004, 0.35), "plain_dark", Color(0.22, 0.22, 0.22))
	# the boarding platform, its step and the grab handle behind the saddle
	k._box(m, Vector3(0.86, 0.014, 0.34), Vector3(0, 0.405, 1.29), "plain_dark", Color(0.22, 0.22, 0.22))
	VehicleFrames.step(k, m, Vector3(0, 0.24, 1.54), Vector2(0.22, 0.1), Vector3.ZERO, "plain_dark", dark)
	VehicleFrames.railing(k, m, [Vector3(-0.14, 0.6, 1.02), Vector3(0.14, 0.6, 1.02)], 0.2, 0.016, "plain_dark", dark, false, Vector3(0, 0, 0.04))
	# jet nozzle and reverse gate under the stern, tow eyes at both ends
	k._cyl(m, 0.075, 0.09, 0.18, Vector3(0, 0.2, 1.55), Vector3(PI / 2, 0, 0), "metal_dark", null, 12)
	k._cyl(m, 0.058, 0.07, 0.1, Vector3(0, 0.2, 1.69), Vector3(PI / 2, 0, 0), "metal_dark", null, 12)
	k._box(m, Vector3(0.17, 0.12, 0.022), Vector3(0, 0.27, 1.73), "plain_dark", dark, Vector3(-0.4, 0, 0))
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.36, 1.493), 0.016, 0.03, Vector3.BACK, Vector3.RIGHT, "steel", VmBoat.STAINLESS)
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.46, VmBoat._stem(p, 0.46) - 0.02), 0.016, 0.03, Vector3.FORWARD, Vector3.RIGHT, "steel", VmBoat.STAINLESS)
	# the handlebar pod, bars and grips, a smoked visor, the display
	k._add(m, VehicleModels.loft("boat_pwc_pod", VmBoat._rr(0.28, 0.28, -0.52, 0.08, 0.06), VmBoat._rr(0.2, 0.18, -0.49, 0.06, 0.05), 0.88, 1.0, 0.015), hm, dark, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		VmBoat._rod(k, m, Vector3(0, 0.99, -0.49), Vector3(s * 0.3, 1.02, -0.41), 0.015, "gunmetal_w", null, 6, true)
		k._cyl(m, 0.023, 0.023, 0.13, Vector3(s * 0.36, 1.025, -0.395), Vector3(0, 0, PI / 2), "rubber", null, 8)
		# mirrors on stalks off the pod
		VmBoat._rod(k, m, Vector3(s * 0.12, 0.97, -0.58), Vector3(s * 0.3, 1.0, -0.62), 0.01, "plain_dark", dark)
		k._box(m, Vector3(0.11, 0.065, 0.03), Vector3(s * 0.34, 1.0, -0.62), hm, liv)
		k._box(m, Vector3(0.09, 0.05, 0.006), Vector3(s * 0.34, 1.0, -0.603), "glass", null, Vector3.ZERO, false)
	k._box(m, Vector3(0.1, 0.045, 0.04), Vector3(0.29, 0.995, -0.44), "plain_dark", dark)
	k._box(m, Vector3(0.28, 0.12, 0.008), Vector3(0, 1.03, -0.62), "glass", Color(0.2, 0.24, 0.27), Vector3(0.95, 0, 0), false)
	k._box(m, Vector3(0.13, 0.012, 0.08), Vector3(0, 1.005, -0.53), "glass", null, Vector3(0.3, 0, 0), false)
	# a strap across the pillion seat, grey panels down the pedestal's sides,
	# air vents on the hood's shoulders, the fuel cap
	k._box(m, Vector3(0.44, 0.012, 0.05), Vector3(0, 0.853, 0.58), "plain_dark", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
	for s: float in [-1.0, 1.0]:
		k._box(m, Vector3(0.01, 0.09, 1.0), Vector3(s * 0.283, 0.48, 0.3), "plain", Color(0.33, 0.33, 0.34), Vector3.ZERO, false)
		# (on the hood's dome section at z = -0.75: half-width 0.495 from 0.464 up 0.441)
		if k.wreck:
			for i in 2:
				var a := deg_to_rad(31.0 + i * 9.0)
				var vp := Vector3(s * 0.495 * pow(cos(a), 2.0 / 2.2), 0.464 + 0.441 * pow(sin(a), 2.0 / 2.2), -0.75)
				k._box(m, Vector3(0.012, 0.022, 0.16), vp, "plain_dark", Color(0.06, 0.06, 0.06), Vector3(0, 0, s * a), false)
	if not k.wreck:
		# The engine breathes through a louvred intake moulded into the deck
		# just ahead of the handlebar pod, its slats across the hull in the
		# deck's grey trim over a dark recess, where spray can't reach it.
		# (Two black slits on each shoulder of the hood, under its curve,
		# read as a pair of eyes over a smile.)
		# (between the pod's front at z = -0.66 and the storage hatch behind
		# the bow, where the hood's crown is 0.905-0.91 m up)
		k._box(m, Vector3(0.26, 0.01, 0.09), Vector3(0, 0.905, -0.715), "plain_dark", Color(0.05, 0.05, 0.05), Vector3(-0.075, 0, 0), false)
		for i in 3:
			k._box(m, Vector3(0.24, 0.008, 0.02), Vector3(0, 0.911 - i * 0.002, -0.69 - i * 0.025), "plain_dark", Color(0.24, 0.24, 0.25), Vector3(0.45, 0, 0), false)
	VehicleFittings.filler(k, m, Vector3(0.2, 0.83, -1.05), 0.035, Basis.from_euler(Vector3(0.3, 0, -0.3)) * Vector3.UP, "plain_dark", dark)
	# the hood's storage hatch seam
	k._box(m, Vector3(0.008, 0.01, 0.42), Vector3(0, 0.905, -0.98), "plain_dark", dark, Vector3(0.24, 0, 0), false)


## A moulded shell lofted through `rings` (VehicleProfiles.loft: shaded round
## across bends gentler than `crease` degrees) and kept in VehicleModels'
## cache under `key`, as VehicleModels.solid keeps the faceted one, so the
## Field Manual and the fixtures still find the part by its name.
static func _moulded(rings: Array, key: String, crease: float) -> ArrayMesh:
	if not VehicleModels._cache.has(key):
		VehicleModels._cache[key] = VehicleProfiles.loft(rings, crease)
	return VehicleModels._cache[key]


## A saddle cross-section ring: half-width w, from y0 up to y1, rounded.
static func _cushion(w: float, y0: float, y1: float, z: float) -> PackedVector3Array:
	var h := y1 - y0
	return VmCore.ring_z([w * 0.9, y0, w, y0 + h * 0.35, w * 0.93, y0 + h * 0.7, w * 0.72, y0 + h * 0.93, w * 0.35, y1,
		-w * 0.35, y1, -w * 0.72, y0 + h * 0.93, -w * 0.93, y0 + h * 0.7, -w, y0 + h * 0.35, -w * 0.9, y0], z)


## A dome-shaped section standing on a base line (a hood, a fairing): half
## base width w at height y, h tall, squareness e, n points.
static func _dome(w: float, y: float, h: float, z: float, e: float, n: int) -> PackedVector3Array:
	var r := PackedVector3Array()
	for i in n:
		var a := PI * i / (n - 1)
		var c := cos(a)
		# At the last station rounding can put sin(PI) just below zero;
		# a fractional power would make the hood's vertices and normals NaN.
		r.append(Vector3(w * signf(c) * pow(absf(c), 2.0 / e), y + h * pow(maxf(sin(a), 0.0), 2.0 / e), z))
	return r
