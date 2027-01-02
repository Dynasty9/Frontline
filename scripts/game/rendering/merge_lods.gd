class_name MergeLods
extends RefCounted
## A merged mesh is drawn as one, so the engine can't pick a lighter version of
## each part in it the way it does for a model of its own: a wood merged into
## a block drew every leaf card and every scanned bough at full detail out to
## the horizon, and cast them all again into the sun's shadow maps. So merged
## meshes are given levels of detail of their own, made of their parts' own:
## a scanned trunk or bough brings the lighter versions its import baked, and
## a crown of leaf cards thins out card by card (a whole card at a time, so
## none is left a torn triangle). Each level is a list of the merged corners
## to draw, so the mesh holds its vertices once and the engine picks a level
## for the eye and the shadow maps alike, as it does for any mesh.
##
## What a group (or a part's flat triangles) carries for it, under "lod": a
## list of [first corner, corners, chain, scale], in order, where the chain
## lists the part's lighter versions as [how far off it is from the full part
## (in the part's own units), its corners (counted from its first)], lightest
## last, and scale is how much the part was scaled in the merge. A part with no
## chain is drawn whole at every level.
##
## Mats merges the parts and calls these; StructureView and TreeModels too.


## The levels a merged mesh gets: how far each may stray from the full mesh,
## in metres. The engine draws a level once that much shrinks under a pixel
## or so (Settings' mesh LOD threshold): at 1080p a pixel is some 0.15 m at
## 120 m and 0.6 m at 450 m, so these are distances, not counts. The first
## two are for a town seen from a street's height, a pixel some 3 cm.
## FL_LOD_LADDER=0.12,0.25,0.5,1,2: others, to measure.
static var LOD_LADDER := _ladder()


static func _ladder() -> Array[float]:
	var out: Array[float] = [0.03, 0.06, 0.12, 0.25, 0.5, 1.0, 2.0]
	if OS.has_environment("FL_LOD_LADDER"):
		out.assign(Array(OS.get_environment("FL_LOD_LADDER").split_floats(",")))
	return out


## A crown thinned card by card: the share of its cards each step keeps, and
## how far off that counts as, in cards' widths. A crown is a cloud of cut-out
## leaves: with a third of its cards gone at a pixel a card it reads the same
## (a lighter step taking only from the cards the one before it kept).
const CARD_KEEP: Array[float] = [0.62, 0.4, 0.24]
const CARD_ERROR: Array[float] = [0.25, 0.5, 1.0]

## FL_DEBUG_NO_LOD: merged meshes without their levels, to compare.
static var _no_lod := OS.has_environment("FL_DEBUG_NO_LOD")

## 0, 1, 2...: a run of corners drawn in order is a slice of it, made without
## a loop. Grown on the main thread only (workers only read it).
static var iota_table := PackedInt32Array()


## Corners first .. first + count - 1, in order, sliced from `iota`.
static func _iota_of(iota: PackedInt32Array, first: int, count: int) -> PackedInt32Array:
	if first + count <= iota.size():
		return iota.slice(first, first + count)
	var out := PackedInt32Array()
	out.resize(count)
	for i in count:
		out[i] = first + i
	return out


## The iota long enough for merges of up to `count` corners (main thread).
static func grow_iota(count: int) -> void:
	if iota_table.size() >= count:
		return
	var n := maxi(count, 1 << 17)
	var old := iota_table.size()
	iota_table.resize(n)
	for i in range(old, n):
		iota_table[i] = i


## The lighter versions an imported mesh's surface came with, as a chain (see
## above) in its own vertices' numbering: [[edge length, indices], ...].
static func engine_lods(mesh: Mesh, si: int, after := -1) -> Array:
	var surface: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
	var lods: Array = surface.get("lods", [])
	var out := []
	if lods.is_empty():
		return out
	var full: PackedByteArray = surface.get("index_data", PackedByteArray())
	var count := int(surface.get("index_count", 0))
	var wide := count > 0 and full.size() >= count * 4
	for li in range(after + 1, lods.size()):
		var data: PackedByteArray = lods[li]["index_data"]
		var picked := PackedInt32Array()
		picked.resize(data.size() >> (2 if wide else 1))
		for i in picked.size():
			picked[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
		out.append([float(lods[li]["edge_length"]), picked])
	return out


## Has a mesh's lighter versions (engine_lods, by surface) go with its
## triangles when it's merged (see _flat). `bias` scales how far off they
## count as: below 1 for a part mostly hidden (a tree's bark under its crown),
## whose lighter versions can show sooner.
static func carry_lods(mesh: Mesh, chains: Dictionary, bias := 1.0) -> void:
	mesh.set_meta(&"lod_chain", chains)
	if bias != 1.0:
		mesh.set_meta(&"lod_bias", bias)


## A chain in a mesh's vertex numbering, as a chain of its flat corners:
## `first` holds, for each vertex, the first corner that was it.
static func chain_to_corners(chain: Array, first: PackedInt32Array) -> Array:
	var out := []
	for entry: Array in chain:
		var src: PackedInt32Array = entry[1]
		var mapped := PackedInt32Array()
		mapped.resize(src.size())
		for i in src.size():
			mapped[i] = first[src[i]]
		out.append([entry[0], mapped])
	return out


## A crown of leaf cards (flat triangles) thinned out card by card: a chain.
## A card is the triangles that share corners; each keeps a fixed draw, so the
## cards a lighter step keeps are among those the step before it kept.
static func card_chain(v: PackedVector3Array) -> Array:
	var tris := v.size() / 3
	if tris < 8:
		return []
	# each corner's place to the first triangle that had it, then joined
	var parent := PackedInt32Array()
	parent.resize(tris)
	for t in tris:
		parent[t] = t
	var seen := {}
	for t in tris:
		for k in 3:
			var p := v[t * 3 + k]
			if seen.has(p):
				var a := _root_of(parent, int(seen[p]))
				var b := _root_of(parent, t)
				if a != b:
					parent[maxi(a, b)] = mini(a, b)
			else:
				seen[p] = t
	var span := 0.0
	var cards := 0
	var card_of := PackedInt32Array()
	card_of.resize(tris)
	var number := {}
	for t in tris:
		var r := _root_of(parent, t)
		if not number.has(r):
			number[r] = cards
			cards += 1
		card_of[t] = int(number[r])
	if cards < 6:
		return []
	# a card's width: the mean of each triangle's longest side
	for t in tris:
		var a := v[t * 3]
		var b := v[t * 3 + 1]
		var c := v[t * 3 + 2]
		span += maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	span /= tris
	var chain := []
	for s in CARD_KEEP.size():
		var keep := CARD_KEEP[s]
		var picked := PackedInt32Array()
		for t in tris:
			# (a fixed draw for each card)
			if float(hash(card_of[t] * 7919 + 13) % 1000) / 1000.0 < keep:
				picked.append(t * 3)
				picked.append(t * 3 + 1)
				picked.append(t * 3 + 2)
		chain.append([span * CARD_ERROR[s], picked])
	return chain


static func _root_of(parent: PackedInt32Array, t: int) -> int:
	while parent[t] != t:
		t = parent[t]
	return t


## A model built of kit parts (a house's sills, gutters and window frames, a
## wreck's fittings, a fence's rails) has no lighter versions of its parts,
## but a part thinner than a fraction of a pixel adds nothing to the picture:
## it goes from the levels where that's so. Its thickness is its middle
## extent (a gutter's depth, not its length; a wall's height, not its
## thickness), doubled, so it goes at under half a pixel. A part that would
## never go (thicker than the last level allows) carries nothing.
const SMALL_PART_K := 2.0
static var _nothing := PackedInt32Array()


static func small_part(mesh: Mesh, cx: Transform3D, corners: int) -> Variant:
	var size := mesh.get_aabb().size
	var a := cx.basis.x.length() * size.x
	var b := cx.basis.y.length() * size.y
	var c := cx.basis.z.length() * size.z
	var mid := maxf(minf(a, b), minf(maxf(a, b), c))
	var err := mid * SMALL_PART_K
	if err > LOD_LADDER[LOD_LADDER.size() - 1] or corners == 0:
		return null
	return [[0, corners, [[err, _nothing]], 1.0]]


## A part's lod list placed at `offset` corners into a group and scaled by
## `scale`, onto the group's.
static func add_lod(g: Dictionary, parts: Array, offset: int, scale: float) -> void:
	if parts.is_empty():
		return
	var mine: Array = g.get("lod", [])
	for p: Array in parts:
		mine.append([int(p[0]) + offset, p[1], p[2], float(p[3]) * scale])
	g["lod"] = mine


## The levels of a merged surface of `count` corners from its lod list:
## `arrays` given every corner in order as its indices (levels need them), and
## the levels returned for add_surface_from_arrays ({} for none). Runs on a
## worker for StructureView's blocks: typed values and no whole-number
## division only (AGENTS.md); `iota` is the one it was handed (a copy of
## iota_table taken on the main thread, which may grow it meanwhile), or the
## corners shared (StructureView._share_corners): the first one like each.
static func lod_surface(arrays: Array, parts: Array, count: int, iota: PackedInt32Array) -> Dictionary:
	var lods := {}
	if parts.is_empty() or count <= 0 or _no_lod:
		return lods
	arrays[Mesh.ARRAY_INDEX] = _iota_of(iota, 0, count)
	Mats.mark("lod index")
	var last := count
	for e: float in LOD_LADDER:
		var idx := PackedInt32Array()
		# (corners drawn whole are gathered into runs, appended a run at a time)
		var run := 0
		for p: Array in parts:
			var chain: Array = p[2]
			var s: float = p[3]
			var src := PackedInt32Array()
			var found := false
			for entry: Array in chain:
				var err: float = entry[0]
				if err * s <= e:
					src = entry[1]
					found = true
			if not found:
				continue
			var first: int = p[0]
			if first > run:
				idx.append_array(_iota_of(iota, run, first - run))
			if not src.is_empty():
				var shifted := PackedInt32Array()
				shifted.resize(src.size())
				for k in src.size():
					shifted[k] = iota[src[k] + first]
					if k & 4095 == 4095:
						Mats.breathe()
				idx.append_array(shifted)
			var n: int = p[1]
			run = first + n
			Mats.breathe()
		if run < count:
			idx.append_array(_iota_of(iota, run, count - run))
		# (a level only where it saves something worth a switch)
		if idx.size() < last - (last >> 4):
			# RenderingServer rejects an empty index buffer. A zero-area triangle
			# keeps the vanished level valid without drawing any surface.
			if idx.is_empty():
				idx = PackedInt32Array([0, 0, 0])
			lods[e] = idx
			last = idx.size()
	if lods.is_empty():
		arrays[Mesh.ARRAY_INDEX] = null
	return lods
