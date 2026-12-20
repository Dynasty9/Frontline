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


## A kind of road's ribbons as the arrays of its mesh (Atmosphere.road_mesh
## makes the mesh of them). It reads nothing but what it's given, so a joining
## player's roads are worked out on a worker while the ground is still being
## shaped (ClientLoad._roads_job): the town's streets were half a second of the
## loading screen in one frame.
static func road_arrays(polys: Array, team: int, wides: Array, bridges: Array) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var road_hw := 2.9 if team == 2 else 2.4
	var y := Vector3(0, 0.02 if team == 2 else 0.026 + team * 0.004, 0)
	var any := false
	for poly: Variant in polys:
		var pts := _points(poly)
		if pts.size() < 2:
			continue
		var kerbs := _Kerbs.new(pts, road_hw, y, wides)
		for i in pts.size() - 1:
			_lay_panel(st, kerbs, i, bridges)
			any = true
	return st.commit_to_arrays() if any else []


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


## The panels between a road's points `i` and `i + 1`: eight crosswise strips,
## so they follow the camber and the ground beneath both shoulders. (UV.x runs
## 0 to 1 kerb to kerb, the shoulders beyond; UV2 is how far outside a bridge
## deck it is and how wide the road is.)
static func _lay_panel(st: SurfaceTool, k: _Kerbs, i: int, bridges: Array) -> void:
	var q: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO]
	var uv: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO]
	var e0 := 1.5 / (k.halves[i] * 2.0)
	var e1 := 1.5 / (k.halves[i + 1] * 2.0)
	var wide: Array[float] = [k.halves[i] * 2.0, k.halves[i] * 2.0, k.halves[i + 1] * 2.0, k.halves[i + 1] * 2.0]
	for strip in 8:
		var u0 := float(strip) / 8.0
		var u1 := float(strip + 1) / 8.0
		q[0] = k.lefts[i].lerp(k.rights[i], u0)
		q[1] = k.lefts[i].lerp(k.rights[i], u1)
		q[2] = k.lefts[i + 1].lerp(k.rights[i + 1], u1)
		q[3] = k.lefts[i + 1].lerp(k.rights[i + 1], u0)
		uv[0] = Vector2(lerpf(-e0, 1.0 + e0, u0), k.vs[i])
		uv[1] = Vector2(lerpf(-e0, 1.0 + e0, u1), k.vs[i])
		uv[2] = Vector2(lerpf(-e1, 1.0 + e1, u1), k.vs[i + 1])
		uv[3] = Vector2(lerpf(-e1, 1.0 + e1, u0), k.vs[i + 1])
		for idx: int in ROAD_QUAD:
			st.set_normal(Vector3.UP)
			st.set_uv(uv[idx])
			st.set_uv2(Vector2(deck_distance(q[idx], bridges), wide[idx]))
			st.add_vertex(q[idx])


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
	var distance := 10000.0
	for bridge: Array in bridges:
		var a: Vector3 = bridge[0]
		var b: Vector3 = bridge[1]
		var axis := Defs.flat(b - a)
		var length := axis.length()
		if length < 0.001:
			continue
		axis /= length
		var offset := p - (a + b) * 0.5
		var across := absf(offset.dot(axis.cross(Vector3.UP))) - float(bridge[2])
		var along := absf(offset.dot(axis)) - length * 0.5
		distance = minf(distance, maxf(across, along))
	return distance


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
