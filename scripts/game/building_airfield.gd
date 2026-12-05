class_name BuildingAirfield
extends RefCounted
## A forward helipad and what's round it: the pad (a regular army's of
## aluminium landing mat, a militia's an old concrete slab), the touchdown
## circle and H painted on it, its edge lights, tie-downs and chocks, the
## windsock, the fuel and the fire point, and the bed of gravel it was laid
## on. In a kit standing on the ground (y = 0). A pad on a slope is laid to
## the ground's fall and its bed made up to the ground round it, and what
## stands round it stands on the ground (`ground`: the height of the ground
## at a point in the kit's frame; level without one).
##
## The pad's top (its panels or bays and their joints, the paint, the wear,
## the stains and the dust) is drawn by its surface's pattern in the pad's
## own frame (Mats "landing_mat", "pad_concrete"), so what is built here is
## what stands proud of it.

const WHITE := Color(0.86, 0.86, 0.82)
const SOCK := Color(0.86, 0.44, 0.2)  # (the orange a season of sun leaves)
## Where the fuel hose comes onto the pad, in the pad's frame: the patterns
## stain the pad round it (Mats.SURFACE_SHADER, LANDING_MAT and PAD_CONCRETE).
const NOZZLE := Vector3(-4.2, 0, -1.6)
## The windsock: a standard sock, 0.9 m across its throat and 3.6 m long, in
## five bands, on a mast that holds its throat well clear of a man's head.
const SOCK_LENGTH := 3.6
const SOCK_THROAT := 0.45
const MAST := 5.0

static var _meshes := {}
static var _bank: ShaderMaterial
## Where a tie-down chain (_chain_mesh) ends, from the ring it's shackled to.
const CHAIN_END := Vector3(1.2, 0, -0.027)


## A helipad `size` square (returns where its flag's hoist is). `wind_local`
## is the wind in the kit's frame: the sock flies with it.
static func helipad(k: BuildingKit, size: Vector3, team: int, rng: RandomNumberGenerator, wind_local := Vector3.RIGHT, ground := Callable()) -> Vector3:
	var hs := size.x * 0.5
	var g := func(p: Vector3) -> float:
		return float(ground.call(p)) if ground.is_valid() else 0.0
	# The pad is laid to the ground's fall under it (a forward pad is graded,
	# not levelled: it keeps the site's degree or two), and lifted wherever the
	# ground humps above that, so the mat never sinks into it.
	var c00: float = g.call(Vector3(-hs, 0, -hs))
	var c10: float = g.call(Vector3(hs, 0, -hs))
	var c01: float = g.call(Vector3(-hs, 0, hs))
	var c11: float = g.call(Vector3(hs, 0, hs))
	var fall := Vector2(c10 + c11 - c00 - c01, c01 + c11 - c00 - c10) / (4.0 * hs)
	var lift := 0.0
	for zi in 5:
		for xi in 5:
			var q := Vector3((xi - 2) * hs * 0.5, 0, (zi - 2) * hs * 0.5)
			lift = maxf(lift, float(g.call(q)) - q.x * fall.x - q.z * fall.y)
	lift = minf(lift, 0.2)
	var plane := func(p: Vector3) -> float:
		return lift + p.x * fall.x + p.z * fall.y
	var pk := k.moved(Transform3D(Basis(Quaternion(Vector3.UP, Vector3(-fall.x, 1.0, -fall.y).normalized())), Vector3(0, lift, 0)))
	var army := team != 1
	# the pad, and the bed it was laid on out to the ground round it: the
	# mat's ramps come down onto the gravel, the slab stands a little proud
	var top := 0.038 if army else 0.1
	var edge := hs + 0.3 if army else hs
	var lip := 0.004 if army else 0.02
	if army:
		_mat(pk, hs)
	else:
		_slab(pk, hs, rng)
	var bed := _bed(edge, lip, g, plane, rng)
	k.part(bed[0], "gravel", Transform3D.IDENTITY, Color(0.34, 0.32, 0.29) if army else Color(0.33, 0.3, 0.25), false)
	k.part(bed[1], "earth", Transform3D.IDENTITY, Color(0.33, 0.29, 0.235), false)
	# what a thing set down round the pad stands on (in the kit's frame):
	# the pad, its ramps, its bed, or out past that the ground
	var lie := func(p: Vector3) -> Vector3:
		var m := maxf(absf(p.x), absf(p.z))
		var y := 0.0
		if m < hs:
			y = float(plane.call(p)) + top
		elif m < edge:
			y = float(plane.call(p)) + top * (edge - m) / (edge - hs)
		else:
			var on_edge := Vector3(clampf(p.x, -edge, edge), 0, clampf(p.z, -edge, edge))
			y = lerpf(float(plane.call(on_edge)) + lip, float(g.call(p)) + 0.015, smoothstep(0.0, 1.1, m - edge))
		return Vector3(p.x, y, p.z)
	# edge lights round it (a militia's only at the middle of each side), and
	# on the mat tie-down rings let in round the circle
	for i in 8:
		if not army and i % 2 == 1:
			continue
		var dir := Vector3(cos(TAU * i / 8.0), 0, sin(TAU * i / 8.0))
		_edge_light(k, lie.call(dir * (edge + 0.4) / maxf(absf(dir.x), absf(dir.z))))
	if army:
		for i in 6:
			var a := TAU * (i + 0.5) / 6.0
			var at := Vector3(cos(a) * 2.6, top, sin(a) * 2.6)
			pk.cyl(0.075, 0.075, 0.006, at + Vector3(0, 0.001, 0), "steel", Color(0.3, 0.3, 0.29), Vector3.ZERO, 10, false)
			pk.part(BuildingKit.ring(0.03, 0.048), "steel", Transform3D(Basis.IDENTITY, at + Vector3(0, 0.008, 0)), Color(0.5, 0.5, 0.48), false)
			# two of them with their tie-down chains still shackled on, the
			# rest of each lying where it was dropped when the aircraft left
			if i % 3 == 1:
				var lay := Transform3D(Basis(Vector3.UP, -a - 0.9 - 0.5 * (i - 1)), at)
				pk.part(_chain_mesh(), "galvanised", lay, Color(0.4, 0.4, 0.38), false)
				pk.block(Vector3(0.1, 0.03, 0.05), lay * CHAIN_END + Vector3(0, 0.012, 0), "steel", Color(0.28, 0.28, 0.27), Vector3(0, -a - 0.4, 0), false)
	else:
		# a militia marks its edge with old tyres, stood on their treads half
		# sunk in the ground and painted white (the paint long since flaking):
		# one at each corner and two along each side
		for side in 4:
			var turn := Basis(Vector3.UP, -side * PI * 0.5)
			for along: float in [-hs - 0.45, -hs / 3.0, hs / 3.0]:
				_tyre(k, lie.call(turn * Vector3(along, 0, -hs - 0.6)), -side * PI * 0.5 + rng.randf_range(-0.15, 0.15), rng)
	# the windsock off one corner, the flag off the opposite one
	windsock(k, lie.call(Vector3(hs + 1.25, 0, -hs - 1.25)), wind_local, rng, not army)
	# the fuel off one side, its hose run onto the pad to the nozzle laid
	# there on its drip pan, and the fire point across from it
	var nozzle: Vector3 = lie.call(NOZZLE)
	_nozzle(pk, NOZZLE + Vector3(0, top, 0))
	if army:
		# (the pit level, at the height of its highest corner: on a slope
		# its berm runs down into the ground below)
		var pit: Vector3 = fuel_pit(hs)[0]
		var pit_y := -INF
		for corner: Vector3 in [Vector3(-0.9, 0, -1.45), Vector3(0.9, 0, -1.45), Vector3(-0.9, 0, 1.45), Vector3(0.9, 0, 1.45)]:
			pit_y = maxf(pit_y, (lie.call(pit + corner) as Vector3).y)
		var outlet := bladder(k, Vector3(pit.x, pit_y, pit.z), -PI * 0.5, rng)
		# the pump past the pit's end, the hose from the tank up out of the
		# pit over its bank (pit_lie: the bank's height there) to it, and on
		# from it to the nozzle at the pad's edge
		var pit_lie := func(q: Vector3) -> Vector3:
			var d := Vector2(absf(q.x - pit.x) - 0.9, absf(q.z - pit.z) - 1.45)
			var out := Vector2(maxf(d.x, 0.0), maxf(d.y, 0.0)).length() + minf(maxf(d.x, d.y), 0.0)
			var bank := 0.6 * sin(clampf(out / 0.46, 0.0, 1.0) * PI * 0.5) if out < 0.46 else 0.6 * (1.0 - smoothstep(0.46, 0.95, out))
			var under: Vector3 = lie.call(q)
			return Vector3(q.x, maxf(under.y, pit_y + (0.03 if out < 0.0 else bank + 0.04)), q.z)
		var pump := fuel_pump(k, lie.call(Vector3(pit.x + 0.3, 0, pit.z + 3.4)), rng)
		_hose(k, [outlet, Vector3(pit.x, 0, pit.z + 1.9), Vector3(pit.x - 0.1, 0, pit.z + 2.7), pump[0]], pit_lie)
		_hose(k, [pump[1], Vector3(-hs - 0.6, 0, -0.95), Vector3(-hs + 0.3, 0, -1.3), nozzle + Vector3(0.25, 0, 0.15)], lie)
		# the grounding rod the pump is bonded to, driven in beside it, its
		# cable clamped on (static, before any fuel moves)
		var rod: Vector3 = lie.call(Vector3(pit.x + 1.15, 0, pit.z + 4.1))
		k.cyl(0.009, 0.009, 0.42, rod + Vector3(0, 0.21, 0), "steel", Color(0.6, 0.36, 0.2), Vector3.ZERO, 6, false)
		k.block(Vector3(0.04, 0.05, 0.04), rod + Vector3(0, 0.36, 0), "steel", Color(0.45, 0.4, 0.3), Vector3.ZERO, false)
		BuildingWire.cable(k, rod + Vector3(0, 0.36, 0), pump[0] + Vector3(0.15, -0.06, 0.2), 0.14, 0.006, "rubber", Color(0.32, 0.42, 0.12))
		extinguisher_cart(k, lie.call(Vector3(hs + 0.95, 0, hs - 2.2)), -PI * 0.5 + rng.randf_range(-0.2, 0.2))
	else:
		var pump := drums(k, lie.call(Vector3(-hs - 1.25, 0, -2.4)), rng)
		_hose(k, [pump, Vector3(-hs - 0.35, 0, -1.55), Vector3(-hs + 0.3, 0, -1.45), nozzle + Vector3(0.25, 0, 0.15)], lie)
		_fire_point(k, lie.call(Vector3(hs + 0.9, 0, hs - 2.0)), rng)
	# chocks waiting by the pad's edge, a rope between them
	var chock := Vector3(-hs + 0.75, top, hs - 1.0)
	for i in 2:
		var cp := chock + Vector3(i * 0.55, 0, rng.randf_range(-0.1, 0.1))
		if army:
			pk.prism(Vector3(0.36, 0.15, 0.2), cp + Vector3(0, 0.075, 0), "paint", Color(0.78, 0.64, 0.12), Vector3(0, PI * 0.5 + rng.randf_range(-0.3, 0.3), 0), false)
		else:
			pk.prism(Vector3(0.34, 0.14, 0.18), cp + Vector3(0, 0.07, 0), "wood_dark", Color(0.34, 0.27, 0.19), Vector3(0, PI * 0.5 + rng.randf_range(-0.4, 0.4), 0), false)
	BuildingWire.cable(pk, chock + Vector3(0.12, 0.1, 0), chock + Vector3(0.45, 0.1, 0), 0.05, 0.008, "canvas", Color(0.5, 0.46, 0.34))
	return BuildingFittings.flagpole(k, lie.call(Vector3(-hs - 1.0, 0, hs + 1.0)), 4.2, Color(0.7, 0.7, 0.68))


# --- the pad ---------------------------------------------------------------------------

## AM-2 landing mat over the pad (its panels, joints, paint and wear are the
## pattern's): 38 mm of it on its membrane, a tapered ramp panel along every
## edge in lengths, staked down through its flange at each join, a corner
## piece at each corner.
static func _mat(k: BuildingKit, hs: float) -> void:
	k.plate(Vector3(hs * 2.0, 0.038, hs * 2.0), Vector3(0, 0.019, 0), "landing_mat", null, Vector3.ZERO, false)
	var length := hs * 0.4
	for side in 4:
		var e := k.moved(Transform3D(Basis(Vector3.UP, side * PI * 0.5), Vector3.ZERO))
		for i in 5:
			e.part(BuildingKit.plain(Vector3(length - 0.012, 0.012, 0.306)), "landing_mat", Transform3D(Basis(Vector3.RIGHT, 0.125), Vector3(-hs + (i + 0.5) * length, 0.013, hs + 0.152)), null, false)
		for i in 6:
			e.block(Vector3(0.06, 0.022, 0.06), Vector3(-hs + i * length, 0.016, hs + 0.24), "steel", Color(0.27, 0.27, 0.26), Vector3(0, 0.4, 0), false)
		e.part(BuildingKit.plain(Vector3(0.29, 0.012, 0.29)), "landing_mat", Transform3D(Basis(Vector3(1, 0, -1).normalized(), 0.09), Vector3(hs + 0.15, 0.012, hs + 0.15)), null, false)


## An old concrete slab `hs` from its middle each way, 0.1 m proud and its
## foot well down, its edge broken back in a few places: earth and broken
## concrete lie in the bites (its bays, joints, cracks, patches and paint are
## the pattern's; the grass grows up to its edge, Grass._blocked_job).
static func _slab(k: BuildingKit, hs: float, rng: RandomNumberGenerator) -> void:
	const TOP := 0.1
	const FOOT := -0.4
	const STEP := 0.25  # (along a sound edge; a broken one in steps of 5 cm)
	# the edge, round the slab: [where it is, the way in, how far its arris
	# is broken back]
	var outline: Array = []
	var bites: Array = []
	for side in 4:
		var turn := Basis(Vector3.UP, -side * PI * 0.5)
		var inward := turn * Vector3.BACK
		var here: Array = []
		for b in rng.randi_range(2, 3):
			here.append(Vector3(rng.randf_range(-hs + 0.3, hs - 0.9), rng.randf_range(0.3, 0.85), rng.randf_range(0.1, 0.42)))
		var phase := rng.randf() * TAU
		var t := -hs
		while t < hs - 0.001:
			var inset := 0.0
			var broken := 0.0
			for b: Vector3 in here:
				var d := absf(t - b.x) / b.y
				if d < 1.0:
					# (broken away in a rounded scallop, ragged along it where
					# lumps came out with it)
					var rag := 1.0 + 0.16 * sin(t * 41.0 + phase) + 0.1 * sin(t * 97.0 + phase * 2.0)
					inset = maxf(inset, b.z * (1.0 - d * d) * rag)
				broken = maxf(broken, 1.0 - smoothstep(0.85, 1.15, d))
			var q := turn * Vector3(t, 0, -hs + inset)
			outline.append([q, inward, lerpf(0.006, 0.035, broken)])
			t += lerpf(STEP, 0.05, broken)
		for b: Vector3 in here:
			bites.append([turn * Vector3(b.x, 0, -hs + b.z * 0.4), turn, b])
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var count := outline.size()
	for i in count:
		var a: Vector3 = outline[i][0]
		var b: Vector3 = outline[(i + 1) % count][0]
		# the top, out to where its arris is broken back, then the arris
		# rounded down to the edge, and the edge's face to the foot
		var ai: Vector3 = a + (outline[i][1] as Vector3) * float(outline[i][2])
		var bi: Vector3 = b + (outline[(i + 1) % count][1] as Vector3) * float(outline[(i + 1) % count][2])
		var drop_a := float(outline[i][2]) * 1.4
		var drop_b := float(outline[(i + 1) % count][2]) * 1.4
		_tri(v, nrm, Vector3(0, TOP, 0), ai + Vector3(0, TOP, 0), bi + Vector3(0, TOP, 0), Vector3.UP)
		var out := Vector3(b.z - a.z, 0, a.x - b.x).normalized()
		if out.dot(a + b) < 0.0:
			out = -out
		var arris := (out + Vector3.UP).normalized()
		_tri(v, nrm, ai + Vector3(0, TOP, 0), bi + Vector3(0, TOP, 0), b + Vector3(0, TOP - drop_b, 0), arris)
		_tri(v, nrm, ai + Vector3(0, TOP, 0), b + Vector3(0, TOP - drop_b, 0), a + Vector3(0, TOP - drop_a, 0), arris)
		_tri(v, nrm, a + Vector3(0, TOP - drop_a, 0), b + Vector3(0, TOP - drop_b, 0), b + Vector3(0, FOOT, 0), out)
		_tri(v, nrm, a + Vector3(0, TOP - drop_a, 0), b + Vector3(0, FOOT, 0), a + Vector3(0, FOOT, 0), out)
	k.part(_commit(v, nrm), "pad_concrete", Transform3D.IDENTITY, null, true)
	# in each bite, the earth it broke away to and a lump or two of it
	for bite: Array in bites:
		var at: Vector3 = bite[0]
		var turn: Basis = bite[1]
		var b: Vector3 = bite[2]
		# (the earth it broke away to lies a hand below the slab's foot there,
		# so the broken face shows the slab's whole thickness)
		k.part(Res.dome(1.0, 10), "earth", Transform3D(turn * Basis.from_scale(Vector3(b.y * 0.95, 0.05, b.z * 0.9 + 0.12)), at + Vector3(0, -0.11, 0)), Color(0.27, 0.23, 0.18), false)
		for j in rng.randi_range(1, 3):
			# a broken-off piece the slab's thickness, lying tipped half on its
			# side off the edge
			# (dirty from where they've lain, their broken faces the darker stone)
			var w := rng.randf_range(0.18, 0.36)
			var tip := rng.randf_range(0.5, 1.1) * (1.0 if rng.randf() < 0.5 else -1.0)
			k.block(Vector3(w, 0.14, w * rng.randf_range(0.55, 0.85)), at + turn * Vector3(rng.randf_range(-b.y, b.y) * 0.7, 0.0, -rng.randf_range(0.2, 0.55)), "concrete", Color(0.33, 0.31, 0.27), Vector3(tip, rng.randf() * TAU, rng.randf_range(-0.4, 0.4)), true)
		# and the rubble it crumbled to, in the bite and spilled past it
		for j in rng.randi_range(3, 5):
			var r := rng.randf_range(0.03, 0.08)
			# (on the earth in the bite, or out past the slab's line on its bed)
			var spill := rng.randf_range(-0.05, 0.4)
			var y := (0.02 if spill > b.z * 0.4 else -0.07) + r * 0.35
			k.block(Vector3(r * 1.4, r, r * rng.randf_range(0.8, 1.3)), at + turn * Vector3(rng.randf_range(-b.y, b.y) * 0.8, y, -spill), "concrete", Color(0.36, 0.34, 0.3).darkened(rng.randf_range(0.0, 0.25)), Vector3(rng.randf_range(-0.5, 0.5), rng.randf() * TAU, rng.randf_range(-0.5, 0.5)), false)


## The bed a pad was laid on: graded gravel from its edge (`edge` out from
## its middle, `lip` above the pad's plane there), then the earth the
## downwash has scoured bare (the soil of the ground it has worn round it,
## Grass.wash_field, which it runs on into), out across a ragged margin to
## the ground, made
## up into a shoulder where the ground falls away and cut back where it
## rises (`g` the ground's height, `plane` the pad's). Returns the gravel's
## mesh and the earth's.
static func _bed(edge: float, lip: float, g: Callable, plane: Callable, rng: RandomNumberGenerator) -> Array[ArrayMesh]:
	const PER_SIDE := 16
	const RINGS := 4
	const OUT: Array[float] = [0.0, 0.3, 0.66, 1.0]
	var n := PER_SIDE * 4
	var raw := PackedFloat32Array()
	for i in n:
		raw.append(rng.randf_range(0.5, 1.75))
	var corners := [Vector3(-edge, 0, -edge), Vector3(edge, 0, -edge), Vector3(edge, 0, edge), Vector3(-edge, 0, edge)]
	var normals := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT]
	var pts := PackedVector3Array()
	for ring in RINGS:
		var t := OUT[ring]
		for i in n:
			var side := int(i / float(PER_SIDE))
			var f := float(i % PER_SIDE) / PER_SIDE
			var on_edge: Vector3 = (corners[side] as Vector3).lerp(corners[(side + 1) % 4], f)
			var out: Vector3 = normals[side]
			if i % PER_SIDE == 0:
				out = (out + (normals[(side + 3) % 4] as Vector3)).normalized()
			var reach := (raw[(i + n - 1) % n] + raw[i] * 2.0 + raw[(i + 1) % n]) * 0.25
			var p := on_edge + out * reach * t
			# (out at its margin it runs a little under the ground, so where the
			# ground is level it's the ground's own scoured soil that shows
			# round the pad, and the bed only where it's made up as a shoulder)
			var y := lerpf(float(plane.call(on_edge)) + lip, float(g.call(p)) - 0.03, smoothstep(0.0, 1.0, t))
			pts.append(Vector3(p.x, y, p.z))
	# (each point's normal the sum of its faces', so the bed shades smooth)
	var sums := PackedVector3Array()
	sums.resize(pts.size())
	var tris: Array[PackedInt32Array] = []
	for ring in RINGS - 1:
		for i in n:
			var a := ring * n + i
			var b := ring * n + (i + 1) % n
			var c := (ring + 1) * n + (i + 1) % n
			var d := (ring + 1) * n + i
			for tri: PackedInt32Array in [PackedInt32Array([a, b, c]), PackedInt32Array([a, c, d])]:
				var fn := (pts[tri[1]] - pts[tri[0]]).cross(pts[tri[2]] - pts[tri[0]])
				if fn.y < 0.0:
					fn = -fn
				for j in tri:
					sums[j] += fn
				tris.append(tri)
	var meshes: Array[ArrayMesh] = []
	for band in 2:
		var v := PackedVector3Array()
		var nrm := PackedVector3Array()
		for tri in tris:
			# (the gravel is the first ring's band, the earth the rest)
			if (tri[0] < n) != (band == 0):
				continue
			var fn := (pts[tri[1]] - pts[tri[0]]).cross(pts[tri[2]] - pts[tri[0]])
			if fn.y < 0.0:
				v.append_array([pts[tri[0]], pts[tri[1]], pts[tri[2]]])
				nrm.append_array([sums[tri[0]].normalized(), sums[tri[1]].normalized(), sums[tri[2]].normalized()])
			else:
				v.append_array([pts[tri[0]], pts[tri[2]], pts[tri[1]]])
				nrm.append_array([sums[tri[0]].normalized(), sums[tri[2]].normalized(), sums[tri[1]].normalized()])
		meshes.append(_commit(v, nrm))
	return meshes


## A battery edge light at `p` on the ground: a squat dark housing and the
## amber lens on it (lit by night: Mats "beacon").
static func _edge_light(k: BuildingKit, p: Vector3) -> void:
	k.cyl(0.055, 0.07, 0.09, p + Vector3(0, 0.035, 0), "metal_dark", Color(0.15, 0.15, 0.14), Vector3.ZERO, 8, false)
	k.part(Res.dome(0.045, 8), "beacon", Transform3D(Basis.IDENTITY, p + Vector3(0, 0.08, 0)), null, false)


## A car tyre stood on its tread at `p`, half sunk in the ground, turned to
## `yaw`, its sidewalls painted white over the rubber and flaking (a brush
## doesn't get far into a tread: that's left black).
static func _tyre(k: BuildingKit, p: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, -0.06, 0))
	var meshes := _tyre_meshes()
	k.part(meshes[0], "tyre_paint", xf, WHITE.darkened(rng.randf_range(0.05, 0.25)), true)
	k.part(meshes[1], "rubber", xf, Color(0.1, 0.1, 0.095), true)


## An old car tyre standing on its tread, its axle along z: only the part of
## it above the ground (the rest is buried), its sidewalls bulged, open where
## its rim was, and (the second mesh) its tread, the blocks in a chevron
## across the crown. One pair for every tyre.
static func _tyre_meshes() -> Array[ArrayMesh]:
	if _meshes.has("tyre"):
		return [_meshes["tyre"], _meshes["tyre_tread"]]
	const STEPS := 16
	const FROM := -0.26  # (radians: a little under the ground either side)
	const TO := PI + 0.26
	# the section, round from the inner bead on one face over the tread to
	# the other's and back along the inside: (radius, across)
	var section := PackedVector2Array([Vector2(0.2, 0.085), Vector2(0.265, 0.1), Vector2(0.305, 0.075), Vector2(0.31, 0.0), Vector2(0.305, -0.075), Vector2(0.265, -0.1), Vector2(0.2, -0.085), Vector2(0.2, 0.085)])
	var rings: Array[PackedVector3Array] = []
	for j in STEPS + 1:
		var th := lerpf(FROM, TO, float(j) / STEPS)
		var radial := Vector3(cos(th), sin(th), 0)
		var ring := PackedVector3Array()
		for q in section.size():
			var rq := section[q].x
			# (the tread's blocks: the shoulders and the middle stand proud on
			# alternate steps, a chevron of grooves between them)
			if q in [2, 4]:
				rq += 0.01 if j % 2 == 0 else -0.008
			elif q == 3:
				rq += 0.01 if j % 2 == 1 else -0.008
			ring.append(radial * rq + Vector3(0, 0, section[q].y))
		rings.append(ring)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var tv := PackedVector3Array()
	var tn := PackedVector3Array()
	for j in STEPS:
		var mid := Vector3(cos(lerpf(FROM, TO, (j + 0.5) / STEPS)), sin(lerpf(FROM, TO, (j + 0.5) / STEPS)), 0)
		for q in section.size() - 1:
			var tread := q == 2 or q == 3
			var a0 := rings[j][q]
			var a1 := rings[j][q + 1]
			var b0 := rings[j + 1][q]
			var b1 := rings[j + 1][q + 1]
			# (each face its own normal, so the blocks and the grooves take the
			# light apart; the sidewalls outward, the inside facing the axle)
			var face := (b0 - a0).cross(a1 - a0).normalized()
			var outward := -mid if q == section.size() - 2 else mid + Vector3(0, 0, (section[q].y + section[q + 1].y) * 4.0)
			if face.dot(outward) < 0.0:
				face = -face
			if tread:
				_tri_n(tv, tn, a0, b0, b1, face, face, face)
				_tri_n(tv, tn, a0, b1, a1, face, face, face)
			else:
				_tri_n(v, n, a0, b0, b1, face, face, face)
				_tri_n(v, n, a0, b1, a1, face, face, face)
	_meshes["tyre"] = _commit(v, n)
	_meshes["tyre_tread"] = _commit(tv, tn)
	return [_meshes["tyre"], _meshes["tyre_tread"]]


## A tie-down chain lying where it was dropped from its ring (the origin)
## out along +x in a lazy curve to its end (CHAIN_END): a run of welded
## links, each lying flat or on its edge in turn. One mesh for every chain.
static func _chain_mesh() -> ArrayMesh:
	if _meshes.has("chain"):
		return _meshes["chain"]
	const LINKS := 17
	const LONG := 0.105  # each link, outside (its inside the links' pitch)
	const WIDE := 0.05
	const BAR := 0.008  # (its bar's radius)
	const AROUND := 8
	const ROUND := 3
	var path := func(x: float) -> Vector3:
		return Vector3(x, 0, sin(x * 3.6 + 0.4) * 0.07 + x * x * 0.03)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for li in LINKS:
		var x := 0.04 + li * (CHAIN_END.x - 0.04) / (LINKS - 1)
		var c: Vector3 = path.call(x)
		var fwd: Vector3 = ((path.call(x + 0.01) as Vector3) - (path.call(x - 0.01) as Vector3)).normalized()
		var flat := li % 2 == 0
		var plane_n := Vector3.UP if flat else fwd.cross(Vector3.UP).normalized()
		var across := plane_n.cross(fwd).normalized()
		c.y = BAR if flat else WIDE * 0.5
		# the link's line: a loop round its length, straight along its sides
		var loop := PackedVector3Array()
		for u in AROUND:
			var th := TAU * u / AROUND
			var lx := signf(cos(th)) * (LONG * 0.5 - WIDE * 0.5) * minf(absf(cos(th)) * 3.0, 1.0) + cos(th) * (WIDE * 0.5 - BAR)
			loop.append(c + fwd * lx + across * sin(th) * (WIDE * 0.5 - BAR))
		var tubes: Array[PackedVector3Array] = []
		var dirs: Array[PackedVector3Array] = []
		for u in AROUND:
			var t := (loop[(u + 1) % AROUND] - loop[(u + AROUND - 1) % AROUND]).normalized()
			var out := t.cross(plane_n).normalized()
			var ring := PackedVector3Array()
			var dir := PackedVector3Array()
			for r in ROUND:
				var ph := TAU * r / ROUND
				var d := out * cos(ph) + plane_n * sin(ph)
				ring.append(loop[u] + d * BAR)
				dir.append(d)
			tubes.append(ring)
			dirs.append(dir)
		for u in AROUND:
			var u2 := (u + 1) % AROUND
			for r in ROUND:
				var r2 := (r + 1) % ROUND
				_tri_n(v, n, tubes[u][r], tubes[u2][r], tubes[u2][r2], dirs[u][r], dirs[u2][r], dirs[u2][r2])
				_tri_n(v, n, tubes[u][r], tubes[u2][r2], tubes[u][r2], dirs[u][r], dirs[u2][r2], dirs[u][r2])
	_meshes["chain"] = _commit(v, n)
	return _meshes["chain"]


## The pad's flag on its halyard: cloth 0.95 by 0.6 m, its hoist edge on
## the origin and its fly out along +x, hanging as a flag does in a light
## breeze (Fires.BREEZE): its fly drooping, folds running down it deeper
## toward the fly, the fly's corner curling; faced both sides. One mesh for
## every pad (Structure turns it to the wind).
static func flag_mesh() -> ArrayMesh:
	if _meshes.has("flag"):
		return _meshes["flag"]
	const NX := 12
	const NY := 5
	const FLY := 0.95
	const DROP := 0.6
	var slack := 1.0 - Fires.BREEZE
	var at := func(i: int, j: int) -> Vector3:
		var u := float(i) / NX
		var v := float(j) / NY
		var x := u * FLY * (1.0 - 0.12 * slack * u)
		var y := -v * DROP - 0.22 * slack * pow(u, 1.6) * (0.6 + 0.4 * v)
		var z := sin(u * PI * 2.6 + 0.4 + v * 0.5) * 0.065 * (0.2 + u) + 0.06 * pow(u, 4.0) * sin(v * 4.0)
		return Vector3(x, y, z)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in NY:
		for i in NX:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i + 1, j)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i, j + 1)
			var face := (b - a).cross(d - a).normalized()
			for side: float in [1.0, -1.0]:
				_tri(v, n, a, b, c, face * side)
				_tri(v, n, a, c, d, face * side)
	var m := _commit(v, n)
	_meshes["flag"] = m
	return m


# --- the windsock ----------------------------------------------------------------------

## The windsock at `base` (on the ground): a galvanised mast hinged at its
## foot on a concrete footing, running up through the throat hoop to the
## swivel at its top, and the sock laced to the hoop, flying out with the
## wind (`wind_local`, in the kit's frame), straight off its frame and
## drooping toward its open tail as a sock does in a fresh breeze, its
## fabric creased. A militia's (`worn`) is a length of scaffold tube (48 mm,
## galvanised, dulled) stood in an old drum filled with concrete, its sock
## faded and grimy.
static func windsock(k: BuildingKit, base: Vector3, wind_local: Vector3, rng: RandomNumberGenerator, worn := false) -> void:
	var foot := base
	if worn:
		BuildingFittings.drum(k, base + Vector3(0, -0.2, 0), Color(0.29, 0.3, 0.24), false, rng.randf() * TAU, "fence_metal")
		k.cyl(0.285, 0.285, 0.02, base + Vector3(0, 0.67, 0), "concrete", Color(0.5, 0.49, 0.46), Vector3.ZERO, 14, false)
		# (the concrete heaped a little round the tube where it was trowelled)
		k.part(Res.dome(1.0, 10), "concrete", Transform3D(Basis.from_scale(Vector3(0.11, 0.05, 0.11)), base + Vector3(0, 0.68, 0)), Color(0.47, 0.46, 0.43), false)
		foot = base + Vector3(0, 0.68, 0)
	else:
		k.box(Vector3(0.55, 0.2, 0.55), base + Vector3(0, 0.04, 0), "concrete", Color(0.52, 0.5, 0.47))
		# the hinge at its foot, so the mast lowers for the sock to be changed
		for sx: float in [-1.0, 1.0]:
			k.plate(Vector3(0.016, 0.34, 0.14), base + Vector3(sx * 0.052, 0.3, 0), "galvanised", null, Vector3.ZERO, true)
		k.cyl(0.016, 0.016, 0.14, base + Vector3(0, 0.36, 0), "galvanised", null, Vector3(0, 0, PI * 0.5), 6, false)
		foot = base + Vector3(0, 0.14, 0)
	var top := base.y + MAST
	if worn:
		k.cyl(0.024, 0.024, top - foot.y, Vector3(base.x, (foot.y + top) * 0.5, base.z), "galvanised", Color(0.46, 0.46, 0.43), Vector3.ZERO, 8)
	else:
		k.cyl(0.032, 0.042, top - foot.y, Vector3(base.x, (foot.y + top) * 0.5, base.z), "galvanised", null, Vector3.ZERO, 8)
	# the swivel: a bearing housing on the mast's head, the frame's arms
	# clamped to its collar so the whole sock turns with the wind
	k.cyl(0.045, 0.045, 0.12, Vector3(base.x, top + 0.04, base.z), "metal_dark", Color(0.22, 0.22, 0.21), Vector3.ZERO, 10, false)
	k.cyl(0.055, 0.055, 0.025, Vector3(base.x, top - 0.035, base.z), "galvanised", Color(0.56, 0.56, 0.53), Vector3.ZERO, 10, false)
	k.cyl(0.02, 0.03, 0.04, Vector3(base.x, top + 0.12, base.z), "metal_dark", Color(0.22, 0.22, 0.21), Vector3.ZERO, 8, false)
	var heading := Basis(Vector3.UP, atan2(-wind_local.z, wind_local.x))
	var side := heading * Vector3.BACK
	# How full the sock flies: the weather's breeze (Fires.BREEZE), a gust
	# more or less. Its first fifth is held round and straight on the frame's
	# two hoops; past that, the less wind, the more it droops toward the tail
	# and the more its slack fabric folds flat. Each band is a part, so it
	# takes its own colour.
	var fill := clampf(Fires.BREEZE + rng.randf_range(-0.12, 0.12), 0.05, 1.0)
	var droop0 := 0.04 + 0.06 * (1.0 - fill)
	var throat := Vector3(base.x, top - SOCK_THROAT - 0.04, base.z)
	var ring_dir := heading * Vector3(cos(droop0), -sin(droop0), 0)
	const STEPS := 20
	const FRAME := 4  # (the step the frame's second hoop is at: 0.72 m in)
	var centres := PackedVector3Array([throat])
	var dirs := PackedVector3Array([ring_dir])
	# (past the frame it breaks: it bends over where the air in it gives
	# out, and in a breeze of 0.4 its tail hangs some 60 degrees, swung a
	# little off the wind's line as the air spills)
	var swing := rng.randf_range(-0.12, 0.12)
	for s in STEPS:
		var t := (s + 1.0) / STEPS
		var sag := smoothstep(0.15, 1.0, t)
		var a := droop0 + 0.1 * sag + (1.0 - fill) * 1.5 * smoothstep(0.3, 0.75, t)
		var d := (heading * Vector3(cos(a), -sin(a), swing * sag)).normalized()
		centres.append(centres[s] + d * SOCK_LENGTH / STEPS)
		dirs.append(d)
	# the frame: the throat hoop round the mast's head, a second hoop inside
	# the sock, and the spine over them both from the swivel
	var second := centres[FRAME]
	var r2 := _sock_radius(float(FRAME) / STEPS)
	var up2 := side.cross(dirs[FRAME]).normalized()
	# (a light galvanised rod, the sock laced round the throat's: a thin
	# hoop at its mouth, not a band)
	var frame := Color(0.6, 0.6, 0.57) if not worn else Color(0.5, 0.49, 0.46)
	k.part(Res.torus(SOCK_THROAT - 0.006, SOCK_THROAT + 0.02), "galvanised", Transform3D(BuildingKit.aim(ring_dir), throat), frame, false)
	k.part(Res.torus(r2 - 0.004, r2 + 0.02), "galvanised", Transform3D(BuildingKit.aim(dirs[FRAME]), second), frame, false)
	var swivel := Vector3(base.x, top, base.z)
	k.rod(swivel, second + up2 * (r2 + 0.02), 0.014, "galvanised", frame, 6, false)
	for sx: float in [-1.0, 1.0]:
		k.rod(swivel + Vector3(0, -0.035, 0), throat + side * sx * (SOCK_THROAT + 0.008), 0.011, "galvanised", frame, 5, false)
	var crease := rng.randf() * TAU
	var orange := Color(0.74, 0.46, 0.32) if worn else SOCK
	var white := Color(0.72, 0.7, 0.64) if worn else Color(0.82, 0.8, 0.75)
	for band in 5:
		var mesh := _sock_band(centres, dirs, side, band * 4, band * 4 + 4, crease, fill)
		mesh.set_meta(&"windsock", band)
		k.part(mesh, "fabric", Transform3D.IDENTITY, orange if band % 2 == 0 else white, true)


## The sock's radius `t` of the way along it: 0.45 m at its throat, tapering
## to half that at its tail.
static func _sock_radius(t: float) -> float:
	return SOCK_THROAT * (1.0 - 0.55 * t)


## One band of a windsock's sock: the tapering tube from centre `i0` to `i1`
## of the sock's line (`centres`, `dirs` its way at each), faced inside too
## (it's open at both ends). Laced round its throat hoop it's held round;
## past the frame, the less it's filled (`fill`), the more its slack fabric
## collapses (its top falling in, flattening it wider than it's deep) and
## folds: deep creases lengthways where the fabric gathers, ripples round
## where it bunches between its seams. Its normals are the folded cloth's
## own, so every crease takes the light.
static func _sock_band(centres: PackedVector3Array, dirs: PackedVector3Array, side: Vector3, i0: int, i1: int, crease: float, fill: float) -> ArrayMesh:
	const SIDES := 24
	var last := centres.size() - 1
	# (a ring either side of the band's own, for the creases' slopes)
	var lo := maxi(i0 - 1, 0)
	var hi := mini(i1 + 1, last)
	var rings: Array[PackedVector3Array] = []
	var outs: Array[PackedVector3Array] = []
	for i in range(lo, hi + 1):
		var t := float(i) / last
		var d := dirs[i]
		var up := side.cross(d).normalized()
		var r := _sock_radius(t)
		var held := smoothstep(0.0, 0.2, t)
		var slack := (1.0 - fill) * smoothstep(0.18, 1.0, t)
		var ring := PackedVector3Array()
		var out := PackedVector3Array()
		for s in SIDES:
			var a := TAU * s / SIDES
			# (three big folds round it, creased sharp into the cloth and
			# rounded where they stand out, twisting as the slack fabric
			# turns; and pinched in every metre or so along it, sharp, where
			# it bunches at its seams)
			var fold := absf(sin(a * 1.5 + crease + t * 3.0 + slack * 1.2 * t)) - 0.64
			var crumple := 1.0 + held * ((0.05 + 0.05 * t + 0.55 * slack) * fold + (0.02 + 0.12 * slack) * sin(a * 2.0 - crease + t * 3.0))
			crumple *= 1.0 + held * (0.04 + 0.5 * slack) * (absf(sin(t * 9.0 + crease)) - 0.64)
			# (and rippling: the cloth bellied out and drawn in again from one
			# step down it to the next, as it flogs)
			crumple *= 1.0 + held * 0.1 * (1.0 if i % 2 == 0 else -1.0)
			var sa := sin(a)
			# (and the flattened tail twists as it hangs, so it shows its
			# breadth and then its edge)
			var turn := slack * 2.2 * t
			var across := side * cos(turn) + up * sin(turn)
			var lift := up * cos(turn) - side * sin(turn)
			var o := across * cos(a) * (1.0 + 0.1 * slack) + lift * (sa * (1.0 - 0.1 * t * t - 0.35 * slack) - 0.3 * slack * maxf(sa, 0.0) * maxf(sa, 0.0))
			ring.append(centres[i] + o * r * crumple)
			out.append(o)
		rings.append(ring)
		outs.append(out)
	# each point's normal across the cloth as it lies: round the ring by
	# its neighbours, along the sock by the rings either side
	var norms: Array[PackedVector3Array] = []
	for i in rings.size():
		var ip := mini(i + 1, rings.size() - 1)
		var im := maxi(i - 1, 0)
		var row := PackedVector3Array()
		for s in SIDES:
			var around := rings[i][(s + 1) % SIDES] - rings[i][(s + SIDES - 1) % SIDES]
			var along := rings[ip][s] - rings[im][s]
			var nn := along.cross(around).normalized()
			row.append(nn if nn.dot(outs[i][s]) >= 0.0 else -nn)
		norms.append(row)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for i in range(i0 - lo, i1 - lo):
		for s in SIDES:
			var s2 := (s + 1) % SIDES
			var a0 := rings[i][s]
			var a1 := rings[i][s2]
			var b0 := rings[i + 1][s]
			var b1 := rings[i + 1][s2]
			var na := norms[i][s]
			var nb := norms[i][s2]
			var nc := norms[i + 1][s]
			var nd := norms[i + 1][s2]
			for face: float in [1.0, -1.0]:
				_tri_n(v, n, a0, b0, b1, na * face, nc * face, nd * face)
				_tri_n(v, n, a0, b1, a1, na * face, nd * face, nb * face)
	return _commit(v, n)


# --- fuel and fire ---------------------------------------------------------------------

## Where the regular army's fuel pit lies, in the pad's frame (`hs` the
## pad's half width): its middle and how far its berm reaches each way (x,
## z), so the grass is cleared off it too (Grass._blocked_job). Off the
## pad's side toward the corner the windsock and the flag leave free, as
## far from the touchdown as it can lie without reaching further past the
## pad's footprint than its fittings ever did (anything may be built hard
## up against the footprint: World.placement_error): its bank 4.4 m out
## past the pad's side and 1.7 m past the corner's end, as the windsock's
## footing is, its tank some 8 m from the H. (A field refuelling point
## keeps its tanks tens of metres off; a site this size can't.)
static func fuel_pit(hs: float) -> Array:
	return [Vector3(-hs - 2.33, 0, -hs + 0.87), Vector2(2.05, 2.6)]


## A pillow tank of fuel (a collapsible bladder of a few hundred gallons)
## lying at `c`, long along `yaw`, in a pit scraped out within a low earth
## berm and lined with sheeting, the liner's edge held down over the berm
## with sandbags; its welded seams and its fill and vent on top, webbing
## handles round its flange, the lifting loops at its corners, the discharge
## at one end. Returns where the hose leaves its valve.
static func bladder(k: BuildingKit, c: Vector3, yaw: float, rng: RandomNumberGenerator) -> Vector3:
	const L := 2.4
	const W := 1.3
	const H := 0.46
	var b := k.at_point(c, Vector3(0, yaw, 0))
	# The berm: a bank of earth thrown up all round the pit, 0.6 m high (it
	# must hold the tank's whole load if it bursts), its inside face steep
	# under the liner, its crest rounded, its outside battered back at 50
	# degrees or so (as steep as a spade leaves sound earth: the pit has to
	# keep inside the pad's reach), its line wandering, and its foot run on
	# down into the ground for a slope. Round the corners it's rounded, as
	# earth heaped round a corner is.
	var pit := Vector2(L * 0.5 + 0.25, W * 0.5 + 0.25)
	var bank := PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.08, 0.12), Vector2(0.16, 0.26), Vector2(0.24, 0.4), Vector2(0.31, 0.5), Vector2(0.38, 0.56),
		Vector2(0.46, 0.6), Vector2(0.51, 0.59), Vector2(0.56, 0.54), Vector2(0.63, 0.43), Vector2(0.71, 0.29), Vector2(0.79, 0.15), Vector2(0.86, 0.06),
		Vector2(0.92, 0.01), Vector2(0.95, 0.0), Vector2(1.1, -0.4)])
	var berm := _berm_mesh("berm", pit, bank, 0.0)
	if b.sink.root != null:
		# (the same earth as every other work's banks: TrenchNet's, as
		# WorksModels.berms puts on a bunker's, here grown over toward its
		# foot as a bank that's stood a season does, so it runs out into the
		# ground round it rather than stopping at a line)
		if _bank == null:
			_bank = TrenchNet.bank_material(false).duplicate()
			_bank.set_shader_parameter("bank_surface", 0.35)
		var earth := MeshInstance3D.new()
		earth.mesh = berm
		earth.transform = b.frame
		earth.material_override = _bank
		b.sink.root.add_child(earth)
	else:
		b.part(berm, "bank", Transform3D.IDENTITY, Color(0.34, 0.3, 0.21), true)
	# The liner: sheeting over the pit's floor, up the inside face and over
	# the crest to where the sandbags hold it, lying in loose folds, dulled
	# with the dust that's blown onto it.
	var liner := PackedVector2Array([Vector2(-0.32, 0.0), Vector2(0.0, 0.0), Vector2(0.08, 0.12), Vector2(0.16, 0.26), Vector2(0.24, 0.4), Vector2(0.31, 0.5),
		Vector2(0.38, 0.56), Vector2(0.46, 0.6), Vector2(0.53, 0.595)])
	b.part(_berm_mesh("liner", pit, liner, 0.014), "bladder", Transform3D.IDENTITY, Color(0.13, 0.125, 0.11), false)
	b.plate(Vector3(pit.x * 2.0 - 0.6, 0.006, pit.y * 2.0 - 0.6), Vector3(0, 0.006, 0), "bladder", Color(0.12, 0.115, 0.1))
	# sandbags along the crest weighting the liner down, two courses of
	# them laid as they come off the pile: the lower pressed flat by the
	# upper, the upper laid over the lower's joints and a bag short here and
	# there, a bag on the round of each corner, each tied off at whichever
	# end, filled and slumped a little differently, and in whatever cloth
	# came (Structure._pillow, the game's own bag)
	var bag := _bag_mesh()
	var placed: Array[Transform3D] = []
	const OUT := 0.48  # (the row's line, out from the pit's edge: on the crest)
	for course in 2:
		var lift := 0.6 + (0.035 if course == 0 else 0.135)
		for side in 4:
			var long := side % 2 == 0
			var run := pit.x if long else pit.y
			var n := maxi(2, roundi(run * 2.0 / 0.5))
			var flip := -1.0 if side < 2 else 1.0
			for i in (n if course == 0 else n - 1):
				if course == 1 and rng.randf() < 0.15:
					continue
				var along := -run + (i + 0.5 + 0.5 * course) * run * 2.0 / n + rng.randf_range(-0.04, 0.04)
				var out := OUT + rng.randf_range(-0.05, 0.04) - 0.04 * course
				var at := Vector3(along, 0.0, (pit.y + out) * flip) if long else Vector3((pit.x + out) * flip, 0.0, along)
				var size := Vector3(rng.randf_range(0.46, 0.58), rng.randf_range(0.1, 0.13) if course == 0 else rng.randf_range(0.13, 0.17), rng.randf_range(0.3, 0.38) * (1.08 if course == 0 else 1.0))
				at.y = lift + rng.randf_range(-0.015, 0.01)
				placed.append(_sandbag(b, bag, at, size, (0.0 if long else PI * 0.5) + rng.randf_range(-0.2, 0.2), course == 0, rng))
		if course == 0:
			# (and one on the round of each corner, laid across it)
			for cx: float in [-1.0, 1.0]:
				for cz: float in [-1.0, 1.0]:
					var at := Vector3(cx * (pit.x + OUT * 0.72), 0.6 + 0.035, cz * (pit.y + OUT * 0.72))
					placed.append(_sandbag(b, bag, at, Vector3(rng.randf_range(0.46, 0.56), rng.randf_range(0.1, 0.13), 0.36), PI * 0.5 - atan2(cz, cx) + rng.randf_range(-0.2, 0.2), true, rng))
	b.part(_bag_necks(placed), "canvas", Transform3D.IDENTITY, Color(0.52, 0.48, 0.38), false)
	# the tank, its welded flange round its foot, the fittings
	b.part(_pillow(L, W, H), "bladder", Transform3D(Basis.IDENTITY, Vector3(0, 0.008, 0)), null, true)
	b.plate(Vector3(L + 0.06, 0.012, W + 0.06), Vector3(0, 0.012, 0), "bladder", Color(0.09, 0.095, 0.085))
	# the welded seams across its top where its sheets were joined, standing
	# a little proud, and the webbing handles round its flange
	for sx: float in [-1.0, 1.0]:
		var seam := PackedVector3Array()
		for j in 9:
			var z := lerpf(-W * 0.5 + 0.06, W * 0.5 - 0.06, j / 8.0)
			seam.append(Vector3(sx * L * 0.2, _pillow_height(L, W, H, sx * L * 0.2, z) + 0.012, z))
		b.part(BuildingKit.tube_mesh(seam, 0.014, 4), "bladder", Transform3D.IDENTITY, Color(0.085, 0.09, 0.08), false)
	if not _meshes.has("handle"):
		# (a loop of webbing stood up off the flange: half a flattened ring)
		var loop := PackedVector3Array()
		for j in 7:
			var a := PI * j / 6.0
			loop.append(Vector3(cos(a) * 0.07, sin(a) * 0.05, 0.0))
		_meshes["handle"] = BuildingKit.tube_mesh(loop, 0.012, 4)
	for hx: float in [-0.75, 0.0, 0.75]:
		for sz: float in [-1.0, 1.0]:
			b.part(_meshes["handle"], "canvas", Transform3D(Basis(Vector3.RIGHT, sz * 0.5).scaled(Vector3(1.0, 1.0, 0.4)), Vector3(hx, 0.02, sz * (W * 0.5 + 0.03))), Color(0.29, 0.3, 0.22), false)
	for sx: float in [-1.0, 1.0]:
		b.part(_meshes["handle"], "canvas", Transform3D(Basis(Vector3.UP, PI * 0.5) * Basis(Vector3.RIGHT, -sx * 0.5), Vector3(sx * (L * 0.5 + 0.03), 0.02, 0.0)), Color(0.29, 0.3, 0.22), false)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			b.part(BuildingKit.ring(0.028, 0.045), "canvas", Transform3D(Basis.IDENTITY, Vector3(sx * (L * 0.5 + 0.03), 0.02, sz * (W * 0.5 + 0.03))), Color(0.36, 0.36, 0.26), false)
	b.cyl(0.09, 0.1, 0.05, Vector3(-L * 0.18, H + 0.02, 0), "metal_dark", Color(0.24, 0.24, 0.22), Vector3.ZERO, 10, false)
	b.cyl(0.05, 0.05, 0.07, Vector3(-L * 0.18, H + 0.07, 0), "metal_dark", Color(0.18, 0.18, 0.17), Vector3.ZERO, 8, false)
	b.cyl(0.035, 0.035, 0.05, Vector3(L * 0.22, H + 0.03, 0), "metal_dark", Color(0.2, 0.2, 0.19), Vector3.ZERO, 8, false)
	b.cyl(0.055, 0.06, 0.16, Vector3(L * 0.5 + 0.06, 0.12, 0), "metal_dark", Color(0.24, 0.24, 0.22), Vector3(0, 0, PI * 0.5), 10, false)
	b.box(Vector3(0.12, 0.14, 0.12), Vector3(L * 0.5 + 0.2, 0.12, 0), "paint", Color(0.42, 0.36, 0.14))
	return b.to_model(Vector3(L * 0.5 + 0.28, 0.1, 0))


## A filled sandbag in a unit box (its length along x): the game's bag
## (Structure._pillow's shape: pressed flat top and bottom, slumped, the neck
## at +x narrower and lower), with the welt of its seam round its edge (its
## tied neck is _bag_necks'). One mesh for every bag.
static func _bag_mesh() -> ArrayMesh:
	if _meshes.has("bag"):
		return _meshes["bag"]
	const SEGS := 8
	const K := 0.4
	# (rings from top to bottom: closer either side of the seam)
	var ths := PackedFloat32Array([0.0, 36.0, 70.0, 82.0, 90.0, 98.0, 110.0, 144.0, 180.0])
	var grid: Array[PackedVector3Array] = []
	for r in ths.size():
		var th := deg_to_rad(ths[r])
		var row := PackedVector3Array()
		for sg in SEGS + 1:
			var ph := TAU * float(sg) / SEGS
			var n := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
			var p := Vector3(signf(n.x) * pow(absf(n.x), K), signf(n.y) * pow(absf(n.y), K * 1.9), signf(n.z) * pow(absf(n.z), K * 1.1)) * 0.5
			var e := smoothstep(0.2, 0.5, p.x)
			p.y = p.y * (1.0 - 0.3 * e) - 0.07 * e
			p.z *= 1.0 - 0.18 * e
			if p.y > 0.0:
				p.y -= 0.06 * (1.0 - 4.0 * p.x * p.x) * (p.y / 0.5)
			# the seam: a welt standing proud round the middle, the cloth
			# drawn in either side of it
			var welt := 1.04 if r == 4 else (0.985 if r == 3 or r == 5 else 1.0)
			p.x *= welt
			p.z *= welt
			row.append(p)
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in ths.size() - 1:
		for sg in SEGS:
			var q := [grid[r][sg], grid[r][sg + 1], grid[r + 1][sg + 1], grid[r + 1][sg]]
			for idx in [0, 2, 1, 0, 3, 2]:
				st.add_vertex(q[idx])
	st.index()
	st.generate_normals()
	_meshes["bag"] = st.commit()
	return _meshes["bag"]


## Every bag's neck (one for each of `bags`, the bags' transforms: their
## unit box placed), gathered and tied off in a tuft standing off its end,
## the cord pulling it in: one mesh, so the necks take a colour of their own,
## the cloth paler where it's bunched and the light catches it.
static func _bag_necks(bags: Array[Transform3D]) -> ArrayMesh:
	if not _meshes.has("neck"):
		# (round in the bag's own proportions: it's some 2.6 times as wide as
		# it's high, so the tuft's height is drawn that much bigger)
		var tuft := [[0.4, 0.17, 0.42], [0.52, 0.065, 0.17], [0.59, 0.12, 0.3], [0.71, 0.06, 0.15]]
		const AROUND := 6
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for ri in tuft.size() - 1:
			for a in AROUND:
				var corners: Array[Vector3] = []
				for c: Vector2i in [Vector2i(ri, a), Vector2i(ri, a + 1), Vector2i(ri + 1, a + 1), Vector2i(ri + 1, a)]:
					var ring: Array = tuft[c.x]
					var ang := TAU * float(c.y % AROUND) / AROUND
					corners.append(Vector3(float(ring[0]), -0.1 + float(ring[0]) * 0.12 + sin(ang) * float(ring[2]), cos(ang) * float(ring[1])))
				for idx in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(corners[idx])
		st.generate_normals()
		_meshes["neck"] = st.commit_to_arrays()
	var one: Array = _meshes["neck"]
	var src_v: PackedVector3Array = one[Mesh.ARRAY_VERTEX]
	var src_n: PackedVector3Array = one[Mesh.ARRAY_NORMAL]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for xf in bags:
		var nb := xf.basis.inverse().transposed()
		v.append_array(xf * src_v)
		for nn in src_n:
			n.append((nb * nn).normalized())
	return _commit(v, n)


## One of the pit's filled sandbags (_bag_mesh) `size` at
## `at`, turned to `yaw` (tied off at either end) and slumped off level, its
## top fallen to one side of its bottom; in faded olive, hessian brown or
## coyote, each a shade of its own, the lower ones (`low`) dirtier from the
## earth they were laid on. Returns where it lies (its unit box placed).
static func _sandbag(k: BuildingKit, bag: ArrayMesh, at: Vector3, size: Vector3, yaw: float, low: bool, rng: RandomNumberGenerator) -> Transform3D:
	var pick := rng.randf()
	var c := Color(0.33, 0.33, 0.235) if pick < 0.45 else (Color(0.38, 0.31, 0.205) if pick < 0.75 else Color(0.43, 0.37, 0.27))
	c = c.lerp(Color(0.31, 0.27, 0.21), rng.randf_range(0.15, 0.45) if low else rng.randf_range(0.0, 0.25)) * rng.randf_range(0.8, 1.0)
	var turn := yaw + (PI if rng.randf() < 0.5 else 0.0)
	var slump := Basis(Vector3.RIGHT, Vector3(rng.randf_range(-0.12, 0.12), 1.0, rng.randf_range(-0.16, 0.16)), Vector3.BACK)
	var basis := Basis(Vector3.UP, turn) * Basis(Vector3.RIGHT, rng.randf_range(-0.09, 0.09)) * Basis(Vector3.FORWARD, rng.randf_range(-0.08, 0.08)) * slump
	# (in the same cloth as the bunker's bags, but merged with the rest of the
	# pad rather than drawn as instances: "bag" is the instanced surface)
	var xf := Transform3D(basis.scaled_local(size), at)
	k.part(bag, "canvas", xf, Color(c.r, c.g, c.b), true)
	return xf


## A ring of earth (or what lies on it) round a rectangle `inner` (half
## extents) from its middle: the cross-section `profile` (out from the
## rectangle's edge, up) swept round it, rounded round the corners (each
## point of the section the same way out from the rectangle all round), its
## line and height wandering a little as earth thrown up by hand does. With
## `folds` the sheet lying on it instead: held that far off the bank, rucked
## into folds along it. Cached by `key`.
static func _berm_mesh(key: String, inner: Vector2, profile: PackedVector2Array, folds: float) -> ArrayMesh:
	var full := "berm|%s|%.2f|%.2f" % [key, inner.x, inner.y]
	if _meshes.has(full):
		return _meshes[full]
	const PER_SIDE := 16
	const PER_CORNER := 6
	# the path round the rectangle: [point on it, the way out from it]
	var path: Array = []
	var corners := [Vector2(inner.x, inner.y), Vector2(-inner.x, inner.y), Vector2(-inner.x, -inner.y), Vector2(inner.x, -inner.y)]
	for side in 4:
		var a: Vector2 = corners[side]
		var b: Vector2 = corners[(side + 1) % 4]
		var out := Vector2((b - a).y, -(b - a).x).normalized()
		if out.dot(a + b) < 0.0:
			out = -out
		for i in PER_SIDE:
			path.append([a.lerp(b, float(i) / PER_SIDE), out])
		var start := atan2(out.y, out.x)
		for i in PER_CORNER:
			var t := start + float(i + 1) / (PER_CORNER + 1) * PI * 0.5
			path.append([b, Vector2(cos(t), sin(t))])
	var n := path.size()
	var rings: Array[PackedVector3Array] = []
	for j in profile.size():
		var ring := PackedVector3Array()
		for i in n:
			var base: Vector2 = path[i][0]
			var out: Vector2 = path[i][1]
			# (one wander for the bank and the sheet on it, so the sheet lies on it)
			var u := float(i) / n * TAU
			var lumpy := 1.0 + 0.07 * sin(u * 3.0 + 0.7) + 0.05 * sin(u * 7.0 + 2.1)
			var spread := 0.05 * sin(u * 4.0 + 1.3) + 0.03 * sin(u * 9.0)
			var q := profile[j]
			var lift := folds * (1.0 + 0.9 * sin(u * 23.0 + q.x * 6.0)) if folds > 0.0 else 0.0
			# (out past where the sheet reaches, the spadefuls it was thrown
			# up in: clods on its outer face, and its foot run out ragged)
			var outer := smoothstep(0.55, 0.75, q.x) if folds <= 0.0 else 0.0
			lift += outer * 0.035 * sin(u * 31.0 + q.x * 9.0) * sin(u * 13.0 + q.x * 4.0 + 1.1)
			var rag := outer * smoothstep(0.75, 1.0, q.x) * (0.07 * sin(u * 11.0 + 0.4) + 0.04 * sin(u * 27.0 + 1.9))
			var xy := base + out * (q.x + spread * q.x + rag)
			ring.append(Vector3(xy.x, q.y * lumpy + lift, xy.y))
		rings.append(ring)
	var sums := PackedVector3Array()
	sums.resize(profile.size() * n)
	var tris: Array[PackedInt32Array] = []
	var flat := PackedVector3Array()
	for r in rings:
		flat.append_array(r)
	for j in profile.size() - 1:
		for i in n:
			var a := j * n + i
			var b := j * n + (i + 1) % n
			var c := (j + 1) * n + (i + 1) % n
			var d := (j + 1) * n + i
			for tri: PackedInt32Array in [PackedInt32Array([a, b, c]), PackedInt32Array([a, c, d])]:
				var fn := (flat[tri[1]] - flat[tri[0]]).cross(flat[tri[2]] - flat[tri[0]])
				if fn.y < 0.0:
					fn = -fn
				for k in tri:
					sums[k] += fn
				tris.append(tri)
	# (how far down its outer face each point is, for the bank's material to
	# grow it over toward its foot: UV.x, as a trench's banks carry theirs)
	var down := PackedVector2Array()
	for j in profile.size():
		var grown := smoothstep(0.55, 0.95, profile[j].x) * 0.95
		for i in n:
			down.append(Vector2(grown, 0.0))
	var v := PackedVector3Array()
	var nrm := PackedVector3Array()
	var uv := PackedVector2Array()
	for tri in tris:
		var na := sums[tri[0]].normalized()
		var nb := sums[tri[1]].normalized()
		var nc := sums[tri[2]].normalized()
		var order := [0, 2, 1] if (flat[tri[1]] - flat[tri[0]]).cross(flat[tri[2]] - flat[tri[0]]).dot(na + nb + nc) > 0.0 else [0, 1, 2]
		for o: int in order:
			v.append(flat[tri[o]])
			nrm.append(sums[tri[o]].normalized())
			uv.append(down[tri[o]])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = nrm
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Mats.keep_arrays(m, arrays)
	_meshes[full] = m
	return m


## The pillow tank's shape, `L` by `W` and `H` high when full: two sheets
## welded round their edges, so it rises steep from its flange to a top that
## is all but flat, its corners rounded, the fabric a little slack and
## creased on top.
static func _pillow(L: float, W: float, H: float) -> ArrayMesh:
	var key := "pillow|%.2f|%.2f|%.2f" % [L, W, H]
	if _meshes.has(key):
		return _meshes[key]
	const NX := 20
	const NZ := 12
	var height := func(x: float, z: float) -> float:
		return _pillow_height(L, W, H, x, z)
	var at := func(i: int, j: int) -> Vector3:
		var x := -L * 0.5 + L * i / NX
		var z := -W * 0.5 + W * j / NZ
		return Vector3(x, float(height.call(x, z)), z)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for j in NZ:
		for i in NX:
			var a: Vector3 = at.call(i, j)
			var b: Vector3 = at.call(i + 1, j)
			var c: Vector3 = at.call(i + 1, j + 1)
			var d: Vector3 = at.call(i, j + 1)
			var nrm := func(p: Vector3) -> Vector3:
				var e := 0.02
				return Vector3(float(height.call(p.x - e, p.z)) - float(height.call(p.x + e, p.z)), 2.0 * e, float(height.call(p.x, p.z - e)) - float(height.call(p.x, p.z + e))).normalized()
			_tri_n(v, n, a, b, c, nrm.call(a), nrm.call(b), nrm.call(c))
			_tri_n(v, n, a, c, d, nrm.call(a), nrm.call(c), nrm.call(d))
	var m := _commit(v, n)
	_meshes[key] = m
	return m


## How high the pillow tank (_pillow) stands at `x`, `z` from its middle.
static func _pillow_height(L: float, W: float, H: float, x: float, z: float) -> float:
	const ROUND := 0.32
	const BULGE := 0.42
	var q := Vector2(absf(x) - (L * 0.5 - ROUND), absf(z) - (W * 0.5 - ROUND))
	var sd := Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() + minf(maxf(q.x, q.y), 0.0) - ROUND
	var t := clampf(-sd / BULGE, 0.0, 1.0)
	var slack := 1.0 - 0.025 * sin(x * 5.3 + 0.7) * sin(z * 6.1 + 1.3) * t - 0.035 * t * (1.0 - absf(x) / (L * 0.5))
	return H * pow(sin(t * PI * 0.5), 0.6) * slack


## A fuel pump skid at `c`, as a forward refuelling point sets up beside its
## tank: a frame, the engine and pump on it, the filter-separator standing
## at one end. Returns [where the hose from the tank comes in, where the
## hose to the pad goes out].
static func fuel_pump(k: BuildingKit, c: Vector3, rng: RandomNumberGenerator) -> Array:
	var p := k.at_point(c, Vector3(0, rng.randf_range(-0.2, 0.2), 0))
	var od := Color(0.3, 0.32, 0.22)
	for sz: float in [-1.0, 1.0]:
		p.bar(Vector3(-0.5, 0.04, sz * 0.28), Vector3(0.5, 0.04, sz * 0.28), 0.05, 0.05, "paint", od.darkened(0.2))
	p.bar(Vector3(-0.45, 0.06, -0.28), Vector3(-0.45, 0.06, 0.28), 0.04, 0.04, "paint", od.darkened(0.2))
	p.bar(Vector3(0.45, 0.06, -0.28), Vector3(0.45, 0.06, 0.28), 0.04, 0.04, "paint", od.darkened(0.2))
	p.box(Vector3(0.42, 0.36, 0.4), Vector3(-0.15, 0.26, 0), "paint", od)
	p.box(Vector3(0.36, 0.05, 0.34), Vector3(-0.15, 0.465, 0), "paint", od.darkened(0.1))
	p.cyl(0.11, 0.11, 0.22, Vector3(0.18, 0.2, 0), "paint", od.lightened(0.05), Vector3(0, 0, PI * 0.5), 10)
	p.cyl(0.13, 0.13, 0.62, Vector3(0.38, 0.39, 0.12), "paint", Color(0.62, 0.6, 0.52), Vector3.ZERO, 12)
	p.cyl(0.14, 0.14, 0.04, Vector3(0.38, 0.72, 0.12), "metal_dark", Color(0.25, 0.25, 0.24), Vector3.ZERO, 12, false)
	p.cyl(0.03, 0.03, 0.35, Vector3(-0.42, 0.62, -0.12), "metal_dark", Color(0.15, 0.15, 0.14), Vector3.ZERO, 6, false)
	return [p.to_model(Vector3(-0.5, 0.12, 0.1)), p.to_model(Vector3(0.5, 0.15, 0.12))]


## A militia's fuel: drums on a pallet, two more lying on timbers, a hand
## pump in the bung of one (returns where its hose comes off).
static func drums(k: BuildingKit, c: Vector3, rng: RandomNumberGenerator) -> Vector3:
	# (their paint faded and chalky, rust coming through at the chimes and
	# down from them, and the ground under them black with what's spilled)
	var colours := [Color(0.3, 0.35, 0.4), Color(0.36, 0.36, 0.3), Color(0.42, 0.3, 0.25), Color(0.36, 0.37, 0.35)]
	var yaw := rng.randf_range(-0.2, 0.2)
	var d := k.at_point(c, Vector3(0, yaw, 0))
	d.part(Res.dome(1.0, 12), "earth", Transform3D(Basis.from_scale(Vector3(1.0, 0.012, 1.55)), Vector3(0, -0.004, -0.5)), Color(0.12, 0.105, 0.085), false)
	BuildingFittings.pallet(d, Vector3(0, 0, 0), Vector2(1.2, 1.2), Color(0.5, 0.42, 0.3), 0.0)
	for i in 4:
		var at := Vector3((i % 2 - 0.5) * 0.6, 0.13, (floorf(i * 0.5) - 0.5) * 0.6)
		BuildingFittings.drum(d, at, colours[rng.randi() % colours.size()], false, rng.randf() * TAU, "rust_steel" if rng.randf() < 0.3 else "fence_metal")
	for i in 2:
		d.block(Vector3(0.1, 0.08, 0.9), Vector3(-0.35 + i * 0.7, 0.04, -1.25), "wood_dark", Color(0.35, 0.27, 0.18))
		BuildingFittings.drum(d, Vector3((i - 0.5) * 0.64, 0.08, -1.25), colours[rng.randi() % colours.size()], true, PI * 0.5, "fence_metal")
	# the rotary hand pump on its standpipe, the crank out to one side
	var top := Vector3(0.3, 1.02, 0.3)
	d.cyl(0.02, 0.02, 0.35, top + Vector3(0, 0.17, 0), "metal_dark", Color(0.2, 0.2, 0.19), Vector3.ZERO, 6, false)
	d.cyl(0.08, 0.08, 0.1, top + Vector3(0, 0.38, 0), "paint", Color(0.55, 0.12, 0.08), Vector3(PI * 0.5, 0, 0), 10)
	d.bar(top + Vector3(0, 0.38, 0.06), top + Vector3(0.18, 0.5, 0.08), 0.02, 0.02, "metal_dark", Color(0.2, 0.2, 0.19))
	d.cyl(0.018, 0.018, 0.14, top + Vector3(0.1, 0.38, 0), "metal_dark", Color(0.2, 0.2, 0.19), Vector3(0, 0, PI * 0.5), 6, false)
	return d.to_model(top + Vector3(0.18, 0.38, 0))


## A hose lying through `points` (in the kit's frame) on whatever is under
## it (`lie`: the pad, its bed, the ground), each leg bowed into a slight
## curve as a hose lies, from the first point's fitting to the last's.
static func _hose(k: BuildingKit, points: Array, lie: Callable) -> void:
	var pts := PackedVector3Array()
	for i in points.size() - 1:
		var a: Vector3 = points[i]
		var b: Vector3 = points[i + 1]
		var bend := (b - a).cross(Vector3.UP).normalized() * (b - a).length() * 0.08 * (1.0 if i % 2 == 0 else -1.0)
		for s in 6:
			var t := s / 6.0
			var p := a.lerp(b, t) + bend * sin(t * PI)
			if i > 0 or s > 0:
				p.y = (lie.call(p) as Vector3).y + 0.032
			pts.append(p)
	pts.append(points[points.size() - 1])
	k.part(BuildingKit.tube_mesh(pts, 0.032, 6), "rubber", Transform3D.IDENTITY, Color(0.07, 0.07, 0.065), false)


## The refuelling nozzle laid on its drip pan at the pad's edge.
static func _nozzle(k: BuildingKit, at: Vector3) -> void:
	k.plate(Vector3(0.5, 0.025, 0.36), at + Vector3(0, 0.012, 0), "steel", Color(0.32, 0.32, 0.3), Vector3(0, 0.3, 0), true)
	k.box(Vector3(0.3, 0.09, 0.1), at + Vector3(0.04, 0.07, 0), "metal_dark", Color(0.22, 0.22, 0.21), Vector3(0, 0.5, 0))
	k.cyl(0.025, 0.03, 0.18, at + Vector3(-0.14, 0.07, -0.06), "steel", Color(0.5, 0.5, 0.48), Vector3(0, 0.5, PI * 0.5), 8, false)


## A wheeled fire extinguisher (a 150 lb unit, as a refuelling point keeps)
## at `c`, its handle toward `yaw`: the red bottle tipped back on its two
## wheels, the hose coiled on its hook.
static func extinguisher_cart(k: BuildingKit, c: Vector3, yaw: float) -> void:
	var x := k.at_point(c, Vector3(0, yaw, 0))
	for sx: float in [-1.0, 1.0]:
		x.cyl(0.2, 0.2, 0.07, Vector3(sx * 0.3, 0.2, 0), "rubber", Color(0.08, 0.08, 0.08), Vector3(0, 0, PI * 0.5), 12)
		x.cyl(0.08, 0.08, 0.075, Vector3(sx * 0.3, 0.2, 0), "paint", Color(0.55, 0.1, 0.07), Vector3(0, 0, PI * 0.5), 8, false)
	x.rod(Vector3(-0.32, 0.2, 0), Vector3(0.32, 0.2, 0), 0.015, "steel", Color(0.3, 0.3, 0.3))
	var lean := Basis(Vector3.RIGHT, -0.28)
	x.part(Res.cyl(0.14, 0.14, 0.95, 12), "paint", Transform3D(lean, Vector3(0, 0.62, 0.1)), Color(0.62, 0.08, 0.06), true)
	x.part(Res.dome(0.14, 12), "paint", Transform3D(lean, Vector3(0, 0.62, 0.1) + lean * Vector3(0, 0.475, 0)), Color(0.62, 0.08, 0.06), true)
	x.cyl(0.03, 0.03, 0.1, Vector3(0, 0.62, 0.1) + lean * Vector3(0, 0.58, 0), "steel", Color(0.45, 0.45, 0.43), Vector3(-0.28, 0, 0), 6, false)
	for sx: float in [-1.0, 1.0]:
		x.rod(Vector3(sx * 0.18, 0.2, -0.02), Vector3(sx * 0.18, 1.05, 0.3), 0.012, "paint", Color(0.18, 0.18, 0.17))
	x.rod(Vector3(-0.18, 1.05, 0.3), Vector3(0.18, 1.05, 0.3), 0.012, "paint", Color(0.18, 0.18, 0.17))
	x.part(BuildingKit.ring(0.13, 0.16), "rubber", Transform3D(Basis(Vector3.RIGHT, PI * 0.5 - 0.28), Vector3(0, 0.7, 0.3)), Color(0.06, 0.06, 0.06), false)


## A militia's fire point: a drum of sand with its scoop, two extinguishers
## stood by it.
static func _fire_point(k: BuildingKit, c: Vector3, rng: RandomNumberGenerator) -> void:
	BuildingFittings.drum(k, c, Color(0.44, 0.16, 0.12), false, rng.randf() * TAU, "fence_metal")
	k.cyl(0.27, 0.27, 0.02, c + Vector3(0, 0.84, 0), "earth", Color(0.62, 0.55, 0.42), Vector3.ZERO, 14, false)
	for i in 2:
		var at := c + Vector3(0.45 + i * 0.25, 0, -0.2 + i * 0.12)
		k.cyl(0.075, 0.075, 0.5, at + Vector3(0, 0.25, 0), "paint", Color(0.6, 0.09, 0.07), Vector3.ZERO, 10)
		k.part(Res.dome(0.075, 10), "paint", Transform3D(Basis.IDENTITY, at + Vector3(0, 0.5, 0)), Color(0.6, 0.09, 0.07), false)
		k.box(Vector3(0.05, 0.05, 0.14), at + Vector3(0, 0.6, 0.02), "metal_dark", Color(0.15, 0.15, 0.14), Vector3.ZERO, false)


# --- meshes ----------------------------------------------------------------------------

## A triangle wound the way Godot draws front faces whichever way it came,
## all three corners sharing `normal`.
static func _tri(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, normal: Vector3) -> void:
	_tri_n(v, n, a, b, c, normal, normal, normal)


## (with a normal at each corner, the face turned to their sum)
static func _tri_n(v: PackedVector3Array, n: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	if (b - a).cross(c - a).dot(na + nb + nc) > 0.0:
		v.append_array([a, c, b])
		n.append_array([na, nc, nb])
	else:
		v.append_array([a, b, c])
		n.append_array([na, nb, nc])


static func _commit(v: PackedVector3Array, n: PackedVector3Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	Mats.keep_arrays(m, arrays)
	return m
