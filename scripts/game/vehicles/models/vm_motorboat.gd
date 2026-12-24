class_name VmMotorboat
extends RefCounted
## civilian motorboat: one of VmBoat's models (VmBoat.build picks it by key).
## Conventions and shared parts as in VmBoat.


## A buoyancy vest left lying on a seat, front up: the nylon shell over its
## foam panels, the collar at its neck end, the zip down the middle and two
## webbing straps across it, each with its plastic buckle. `pos` is the
## middle of its underside, `yaw` turns it on the seat.
static func _life_jacket(k: VehicleModels, parent: Node3D, pos: Vector3, yaw: float, col: Color) -> void:
	var v := k._pivot(parent, pos)
	v.rotation.y = yaw
	# (the foam panels make it a soft pad, its corners rounded and its face
	# crowned, not a slab)
	k._add(v, VehicleProfiles.loft([VmBoat._ry(VmBoat._rnd(0.36, 0.46, 0.0, 0.07, 0.05), 0.0), VmBoat._ry(VmBoat._rnd(0.36, 0.46, 0.0, 0.07, 0.05), 0.03),
		VmBoat._ry(VmBoat._rnd(0.31, 0.41, 0.0, 0.055, 0.04), 0.05)], 50.0), "fabric", col, Vector3.ZERO)
	k._box(v, Vector3(0.3, 0.035, 0.09), Vector3(0, 0.06, -0.19), "fabric", col.darkened(0.12), Vector3.ZERO, false)
	k._box(v, Vector3(0.022, 0.006, 0.34), Vector3(0, 0.052, 0.04), "plain_dark", Color(0.1, 0.1, 0.1), Vector3.ZERO, false)
	for z: float in [-0.02, 0.13]:
		k._box(v, Vector3(0.372, 0.008, 0.032), Vector3(0, 0.051, z), "webbing", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
		k._box(v, Vector3(0.045, 0.014, 0.036), Vector3(0, 0.057, z), "plain_dark", Color(0.12, 0.12, 0.12), Vector3.ZERO, false)
	k._fold(v)


## The bimini top over a runabout's helm: acrylic canvas on three stainless
## bows that all pivot from one deck hinge a side, so the whole top folds
## aft. Most owners leave it up against the sun, the canvas crowned and
## slack between the bows, its valance hanging round the edge, two straps
## holding it back to the stern quarters; a third run with it folded down,
## the canvas zipped into its boot on the laid-back bows. The canvas comes
## in the usual chandlery colours, or matched to the hull's stripe.
static func _bimini(k: VehicleModels, m: Node3D, p: Dictionary, rng_seed: int, stripe: Color) -> void:
	var cloth: Color = [Color(0.13, 0.17, 0.27), Color(0.52, 0.48, 0.39), Color(0.11, 0.11, 0.115), stripe.darkened(0.2)][(rng_seed >> 2) % 4]
	var hz := 0.85  # the hinges, on the gunwale beside the helm bench
	var hst := VmBoat._station(p, VmBoat._u(p, hz))
	var hx := VmBoat._beam(hst) - 0.07
	var hy := VmBoat._top(hst)
	var top := 2.05
	var bows: Array[float] = [0.25, 0.85, 1.45]
	if (rng_seed >> 4) % 3 == 0:
		# folded: the bows laid back over the stern, the canvas in its boot
		var boot := Vector3(0, hy + 0.32, hz + 1.05)
		for s: float in [-1.0, 1.0]:
			for i in 3:
				VmBoat._rod(k, m, Vector3(s * hx, hy + 0.02, hz), Vector3(s * 0.8, boot.y - 0.02 + i * 0.03, boot.z - 0.06 + i * 0.05), 0.012, "steel", VmBoat.STAINLESS, 5)
			# the rear support it rests in, down to the quarter
			var qst := VmBoat._station(p, VmBoat._u(p, boot.z + 0.35))
			VmBoat._rod(k, m, Vector3(s * 0.8, boot.y - 0.05, boot.z), Vector3(s * (VmBoat._beam(qst) - 0.07), VmBoat._top(qst), boot.z + 0.35), 0.012, "steel", VmBoat.STAINLESS, 5)
		# (the boot: a zipped canvas sleeve round the folded top, its zip
		# along the top, pressed flat and wide by the bows and the cloth
		# folded in it: round, it stood up as a glossy sausage, its sheen one
		# hard line down its length)
		k._add(m, Res.capsule(0.085, 1.72, 10), "canvas", cloth, boot, Vector3(0, 0, PI / 2), Vector3(0.58, 1, 1.3))
		k._box(m, Vector3(1.5, 0.006, 0.014), boot + Vector3(0, 0.05, 0), "plain_dark", Color(0.08, 0.08, 0.08), Vector3.ZERO, false)
		return
	var corner: Array[float] = [top - 0.02, top + 0.02, top - 0.03]
	for b in 3:
		var z: float = bows[b]
		var y: float = corner[b] - 0.05
		var path := [Vector3(-hx, hy + 0.02, hz), Vector3(-0.76, y, z), Vector3(0.76, y, z), Vector3(hx, hy + 0.02, hz)]
		for i in path.size() - 1:
			VmBoat._rod(k, m, path[i], path[i + 1], 0.013, "steel", VmBoat.STAINLESS, 5)
	# the canvas: crowned across, slack between the bows, its valance turned
	# down along all four edges (columns and rows at the very edge drop)
	var xs: Array[float] = [-0.9, -0.86, -0.5, 0.0, 0.5, 0.86, 0.9]
	var zs: Array[float] = [0.18, 0.23, 0.55, 0.85, 1.15, 1.47, 1.52]
	var pts := PackedVector3Array()
	for j in zs.size():
		var z: float = zs[j]
		var v := clampf((z - 0.25) / 1.2, 0.0, 1.0)
		var ridge := lerpf(corner[0], corner[1], v * 2.0) if v < 0.5 else lerpf(corner[1], corner[2], v * 2.0 - 1.0)
		var sag := 0.025 * absf(sin(v * TAU))
		for i in xs.size():
			var x: float = xs[i]
			var y := ridge + 0.06 * (1.0 - x * x / 0.74) - sag * (1.0 - absf(x) / 0.9)
			if i == 0 or i == xs.size() - 1 or j == 0 or j == zs.size() - 1:
				y -= 0.08
			pts.append(Vector3(x, y, z))
	k._add(m, VehicleMarine.cloth("boat_mb_bimini", pts, xs.size(), zs.size()), "canvas", cloth, Vector3.ZERO)
	# the straps back to the stern quarters that hold it up against the wind
	for s: float in [-1.0, 1.0]:
		var qst := VmBoat._station(p, VmBoat._u(p, 2.3))
		VehicleCloth.strap(k, m, [Vector3(s * 0.82, corner[2] - 0.06, 1.5), Vector3(s * (VmBoat._beam(qst) - 0.07), VmBoat._top(qst) + 0.02, 2.3)], 0.025, cloth.darkened(0.3), Vector3(1, 0, 0))


## A small open centre-console runabout: a white V-hull with a coloured stripe
## and rub rail, a short foredeck with a bow rail, the console with its wrap
## windscreen, a helm bench and a stern bench, a 115 hp outboard.
static func build(k: VehicleModels, rng_seed: int, team := -1) -> void:
	var m := k.root
	var p := VmBoat.MOTORBOAT
	var hm := "plain"
	var white := Color(0.86, 0.86, 0.83)
	var stripe: Color = [Color(0.16, 0.24, 0.38), Color(0.42, 0.14, 0.12), Color(0.15, 0.33, 0.33), Color(0.18, 0.28, 0.42)][rng_seed % 4]
	var vinyl := Color(0.86, 0.84, 0.78)
	var sole := 0.4
	var t := 0.06
	var zt: float = p["z0"]
	var zf := -1.5  # where the foredeck starts
	var uf := VmBoat._u(p, zf)
	var aft := VmBoat._hull(p, 0.0, uf)
	var fwd := VmBoat._hull(p, uf, 1.0)
	var all := VmBoat._hull(p)
	k._add(m, VmBoat._band_mesh(aft, -9.0, sole), hm, white, Vector3.ZERO)
	k._add(m, VmBoat._band_mesh(fwd, -9.0, 9.0, 0.05), hm, white, Vector3.ZERO)
	for s: float in [-1.0, 1.0]:
		# topsides round the cockpit, in two runs so they keep the chine
		var lo := []
		var hi := []
		for st: Variant in aft:
			var side: Array = st[1]
			var cy := maxf(float(side[3]), sole)
			lo.append(VmBoat._skin(st, sole, cy, 0.0, t, s))
			hi.append(VmBoat._skin(st, cy, 99.0, 0.0, t, s))
		k._add(m, VmBoat._faired(lo), hm, white, Vector3.ZERO)
		k._add(m, VmBoat._faired(hi), hm, white, Vector3.ZERO)
		# the stripe, the rub rail under the sheer, spray rails on the bottom
		var sa := []
		var rail := []
		var chine := []
		var sp1 := []
		var sp2 := []
		for st: Variant in all:
			var side: Array = st[1]
			var ys := VmBoat._top(st)
			var z: float = st[0]
			sa.append(VmBoat._skin(st, ys - 0.25, ys - 0.15, 0.005, 0.03, s))
			rail.append(Vector3(s * (VmBoat._beam(st) + 0.012), ys - 0.03, z))
			if z > -2.6:
				var kp := Vector2(side[0], side[1])
				var cp := Vector2(side[2], side[3])
				chine.append(Vector3(s * (cp.x + 0.012), cp.y - 0.006, z))
				var q1 := kp.lerp(cp, 0.38)
				var q2 := kp.lerp(cp, 0.7)
				sp1.append(Vector3(s * q1.x, q1.y - 0.006, z))
				sp2.append(Vector3(s * q2.x, q2.y - 0.006, z))
		k._add(m, VmBoat._faired(sa), "plain", stripe, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_mb_rail%d" % int(s), rail, 0.02, 0.026), "rubber", Color(0.12, 0.12, 0.12), Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_mb_chine%d" % int(s), chine, 0.022, 0.01), hm, white, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_mb_sp1%d" % int(s), sp1, 0.018, 0.012), hm, white, Vector3.ZERO)
		k._add(m, VmBoat._strip("boat_mb_sp2%d" % int(s), sp2, 0.018, 0.012), hm, white, Vector3.ZERO)
	# the transom above the sole, notched for the motor, and the splash well
	k._add(m, VmBoat._slab(p, "boat_mb_tr_lo", zt - 0.07, zt, sole - 0.01, 0.7), hm, white, Vector3.ZERO)
	var ta := VmBoat._station(p, VmBoat._u(p, zt - 0.07))
	var tb := VmBoat._station(p, 0.0)
	for s: float in [-1.0, 1.0]:
		k._add(m, VehicleModels.solid([VmBoat._skin(ta, 0.7, 99.0, 0.0, 0.72, s), VmBoat._skin(tb, 0.7, 99.0, 0.0, 0.72, s)], "boat_mb_tr_hi%d" % int(s)), hm, white, Vector3.ZERO)
	k._add(m, VmBoat._slab(p, "boat_mb_well", zt - 0.46, zt - 0.06, sole - 0.01, 0.62, 0.02), hm, white, Vector3.ZERO)
	k._add(m, VmBoat._slab(p, "boat_mb_bulk", zt - 0.5, zt - 0.44, sole - 0.01, 0.84, 0.02), hm, white, Vector3.ZERO)
	# the stern bench in front of it: its moulded base, the cushion and backrest
	k._add(m, VmBoat._slab(p, "boat_mb_bench", zt - 0.95, zt - 0.5, sole - 0.01, 0.68, 0.03), hm, white, Vector3.ZERO)
	VehicleCab.bench(k, m, Vector3(0, 0.72, zt - 0.73), Vector3(1.55, 0.08, 0.42), Vector3.FORWARD, Vector3(0.03, 0.26, 0.08), "canvas_white", vinyl, 0.0, false, 0.12, 0.02)
	# the centre console: a sloped dash, a wrap windscreen, wheel and throttle
	var cz := -0.25
	k._add(m, VehicleModels.solid([VmBoat._ry(VmBoat._rr(0.76, 0.72, cz, 0.1, 0.03), sole - 0.01), VmBoat._ry(VmBoat._rr(0.76, 0.72, cz, 0.1, 0.03), 0.98), VmBoat._ry(VmBoat._rr(0.7, 0.38, cz - 0.15, 0.08, 0.02), 1.14)], "boat_mb_console", false, 0.03), hm, white, Vector3.ZERO)
	k._box(m, Vector3(0.72, 0.04, 0.4), Vector3(0, 1.15, cz - 0.15), hm, white.darkened(0.1))
	# the windscreen: a raked front pane and two side wings, framed, a grab rail on top
	var smoke := Color(0.2, 0.24, 0.27)
	VehicleGlazing.rectangle(k, m, Vector2(0.6, 0.32), Vector3(0, 1.276, -0.496), Vector3(0.55, 0, 0), false, smoke, 0.012)
	VmBoat._rod(k, m, Vector3(-0.31, 1.41, -0.41), Vector3(0.31, 1.41, -0.41), 0.016, "gunmetal_w")
	for s: float in [-1.0, 1.0]:
		VehicleGlazing.rectangle(k, m, Vector2(0.24, 0.25), Vector3(s * 0.33, 1.27, -0.4), (Basis.from_euler(Vector3(0.0, -s * 0.22, 0)) * Basis(Vector3.UP, PI / 2)).get_euler(), false, smoke, 0.012)
		VmBoat._rod(k, m, Vector3(s * 0.31, 1.41, -0.41), Vector3(s * 0.31, 1.14, -0.58), 0.016, "gunmetal_w")
		VmBoat._rod(k, m, Vector3(s * 0.31, 1.41, -0.41), Vector3(s * 0.35, 1.15, -0.27), 0.014, "steel", VmBoat.STAINLESS)
	var dash := Vector3(0.46, 0, 0)  # the dash panel's tilt
	k._box(m, Vector3(0.26, 0.016, 0.15), Vector3(-0.12, 1.07, -0.06), "glass", null, dash, false)
	VehicleCab.steering_wheel(k, m, Vector3(0.12, 1.16, 0.03), 0.165, dash, "rubber", null)
	VmBoat._rod(k, m, Vector3(0.12, 1.06, -0.03), Vector3(0.12, 1.16, 0.03), 0.02, "gunmetal_w")
	k._add(m, Res.sphere(0.05, 10), "glass", null, Vector3(0.0, 1.16, -0.48))
	k._box(m, Vector3(0.08, 0.1, 0.16), Vector3(0.41, 0.98, -0.05), "gunmetal_w")
	VmBoat._rod(k, m, Vector3(0.43, 1.0, -0.05), Vector3(0.43, 1.18, 0.02), 0.012, "steel", VmBoat.STAINLESS)
	k._add(m, Res.sphere(0.025, 8), "rubber", null, Vector3(0.43, 1.19, 0.03))
	# a seat on a cool box in front of the console, the helm bench behind it
	k._box(m, Vector3(0.6, 0.34, 0.42), Vector3(0, sole + 0.17, -0.9), hm, white)
	VehicleCab.bench(k, m, Vector3(0, sole + 0.38, -0.9), Vector3(0.62, 0.08, 0.44), Vector3.FORWARD, Vector3.ZERO, "canvas_white", vinyl)
	k._box(m, Vector3(0.88, 0.42, 0.48), Vector3(0, sole + 0.21, 0.72), hm, white)
	VehicleCab.bench(k, m, Vector3(0, sole + 0.46, 0.72), Vector3(0.92, 0.09, 0.5), Vector3.FORWARD, Vector3(0.035, 0.36, 0.09), "canvas_white", vinyl, 0.0, false, 0.18, 0.045)
	# a life jacket thrown on the stern bench, on some boats a second on the
	# cool-box seat; every boat carries them, in whichever colour its owner
	# bought (a wreck's have burned)
	if not k.wreck:
		var vests: Array[Color] = [Color(0.92, 0.4, 0.08), Color(0.78, 0.17, 0.1), Color(0.86, 0.68, 0.1)]
		_life_jacket(k, m, Vector3(-0.2, sole + 0.505, 0.715), 0.15, vests[rng_seed % 3])
		if (rng_seed >> 1) % 2 == 0:
			_life_jacket(k, m, Vector3(0.03, sole + 0.42, -0.9), PI / 2 + 0.1, vests[(rng_seed + 1) % 3])
	VmBoat._rod(k, m, Vector3(-0.44, sole + 0.93, 1.03), Vector3(0.44, sole + 0.93, 1.03), 0.014, "steel", VmBoat.STAINLESS)
	for s: float in [-1.0, 1.0]:
		VmBoat._rod(k, m, Vector3(s * 0.44, sole + 0.93, 1.03), Vector3(s * 0.44, sole + 0.45, 0.98), 0.014, "steel", VmBoat.STAINLESS)
	if not k.wreck:
		_bimini(k, m, p, rng_seed, stripe)
	# the bow rail on its stanchions
	var rp := []
	for u: Variant in [uf + 0.03, 0.8, 0.86, 0.91, 0.95, 0.98]:
		var st := VmBoat._station(p, u)
		rp.append(Vector3(maxf(VmBoat._beam(st) - 0.08, 0.0), VmBoat._top(st) + 0.38, st[0]))
	var tip := VmBoat._station(p, 0.995)
	rp.append(Vector3(0, VmBoat._top(tip) + 0.36, float(tip[0]) - 0.02))
	for s: float in [-1.0, 1.0]:
		for i in rp.size() - 1:
			var a: Vector3 = rp[i]
			var b: Vector3 = rp[i + 1]
			VmBoat._rod(k, m, Vector3(s * a.x, a.y, a.z), Vector3(s * b.x, b.y, b.z), 0.014, "steel", VmBoat.STAINLESS)
		for i: int in [0, 2, 4]:
			var a: Vector3 = rp[i]
			VmBoat._rod(k, m, Vector3(s * a.x, a.y, a.z), Vector3(s * a.x, a.y - 0.38, a.z), 0.013, "steel", VmBoat.STAINLESS)
	var tp: Vector3 = rp[rp.size() - 1]
	VmBoat._rod(k, m, tp, tp - Vector3(0, 0.36, -0.02), 0.013, "steel", VmBoat.STAINLESS)
	# cleats, a bow navigation light, the stern light's pole
	var bst := VmBoat._station(p, 0.86)
	VmBoat._cleat(k, m, Vector3(0, VmBoat._top(bst) + 0.04, bst[0]))
	# the bow line made off on it, its tail coiled down on the foredeck
	var lz := float(bst[0]) + 0.3
	VehicleMarine.line_coil(k, m, Vector3(0.04, VmBoat._top(bst) + 0.07, bst[0]), Vector3(0.26, VmBoat._top(VmBoat._station(p, VmBoat._u(p, lz))) + 0.025, lz), 0.12, 0.008, Color(0.82, 0.8, 0.74))
	for s: float in [-1.0, 1.0]:
		for z: Variant in [zt - 0.3, 0.2]:
			var st := VmBoat._station(p, VmBoat._u(p, z))
			VmBoat._cleat(k, m, Vector3(s * (VmBoat._beam(st) - 0.035), VmBoat._top(st), z), 0.0, 0.8)
	var nst := VmBoat._station(p, 0.965)
	for s: float in [-1.0, 1.0]:
		VehicleFittings.nav_light(k, m, Vector3(s * 0.025, VmBoat._top(nst) + 0.06, float(nst[0]) + 0.05), Vector3(0.045, 0.05, 0.08), s)
	var lst := VmBoat._station(p, VmBoat._u(p, zt - 0.2))
	var lx := -(VmBoat._beam(lst) - 0.035)
	VmBoat._rod(k, m, Vector3(lx, VmBoat._top(lst), zt - 0.2), Vector3(lx, VmBoat._top(lst) + 1.0, zt - 0.2), 0.014, "steel", VmBoat.STAINLESS)
	VehicleFittings.dome_light(k, m, Vector3(lx, VmBoat._top(lst) + 1.03, zt - 0.2), 0.04, Color(0.9, 0.9, 0.86))
	# the flag of whoever has her now, tied on under the stern light
	VehicleMarine.ensign(k, m, Vector3(lx, VmBoat._top(lst) + 0.97, zt - 0.18), team, 0.45, 0.28)
	# a non-skid sole between the topsides
	var sr := []
	for st: Variant in aft:
		var x := maxf(VmBoat._hw(st[1], sole) - t - 0.012, 0.02)
		sr.append(VmCore.ring_z([x, sole - 0.01, x, sole + 0.01, -x, sole + 0.01, -x, sole - 0.01], st[0]))
	k._add(m, VehicleModels.solid(sr, "boat_mb_sole"), "nonslip", Color(0.7, 0.7, 0.68), Vector3.ZERO)
	# two fenders stowed on the sole, a VHF whip on the console
	for f: Variant in [[-0.62, 1.45, 0.25], [-0.46, 1.5, 0.0]]:
		var fz: float = f[1]
		VehicleMarine.fender(k, m, Vector3(f[0], sole + 0.085, fz), 0.075, 0.46, Vector3(PI / 2, f[2], 0), white, stripe)
	k._cyl(m, 0.025, 0.03, 0.08, Vector3(-0.39, 1.0, -0.05), Vector3.ZERO, "gunmetal_w", null, 8, false)
	VmBoat._rod(k, m, Vector3(-0.39, 1.04, -0.05), Vector3(-0.42, 2.45, 0.12), 0.011, "plain", Color(0.85, 0.85, 0.82), 5)
	# the bow eye and the registration number on both bows
	VehicleMarine.bow_eye(k, m, Vector3(0, 0.56, VmBoat._stem(p, 0.56) - 0.03), 0.022, 0.045, Vector3.FORWARD, Vector3.RIGHT, "steel", VmBoat.STAINLESS)
	# (a state's letters and her number, three inches high: on a wreck the
	# paint has burned off with it)
	var reg := VehicleMarkings.craft_number(rng_seed, 2, 4)
	for s: float in [-1.0, 1.0]:
		VmBoat._lettering(k, m, p, s, reg, -1.72, 0.1, 0.076, stripe.darkened(0.3))
	# 115 hp outboard on the transom notch
	VmBoat._bake(k, VmBoat._outboard(k, m, Vector3(0, 0.71, zt + 0.04), 0.92, 0.66, "plain", Color(0.86, 0.86, 0.84), "plain", Color(0.7, 0.7, 0.69), "boat_mb_ob"))
	# the PKM it's armed with: on a pintle stepped into the foredeck, where the
	# gunner can kneel behind it, its 100-round box hung on the right (a PK
	# feeds from the right and throws its links and cases out to the left)
	var pz := -1.72
	var pk_deck := VmBoat._top(VmBoat._station(p, VmBoat._u(p, pz)))
	var pk_base := Vector3(0, pk_deck, pz)
	var pk_head := pk_base + Vector3(0, 0.56, 0)
	var pk := k._pivot(m, pk_head)
	k.turret = pk
	# (the round post turns in its socket with the gun, the cradle on top)
	VehicleMounts.pintle(k, pk, pk_base - pk_head, Vector3.ZERO, "gunmetal_w", null, Vector2(0.026, 0.034), Vector2(0.08, 0.13))
	var pk_muzzle := VehicleWeapons.mmg(k, pk, Vector3.ZERO, Vector3(0, 0, -0.98), 1.0, 1.0, true, "gunmetal_w", Color(0.3, 0.3, 0.26), true)
	k.mg_tip = k._tip(pk, pk_muzzle + Vector3(0, 0, -0.02))
