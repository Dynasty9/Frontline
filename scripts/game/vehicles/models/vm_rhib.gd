class_name VmRhib
extends RefCounted
## RHIB: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## A centre-console rigid-hulled inflatable: a deep-V grey hull under a dark
## grey collar that rides up at the bow, the console with its windscreen
## under a radar arch, two rows of jockey seats, twin outboards.
static func build(k: VehicleModels, team: int) -> void:
	var m := k.root
	var p := VmBoat.RHIB
	var hm := "plain"
	var hc := Color(0.36, 0.38, 0.4)
	# the collar is coated fabric (Hypalon over nylon), as a CRRC's tubes
	var cm := "plain_dark" if k.wreck else "coated"
	# (a navy RIB's grey Hypalon, its black strake and paler seam tapes on it)
	var cc := Color(0.19, 0.2, 0.21) if k.wreck else Color(0.24, 0.25, 0.26)
	var zt: float = p["z0"]
	var r := 0.28
	var all := VmBoat._hull(p)
	k._add(m, VmBoat._band_mesh(all, -9.0, 9.0, 0.0), hm, hc, Vector3.ZERO)
	k._add(m, VmBoat._deck_mesh("boat_rhib_deck", VmBoat._hull(p, 0.0, 0.93), 0.09, 0.012), "tread", Color(0.22, 0.23, 0.24), Vector3.ZERO)
	# spray rails along the bottom
	for s: float in [-1.0, 1.0]:
		var sp1 := []
		var sp2 := []
		for st: Variant in VmBoat._hull(p, 0.0, 0.85):
			var side: Array = st[1]
			var kp := Vector2(side[0], side[1])
			var cp := Vector2(side[2], side[3])
			var q1 := kp.lerp(cp, 0.35)
			var q2 := kp.lerp(cp, 0.68)
			sp1.append(Vector3(s * q1.x, q1.y - 0.008, st[0]))
			sp2.append(Vector3(s * q2.x, q2.y - 0.008, st[0]))
		k._add(m, VmBoat._strip("boat_rhib_sp1%d" % int(s), sp1, 0.022, 0.014), hm, hc, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_rhib_sp2%d" % int(s), sp2, 0.022, 0.014), hm, hc, Vector3.ZERO)
	# the collar: runs along the sheer, kicks up at the bow, its ends past the transom
	var right := [Vector3(1.22, VmBoat._sheer(p, 0.0) + 0.16, zt + 0.16)]
	for u: float in [0.0, 0.2, 0.4, 0.52, 0.62, 0.7, 0.77, 0.83, 0.88, 0.92, 0.955, 0.98]:
		var st := VmBoat._station(p, u)
		var kick := 0.36 * pow(clampf((u - 0.45) / 0.55, 0.0, 1.0), 2.0)
		right.append(Vector3(maxf(VmBoat._beam(st) + 0.14, 0.0), VmBoat._top(st) + 0.16 + kick, st[0]))
	var nose := Vector3(0, VmBoat._sheer(p, 1.0) + 0.16 + 0.36, zt - float(p["len"]) + 0.1)
	var path := right.duplicate()
	path.append(nose)
	for i in range(right.size() - 1, -1, -1):
		var q: Vector3 = right[i]
		path.append(Vector3(-q.x, q.y, q.z))
	VmBoat._tube(k, m, path, r, cm, cc)
	var rk := right.duplicate()
	rk.append(nose)
	for s: float in [-1.0, 1.0]:
		var e: Vector3 = right[0]
		k._cyl(m, 0.19, r, 0.26, Vector3(s * e.x, e.y, e.z + 0.13), Vector3(PI / 2, 0, 0), cm, cc, 16)
		k._add(m, Res.sphere(0.19, 14), cm, cc, Vector3(s * e.x, e.y, e.z + 0.26))
		VmBoat._tube_kit(k, m, rk, r, -1.5, cm, cc, s)
		for i: int in [2, 5, 8]:
			var a: Vector3 = right[i]
			var b: Vector3 = right[i + 1]
			k._cyl(m, r + 0.008, r + 0.008, 0.04, Vector3(s * a.x, a.y, a.z), VmBoat._aim(Vector3(s * (b.x - a.x), b.y - a.y, b.z - a.z)), cm, cc.darkened(0.35) if k.wreck else cc.lightened(0.12), 16, false)
	# the centre console under its radar arch
	var cz := -0.75
	var dy := VmBoat._top(VmBoat._station(p, VmBoat._u(p, cz)))
	k._add(m, VehicleModels.solid([VmBoat._ry(VmBoat._rr(0.95, 0.85, cz, 0.14, 0.05), dy - 0.03), VmBoat._ry(VmBoat._rr(0.95, 0.85, cz, 0.14, 0.05), dy + 0.8), VmBoat._ry(VmBoat._rr(0.88, 0.45, cz - 0.17, 0.12, 0.03), dy + 0.98)], "boat_rhib_console", false, 0.035), hm, hc, Vector3.ZERO)
	k._box(m, Vector3(0.78, 0.05, 0.12), Vector3(0, dy + 0.9, cz + 0.27), "gunmetal_w", null, Vector3(0.48, 0, 0), false)
	k._box(m, Vector3(0.3, 0.016, 0.2), Vector3(-0.15, dy + 0.9, cz + 0.2), "glass", null, Vector3(0.48, 0, 0), false)
	VehicleCab.steering_wheel(k, m, Vector3(0.18, dy + 0.98, cz + 0.32), 0.165, Vector3(0.48, 0, 0), "rubber", null)
	k._box(m, Vector3(0.08, 0.1, 0.16), Vector3(0.5, dy + 0.85, cz + 0.2), "gunmetal_w")
	for i in 2:
		VmBoat._rod(k, m, Vector3(0.52, dy + 0.88, cz + 0.17 + i * 0.06), Vector3(0.52, dy + 1.06, cz + 0.24 + i * 0.06), 0.012, "gunmetal_w")
	# the smoked windscreen and its wings in their rubber seals
	VehicleGlazing.rectangle(k, m, Vector2(0.8, 0.42), Vector3(0, dy + 1.17, cz - 0.4), Vector3(0.42, 0, 0), false, Color(0.2, 0.24, 0.27), 0.014)
	VmBoat._rod(k, m, Vector3(-0.42, dy + 1.4, cz - 0.31), Vector3(0.42, dy + 1.4, cz - 0.31), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleGlazing.rectangle(k, m, Vector2(0.3, 0.36), Vector3(s * 0.44, dy + 1.15, cz - 0.28), (Basis.from_euler(Vector3(0.0, -s * 0.28, 0)) * Basis(Vector3.UP, PI / 2)).get_euler(), false, Color(0.2, 0.24, 0.27), 0.014)
		VmBoat._rod(k, m, Vector3(s * 0.42, dy + 1.4, cz - 0.31), Vector3(s * 0.45, dy + 0.98, cz - 0.15), 0.016, "gunmetal_w")
		# side lights on the console's shoulders, the team panel below them
		VehicleFittings.nav_light(k, m, Vector3(s * 0.48, dy + 0.72, cz - 0.2), Vector3(0.03, 0.06, 0.1), s)
		k._team_mark(m, team, Vector3(s * 0.48, dy + 0.4, cz + 0.05), Vector3(0.012, 0.18, 0.36))
	# the arch: two legs a side up to a platform with the radar, lights, whips.
	# Each side is one tube bent up from its front foot, along under the
	# platform's edge and down to its back foot, the feet bolted to the deck on
	# plates; a rail between the legs is clamped on halfway up.
	var ah := dy + 1.95
	var am := "plain"
	var ac := Color(0.5, 0.52, 0.53)
	for s: float in [-1.0, 1.0]:
		VehicleFrames.roll_bar(k, m, [[Vector3(s * 0.62, dy + 0.015, cz - 0.55), Vector3(s * 0.5, ah, cz - 0.05), Vector3(s * 0.5, ah, cz + 0.35), Vector3(s * 0.62, dy + 0.015, cz + 0.85)],
			[Vector3(s * 0.585, dy + 0.75, cz - 0.38), Vector3(s * 0.585, dy + 0.75, cz + 0.68), 0.025]], 0.035, am, ac)
		VehicleFittings.antenna(k, m, Vector3(s * 0.42, ah + 0.02, cz + 0.32), 0.0, Vector3(s * 0.06, 1.98, 0.23), 0.01, "gunmetal_w", null, "whip", Vector3(0.02, 0.025, 0.12))
	k._box(m, Vector3(1.06, 0.05, 0.5), Vector3(0, ah + 0.01, cz + 0.15), am, ac)
	# The radar's radome (a small-boat set's, 0.6 m across and 0.25 m tall): a
	# short upright base, chamfered at its foot where it's bolted down, the
	# cover on it tapering in over a well-rounded shoulder to a low crowned
	# top, and the split line between them. A tall straight wall under a flat
	# cap read as a drum.
	# (A wreck's stays the drum it was.)
	if k.wreck:
		k._cyl(m, 0.3, 0.3, 0.2, Vector3(0, ah + 0.14, cz + 0.12), Vector3.ZERO, "plain", Color(0.82, 0.82, 0.79), 18)
		VehicleMounts.radome(k, m, Vector3(0, ah + 0.24, cz + 0.12), Vector3(1, 0.25, 1) * 0.6, "plain", Color(0.82, 0.82, 0.79))
	else:
		var rd := [Vector2(0.27, 0.0), Vector2(0.29, 0.012), Vector2(0.3, 0.03), Vector2(0.3, 0.105), Vector2(0.296, 0.14), Vector2(0.287, 0.175),
			Vector2(0.268, 0.205), Vector2(0.235, 0.228), Vector2(0.17, 0.244), Vector2(0.08, 0.252), Vector2(0.0, 0.254)]
		k._add(m, VehicleProfiles.revolve(rd, 20, 40.0), "plain", Color(0.82, 0.82, 0.79), Vector3(0, ah + 0.035, cz + 0.12), Vector3(-PI / 2, 0, 0))
		var split := []
		for i in 21:
			var a := TAU * i / 20.0
			split.append(Vector3(0, ah + 0.14, cz + 0.12) + Vector3(cos(a), 0, sin(a)) * 0.3)
		VehicleBody.seam(k, m, split, 0.004)
	# the masthead light's pole runs up into the light's base
	VmBoat._rod(k, m, Vector3(0, ah + 0.03, cz + 0.36), Vector3(0, ah + 0.63, cz + 0.36), 0.018, am, ac)
	VehicleFittings.dome_light(k, m, Vector3(0, ah + 0.66, cz + 0.36), 0.04, Color(0.9, 0.9, 0.86))
	# a small ensign bent on to the pole under the light, flown aft over the
	# arch as a navy boat flies it underway (clear of the radome below)
	VehicleMarine.ensign(k, m, Vector3(0, ah + 0.6, cz + 0.385), team, 0.5, 0.28)
	VehicleFittings.searchlight(k, m, Vector3(0.36, ah + 0.13, cz - 0.08), Vector3.FORWARD, 0.09, 0.14, "", Vector3.ZERO, "gunmetal_w", null, 0.075)
	k._box(m, Vector3(0.12, 0.06, 0.04), Vector3(-0.32, ah + 0.07, cz - 0.05), "gunmetal_w")
	# The driver perches on the front of the first starboard seat to reach the wheel.
	var seat_z := cz + 1.3
	k.helm_seat = Vector3(0.31, VmBoat._top(VmBoat._station(p, VmBoat._u(p, seat_z))) + 0.69, seat_z - 0.26)
	# two rows of jockey seats, each with a grab bar
	for zr: Variant in [cz + 1.3, cz + 2.15]:
		var sy := VmBoat._top(VmBoat._station(p, VmBoat._u(p, zr)))
		for s: float in [-1.0, 1.0]:
			var x: float = s * 0.38
			if k.wreck:
				k._box(m, Vector3(0.34, 0.5, 0.5), Vector3(x, sy + 0.24, zr), hm, hc)
				VehicleCab.seat(k, m, Vector3(x, sy + 0.55, zr + 0.02), Vector3(0.36, 0.2, 0.6), Vector3.ZERO, Color(0.12, 0.12, 0.12), "rubber")
			else:
				# (upholstered in marine vinyl, a coated cloth that sheds the spray)
				VmBoat._jockey(k, m, Vector3(x, sy - 0.01, zr + 0.02), hc)
			for dx: float in [-0.13, 0.13]:
				VmBoat._rod(k, m, Vector3(x + dx, sy + 0.58, zr - 0.25), Vector3(x + dx, sy + 0.84, zr - 0.31), 0.015, "steel", VmBoat.STAINLESS)
			VmBoat._rod(k, m, Vector3(x - 0.13, sy + 0.84, zr - 0.31), Vector3(x + 0.13, sy + 0.84, zr - 0.31), 0.015, "steel", VmBoat.STAINLESS)
	# a seat box forward of the console with its cushion, the stern locker
	var by := VmBoat._top(VmBoat._station(p, VmBoat._u(p, -1.8)))
	k._box(m, Vector3(1.0, 0.44, 0.62), Vector3(0, by + 0.2, -1.8), hm, hc)
	VehicleCab.bench(k, m, Vector3(0, by + 0.46, -1.8), Vector3(0.96, 0.09, 0.58), Vector3.FORWARD, Vector3.ZERO, "plain_dark" if k.wreck else "coated", Color(0.12, 0.12, 0.12))
	var sy2 := VmBoat._top(VmBoat._station(p, VmBoat._u(p, 2.95)))
	VehicleEquipment.storage(k, m, Vector3(0, sy2 + 0.18, 2.95), Vector3(1.3, 0.4, 0.75), hm, hc.darkened(0.25))
	# bow: an anchor locker hatch hinged at its forward edge (laid on the deck
	# as it rises to the bow), a cleat and the towing eye on the stem
	var hst := VmBoat._station(p, 0.86)
	var hz := float(hst[0]) + 0.1
	var pitch := atan2(VmBoat._top(VmBoat._station(p, VmBoat._u(p, hz - 0.21))) - VmBoat._top(VmBoat._station(p, VmBoat._u(p, hz + 0.21))), 0.42)
	VehicleFittings.panel_hatch(k, m, Vector3(0, VmBoat._top(hst) + 0.01, hz), Vector3(0.5, 0.03, 0.42), hm, hc.darkened(0.1), -1.0, true, Vector3(pitch, 0, 0))
	var cst := VmBoat._station(p, 0.93)
	VmBoat._cleat(k, m, Vector3(0, VmBoat._top(cst), cst[0]))
	for s: float in [-1.0, 1.0]:
		VmBoat._cleat(k, m, Vector3(s * 0.8, VmBoat._sheer(p, 0.02), zt - 0.2), 0.0, 1.2)
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.62, VmBoat._stem(p, 0.62) - 0.04), 0.025, 0.05, Vector3.FORWARD, Vector3.RIGHT, "steel", VmBoat.STAINLESS)
	# twin outboards and the tie bar between them
	for s: float in [-1.0, 1.0]:
		VmBoat._bake(k, VmBoat._outboard(k, m, Vector3(s * 0.46, VmBoat._sheer(p, 0.0) + 0.02, zt + 0.04), 1.15, 0.78, "plain_dark", Color(0.12, 0.12, 0.125), "plain_dark", Color(0.1, 0.1, 0.105), "boat_rhib_ob"))
	VmBoat._rod(k, m, Vector3(-0.46, 0.9, zt + 0.02), Vector3(0.46, 0.9, zt + 0.02), 0.018, "gunmetal_w")
