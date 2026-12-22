## The road ribbons' geometry: each kind of road as one strip of panels that
## follows the ground, widened along a town's main streets and clipped where a
## bridge deck carries it. It reads nothing but what it's given, so a joining
## player's roads are worked out on a worker (ClientLoad._roads_job);
## Atmosphere.road_mesh makes the meshes of them.
class_name RoadRibbons
extends RefCounted


## The town's main streets in `decor` (its "street_wide" entries): they're
## wider than a country road by a parking lane down each side, how much the
## decor says (TownGen._lane_lines).
static func street_wides(decor: Array) -> Array:
	var wides: Array = []
	for e: Array in decor:
		if String(e[0]) == "street_wide":
			wides.append(e)
	return wides


## The corners of a road panel's two triangles, of its four.
const ROAD_QUAD: Array[int] = [0, 2, 1, 0, 3, 2]
## How many crosswise strips a panel has: enough to follow the camber and the
## ground beneath both shoulders.
const STRIPS := 8
## Each panel's vertices: two triangles a strip.
const PANEL_VERTS := STRIPS * 6


## A kind of road's ribbons as the arrays of its mesh (Atmosphere.road_mesh
## makes the mesh of them). It reads nothing but what it's given, so a joining
## player's roads are worked out on a worker while the ground is still being
## shaped (ClientLoad._roads_job): the town's streets were half a second of the
## loading screen in one frame.
##
## In a battle it's done in the frame a side's roads change (a supply route to
## a town just taken), so it writes straight into arrays sized for it: added
## up a vertex at a time it took 75-190 ms for one side's few routes, and the
## picture stopped for that long. Each row of a road's points is worked out
## once (its nine points across, how far each is off a bridge deck), and the
## two panels either side of it take their corners from there.
static func road_arrays(polys: Array, team: int, wides: Array, bridges: Array) -> Array:
	var road_hw := 2.9 if team == 2 else 2.4
	var y := Vector3(0, 0.02 if team == 2 else 0.026 + team * 0.004, 0)
	var roads: Array[_Kerbs] = []
	var panels := 0
	for poly: Variant in polys:
		var pts := _points(poly)
		if pts.size() < 2:
			continue
		roads.append(_Kerbs.new(pts, road_hw, y, wides))
		panels += pts.size() - 1
	if panels == 0:
		return []
	var n := panels * PANEL_VERTS
	var verts := PackedVector3Array()
	verts.resize(n)
	var normals := PackedVector3Array()
	normals.resize(n)
	normals.fill(Vector3.UP)
	var uvs := PackedVector2Array()
	uvs.resize(n)
	var uv2s := PackedVector2Array()
	uv2s.resize(n)
	var decks := _Decks.new(bridges)
	var at := 0
	for k: _Kerbs in roads:
		at = _lay_road(k, decks, verts, uvs, uv2s, at)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_TEX_UV2] = uv2s
	return arrays


## A road's points on the flat, near-duplicates dropped and long stretches cut
## to 2 m: short panels follow the terrain instead of bridging over its folds.
static func _points(src: PackedVector3Array) -> PackedVector3Array:
	var pts := PackedVector3Array()
	for p in src:
		if pts.is_empty() or Defs.flat(p - pts[pts.size() - 1]).length() > 0.3:
			var end := Vector3(p.x, 0, p.z)
			if not pts.is_empty():
				var start := pts[pts.size() - 1]
				var steps := ceili(start.distance_to(end) / 2.0)
				for step in range(1, steps):
					pts.append(start.lerp(end, float(step) / steps))
			pts.append(end)
	return pts


## A road's two edges, shoulders included, as one continuous strip with
## mitred joints (no gaps or spikes on curves): at each point, the left and
## right edge, how far along the road it is and how wide it is there (kerb to
## middle).
class _Kerbs:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	var vs := PackedFloat32Array()
	var halves := PackedFloat32Array()

	func _init(pts: PackedVector3Array, road_hw: float, y: Vector3, wides: Array) -> void:
		var along := 0.0
		for i in pts.size():
			var d_in := (pts[i] - pts[maxi(i - 1, 0)]).normalized() if i > 0 else (pts[1] - pts[0]).normalized()
			var d_out := (pts[mini(i + 1, pts.size() - 1)] - pts[i]).normalized() if i < pts.size() - 1 else d_in
			var tang := (d_in + d_out).normalized()
			if tang.length() < 0.01:
				tang = d_out
			var side := tang.cross(Vector3.UP).normalized()
			var miter := 1.0 / maxf(0.5, side.dot(d_out.cross(Vector3.UP).normalized()))
			if i > 0:
				along += Defs.flat(pts[i] - pts[i - 1]).length()
			var half := RoadRibbons._street_half(pts[i], tang, road_hw, wides)
			lefts.append(pts[i] - side * (half + 1.5) * miter + y)
			rights.append(pts[i] + side * (half + 1.5) * miter + y)
			vs.append(along)
			halves.append(half)


## A road's panels, written into the arrays from `at` on; returns where the
## next road's begin. Between each two of its points `i` and `i + 1`, STRIPS
## crosswise strips, so they follow the camber and the ground beneath both
## shoulders. (UV.x runs 0 to 1 kerb to kerb, the shoulders beyond; UV2 is how
## far outside a bridge deck it is and how wide the road is.)
static func _lay_road(k: _Kerbs, decks: _Decks, verts: PackedVector3Array, uvs: PackedVector2Array, uv2s: PackedVector2Array, at: int) -> int:
	var across := STRIPS + 1
	# each row's points across, kerb to kerb: [row * across + s]
	var rows := k.lefts.size()
	var row_p := PackedVector3Array()
	row_p.resize(rows * across)
	var row_uv := PackedVector2Array()
	row_uv.resize(rows * across)
	var row_uv2 := PackedVector2Array()
	row_uv2.resize(rows * across)
	for i in rows:
		var e := 1.5 / (k.halves[i] * 2.0)
		var wide := k.halves[i] * 2.0
		var left := k.lefts[i]
		var right := k.rights[i]
		var v := k.vs[i]
		for s in across:
			var u := float(s) / float(STRIPS)
			var p := left.lerp(right, u)
			row_p[i * across + s] = p
			row_uv[i * across + s] = Vector2(lerpf(-e, 1.0 + e, u), v)
			row_uv2[i * across + s] = Vector2(decks.distance(p), wide)
	# each strip's corners, from its first: q0 this row at s, q1 this row at
	# s + 1, q2 the next row at s + 1, q3 the next row at s, in ROAD_QUAD's order
	var corner_of: Array[int] = [0, 1, across + 1, across]
	var steps := PackedInt32Array()
	for idx: int in ROAD_QUAD:
		steps.append(corner_of[idx])
	for i in rows - 1:
		for s in STRIPS:
			var c0 := i * across + s
			for step: int in steps:
				var c := c0 + step
				verts[at] = row_p[c]
				uvs[at] = row_uv[c]
				uv2s[at] = row_uv2[c]
				at += 1
	return at


## How wide a road is at `p` (kerb to middle) running along `tang`: a town's
## main street (one of `wides`, its "street_wide" decor) a parking lane wider
## each side, narrowing back to the country road's `base` over the few metres
## past the edge of town. (Only a road running along the street: a side street
## starts on a main street's middle.)
static func _street_half(p: Vector3, tang: Vector3, base: float, wides: Array) -> float:
	var half := base
	for e: Array in wides:
		var b := Basis(Vector3.UP, float(e[2]))
		var r := Defs.flat(p - (e[1] as Vector3))
		if absf(r.dot(b.z)) > 1.0 or absf(tang.dot(b.x)) < 0.9:
			continue
		var size: Vector3 = e[3]
		half = maxf(half, lerpf(size.z * 0.5, base, smoothstep(0.0, 6.0, absf(r.dot(b.x)) - size.x * 0.5)))
	return half


## How far `p` is outside the nearest of `bridges`' decks (WaterMap.bridges).
static func deck_distance(p: Vector3, bridges: Array) -> float:
	return _Decks.new(bridges).distance(p)


## The bridges' decks, measured once for the thousands of points a side's
## roads ask about: each one's middle, its axis and the way across it, half
## its length and half its width. (The same sums in the same order as
## measuring each deck afresh for each point, so the distances are the same to
## the last bit: kept as 64-bit numbers, as a script's are.)
class _Decks:
	var mids := PackedVector3Array()
	var axes := PackedVector3Array()
	var sides := PackedVector3Array()
	var half_lengths := PackedFloat64Array()
	var half_widths := PackedFloat64Array()

	func _init(bridges: Array) -> void:
		for bridge: Array in bridges:
			var a: Vector3 = bridge[0]
			var b: Vector3 = bridge[1]
			var axis := b - a
			axis.y = 0.0
			var length := axis.length()
			if length < 0.001:
				continue
			axis /= length
			mids.append((a + b) * 0.5)
			axes.append(axis)
			sides.append(axis.cross(Vector3.UP))
			half_lengths.append(length * 0.5)
			half_widths.append(float(bridge[2]))

	func distance(p: Vector3) -> float:
		var d := 10000.0
		for j in mids.size():
			var offset := p - mids[j]
			var across := absf(offset.dot(sides[j])) - half_widths[j]
			var along := absf(offset.dot(axes[j])) - half_lengths[j]
			d = minf(d, maxf(across, along))
		return d


## A kind of road's arrays cut into tiles, one per ground chunk
## (WebDecals.cell: each triangle goes with the chunk its middle is over), so
## the browser can draw them as instances of their own. Compatibility draws
## at most 8 decals on an instance, and a road drawn as one instance across
## the map shows only 8 scorch marks on all its roads (WebDecals). Takes the
## arrays road_arrays makes: unindexed triangles of vertex, normal, uv, uv2.
static func split_by_chunk(arrays: Array) -> Array[Array]:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var uv2s: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var tiles := {}  # chunk -> its triangles' first vertices
	var order: Array[Vector2i] = []
	for t in range(0, vs.size() - 2, 3):
		var mid := (vs[t] + vs[t + 1] + vs[t + 2]) / 3.0
		var c := WebDecals.cell(Vector2(mid.x, mid.z))
		if not tiles.has(c):
			var firsts: Array[int] = []
			tiles[c] = firsts
			order.append(c)
		(tiles[c] as Array[int]).append(t)
	var out: Array[Array] = []
	for c in order:
		var tv := PackedVector3Array()
		var tn := PackedVector3Array()
		var tu := PackedVector2Array()
		var tu2 := PackedVector2Array()
		for t: int in tiles[c]:
			for k in 3:
				tv.append(vs[t + k])
				tn.append(ns[t + k])
				tu.append(uvs[t + k])
				tu2.append(uv2s[t + k])
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = tv
		a[Mesh.ARRAY_NORMAL] = tn
		a[Mesh.ARRAY_TEX_UV] = tu
		a[Mesh.ARRAY_TEX_UV2] = tu2
		out.append(a)
	return out
