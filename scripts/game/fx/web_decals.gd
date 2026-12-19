class_name WebDecals
## Room for marks on the ground in the browser.
##
## The browser draws with Godot's Compatibility renderer, which gives each
## mesh instance at most 8 decals (MAX_DECAL_CULL in drivers/gles3). It pairs
## every decal whose box overlaps an instance's box, near or far, faded or
## not, and draws the first 8 of them; the rest are dropped from that
## instance, so a mark can vanish from one ground chunk while it still shows
## on the next. It counts per instance, not per mesh resource: the ground's
## chunks (64 m at most) share their meshes but each is an instance of its own, and so
## is each road tile there (Atmosphere.road_mesh).
##
## So before a scorch or ember mark is laid in the browser, every receiver
## under it (ground chunk or road tile) must hold fewer than 8 marks, counted
## by overlapping boxes as the renderer counts them. Where one is full, the
## oldest scorch mark over it makes room; where only marks that must stay
## (wrecks' burnt ground, glowing embers) fill it, the new mark is left out.

## What a Compatibility mesh instance draws at most.
const PER_INSTANCE := 8
## Every decal projected on the ground (Res.GROUND_DECAL_LAYER) is in this group.
const GROUP := &"ground_decal"
## Road tiles in the browser (Atmosphere.road_mesh) are in this group.
const ROAD_TILES := &"web_road_tile"
## Added round every box, so the count never comes out under the renderer's.
const MARGIN := 0.5
## The most the ground's chunks span: Atmosphere cuts the ground into as few
## equal chunks as keep each within this (61.2 m on a 1 km map), chunk_side.
const CHUNK_MAX := 64.0
## Drawing with the Compatibility renderer (the browser's), where the limit
## holds. (Not Vfx.gl, which a test sets to try the CPU particles alone.)
static var compat := RenderingServer.get_current_rendering_method() == "gl_compatibility"
## FL_WEB_DECALS_OFF: lay every mark and draw roads whole, as before this
## (to measure what the browser drops without it: report).
static var off := OS.has_environment("FL_WEB_DECALS_OFF")
## Metadata on a decal that grows (an ember patch): the size it grows to.
const REACH := &"web_reach"


## The ground under a decal: its box seen from above, grown by MARGIN. A
## growing decal counts at the size it will reach.
static func decal_rect(dc: Decal) -> Rect2:
	var size := dc.size
	var reach: float = dc.get_meta(REACH, 0.0)
	size.x = maxf(size.x, reach)
	size.z = maxf(size.z, reach)
	var b := dc.global_transform.basis
	var h := size * 0.5
	var ex := absf(b.x.x) * h.x + absf(b.y.x) * h.y + absf(b.z.x) * h.z
	var ez := absf(b.x.z) * h.x + absf(b.y.z) * h.y + absf(b.z.z) * h.z
	var p := dc.global_position
	return Rect2(p.x - ex, p.z - ez, ex * 2.0, ez * 2.0).grow(MARGIN)


## The ground under a mark `d` across at p, whichever way it is turned.
static func footprint(p: Vector3, d: float) -> Rect2:
	var h := d * 0.5 * sqrt(2.0)
	return Rect2(p.x - h, p.z - h, h * 2.0, h * 2.0).grow(MARGIN)


## The side of the ground's chunks on this map, as Atmosphere._build_ground
## cuts them: GROUND_HALF * 2 into GROUND_CHUNKS equal parts.
static func chunk_side() -> float:
	var span := (MapDims.HALF + 8.0) * 2.0
	return span / ceilf(span / CHUNK_MAX)


## The ground chunk a point is over.
static func cell(p: Vector2) -> Vector2i:
	var half := MapDims.HALF + 8.0
	var side := chunk_side()
	return Vector2i(floori((p.x + half) / side), floori((p.y + half) / side))


static func cell_rect(c: Vector2i) -> Rect2:
	var half := MapDims.HALF + 8.0
	var side := chunk_side()
	return Rect2(-half + c.x * side, -half + c.y * side, side, side)


## The ground chunks `r` reaches.
static func cells_under(r: Rect2) -> Array[Rect2]:
	var out: Array[Rect2] = []
	var a := cell(r.position)
	var b := cell(r.end)
	for x in range(a.x, b.x + 1):
		for z in range(a.y, b.y + 1):
			out.append(cell_rect(Vector2i(x, z)))
	return out


## Of `under`, those `r` reaches that already hold PER_INSTANCE of `laid`.
static func full(r: Rect2, under: Array[Rect2], laid: Array[Rect2]) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for rc in under:
		if not rc.intersects(r):
			continue
		var n := 0
		for m in laid:
			if m.intersects(rc):
				n += 1
		if n >= PER_INSTANCE:
			out.append(rc)
	return out


## The oldest of `kept` (oldest first) over any of `crowded`, or -1.
static func oldest_over(crowded: Array[Rect2], kept: Array[Rect2]) -> int:
	for i in kept.size():
		for rc in crowded:
			if kept[i].intersects(rc):
				return i
	return -1


## The receivers under r in the scene: ground chunks and the road tiles there.
static func receivers(tree: SceneTree, r: Rect2) -> Array[Rect2]:
	var out := cells_under(r)
	for n in tree.get_nodes_in_group(ROAD_TILES):
		var mi := n as MeshInstance3D
		if mi == null or not mi.is_inside_tree():
			continue
		var ab := mi.global_transform * mi.get_aabb()
		var tile := Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z)
		if tile.intersects(r):
			out.append(tile)
	return out


## Every mark on the ground in the scene.
static func marks(tree: SceneTree) -> Array[Rect2]:
	var out: Array[Rect2] = []
	for n in tree.get_nodes_in_group(GROUP):
		var dc := n as Decal
		if dc and dc.is_inside_tree() and not dc.is_queued_for_deletion():
			out.append(decal_rect(dc))
	return out


## Makes room for a mark over `r` by taking away the oldest of `scorches`
## ([decal, ...] entries, oldest first) over full receivers. False when it
## can't: something that has to stay fills a receiver there.
static func make_room(tree: SceneTree, r: Rect2, scorches: Array) -> bool:
	var under := receivers(tree, r)
	for _try in scorches.size() + 1:
		var crowded := full(r, under, marks(tree))
		if crowded.is_empty():
			return true
		var kept: Array[Rect2] = []
		for e: Array in scorches:
			kept.append(decal_rect(e[0]))
		var i := oldest_over(crowded, kept)
		if i < 0:
			return false
		var dc: Decal = scorches[i][0]
		scorches.remove_at(i)
		dc.remove_from_group(GROUP)
		dc.queue_free()
	return false


## What the renderer drops now, counted as it counts: for every ground chunk,
## road tile and whole road (`roads`, drawn as one instance) the marks
## overlapping it, and how many of those are past its 8.
static func report(tree: SceneTree, roads: Array[MeshInstance3D]) -> String:
	var ms := marks(tree)
	var counts := {}  # receiver rect -> marks on it
	for m in ms:
		for rc in cells_under(m):
			counts[rc] = int(counts.get(rc, 0)) + 1
	var others: Array[Rect2] = []
	for n in tree.get_nodes_in_group(ROAD_TILES):
		var mi := n as MeshInstance3D
		if mi and mi.is_inside_tree():
			var ab := mi.global_transform * mi.get_aabb()
			others.append(Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z))
	for mi in roads:
		var ab := mi.global_transform * mi.get_aabb()
		others.append(Rect2(ab.position.x, ab.position.z, ab.size.x, ab.size.z))
	for rc in others:
		for m in ms:
			if m.intersects(rc):
				counts[rc] = int(counts.get(rc, 0)) + 1
	var worst := 0
	var over := 0
	var dropped := 0
	for rc: Rect2 in counts:
		var n: int = counts[rc]
		worst = maxi(worst, n)
		if n > PER_INSTANCE:
			over += 1
			dropped += n - PER_INSTANCE
	return "marks=%d receivers=%d worst=%d over8=%d dropped=%d" % [ms.size(), counts.size(), worst, over, dropped]
