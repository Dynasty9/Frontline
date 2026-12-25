class_name TownGen
extends RefCounted
## Lays out the built-up parts of the map so they read like real places: a
## town on a street grid around a square (houses on lots facing the street,
## gardens behind them closed off by hedges and fences, sidewalks, street
## lights, power lines with drops to the houses, a playground, a park, shops
## near the middle), hamlets strung along the country road, farmsteads with
## orchards, and hedged fields laid out along the roads.
##
## Anything that matters to the fighting (walls, hedges, trees, cars, crates)
## is a structure. Street furniture goes into world.decor and is drawn by
## Decor on each client.

const ROAD_HW := 2.9
const CURB := ROAD_HW  # the kerb meets the carriageway without a grass strip
const WALK := 4.8  # back of the sidewalk
const CORNER_R := 1.6  # the kerb's radius round a crossroads corner (the sidewalk is 1.9 m wide)


## Where a post stands on a crossroads corner (from the crossing's middle,
## toward the sx, sz corner): on the rounded paving, 0.55 m back from its kerb.
## (`wide_x`, `wide_z`: how much wider than a side street the streets running
## along x and along z are there, PARK_LANE for a main street.)
static func corner_post(sx: float, sz: float, wide_x := 0.0, wide_z := 0.0) -> Vector3:
	var back := CURB + CORNER_R - (CORNER_R - 0.55) * sqrt(0.5)
	return Vector3(sx * (back + wide_z), 0, sz * (back + wide_x))

const FRONT := 5.2  # lot frontage line
const S := 40.0  # between parallel streets
const REACH := 56.0  # the main streets run this far each way from the middle
const LOT_D := 14.5  # lot depth
## The main streets are wider than the side streets by a parking lane down
## each side, outside the two traffic lanes, marked off from them by a solid
## line: the kerbs, pavements and lots along them stand that much further
## back. Cars park there and the traffic gets by; the side streets have no
## room for it.
const PARK_LANE := 2.2
# The bits of a junction's arms, in order.
const JUNCTION_ARMS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
## Nests on the country power poles: at most this many on a map, on about
## this many poles in a hundred of those out in the open country, this far
## from the town's middle and a village's, and this far apart.
const NEST_MOST := 4
const NEST_ODDS := 30
const NEST_FROM_TOWN := 240.0
const NEST_FROM_VILLAGE := 130.0
const NEST_APART := 180.0
const BAY_L := 5.8  # a parking bay marked out in a parking lane: its length along it (room to pull in and out)
const BAY_W := PARK_LANE  # and its width: the lane's
const PARK_OUT := CURB + PARK_LANE - BAY_W * 0.5  # a car parked in one: its middle from the middle of the road
const BUILD_L := 2.6  # a kerb build-out between runs of bays: its length along the kerb
## The decor that lies flat on the ground or hangs overhead: nothing stands
## on it, nothing need keep clear of it.
const FLAT_DECOR := ["yard", "walk", "curb", "walk_crossing", "curb_crossing", "junction", "zebra", "bays", "lane_edge", "street_wide", "stop_line", "tactile", "buildout", "drive", "path", "pave", "lot_pave", "forecourt", "road_seal", "crop", "wire", "drop", "garden", "soft"]

var mg: Variant  # MapGen
var world: Variant
var rng: RandomNumberGenerator
var decor: Array = []  # [kind, pos, yaw, extra]
var center := Vector3.ZERO
var reach := REACH  # how far the main streets run each way from the middle (a premade city's grid is wider)
## (a premade city: plan_grid) The city thins out towards its edge as a real
## one does: tall terraces round the middle, then houses on their own plots,
## then bungalows with big gardens and empty lots, and the street grid's
## corners left as fields, so its outline is round, not a square.
var taper := false
var _half_grid := Vector2.ONE  # (taper) the grid's half-size in metres, to the last side street
var pieces: Array = []  # straight street pieces [a, b, main?]
var node_dirs := {}  # Vector2i (rounded node) -> {Vector2i direction: true}
var rect := Rect2()
var main_road := PackedVector3Array()  # HQ to HQ through the town
var cross_road := PackedVector3Array()  # edge to edge through the town
var hamlet := {}  # the first of the hamlets
var hamlets: Array = []  # {"c": centre, "d": road direction} of every village on the country roads
var poles: Array = []  # [base, yaw] of every utility pole (town and country)
var keep_clear: Array = []  # [centre, half, yaw] of each place the country power line keeps off (a filling station's apron)
var _fronts: Array = []  # front wall tops of houses, for the service drops
var _fence_keys := {}
var _depth := LOT_D  # depth of the lot being built (shallower where the block is crowded)
var square := Vector3.INF  # the middle of the town square
var square_q := Vector3.ZERO  # which corner of the central crossroads it fills
var square_flag: Array = []  # the flagpole on it (decor; the town's supply dump takes its place)
## Yard dressing (see _yard_life), kept apart and put after the rest of the
## decor, so every older piece keeps its place in the list and so its look.
var _yard_decor: Array = []
var church_at := Vector3.INF  # where the parish church stands (none: INF)
var _church_decor: Array = []  # its churchyard's dressing (decor, after everything else)
var _shop_decor: Array = []  # what the shops put out (decor, after the yards'; see _shop_wares)
var _street_decor: Array = []  # the streets' furniture (decor, after the shops'; see _street_furniture)
var _lane_decor: Array = []  # the main streets' lane lines (decor, after everything else; see _lane_lines)
var _vacant: Array = []  # [front, n, d, W] of each car park and bombed-out lot, for the hoardings
var farmsteads: Array = []  # {"base", "t", "n"} of each farm (its gate, along the road, away from it), for farmyards()
var _playgrounds: Array = []  # [middle, n, d, W, depth] of each playground, for playground_riders()


func _init(m: Variant) -> void:
	mg = m
	world = m.world
	rng = m.rng


func _d(kind: String, p: Vector3, yaw := 0.0, extra: Variant = null) -> void:
	if kind == "fence" and (extra as Vector3).x > 2.2:
		var size: Vector3 = extra
		var count := ceili(size.x / 2.2)
		var length := size.x / count
		for i in count:
			# (every bay but the last shares its end post with the next)
			var linked := BuildingFences.LINKED if i < count - 1 else 0
			_d(kind, p + Basis(Vector3.UP, yaw).x * ((i + 0.5) * length - size.x * 0.5), yaw, Vector3(length, size.y, int(size.z) | linked))
		return
	# Store world heights once so clients, replay and breakage agree on the same positions.
	p.y += world.terrain.landform.height(p)
	if kind == "wire":
		extra = extra.duplicate()
		var end: Vector3 = extra[0]
		end.y += world.terrain.landform.height(end)
		extra[0] = end
	elif kind == "drop":
		var end: Vector3 = extra
		end.y += world.terrain.landform.height(end)
		extra = end
	decor.append([kind, p, yaw, extra])


static func yaw_along(d: Vector3) -> float:
	return atan2(-d.z, d.x)  # local +x runs along d


static func _perp(d: Vector3) -> Vector3:
	return Vector3(-d.z, 0, d.x)


static func _key(p: Vector3) -> Vector2i:
	return Vector2i(int(round(p.x)), int(round(p.z)))


static func _dkey(d: Vector3) -> Vector2i:
	return Vector2i(int(round(d.x)), int(round(d.z)))


func _has_dir(node: Vector3, d: Vector3) -> bool:
	return (node_dirs.get(_key(node), {}) as Dictionary).has(_dkey(d))


## How much wider than a side street piece `pc` is (its parking lanes).
static func _wide(pc: Array) -> float:
	return PARK_LANE if pc[2] else 0.0


## How much wider than a side street the street running off `node` along `d`
## is: the main streets are the two through the middle of the town.
func _arm(node: Vector3, d: Vector3) -> float:
	var along_x := absf(d.x) > 0.5 and absf(node.z - center.z) < 0.5
	var along_z := absf(d.z) > 0.5 and absf(node.x - center.x) < 0.5
	return PARK_LANE if along_x or along_z else 0.0


func _straight(a: Vector3, b: Vector3) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := maxi(1, int(ceil(a.distance_to(b) / 3.0)))
	for i in n + 1:
		out.append(a.lerp(b, float(i) / n))
	return out


## Paved things are road as far as the fighting goes: quick to cross, no cover.
func _pave(p: Vector3, yaw: float, size: Vector3) -> void:
	if world.terrain:
		world.terrain.paint_box(p, Vector2(size.x * 0.5, size.z * 0.5), yaw, TerrainMap.ROAD)


func _reserve(p: Vector3, half: Vector2, yaw: float) -> void:
	mg._place([Vector2(p.x, p.z), half, yaw])


# --- the street plan ---------------------------------------------------------------

func plan_town(c: Vector3) -> void:
	center = c
	rect = Rect2(c.x - reach, c.z - reach, reach * 2.0, reach * 2.0)
	# the two main streets cross in the middle; side streets close some of the blocks
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var stops := [-reach, -S, 0.0, S, reach]
		for i in 4:
			pieces.append([c + ax * stops[i], c + ax * stops[i + 1], true])
	var ring := []
	for sx: int in [-1, 1]:
		for sz: int in [-1, 1]:
			ring.append([Vector3(0, 0, sz), Vector3(sx, 0, sz)])
			ring.append([Vector3(sx, 0, 0), Vector3(sx, 0, sz)])
	for i in range(ring.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: Array = ring[i]
		ring[i] = ring[j]
		ring[j] = t
	var k := rng.randi_range(4, 6)
	for i in k:
		pieces.append([c + (ring[i][0] as Vector3) * S, c + (ring[i][1] as Vector3) * S, false])
	for pc: Variant in pieces:
		var d: Vector3 = ((pc[1] as Vector3) - (pc[0] as Vector3)).normalized()
		for e: Variant in [[pc[0], d], [pc[1], -d]]:
			var key := _key(e[0])
			if not node_dirs.has(key):
				node_dirs[key] = {}
			node_dirs[key][_dkey(e[1])] = true


## (a premade map's town) A bigger place's street plan: the two main streets
## cross in the middle and run out a block past the last side street; a side
## street runs on every line of the grid, `blocks` (x, z) streets each way,
## all but those `drop` names (each [x0, z0, x1, z1] in streets from the
## middle: the grid lines' crossings it runs between).
func plan_grid(c: Vector3, blocks: Vector2i, drop: Array = [], keep: Array[Vector3] = []) -> void:
	center = c
	var ext := Vector2(blocks.x * S + 16.0, blocks.y * S + 16.0)
	reach = maxf(ext.x, ext.y)
	_half_grid = Vector2(maxf(1, blocks.x) * S, maxf(1, blocks.y) * S)
	rect = Rect2(c.x - ext.x, c.z - ext.y, ext.x * 2.0, ext.y * 2.0)
	var dropped := {}
	for dd: Array in drop:
		var a := Vector2i(int(dd[0]), int(dd[1]))
		var b := Vector2i(int(dd[2]), int(dd[3]))
		dropped[[a, b]] = true
		dropped[[b, a]] = true
	for ax: int in 2:
		var n: int = blocks.x if ax == 0 else blocks.y
		var along := Vector3.RIGHT if ax == 0 else Vector3.BACK
		var stops := [-(n * S + 16.0)]
		for k: int in range(-n, n + 1):
			stops.append(k * S)
		stops.append(n * S + 16.0)
		for i: int in stops.size() - 1:
			pieces.append([c + along * float(stops[i]), c + along * float(stops[i + 1]), true])
	# the side streets: every grid line but the main streets', a block at a time
	# (a tapering city's grid stops short of its corners, a street or two
	# further out here than there: its edge is ragged and round)
	var edge := RandomNumberGenerator.new()
	edge.seed = int(absf(c.x) * 7.0) * 7919 + int(absf(c.z) * 7.0) * 31 + 29
	for x: int in range(-blocks.x, blocks.x + 1):
		for z: int in range(-blocks.y, blocks.y + 1):
			var cut := 0.98 + edge.randf_range(-0.1, 0.1)
			# (never one a road or a bridge comes in to: `keep`)
			var held := false
			for kp: Vector3 in keep:
				if Defs.flat(kp - (c + Vector3(x * S, 0, z * S))).length() < S * 0.5 + 2.0:
					held = true
			if held:
				cut = INF
			if z != 0 and x < blocks.x and not dropped.has([Vector2i(x, z), Vector2i(x + 1, z)]):
				if not taper or ring_at(c + Vector3((x + 0.5) * S, 0, z * S)) < cut:
					pieces.append([c + Vector3(x * S, 0, z * S), c + Vector3((x + 1) * S, 0, z * S), false])
			if x != 0 and z < blocks.y and not dropped.has([Vector2i(x, z), Vector2i(x, z + 1)]):
				if not taper or ring_at(c + Vector3(x * S, 0, (z + 0.5) * S)) < cut:
					pieces.append([c + Vector3(x * S, 0, z * S), c + Vector3(x * S, 0, (z + 1) * S), false])
	for pc: Array in pieces:
		var d: Vector3 = ((pc[1] as Vector3) - (pc[0] as Vector3)).normalized()
		for e: Array in [[pc[0], d], [pc[1], -d]]:
			var key := _key(e[0])
			if not node_dirs.has(key):
				node_dirs[key] = {}
			node_dirs[key][_dkey(e[1])] = true


## The town's own streets as roads: the main streets end to end, and every
## side street.
func grid_roads() -> Array:
	var out := []
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		var lo := center
		var hi := center
		for pc: Array in pieces:
			if pc[2]:
				for p: Vector3 in [pc[0], pc[1]]:
					if absf((p - center).dot(ax.cross(Vector3.UP))) < 0.1:
						if (p - center).dot(ax) < (lo - center).dot(ax):
							lo = p
						if (p - center).dot(ax) > (hi - center).dot(ax):
							hi = p
		out.append(_straight(lo, hi))
	for pc: Array in pieces:
		if not pc[2]:
			out.append(_straight(pc[0], pc[1]))
	return out


## Country roads in from both HQs and both map edges, joining the main streets
## where they leave town; a hamlet sits on the longer side of the cross road -
## on a big map one on each side, and a village on the road between each HQ
## and the town as well.
func build_roads(hq0: Vector3, hq1: Vector3) -> Array:
	var c := center
	var edge := MapDims.HALF + 4.0
	var big := MapDims.HALF > 200.0
	var s_end := c + Vector3(0, 0, reach)
	var n_end := c - Vector3(0, 0, reach)
	var w_end := c - Vector3(reach, 0, 0)
	var e_end := c + Vector3(reach, 0, 0)
	var south := [Vector3(hq0.x + 14.0, 0, edge), hq0 + Vector3(14.0, 0, -12.0)]
	if big:
		var vs := TrenchNet.snap_pos((south.back() as Vector3).lerp(s_end + Vector3(0, 0, 14), 0.5))
		hamlets.append({"c": vs, "d": Vector3.FORWARD})
		mg._wobble(south, south.back(), vs + Vector3(0, 0, 20))
		for o: float in [20.0, 7.0, -7.0, -20.0]:
			south.append(vs + Vector3(0, 0, o))
	mg._wobble(south, south.back(), s_end + Vector3(0, 0, 14))
	south.append(s_end + Vector3(0, 0, 14))
	south.append(s_end)
	var north := [n_end, n_end - Vector3(0, 0, 14)]
	if big:
		var vn := TrenchNet.snap_pos((north.back() as Vector3).lerp(hq1 + Vector3(-14.0, 0, 12.0), 0.5))
		hamlets.append({"c": vn, "d": Vector3.FORWARD})
		mg._wobble(north, north.back(), vn + Vector3(0, 0, 20))
		for o: float in [20.0, 7.0, -7.0, -20.0]:
			north.append(vn + Vector3(0, 0, o))
	mg._wobble(north, north.back(), hq1 + Vector3(-14.0, 0, 12.0))
	north.append(hq1 + Vector3(-14.0, 0, 12.0))
	north.append(Vector3(hq1.x - 14.0, 0, -edge))
	main_road = mg._smooth(south)
	main_road.append_array(_straight(s_end, n_end).slice(1))
	main_road.append_array(mg._smooth(north).slice(1))
	# the cross road, with a straight run through a hamlet on its longer side
	var west := [Vector3(-edge, 0, c.z + rng.randf_range(-22, 22))]
	var east := [e_end, e_end + Vector3(14, 0, 0)]
	var east_far := Vector3(edge, 0, c.z + rng.randf_range(-22, 22))
	var on_west := (w_end.x + edge) > (edge - e_end.x)
	if on_west or big:
		var hx := (-edge + w_end.x) * 0.5
		var h := TrenchNet.snap_pos(Vector3(hx, 0, lerpf((west[0] as Vector3).z, c.z, 0.55)))
		hamlets.append({"c": h, "d": Vector3.RIGHT})
		mg._wobble(west, west[0], h - Vector3(20, 0, 0))
		for o: float in [-20.0, -7.0, 7.0, 20.0]:
			west.append(h + Vector3(o, 0, 0))
		mg._wobble(west, west.back(), w_end - Vector3(14, 0, 0))
	else:
		mg._wobble(west, west[0], w_end - Vector3(14, 0, 0))
	west.append(w_end - Vector3(14, 0, 0))
	west.append(w_end)
	if not on_west or big:
		var hx2 := (e_end.x + edge) * 0.5
		var h2 := TrenchNet.snap_pos(Vector3(hx2, 0, lerpf(c.z, east_far.z, 0.45)))
		hamlets.append({"c": h2, "d": Vector3.RIGHT})
		mg._wobble(east, east.back(), h2 - Vector3(20, 0, 0))
		for o: float in [-20.0, -7.0, 7.0, 20.0]:
			east.append(h2 + Vector3(o, 0, 0))
		mg._wobble(east, east.back(), east_far)
	else:
		mg._wobble(east, east.back(), east_far)
	east.append(east_far)
	if not hamlets.is_empty():
		hamlet = hamlets[0]
	cross_road = mg._smooth(west)
	cross_road.append_array(_straight(w_end, e_end).slice(1))
	cross_road.append_array(mg._smooth(east).slice(1))
	var roads := [main_road, cross_road]
	for pc: Variant in pieces:
		if not pc[2]:
			roads.append(_straight(pc[0], pc[1]))
	return roads


# --- streetscape ------------------------------------------------------------------

func streetscape() -> void:
	# sidewalks and curbs along both sides of every piece of street
	# (the main streets' kerbs and pavements a parking lane further out: see PARK_LANE)
	for pc: Variant in pieces:
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		var yaw := yaw_along(d)
		var ex := _wide(pc)
		for s: float in [-1.0, 1.0]:
			var n := _perp(d) * s
			var t0 := WALK + _arm(a, n) if _has_dir(a, n) else 0.0
			var t1 := length - WALK - _arm(b, n) if _has_dir(b, n) else length
			var mid := a + d * (t0 + t1) * 0.5
			var ws := Vector3(t1 - t0, 0.12, WALK - CURB)
			var wp := mid + n * ((CURB + WALK) * 0.5 + ex)
			_d("walk", wp, yaw, ws)
			_pave(wp, yaw, ws)
			_d("curb", mid + n * (CURB + ex + 0.09), yaw, Vector3(t1 - t0, 0.17, 0.18))
			if ex > 0.0:
				_pave(a + d * length * 0.5 + n * (CURB + ex * 0.5), yaw, Vector3(length, 0.0, ex))
	# corners and junctions
	for key: Variant in node_dirs:
		var dirs: Dictionary = node_dirs[key]
		var p := Vector3(key.x, 0, key.y)
		if dirs.size() >= 2 and not (dirs.size() == 2 and (dirs.has(Vector2i(1, 0)) and dirs.has(Vector2i(-1, 0)) or dirs.has(Vector2i(0, 1)) and dirs.has(Vector2i(0, -1)))):
			# (as wide across x as the street running along z, and the other way)
			var jx := maxf(_arm(p, Vector3.BACK) if dirs.has(Vector2i(0, 1)) else 0.0, _arm(p, Vector3.FORWARD) if dirs.has(Vector2i(0, -1)) else 0.0)
			var jz := maxf(_arm(p, Vector3.RIGHT) if dirs.has(Vector2i(1, 0)) else 0.0, _arm(p, Vector3.LEFT) if dirs.has(Vector2i(-1, 0)) else 0.0)
			# (and in its height which ways a street runs off it: Decor)
			var arms := 0
			for i in 4:
				if dirs.has(JUNCTION_ARMS[i]):
					arms += 1 << i
			_d("junction", p, 0.0, Vector3((ROAD_HW + jx) * 2.0 + 0.1, arms + 0.02, (ROAD_HW + jz) * 2.0 + 0.1))
		for sx: int in [-1, 1]:
			for sz: int in [-1, 1]:
				var hx: bool = dirs.has(Vector2i(sx, 0))
				var hz: bool = dirs.has(Vector2i(0, sz))
				var m := (CURB + WALK) * 0.5
				var w := WALK - CURB
				if hx and hz:
					# the kerb turns the corner on a radius, as lorries need it to
					# (back from each street's kerb: the one along x sets how far
					# out along z it is, and the other way round)
					var cp := p + Vector3(sx * (m + _arm(p, Vector3(0, 0, sz))), 0, sz * (m + _arm(p, Vector3(sx, 0, 0))))
					_d("walk_corner", cp, 0.0, Vector3(sx * w, CORNER_R, sz * w))
					_pave(cp, 0.0, Vector3(w, 0.12, w))
				elif not hx and not hz and dirs.has(Vector2i(-sx, 0)) and dirs.has(Vector2i(0, -sz)):
					# the outside of a bend
					var r1 := p + Vector3(sx * WALK * 0.5, 0, sz * m)
					_d("walk", r1, 0.0, Vector3(WALK, 0.12, w))
					var r2 := p + Vector3(sx * m, 0, sz * CURB * 0.5)
					_d("walk", r2, PI * 0.5, Vector3(CURB, 0.12, w))
					_pave(r1, 0.0, Vector3(WALK, 0.12, w))
					_d("curb", p + Vector3(sx * CURB * 0.5, 0, sz * (CURB + 0.09)), 0.0, Vector3(CURB, 0.17, 0.18))
					_d("curb", p + Vector3(sx * (CURB + 0.09), 0, sz * CURB * 0.5), PI * 0.5, Vector3(CURB, 0.17, 0.18))
	# zebra crossings round the central crossroads (across the parking lanes too)
	var zebras: Array[Vector3] = []
	for d4: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		zebras.append(center + d4 * (7.0 + PARK_LANE))
		_d("zebra", zebras.back(), yaw_along(d4), (ROAD_HW + PARK_LANE) * 2.0 - 0.4)
	_lane_lines(zebras)
	_street_lights()
	_town_poles()
	_street_bits()


## The main streets' lanes: down both sides of both of them, the solid line
## that marks the parking lane off from the traffic, from one side street's
## corner to the next and stopped short of the zebras; and, for the road's own
## surface (Atmosphere.make_road_mesh), how wide each main street is. Put after
## the rest of the decor, so every older piece keeps its look.
func _lane_lines(zebras: Array[Vector3]) -> void:
	var main_decor := decor
	decor = _lane_decor
	for ax: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
		_d("street_wide", center, yaw_along(ax), Vector3(reach * 2.0, 0.0, (ROAD_HW + PARK_LANE) * 2.0))
	for pc: Variant in pieces:
		if not pc[2]:
			continue
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		for s: float in [-1.0, 1.0]:
			var n := _perp(d) * s
			# where it doesn't run: round a side street's corner, the last metre
			# before the street leaves town, either side of a zebra
			var gaps: Array[Vector2] = []
			for e: Array in [[a, 0.0], [b, length]]:
				var node: Vector3 = e[0]
				var r := 0.0
				if _has_dir(node, n):
					r = CURB + _arm(node, n) + CORNER_R + 0.6
				elif (node_dirs.get(_key(node), {}) as Dictionary).size() <= 1:
					r = 1.0
				gaps.append(Vector2(float(e[1]) - r, float(e[1]) + r))
			for z in zebras:
				if absf((z - a).dot(n)) < 1.0:
					gaps.append(Vector2((z - a).dot(d) - 2.4, (z - a).dot(d) + 2.4))
			gaps.sort_custom(func(p: Vector2, q: Vector2) -> bool: return p.x < q.x)
			gaps.append(Vector2(length, length))
			var t := 0.0
			for g: Vector2 in gaps:
				var end := clampf(g.x, 0.0, length)
				if end - t > 1.0:
					_d("lane_edge", a + d * (t + end) * 0.5 + n * (CURB + 0.06), yaw_along(d), end - t)
				t = maxf(t, g.y)
	_lane_decor = decor
	decor = main_decor


func _street_lights() -> void:
	var flip := 1.0
	for pc: Variant in pieces:
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		var t := 8.0
		while t < length - 3.0:
			var n := _perp(d) * flip
			flip = -flip
			if (t < 7.0 + _arm(a, n) and _has_dir(a, n)) or (length - t < 7.0 + _arm(b, n) and _has_dir(b, n)):
				t += 17.0
				continue
			# (in the middle of town by the kerb, clear of the shops' awnings;
			# elsewhere at the back of the pavement, by the garden fences)
			var p := a + d * t + n * ((CURB + 0.45 if _core(pc) else 4.3) + _wide(pc))
			_d("lamp", p, yaw_along(-n))
			_reserve(p, Vector2(0.3, 0.3), 0.0)
			t += 17.0


## Wooden utility poles down one side of each main street (and some side
## streets), wired pole to pole; houses get a drop from the nearest pole.
func _town_poles() -> void:
	for pc: Variant in pieces:
		if not pc[2] and rng.randf() < 0.4:
			continue
		if _core(pc):
			continue  # (the middle of town has its cables under the pavements)
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var n := _perp(d) * (1.0 if pc[2] else -1.0)
		var length := a.distance_to(b)
		var prev: Variant = null
		var t := 3.5
		while t < length - 2.0:
			var p := a + d * t + n * (4.55 + _wide(pc))
			var clash := false
			for e: Variant in decor:
				if e[0] == "lamp" and (e[1] as Vector3).distance_to(p) < 2.5:
					clash = true
					break
			if clash:
				p += d * 3.0
			if _has_dir(a, n) and t < 6.0 + _arm(a, n) or _has_dir(b, n) and length - t < 6.0 + _arm(b, n):
				t += 26.0
				continue
			var pole := [p, yaw_along(d), n]
			poles.append(pole)
			_d("pole", p, yaw_along(d))
			_reserve(p, Vector2(0.3, 0.3), 0.0)
			if prev != null:
				_d("wire", prev[0], prev[1], [p, pole[1]])
			prev = pole
			t += 26.0


func _street_bits() -> void:
	for pc: Variant in pieces:
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		# a fire hydrant on some sidewalks
		if rng.randf() < 0.6:
			var n := _perp(d) * (1.0 if rng.randf() < 0.5 else -1.0)
			_d("hydrant", a + d * (length * 0.5 + rng.randf_range(-4, 4)) + n * (4.3 + _wide(pc)), yaw_along(d))
		# side streets stop at the main street
		if not pc[2]:
			for e: Variant in [[b, d], [a, -d]]:
				var node: Vector3 = e[0]
				var dir: Vector3 = e[1]
				if (node_dirs.get(_key(node), {}) as Dictionary).size() >= 3:
					var right := dir.cross(Vector3.UP)
					_d("sign_stop", node - dir * (6.0 + _arm(node, right)) + right * 4.2, Defs.yaw_of(-dir))
	# the town's name on the way in
	for d4: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var end := center + d4 * (reach + 3.0)
		var right2 := (-d4).cross(Vector3.UP)
		_d("sign_town", end + right2 * (5.0 + PARK_LANE), Defs.yaw_of(d4))
	# a bus stop on one of the main street's outer stretches
	var outer := []
	for pc: Variant in pieces:
		if pc[2] and not _core(pc):
			outer.append(pc)
	if not outer.is_empty():
		var pc2: Array = outer[rng.randi() % outer.size()]
		var d2: Vector3 = ((pc2[1] as Vector3) - (pc2[0] as Vector3)).normalized()
		var n2 := _perp(d2) * (1.0 if rng.randf() < 0.5 else -1.0)
		var bp: Vector3 = (pc2[0] as Vector3).lerp(pc2[1], 0.5) + n2 * (5.6 + PARK_LANE)
		_d("bus_stop", bp, yaw_along(d2) + (PI if n2.dot(_perp(d2)) < 0 else 0.0))
		_reserve(bp, Vector2(1.9, 1.2), yaw_along(d2))
		_d("bin", bp + d2 * 2.4 - n2 * 0.9, 0.0)


# --- lots ----------------------------------------------------------------------------

func lots() -> void:
	# the square: a corner of the central crossroads
	var q := Vector3(1.0 if rng.randf() < 0.5 else -1.0, 0, 1.0 if rng.randf() < 0.5 else -1.0)
	var park_c := center + Vector3(q.x * (WALK + PARK_LANE + 10.0), 0, q.z * (WALK + PARK_LANE + 10.0))
	_reserve(park_c, Vector2(10.3, 10.3), 0.0)
	_square(park_c, q)
	# then every street's lots, main streets first so the corner houses face them
	var order := pieces.duplicate()
	order.sort_custom(func(x: Variant, y: Variant) -> bool: return int(x[2]) > int(y[2]))
	# the middle of town first: the main streets' inner stretches built up
	# as a high street, shop by shop shoulder to shoulder; the yards behind
	# them once they all stand, so none runs into the next street's backs
	for pc: Variant in order:
		if _core(pc):
			for s: float in [-1.0, 1.0]:
				_terrace(pc, _perp(((pc[1] as Vector3) - (pc[0] as Vector3)).normalized()) * s)
	_back_yards()
	# (the playground, the park, the car park, the allotments and the bombed
	# site go in among the houses further out)
	var specials := ["playground", "park", "parking", "garden", "garden", "ruin"]
	for i in range(specials.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var t: String = specials[i]
		specials[i] = specials[j]
		specials[j] = t
	var lot_i := 0
	for pc: Variant in order:
		if _core(pc):
			continue
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		for s: float in [-1.0, 1.0]:
			var n := _perp(d) * s
			var t0 := FRONT + 0.6 + _arm(a, n) if _has_dir(a, n) else 0.5
			var t1 := length - FRONT - 0.6 - _arm(b, n) if _has_dir(b, n) else length - 0.5
			var t := t0
			while t1 - t >= 9.0:
				# (further out the plots widen: a house on its own with a garden
				# round it, at the edge a bungalow on a big plot)
				var out := clampf((ring_at(a + d * t) - 0.45) / 0.55, 0.0, 1.0) if taper else 0.0
				var width := minf(rng.randf_range(lerpf(11.0, 15.0, out), lerpf(15.0, 21.0, out)), t1 - t)
				if t1 - t - width < 9.0:
					width = t1 - t
				width = minf(width, lerpf(17.0, 23.0, out))
				var front := a + d * (t + width * 0.5) + n * (FRONT + _wide(pc))
				var near := front.distance_to(center) < 36.0
				if taper:
					near = ring_at(front) < 0.55
					if out > 0.55 and rng.randf() < (out - 0.55) * 0.8:
						# an empty plot: rough grass and a tree or two, not built on yet
						for k: int in rng.randi_range(0, 2):
							mg._try("tree", front + n * rng.randf_range(5.0, 11.0) + d * rng.randf_range(-width * 0.35, width * 0.35), 0.0, -1)
						world.stat("town_empty_plot")
						t += width + rng.randf_range(0.0, 1.0)
						continue
				_depth = LOT_D
				var room := false
				for dep_try: Variant in [LOT_D, 11.0, 9.4]:
					_depth = dep_try
					if _lot_free(front, n, d, width):
						room = true
						break
				if not room:
					# (something's in the way, the yards behind a terrace round the
					# corner say: the plot starts a little further on)
					t += 1.0
					continue
				var kind := "house"
				lot_i += 1
				if near and pc[2] and rng.randf() < 0.6:
					kind = "shop"
				elif lot_i % 4 == 2 and not specials.is_empty() and width >= 11.0 and front.distance_to(center) > 44.0:
					kind = specials.pop_back()
					if kind in ["playground", "park"] and width < 13.0:
						specials.append(kind)
						kind = "house"
				match kind:
					"house":
						_lot_house(front, n, d, width, false)
					"shop":
						_lot_house(front, n, d, width, true)
					"playground":
						_playground(front, n, d, width)
					"park":
						_park(front, n, d, width)
					"parking":
						_parking(front, n, d, width)
					"garden":
						_allotment(front, n, d, width)
					"ruin":
						_ruin_lot(front, n, d, width)
				t += width + rng.randf_range(0.0, 1.0)
	_drops()
	_water_tower()


## Whether street piece `pc` is in the middle of town: a main street's stretch
## between the crossroads and the side streets, built up as a high street
## (_terrace), not in lots.
func _core(pc: Array) -> bool:
	if taper:
		# (a city's middle is wider: its terraces line every street near it)
		return ring_at(pc[0]) < 0.62 and ring_at(pc[1]) < 0.62 and (pc[2] or ring_at(((pc[0] as Vector3) + (pc[1] as Vector3)) * 0.5) < 0.5)
	return pc[2] and (pc[0] as Vector3).distance_to(center) < S + 1.0 and (pc[1] as Vector3).distance_to(center) < S + 1.0


## (taper) How far out in the city p is: 0 in the middle, 1 at the last side
## street, measured on a rounded square, so the corners count as further out.
func ring_at(p: Vector3) -> float:
	var q := Vector2(absf(p.x - center.x) / _half_grid.x, absf(p.z - center.z) / _half_grid.y)
	return pow(q.x * q.x * q.x + q.y * q.y * q.y, 1.0 / 3.0)


## The houses of the terraces, for their yards (_back_yards): [front, n, d,
## width, how far back from the front their back wall stands, shop].
var _units: Array = []


## Side `n` of a main street's stretch through the middle of town, built up
## as a town builds its high street: a terrace of shops with flats over them
## and the odd house among them, each on a narrow plot, shoulder to shoulder
## (a party wall between each and the next: MapGen._house), their fronts on the
## back of the pavement, two or three storeys and now and then one, from the
## corner of the street it crosses to the next. Every few a passage between
## two through to the yards behind (and to the backs of the houses on the
## next street), as a terrace has its alleys; where the square, or the corner
## house of the street round the corner, is in the way, the row stops and
## takes up again past it. Their shopfronts, awnings and what they put out
## on the pavement as any shop's (_lot_house); the yards later (_back_yards).
func _terrace(pc: Array, n: Vector3) -> void:
	var a: Vector3 = pc[0]
	var b: Vector3 = pc[1]
	var d := (b - a).normalized()
	var length := a.distance_to(b)
	var wide := _wide(pc)
	# (the end walls' faces on the back of the pavement of the street crossing
	# at a corner)
	var t0 := WALK + _arm(a, n) + 0.2 if _has_dir(a, n) else 0.5
	var t1 := length - (WALK + _arm(b, n) + 0.2) if _has_dir(b, n) else length - 0.5
	var axis := atan2(n.x, n.z)  # (local +z away from the street, as a house's)
	# (which of a house's ends, -x or +x, comes first along the street)
	var first_end := 1 if Vector3(n.z, 0, -n.x).dot(d) > 0.0 else 2
	var last_end := 3 - first_end
	# one depth all along, so the party walls meet; the front walls' faces on
	# the back of the pavement
	var dep := snappedf(rng.randf_range(9.0, 10.5), 0.1)
	var setback := -0.2
	var t := t0
	var prev_end := -INF
	var row := 0
	var alley_every := rng.randi_range(2, 4)
	while t1 - t >= 4.6:
		var w := snappedf(rng.randf_range(5.0, 7.4), 0.1)
		if t1 - t - w < 4.6:
			w = minf(t1 - t, 12.0)  # (the last on the corner takes up what's left)
		# a passage after this one, where there's room for more past it
		var alley := row + 1 >= alley_every and t1 - (t + w) > 10.0
		var more := not alley and t1 - (t + w) >= 4.6
		var party := 0
		var shared := 0
		if absf(prev_end - t) < 0.01:
			party |= first_end
			shared |= first_end
		if more:
			party |= last_end
		var shop := rng.randf() < 0.78
		var r := rng.randf()
		# (two or three storeys, a shop now and then only the one)
		var storeys := 3 if r < 0.38 else (1 if r > 0.92 and shop else 2)
		var front := a + d * (t + w * 0.5) + n * (FRONT + wide)
		var hc := front + n * (setback + dep * 0.5)
		var plan := {"shop": shop, "terrace": true, "party": party, "shared": shared, "storeys": storeys}
		var entrances: Array[Vector3] = []
		_wing_at = []
		if not mg._house(hc, w, dep, axis, 1.0, false, 0.08, entrances, false, plan):
			# (no room: the square, or the corner of the street round the corner)
			t += 0.5
			prev_end = -INF
			continue
		world.stat("terrace_unit")
		if storeys == 3:
			world.stat("terrace_three_storeys")
		if shop:
			var shop_kind := rng.randi() % 5
			_d("awning", hc - n * dep * 0.5, axis, Vector3(w - 0.6, int(plan.get("color", -1)) + 1, shop_kind))
			_shop_wares(hc, n, w, dep, shop_kind, entrances)
		_units.append([front, n, d, w, setback + dep, shop])
		prev_end = t + w
		t += w
		row += 1
		if alley:
			# the passage: paved, from the pavement through to the yards
			var gap := snappedf(rng.randf_range(2.2, 2.8), 0.1)
			_d("path", a + d * (t + gap * 0.5) + n * (FRONT + wide + LOT_D * 0.5 - 0.2), axis, Vector3(gap - 0.4, 0, LOT_D + 0.4))
			world.stat("terrace_alley")
			t += gap
			prev_end = -INF
			row = 0
			alley_every = rng.randi_range(2, 4)


## The yards behind the terraces: a concrete yard to each, as deep as the lot
## (shallower where the backs of the next street's houses or another
## terrace's corner are in the way), a brick wall along its back with a gate
## out to the alley, close-boarded fences between it and the next, and the
## bins. Laid once every terrace stands.
func _back_yards() -> void:
	for u: Array in _units:
		var front: Vector3 = u[0]
		var n: Vector3 = u[1]
		var d: Vector3 = u[2]
		var w: float = u[3]
		var back: float = float(u[4]) + 0.2  # (the back wall's face)
		var yaw_d := yaw_along(d)
		var axis := atan2(n.x, n.z)
		var yd := 0.0
		for want: float in [LOT_D - back, 3.2, 2.0]:
			if want > 1.2 and mg._is_free(front + n * (back + want * 0.5), Vector2(w * 0.5 - 0.15, want * 0.5 - 0.05), yaw_d, 0.0, false):
				yd = want
				break
		if yd <= 0.0:
			continue
		var yc := front + n * (back + yd * 0.5)
		_d("drive", yc, axis, Vector3(w - 0.2, 0, yd - 0.1))
		_reserve(yc, Vector2(w * 0.5, yd * 0.5), yaw_d)
		# its back wall (brick), a gap in it for the gate
		var gate := rng.randf_range(-w * 0.25, w * 0.25)
		for e: float in [-1.0, 1.0]:
			var x0 := -w * 0.5 if e < 0.0 else gate + 0.6
			var x1 := gate - 0.6 if e < 0.0 else w * 0.5
			if x1 - x0 > 0.6:
				world.spawn("structure", {"skind": "low_wall", "pos": front + n * (back + yd - 0.25) + d * ((x0 + x1) * 0.5), "yaw": yaw_d, "size": Vector3(x1 - x0, 1.0, 0.5), "variant": 2})
		# the fences either side (shared: put up once)
		var timber := BuildingFences.code(BuildingFences.CLOSE_BOARD, rng.randi() % 4)
		for e: float in [-1.0, 1.0]:
			var sp := front + d * (w * 0.5 * e) + n * (back + yd * 0.5 - 0.25)
			var key := _key(sp)
			if yd > 1.5 and not _fence_keys.has(key):
				_fence_keys[key] = true
				_d("fence", sp, yaw_along(n), Vector3(yd - 0.6, 1.8, timber))
		if rng.randf() < 0.6:
			_d("bins", front + n * (back + 0.6) + d * (w * 0.5 - 0.7) * (1.0 if rng.randf() < 0.5 else -1.0), axis, rng.randi_range(1, 2) * 10 + rng.randi() % BuildingYards.BIN_COLS.size())


func _lot_free(front: Vector3, n: Vector3, d: Vector3, width: float) -> bool:
	var lc := front + n * _depth * 0.5
	return mg._is_free(lc, Vector2(width * 0.5 - 0.4, _depth * 0.5 - 0.4), yaw_along(d), 0.0, false)


## Where the house just built put its wing ([centre, half size, yaw], or
## none: MapGen._house), so what goes in its garden keeps clear of it.
var _wing_at: Array = []


func _in_wing(p: Vector3, r: float) -> bool:
	if _wing_at.is_empty():
		return false
	return Defs.point_in_obb(Vector2(p.x, p.z), _wing_at[0], (_wing_at[1] as Vector2) + Vector2(r, r), float(_wing_at[2]))


## A piece of decor, unless it would stand in the wing (its arguments drawn
## all the same, so the rest of the garden is as it was).
func _d_clear(kind: String, p: Vector3, yaw: float, extra: Variant, r: float) -> void:
	if not _in_wing(p, r):
		_d(kind, p, yaw, extra)


## How a house is built beyond its four walls (MapGen._house): a floor over
## the ground floor for many of the bigger houses and most shops near the
## middle (flats over the shops), and on a wide house with the garden for it
## a wing out of the back, at one end (an L) or in the middle (a T); `room` is
## how deep it may go. A farmhouse (`farm`) has both, as most do. From a
## stream of its own, seeded from where the house is, so the town is laid out
## as it was.
func _plan(at: Vector3, w: float, dep: float, room: float, shop: bool, farm := false) -> Dictionary:
	var pr := RandomNumberGenerator.new()
	pr.seed = int(absf(at.x) * 11.0) * 7919 + int(absf(at.z) * 11.0) * 31 + 53
	var plan := {"seed": pr.randi(), "shop": shop}
	var central := at.distance_to(center) < 48.0
	var up := 0.85 if farm else ((0.65 if central else 0.35) if shop else (0.5 if w >= 10.0 else (0.32 if w >= 8.0 else 0.12)))
	if taper and not farm:
		# (two floors near the middle, one at the edge)
		var out := clampf((ring_at(at) - 0.45) / 0.55, 0.0, 1.0)
		up = lerpf(0.8 if shop else 0.7, 0.08, out)
	if w >= 7.0 and pr.randf() < up:
		plan["storeys"] = 2
	var bays := maxi(1, int(round(w / 2.8)))
	var r := pr.randf() * (0.35 if farm else 1.0)
	if shop or bays < 3 or room < 2.8 or w < dep + 0.5 or r >= 0.55:
		return plan
	var two := int(plan.get("storeys", 1)) > 1
	# an L over half the back or more, from its left end (the downpipe is at
	# the right); a T over all but the end bays
	var k0 := 0 if r < 0.35 else 1
	var n := (bays - 1 if bays == 3 else (bays + 1) >> 1) if k0 == 0 else bays - 2
	var ww := n * w / bays
	# (deep as it may go; on one floor no deeper than it's wide, so its
	# ridge runs with the house's and its gable stays out of the roof)
	var wd := minf(pr.randf_range(3.0, 4.8 if two else 4.4), room)
	if not two:
		wd = minf(wd, ww - 0.2)
	if ww < 2.6 or wd < 2.8:
		return plan
	plan["wing"] = [k0, n, wd, pr.randf() < 0.3]
	return plan


func _lot_house(front: Vector3, n: Vector3, d: Vector3, width: float, shop: bool) -> void:
	var axis := atan2(n.x, n.z)  # local +z points away from the street
	var w := clampf(width - rng.randf_range(1.8, 3.0), 6.5, 13.0)
	var setback := rng.randf_range(0.2, 0.5) if shop else rng.randf_range(1.2, 2.4)
	var dep := rng.randf_range(9.0, 10.5) if shop else rng.randf_range(7.0, 8.6)
	dep = minf(dep, _depth - setback - 0.6)
	var side := 0.0
	var drive := not shop and width >= 12.5 and rng.randf() < 0.4
	if drive:
		w = minf(w, width - 4.4)
		side = (width - w) * 0.5 - 0.7
		if rng.randf() < 0.5:
			side = -side
	var hc := front + n * (setback + dep * 0.5) + d * side
	var entrances: Array[Vector3] = []
	var plan := _plan(front, w, dep, _depth - setback - dep - 1.8, shop)
	_wing_at = []
	if not mg._house(hc, w, dep, axis, 1.0, false, 0.18 if shop else 0.25, entrances, false, plan):
		return
	_wing_at = plan.get("built_wing", [])
	_fronts.append(hc - n * dep * 0.5 + Vector3(0, 2.85, 0))
	_d("yard", front + n * (_depth * 0.5), axis, Vector3(width - 0.3, 0.015, _depth - 0.3))
	# A narrow apron connects side doors without paving over the entire garden.
	# (and along the back either side of a wing, not under it)
	var lx := Vector3(n.z, 0, -n.x)  # (the house's own x)
	var whole: Array[Vector2] = [Vector2(-w * 0.5, w * 0.5)]
	var spans: Array[Vector2] = whole
	if not _wing_at.is_empty():
		var wx: float = (Vector3(_wing_at[0].x, 0, _wing_at[0].y) - Defs.flat(hc)).dot(lx)
		var hw: float = (_wing_at[1] as Vector2).x
		spans = BuildingWalls.runs(-w * 0.5, w * 0.5, 0.0, 1.0, [Rect2(wx - hw, 0.0, hw * 2.0, 1.0)])
	for edge: float in [-1.0, 1.0]:
		_d("drive", hc + d * edge * (w * 0.5 + 0.3), axis, Vector3(0.6, 0, dep + 1.2))
		for sp in (spans if edge > 0.0 else whole):
			if sp.y - sp.x > 0.3:
				_d("drive", hc + n * edge * (dep * 0.5 + 0.3) + lx * ((sp.x + sp.y) * 0.5), axis, Vector3(sp.y - sp.x, 0, 0.6))
	var gate := side
	if not entrances.is_empty():
		gate = _approach(front, n, d, entrances[0], side, setback, width)
	var drive_x := -signf(side) * (width * 0.5 - 1.8) if drive else INF
	var yaw_d := yaw_along(d)
	if shop:
		var shop_kind := rng.randi() % 5
		_d("awning", hc - n * dep * 0.5, axis, Vector3(w - 0.6, int(plan.get("color", -1)) + 1, shop_kind))
		_shop_wares(hc, n, w, dep, shop_kind, entrances)
	# the garden behind: hedge (or a wall) along the back, fences down the sides
	var back := front + n * _depth
	var kind := rng.randf()
	var segs := maxi(1, int(round(width / 4.0)))
	var sl := width / segs
	for k in segs:
		if rng.randf() < 0.12:
			continue
		var bp := back + d * ((k + 0.5) * sl - width * 0.5) - n * 0.5
		if kind < 0.7:
			mg._try("low_wall", bp, yaw_d, -1, {"size": Vector3(sl, 1.0, 0.5), "variant": 1})
		elif kind < 0.88:
			mg._try("low_wall", bp, yaw_d, -1, {"size": Vector3(sl, 1.0, 0.5), "variant": 0})
	var fences := _house_fences(front, rng.randi() % 3)
	for e: float in [-1.0, 1.0]:
		var sp := front + d * (width * 0.5 * e) + n * (_depth * 0.5 + (setback + dep) * 0.5)
		var flen := _depth - (setback + dep)
		var key := _key(sp)
		if flen > 1.5 and not _fence_keys.has(key):
			_fence_keys[key] = true
			_d("fence", sp, yaw_along(n), Vector3(flen - 0.6, fences[3], fences[2]))
	if not shop:
		# a low front fence with a gate, a mailbox, a tree or a vegetable patch behind
		if rng.randf() < 0.55:
			_front_fence(front, n, d, width, gate, drive_x, fences[0], fences[1])
		if rng.randf() < 0.4:
			_d("mailbox", front + n * 0.5 + d * (width * 0.5 - 1.2), axis)
		var yard := _depth - setback - dep
		if yard > 3.0:
			var yc := front + n * (setback + dep + yard * 0.5)
			var r := rng.randf()
			# (where a wing stands in the garden: the tree the other side of
			# it, no vegetable patch or washing line)
			if r < 0.4:
				var off := rng.randf_range(-width * 0.3, width * 0.3)
				mg._try("tree", yc + d * (-off if _in_wing(yc + d * off, 1.0) else off), 0.0, -1)
			elif r < 0.65:
				var gp := yc + d * rng.randf_range(-width * 0.2, width * 0.2)
				var gs := Vector3(minf(width - 3.0, 6.0), 0, minf(yard - 1.0, 3.0))
				if not _in_wing(gp, gs.x * 0.5):
					_d("garden", gp, yaw_d, gs)
			elif r < 0.85 and not _in_wing(yc, 2.0):
				_d("clothesline", yc, yaw_d)
		_yard_life(front, n, d, width, hc, w, dep, setback, entrances)
	if drive:
		var dc := front + n * (setback + 2.6) + d * (-signf(side) * (width * 0.5 - 1.8))
		var apron := FRONT - WALK if _curb_crossing(front + d * drive_x, n, d, 2.6) else 0.0
		_d("drive", front + n * (setback + 2.6 - apron) * 0.5 + d * drive_x, axis, Vector3(2.6, 0, setback + 2.6 + apron))
		if rng.randf() < 0.75:
			mg._try("car", dc, axis + (PI if rng.randf() < 0.5 else 0.0), -1, {"variant": rng.randi() % 5})


## What a shop puts out on the pavement in front of it (BuildingShops.wares):
## one or two lots of it along the front, clear of the door. From a stream of
## its own (seeded from where the shop is), after the rest of the decor, so
## the map is the same as it was.
func _shop_wares(hc: Vector3, n: Vector3, w: float, dep: float, shop_kind: int, entrances: Array[Vector3]) -> void:
	var main_decor := decor
	decor = _shop_decor
	var wr := RandomNumberGenerator.new()
	wr.seed = int(absf(hc.x) * 17.0) * 7919 + int(absf(hc.z) * 17.0) * 31 + 29
	var wall := hc - n * dep * 0.5
	var along := Vector3(n.z, 0, -n.x)  # (the shop front's own x)
	var door_x := INF
	for e in entrances:
		if absf((e - wall).dot(n)) < 1.0:
			door_x = (e - wall).dot(along)
	var spots: Array[float] = []
	for x: float in [-(w * 0.5 - 1.1), w * 0.5 - 1.1, 0.0]:
		if absf(x - door_x) > 1.5 and spots.size() < 2 and wr.randf() < 0.8:
			spots.append(x)
	for x in spots:
		_d("wares", wall + along * x, atan2(n.x, n.z), shop_kind)
	_shop_decor = decor
	decor = main_decor


## What the people living in a house keep round it (BuildingYards): bins at
## the front corner away from the door, pots by the door, a bicycle against a
## side wall, a woodpile against the back wall, a table and chairs out the back,
## a kennel in a corner of the garden. Drawn from a stream of their own (seeded
## from where the lot is), so the map is the same as it was. All set dressing.
func _yard_life(front: Vector3, n: Vector3, d: Vector3, width: float, hc: Vector3, w: float, dep: float, setback: float, entrances: Array[Vector3]) -> void:
	var main_decor := decor
	decor = _yard_decor
	_place_yard_life(front, n, d, width, hc, w, dep, setback, entrances)
	_yard_decor = decor
	decor = main_decor


func _place_yard_life(front: Vector3, n: Vector3, d: Vector3, width: float, hc: Vector3, w: float, dep: float, setback: float, entrances: Array[Vector3]) -> void:
	var life := RandomNumberGenerator.new()
	life.seed = int(absf(front.x) * 13.0) * 7919 + int(absf(front.z) * 13.0) * 31 + 17
	var axis := atan2(n.x, n.z)
	var door := entrances[0] if not entrances.is_empty() else hc - n * dep * 0.5
	var out := Defs.flat(door - hc)
	out = (n if absf(out.dot(n)) > absf(out.dot(d)) else d) * signf(out.dot(n) if absf(out.dot(n)) > absf(out.dot(d)) else out.dot(d))
	var along := Vector3(out.z, 0, -out.x)
	# the front corner away from the door
	var corner := -1.0 if (door - hc).dot(d) > 0.0 else 1.0
	if life.randf() < 0.7 and setback > 0.9:
		_d("bins", hc - n * (dep * 0.5 + 0.75) + d * corner * (w * 0.5 - 0.5), axis + PI, life.randi_range(1, 2) * 10 + life.randi() % BuildingYards.BIN_COLS.size())
	if life.randf() < 0.35:
		_d("pots", door + out * 0.62 + along * 1.4, atan2(out.x, out.z), life.randi_range(1, 3))
	if life.randf() < 0.25 and (width - w) * 0.5 > 0.9:
		var sd := -corner
		_d("bike", hc + d * sd * (w * 0.5 + 0.2) + n * life.randf_range(-dep * 0.25, dep * 0.25), atan2(d.x * sd, d.z * sd), life.randi() % BuildingYards.BIKE_COLS.size())
	var back := hc + n * (dep * 0.5 + 0.2)
	var yard := _depth - setback - dep
	if life.randf() < 0.4:
		var wood := snappedf(life.randf_range(1.4, 2.2), 0.1)
		_d_clear("woodpile", back + n * 0.21 + d * corner * (w * 0.5 - 1.5), axis, wood, 1.0)
	var has_set := false
	var has_kennel := false
	if yard > 4.0 and life.randf() < 0.4:
		var set_yaw := life.randf() * TAU
		_d_clear("garden_set", back + n * 1.7 - d * corner * w * 0.22, set_yaw, 1 if life.randf() < 0.4 else 0, 0.9)
		has_set = true
	if yard > 4.0 and life.randf() < 0.15:
		_d_clear("kennel", front + n * (_depth - 1.2) + d * corner * (width * 0.5 - 1.1), axis + PI + life.randf_range(-0.4, 0.4), null, 0.6)
		has_kennel = true
	# a shed at the bottom of the garden (in the corner the kennel isn't in),
	# its door to the house; a trampoline on a lawn with room for it (drawn
	# last, so the rest stays as it was)
	var shed_side := corner if not has_kennel else -corner
	var has_shed := false
	if yard > 4.2 and life.randf() < 0.4 and not (shed_side != corner and has_set and yard < 5.4):
		_d_clear("shed", front + n * (_depth - 2.0) + d * shed_side * (width * 0.5 - 1.7), axis + PI, life.randi() % BuildingYards.SHEDS.size(), 1.3)
		has_shed = true
	if yard > 4.4 and not has_set and not has_shed and life.randf() < 0.3:
		_d_clear("trampoline", back + n * (yard * 0.5), 0.0, life.randi() % BuildingYards.PADS.size(), 1.7)


func _curb_crossing(front: Vector3, n: Vector3, d: Vector3, width: float) -> bool:
	var cut := false
	for i in decor.size():
		var entry: Array = decor[i]
		if entry[0] != "walk" and entry[0] != "curb":
			continue
		var along := Basis(Vector3.UP, float(entry[2])).x
		var p: Vector3 = entry[1]
		var depth := (p - front).dot(n)
		if absf(along.dot(d)) < 0.999 or depth < CURB - FRONT - 0.1 or depth > WALK - FRONT + 0.1:
			continue
		var size: Vector3 = entry[3]
		var center_v := (front - p).dot(along)
		var low := Vector2(center_v - width * 0.5, center_v + width * 0.5)
		var start := maxf(-size.x * 0.5, low.x - 0.6)
		var end := minf(size.x * 0.5, low.y + 0.6)
		if end - start < 0.01:
			continue
		# Keep existing furniture indices stable so their seeded appearance does not change.
		var middle := (start + end) * 0.5
		var crossing := Defs.flat(p + along * middle)
		crossing.y = world.terrain.landform.height(crossing)
		decor[i] = [entry[0] + "_crossing", crossing, entry[2], [Vector3(end - start, size.y, size.z), low - Vector2.ONE * middle]]
		for interval: Vector2 in [Vector2(-size.x * 0.5, start), Vector2(end, size.x * 0.5)]:
			if interval.y - interval.x > 0.01:
				_d(entry[0], Defs.flat(p + along * (interval.x + interval.y) * 0.5), entry[2], Vector3(interval.y - interval.x, size.y, size.z))
		cut = true
	return cut


func _approach(front: Vector3, n: Vector3, d: Vector3, door: Vector3, side: float, setback: float, width: float) -> float:
	var across := (door - front).dot(d)
	var depth := (door - front).dot(n)
	var gate := across
	if depth > setback + 0.4:
		gate += signf(across - side) * 0.65
	gate = clampf(gate, -width * 0.5 + 0.6, width * 0.5 - 0.6)
	_d("path", front + d * gate + n * (depth * 0.5 - 0.2), atan2(n.x, n.z), Vector3(1.15, 0, depth + 0.4))
	if absf(gate - across) > 0.1:
		_d("path", front + d * ((gate + across) * 0.5) + n * depth, yaw_along(d), Vector3(absf(gate - across) + 0.4, 0, 1.15))
	return gate


## The fences a house puts up, from its `family` (picket, rustic, iron) and its
## own look (drawn apart from the map's numbers, so the map is the same with
## them or without): [front code, front height, side code, side height]. The
## sides, behind the house, are taller: the back garden is private.
func _house_fences(front: Vector3, family: int) -> Array:
	var look := RandomNumberGenerator.new()
	look.seed = int(absf(front.x) * 7.0) * 15485863 + int(absf(front.z) * 7.0) * 92821 + 5
	var timber := look.randi() % 4 + (4 if look.randf() < 0.4 else 0)
	match family:
		0:
			var paint := look.randi() % BuildingFences.PICKET_PAINT.size()
			if look.randf() < 0.3:
				return [BuildingFences.code(BuildingFences.PICKET, paint), 0.9, BuildingFences.code(BuildingFences.PICKET, paint), 1.15]
			return [BuildingFences.code(BuildingFences.PICKET, paint), 0.9, BuildingFences.code(BuildingFences.CLOSE_BOARD, timber), 1.8]
		1:
			if look.randf() < 0.5:
				return [BuildingFences.code(BuildingFences.PALING, look.randi() % 4), 0.95, BuildingFences.code(BuildingFences.PALING, look.randi() % 4), 1.25]
			return [BuildingFences.code(BuildingFences.PALING, look.randi() % 4), 0.95, BuildingFences.code(BuildingFences.CLOSE_BOARD, timber), 1.8]
		_:
			var iron := look.randi() % BuildingFences.RAIL_PAINT.size()
			if look.randf() < 0.5:
				return [BuildingFences.code(BuildingFences.RAILINGS, iron), 0.85, BuildingFences.code(BuildingFences.CHAIN_LINK, look.randi() % BuildingFences.LINK_COLOURS.size()), 1.4]
			return [BuildingFences.code(BuildingFences.RAILINGS, iron), 0.85, BuildingFences.code(BuildingFences.CLOSE_BOARD, timber), 1.8]


func _front_fence(front: Vector3, n: Vector3, d: Vector3, width: float, gate: float, drive: float, style: int, height := 0.85) -> void:
	var openings := [Vector2(gate - 0.8, gate + 0.8)]
	if is_finite(drive):
		openings.append(Vector2(drive - 1.4, drive + 1.4))
	openings.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.x < b.x)
	openings.append(Vector2(width * 0.5, width * 0.5))
	var start := -width * 0.5
	for gap: Vector2 in openings:
		var end := clampf(gap.x, -width * 0.5, width * 0.5)
		if end - start > 0.15:
			_d("fence", front + n * 0.35 + d * ((start + end) * 0.5), yaw_along(d), Vector3(end - start, height, style))
		start = maxf(start, gap.y)
	# the garden gate in its opening (put with the yard dressing, after the
	# rest of the decor, so every older piece keeps its look)
	if absf(gate) < width * 0.5 - 0.85 and (not is_finite(drive) or absf(drive - gate) > 2.4):
		var main_decor := decor
		decor = _yard_decor
		_d("fence", front + n * 0.35 + d * gate, yaw_along(d), Vector3(1.6, height, style | BuildingFences.GATE))
		_yard_decor = decor
		decor = main_decor


func _square(c: Vector3, q: Vector3) -> void:
	var size := Vector3(20.0, 0.1, 20.0)
	_d("pave", c, 0.0, size)
	_pave(c, 0.0, size)
	# a clock tower in the middle of the square more often than not, where
	# the fountain or the statue would stand (Vantage); its own generator, so
	# the rest of the town lies as it did
	var cr := RandomNumberGenerator.new()
	cr.seed = int(absf(c.x) * 13.0) * 7919 + int(absf(c.z) * 13.0) * 31 + 977
	var clock := String(world.settings.get("mission", "")) == "" and cr.randf() < 0.6
	if clock:
		# (its door toward the main street the square's corner is on)
		mg._spawn("clocktower", c, q.x * PI * 0.5, -1, {"size": Vector3(Vantage.CLOCK_W + 0.3, 21.0, Vantage.CLOCK_W + 0.3), "variant": cr.randi() % 10})
		_reserve(c, Vector2(2.6, 2.6), 0.0)
	if rng.randf() < 0.55:
		if not clock:
			_d("fountain", c)
			_reserve(c, Vector2(2.6, 2.6), 0.0)
	else:
		var sy := rng.randf() * TAU
		if not clock:
			_d("statue", c, sy)
			_reserve(c, Vector2(1.2, 1.2), 0.0)
	for i in 4:
		var a := PI * 0.25 + i * PI * 0.5
		var off := Vector3(cos(a), 0, sin(a)) * 5.2
		# The dump's rear panel stays need room beyond the mesh, including their
		# concrete feet. Move this bench before later street furniture chooses space.
		if String(world.settings.get("mission", "")) == "" and off.x * q.x < 0.0 and off.z * q.z > 0.0:
			off.x += q.x * 1.4
		_d("bench", c + off, Defs.yaw_of(-off))
		_d("lamp_deco", c + Vector3(signf(cos(a)) * 8.6, 0, signf(sin(a)) * 8.6))
	# trees in the far corner, planters and a flag along the edges
	var far := c + Vector3(q.x * 6.4, 0, q.z * 6.4)
	mg._try("tree", far, 0.0, -1)
	for i in 3:
		var e := c + Vector3(q.x * 9.0, 0, -q.z * 5.4 + q.z * i * 5.4)
		_d("planter", e)
		var e2 := c + Vector3(-q.x * 5.4 + q.x * i * 5.4, 0, q.z * 9.0)
		_d("planter", e2)
	_d("bin", c + Vector3(-q.x * 6.0, 0, -q.z * 8.6))
	_d("flagpole", c + Vector3(-q.x * 8.6, 0, q.z * 3.6))
	square = c
	square_q = q
	square_flag = decor.back()
	# market stalls along one side, bollards where it meets the streets
	for i in 3:
		_d("stall", c + Vector3(q.x * (1.8 - i * 3.0), 0, q.z * 7.6), PI if q.z > 0 else 0.0, rng.randi() % 4)
	# (each with its carriageway side, its +z, to the street: see square_posts)
	for i in 6:
		_d("bollard", c + Vector3(-q.x * 9.6, 0, -8.0 + i * 3.2), Defs.yaw_of(Vector3(q.x, 0, 0)))
		_d("bollard", c + Vector3(-8.0 + i * 3.2, 0, -q.z * 9.6), Defs.yaw_of(Vector3(0, 0, q.z)))
	_d("transformer", c + Vector3(q.x * 9.0, 0, q.z * 9.0), 0.0)


func _playground(front: Vector3, n: Vector3, d: Vector3, width: float) -> void:
	if not _lot_free(front, n, d, width):
		return
	var yaw := yaw_along(d)
	var c := front + n * _depth * 0.5
	_reserve(c, Vector2(width * 0.5, _depth * 0.5), yaw)
	# (its floor; y says whether into the lot runs along its +z or -z)
	_d("soft", c, yaw, Vector3(width - 1.0, n.dot(_perp(d)), _depth - 1.0))
	# a green railing all round, with the gate on the street
	var bow := BuildingFences.BOW_TOP
	_d("fence", front + n * 0.3 + d * (-width * 0.25 - 0.5), yaw, Vector3(width * 0.5 - 1.6, 1.0, bow))
	_d("fence", front + n * 0.3 + d * (width * 0.25 + 0.5), yaw, Vector3(width * 0.5 - 1.6, 1.0, bow))
	_d("fence", front + n * (_depth - 0.3), yaw, Vector3(width - 0.4, 1.0, bow))
	for e: float in [-1.0, 1.0]:
		_d("fence", front + d * (width * 0.5 - 0.3) * e + n * _depth * 0.5, yaw_along(n), Vector3(_depth - 0.6, 1.0, bow))
	var lx := width * 0.5 - 3.2
	for piece: Array in playground_layout(width, _depth):
		if piece[0] != "spring_rider":
			_d(piece[0], c + d * (piece[1] as Vector2).x + n * (piece[1] as Vector2).y, _play_yaw(piece[2], d, n))
	_playgrounds.append([c, n, d, width, _depth])
	_d("bench", front + n * 1.4 + d * (width * 0.25), Defs.yaw_of(n))
	_d("bench", front + n * 1.4 - d * (width * 0.25), Defs.yaw_of(n))
	_d("bin", front + n * 1.2)
	mg._try("tree", c + d * (lx + 1.6) + n * (_depth * 0.5 - 1.6), 0.0, -1)
	mg._try("tree", c - d * (lx + 1.6) + n * (_depth * 0.5 - 1.6), 0.0, -1)


## Where a playground's equipment stands on a lot `W` wide and `depth` deep:
## [kind, Vector2(along the street, into the lot from its middle), how it's
## turned (see _play_yaw)]. The swings and the slide at the back, the
## sandpit, the climbing dome and the roundabout at the front behind the
## benches, the seesaw between, spring riders where there's room. On a
## narrow or shallow lot the rows close up and the dome stands off along the
## street rather than in the roundabout.
static func playground_layout(width: float, depth: float) -> Array:
	var lx := width * 0.5 - 3.2
	var front := -depth * 0.5 + 2.1  # clear of the benches inside the gate
	var back := depth * 0.5 - 0.55  # clear of the back railing
	var swing := Vector2(-lx + 0.8, minf(3.5, back - 0.9))
	var slide := Vector2(lx - 1.2, minf(3.2, back - 1.6))
	var rounded := Vector2(0.5, maxf(-3.8, front + 0.97))
	var sand := Vector2(minf(-lx + 1.5, -2.05), maxf(-2.6, front + 1.4))
	# (the dome's and the roundabout's radii and a gap between them)
	var dome_z := maxf(-2.4, front + 1.16)
	var dz := absf(dome_z - rounded.y)
	var dome := Vector2(maxf(maxf(lx - 1.5, 2.25), rounded.x + sqrt(maxf(0.0, 2.25 * 2.25 - dz * dz))), dome_z)
	# the seesaw's low end clear of the roundabout
	var seesaw := Vector2(0.0, maxf(0.4, rounded.y + 2.8))
	# two riders at the back between the swings and the tower, out of the
	# swings' way and behind the seesaw, and one past the slide's run-out
	var rider_z := minf(maxf(seesaw.y + 2.5, back - 2.4), back - 0.55)
	return [["swing", swing, "d"], ["slide", slide, "n_back"], ["climber", dome, "d"], ["sandbox", sand, "d"],
		["seesaw", seesaw, "n"], ["roundabout", rounded, ""],
		["spring_rider", Vector2(-0.125, rider_z), "n_back"], ["spring_rider", Vector2(0.875, rider_z - 0.3), "n_back"],
		["spring_rider", Vector2(lx + 0.6, slide.y - 1.4), "n_back"]]


## A playground piece's yaw: "d" along the street, "n" into the lot,
## "n_back" out of it, "" as it comes (the roundabout: round anyway).
static func _play_yaw(mode: String, d: Vector3, n: Vector3) -> float:
	match mode:
		"d":
			return yaw_along(d)
		"n":
			return yaw_along(n)
		"n_back":
			return yaw_along(n) + PI
	return 0.0


## The playgrounds' spring riders, put last of all so every older piece of
## the town keeps its place in the decor list and so its look.
func playground_riders() -> void:
	for pg: Array in _playgrounds:
		var c: Vector3 = pg[0]
		var n: Vector3 = pg[1]
		var d: Vector3 = pg[2]
		var i := 0
		for piece: Array in playground_layout(pg[3], pg[4]):
			if piece[0] == "spring_rider":
				_d("spring_rider", c + d * (piece[1] as Vector2).x + n * (piece[1] as Vector2).y, _play_yaw(piece[2], d, n), i)
				i += 1


func _park(front: Vector3, n: Vector3, d: Vector3, width: float) -> void:
	if not _lot_free(front, n, d, width):
		return
	var yaw := yaw_along(d)
	var c := front + n * _depth * 0.5
	_reserve(c, Vector2(width * 0.5, _depth * 0.5), yaw)
	_d("path", c, yaw_along(n), Vector3(_depth, 0, 1.6))
	_d("path", c, yaw, Vector3(width - 1.0, 0, 1.6))
	_d("statue", c, yaw, 1)
	for e: float in [-1.0, 1.0]:
		_d("bench", c + d * 3.2 * e + n * 1.6, Defs.yaw_of(-n))
		_d("lamp_deco", c + d * (width * 0.5 - 1.5) * e - n * (_depth * 0.5 - 1.5))
	for i in rng.randi_range(4, 6):
		var tp := c + d * rng.randf_range(-width * 0.42, width * 0.42) + n * rng.randf_range(-_depth * 0.4, _depth * 0.4)
		if absf((tp - c).dot(d)) > 1.6 and absf((tp - c).dot(n)) > 1.6:
			mg._try("tree", tp, 0.0, -1)
	var segs := maxi(1, int(round(width / 4.0)))
	for k in segs:
		if k == segs / 2:
			continue
		mg._try("low_wall", front + n * 0.5 + d * ((k + 0.5) * width / segs - width * 0.5), yaw, -1, {"size": Vector3(width / segs, 1.0, 0.5), "variant": 1})
	_d("bin", front + n * 1.0 + d * 1.6)


func _parking(front: Vector3, n: Vector3, d: Vector3, width: float) -> void:
	if not _lot_free(front, n, d, width):
		return
	_vacant.append([front, n, d, width, 10.6])
	var c := front + n * 5.5
	var size := Vector3(width - 1.0, 0, 11.0)
	_reserve(c, Vector2(width * 0.5, 5.6), yaw_along(d))
	_d("lot_pave", c, yaw_along(d), Vector3(width - 1.0, signf(n.dot(_perp(d))), 11.0))
	_pave(c, yaw_along(d), size)
	var slots := int((width - 1.0) / 2.6)
	for i in slots:
		if rng.randf() < 0.5:
			var cp := c + d * ((i + 0.5) * 2.6 - (width - 1.0) * 0.5) + n * 2.4
			mg._try("car", cp, atan2(n.x, n.z) + rng.randf_range(-0.05, 0.05), -1, {"variant": rng.randi() % 5})


func _allotment(front: Vector3, n: Vector3, d: Vector3, width: float) -> void:
	if not _lot_free(front, n, d, width):
		return
	var yaw := yaw_along(d)
	var c := front + n * _depth * 0.5
	_reserve(c, Vector2(width * 0.5, _depth * 0.5), yaw)
	for i in 2:
		_d("garden", c + n * (-3.0 + i * 5.0) + d * rng.randf_range(-1, 1), yaw, Vector3(width - 3.0, 0, 3.6))
	# allotment holders keep the street out with chain-link
	_d("fence", front + n * 0.3, yaw, Vector3(width - 0.6, 1.5, BuildingFences.code(BuildingFences.CHAIN_LINK, int(absf(front.x + front.z)) % 2)))
	mg._try("crates", c + d * (width * 0.5 - 1.8) + n * (_depth * 0.5 - 1.5), yaw, -1, {"variant": 0})
	if rng.randf() < 0.6:
		mg._try("tree", c - d * (width * 0.5 - 1.8) + n * (_depth * 0.5 - 1.8), 0.0, -1)


func _ruin_lot(front: Vector3, n: Vector3, d: Vector3, width: float) -> void:
	if not _lot_free(front, n, d, width):
		return
	_vacant.append([front, n, d, width, 1.7])
	var c := front + n * 5.0
	_reserve(c, Vector2(width * 0.5, _depth * 0.5), yaw_along(d))
	for i in rng.randi_range(2, 4):
		world.spawn("structure", {"skind": "rubble", "pos": c + d * rng.randf_range(-width * 0.35, width * 0.35) + n * rng.randf_range(-3, 4), "yaw": rng.randf() * TAU, "size": Vector3(rng.randf_range(2.0, 3.6), 0, rng.randf_range(1.2, 2.0))})
	if rng.randf() < 0.6:
		mg._try("low_wall", front + n * 0.6, yaw_along(d), -1, {"size": Vector3(minf(width - 2.0, 6.0), 1.0, 0.5), "variant": 0})


## The streets' furniture beyond their lamps and poles (BuildingStreet):
## traffic lights at the central crossroads, a telephone box and post boxes
## on the main street's pavements, an advertising column on the square, a
## hoarding over each car park and bombed-out lot, street names on posts at
## the junctions, and what people running from the fighting dropped on the
## pavements. Laid once everything else is down, each kept clear of what's
## on the pavement already (and off the drives); a stream of its own and a
## list of its own after the rest, so the town is as it was.
func _street_furniture() -> void:
	if pieces.is_empty():
		return  # (a premade map with villages and no town: no streets to furnish)
	var sr := RandomNumberGenerator.new()
	sr.seed = int(absf(center.x) * 13.0) * 7919 + int(absf(center.z) * 13.0) * 31 + 71
	var main_decor := decor
	decor = _street_decor
	var taken: Array = []  # [position, reach] of every piece standing on the ground
	var drives: Array = []
	for list: Array in [main_decor, _yard_decor, _shop_decor]:
		for e: Array in list:
			var k: String = e[0]
			if k == "drive":
				drives.append(e)
			elif k == "awning":
				# (nothing tall under a shop's awning: kept off the pavement it
				# shades, 1.35 m out from the shopfront, as a drive is)
				var width: float = (e[3] as Vector3).x
				drives.append([k, (e[1] as Vector3) + Basis(Vector3.UP, float(e[2])) * Vector3(0, 0, -0.75), e[2], Vector3(width, 0, 1.5)])
			elif not k in ["walk", "walk_corner", "curb", "junction", "zebra", "pave", "lot_pave", "yard", "wire", "drop", "garden", "fence", "soft"]:
				taken.append([e[1], 1.0])
	var clear := func(p: Vector3, r: float) -> bool:
		for t: Array in taken:
			if Defs.flat((t[0] as Vector3) - p).length() < r + float(t[1]):
				return false
		for e: Array in drives:
			var half: Vector2 = Vector2((e[3] as Vector3).x, (e[3] as Vector3).z) * 0.5 + Vector2(r, r)
			if Defs.point_in_obb(Vector2(p.x, p.z), Vector2(e[1].x, e[1].z), half, float(e[2])):
				return false
		return true
	var put := func(kind: String, p: Vector3, yaw: float, extra: Variant, r: float) -> bool:
		if not clear.call(p, r):
			return false
		_d(kind, p, yaw, extra)
		taken.append([p, r])
		world.stat("street_" + kind)
		return true
	# traffic lights at the four corners of the central crossroads, each with
	# a head down its street and one down the cross street (all dark now)
	if (node_dirs.get(_key(center), {}) as Dictionary).size() >= 4:
		for sx: float in [-1.0, 1.0]:
			for sz: float in [-1.0, 1.0]:
				var tp := center + corner_post(sx, sz, PARK_LANE, PARK_LANE)
				var yaw := Defs.yaw_of(Vector3(sx, 0, 0))
				var side := signf((Basis(Vector3.UP, yaw) * Vector3.RIGHT).dot(Vector3(0, 0, sz)))
				put.call("traffic_light", tp, yaw, side, 0.4)
	# a telephone box and two post boxes along the main street near the middle
	var mains: Array = []
	for pc: Array in pieces:
		if pc[2] and ((pc[0] as Vector3).lerp(pc[1], 0.5)).distance_to(center) < 36.0:
			mains.append(pc)
	for item: Array in [["phone_box", 0.75], ["post_box", 0.4], ["post_box", 0.4]]:
		for attempt in 8:
			if mains.is_empty():
				break
			var pc: Array = mains[sr.randi() % mains.size()]
			var a: Vector3 = pc[0]
			var b: Vector3 = pc[1]
			var dd := (b - a).normalized()
			var n := _perp(dd) * (1.0 if sr.randf() < 0.5 else -1.0)
			var span := a.distance_to(b)
			var pp := a + dd * sr.randf_range(WALK + PARK_LANE + 1.5, span - WALK - PARK_LANE - 1.5) + n * ((4.15 if item[0] == "phone_box" else 4.3) + PARK_LANE)
			if put.call(item[0], pp, Defs.yaw_of(-n), sr.randi() % 3, item[1]):
				break
	# an advertising column on the square
	if square != Vector3.INF:
		for attempt in 8:
			var cp := square + Vector3(sr.randf_range(-7.5, 7.5), 0, sr.randf_range(-7.5, 7.5))
			if put.call("ad_column", cp, sr.randf() * TAU, null, 1.1):
				break
	# a hoarding over each car park and bombed-out lot, facing the street
	for v: Array in _vacant:
		var front: Vector3 = v[0]
		var n: Vector3 = v[1]
		var w := minf(float(v[3]) - 2.0, 6.0)
		if w >= 3.0:
			put.call("hoarding", front + n * float(v[4]), Defs.yaw_of(-n), snappedf(w, 0.1), 0.3)
	# street names at the junctions, on whichever corner has room
	for key: Variant in node_dirs:
		var dirs: Dictionary = node_dirs[key]
		if dirs.size() < 3:
			continue
		var p := Vector3(key.x, 0, key.y)
		var corners: Array = []
		for sx: int in [-1, 1]:
			for sz: int in [-1, 1]:
				if dirs.has(Vector2i(sx, 0)) and dirs.has(Vector2i(0, sz)):
					corners.append(Vector3(sx, 0, sz))
		var first := sr.randi() % maxi(1, corners.size())
		for i in corners.size():
			var c: Vector3 = corners[(first + i) % corners.size()]
			var at := p + Vector3(c.x * (CURB + 0.45 + _arm(p, Vector3(0, 0, c.z))), 0, c.z * (CURB + 0.45 + _arm(p, Vector3(c.x, 0, 0))))
			if put.call("street_name", at, Defs.yaw_of(Vector3(0, 0, -c.z)), null, 0.3):
				break
	# what people running from the fighting dropped on the pavements
	for i in sr.randi_range(4, 7):
		for attempt in 6:
			var pc: Array = pieces[sr.randi() % pieces.size()]
			var a: Vector3 = pc[0]
			var b: Vector3 = pc[1]
			var dd := (b - a).normalized()
			var span := a.distance_to(b)
			if span < (WALK + PARK_LANE) * 2.0 + 3.0:
				break
			var n := _perp(dd) * (1.0 if sr.randf() < 0.5 else -1.0)
			var bp := a + dd * sr.randf_range(WALK + PARK_LANE + 1.0, span - WALK - PARK_LANE - 1.0) + n * (sr.randf_range(3.5, 4.2) + _wide(pc))
			if put.call("belongings", bp, sr.randf() * TAU, null, 1.2):
				break
	_street_decor = decor
	decor = main_decor


## Every house within reach of a pole gets its service wire.
func _drops() -> void:
	for fp: Variant in _fronts:
		var best: Variant = null
		var bd := 26.0
		for pl: Variant in poles:
			var dd: float = Defs.flat((pl[0] as Vector3) - fp).length()
			if Defs.flat(fp - (pl[0] as Vector3)).dot(pl[2]) < 0.5:
				continue  # across the street: that house is fed from its own side
			if dd < bd:
				bd = dd
				best = pl
		if best != null:
			_d("drop", (best[0] as Vector3) + Vector3(0, 7.0, 0), 0.0, fp)


func _water_tower() -> void:
	for i in 24:
		var a := rng.randf() * TAU
		var p := TrenchNet.snap_pos(center + Vector3(cos(a), 0, sin(a)) * rng.randf_range(reach - 6.0, reach + 10.0))
		if mg._is_free(p, Vector2(3.2, 3.2), 0.0, 0.5) and _road_dist(p, 9.0) > 8.0:
			# (a structure, not street furniture: men climb it, Vantage)
			mg._spawn("water_tower", p, TrenchNet.snap_yaw(a), -1, {"size": Vector3(5.6, 13.7, 5.6)})
			_reserve(p, Vector2(3.0, 3.0), 0.0)
			return


# --- the countryside ---------------------------------------------------------------

## How far p is from the nearest stretch of the map's roads. Asked whether
## it's nearer than some distance (`upto`), only the stretches filed within
## reach of p are looked at (see _road_grid): the answer is the same where it's
## nearer than that, and at least `upto` where it isn't.
func _road_dist(p: Vector3, upto := INF) -> float:
	var best := 1e9
	var q := Vector3(p.x, 0, p.z)
	if upto == INF:
		for poly: Variant in world.roads[2]:
			var pts: PackedVector3Array = poly
			for i in range(0, pts.size() - 1):
				best = minf(best, Defs.dist_point_segment(q, pts[i], pts[i + 1]))
		return best
	_road_grid()
	var r := upto + 1.0
	for gx in range(floori((p.x - r) / ROAD_CELL), floori((p.x + r) / ROAD_CELL) + 1):
		for gz in range(floori((p.z - r) / ROAD_CELL), floori((p.z + r) / ROAD_CELL) + 1):
			var segs: Variant = _road_at.get(Vector2i(gx, gz))
			if segs == null:
				continue
			var ends: PackedVector3Array = segs
			for i in range(0, ends.size(), 2):
				best = minf(best, Defs.dist_point_segment(q, ends[i], ends[i + 1]))
	return best  # (from those near: no nearer than `upto` if the nearest wasn't among them)


const ROAD_CELL := 16.0
var _road_at := {}  # Vector2i -> the ends of every stretch of road whose box (and a metre) touches that square
var _road_was: Array = []  # the roads as they were filed


## Files the map's roads (world.roads[2]) by the squares they cross, again
## whenever they've changed.
func _road_grid() -> void:
	var roads: Array = world.roads[2]
	if roads == _road_was and not _road_at.is_empty():
		return
	_road_was = roads.duplicate(true)
	_road_at.clear()
	for poly: Variant in roads:
		var pts: PackedVector3Array = poly
		for i in range(0, pts.size() - 1):
			var a := pts[i]
			var b := pts[i + 1]
			for gx in range(floori((minf(a.x, b.x) - 1.0) / ROAD_CELL), floori((maxf(a.x, b.x) + 1.0) / ROAD_CELL) + 1):
				for gz in range(floori((minf(a.z, b.z) - 1.0) / ROAD_CELL), floori((maxf(a.z, b.z) + 1.0) / ROAD_CELL) + 1):
					var k := Vector2i(gx, gz)
					if not _road_at.has(k):
						_road_at[k] = PackedVector3Array()
					var ends: PackedVector3Array = _road_at[k]
					ends.append(a)
					ends.append(b)
					_road_at[k] = ends


## A handful of houses either side of the straight run of the road through
## each village.
func hamlet_houses() -> void:
	for hm: Variant in hamlets:
		_hamlet(hm)


func _hamlet(hm: Dictionary) -> void:
	var h: Vector3 = hm.c
	var d: Vector3 = hm.d
	# (a premade village may run longer down its street than a hamlet's 34 m)
	var street: float = hm.get("len", 34.0)
	var lamp := 15.0 * street / 34.0
	for s: float in [-1.0, 1.0]:
		var n := _perp(d) * s
		var t := -street * 0.5 - 2.0
		while t < street * 0.5 - 2.0:
			var width := rng.randf_range(11.0, 14.0)
			if rng.randf() < 0.8:
				_depth = LOT_D
				_lot_house(h + d * (t + width * 0.5) + n * 6.0, n, d, width, false)
			t += width + rng.randf_range(0.5, 3.0)
	# old lamps on wooden posts, a bench and a phone-pole bus stop
	for i in 3:
		_d("lamp", h + d * (-lamp + i * lamp) + _perp(d) * 4.6 * (1.0 if i % 2 == 0 else -1.0), yaw_along(-_perp(d) * (1.0 if i % 2 == 0 else -1.0)), 1)
	_d("bench", h + _perp(d) * 4.7 + d * 4.0, Defs.yaw_of(-_perp(d)))


## Farmsteads off the country roads: farmhouse and barn round a yard, hay,
## a fenced road frontage and an orchard behind.
func farms(k: int) -> void:
	var made := 0
	for attempt in 40 + k * 12:
		if made >= k:
			return
		var poly: PackedVector3Array = main_road if rng.randf() < 0.5 else cross_road
		var i := rng.randi_range(4, poly.size() - 5)
		var p := poly[i]
		if rect.grow(16.0).has_point(Vector2(p.x, p.z)) or not Defs.in_map(p, 22.0):
			continue
		var by_village := false
		for hm: Variant in hamlets:
			if p.distance_to(hm.c) < 45.0:
				by_village = true
		if by_village:
			continue
		var t := TrenchNet.snap_dir(poly[i + 2] - poly[i - 2])
		var n := _perp(t) * (1.0 if rng.randf() < 0.5 else -1.0)
		var axis := atan2(n.x, n.z)
		var base := TrenchNet.snap_pos(p + n * 9.0)
		var hc := base + n * 4.5 - t * 7.0
		var bc := base + n * 6.5 + t * 8.0
		if _road_dist(hc, 9.0) < 9.0 or _road_dist(bc, 10.0) < 10.0:
			continue
		if not mg._is_free(hc, Vector2(6, 5), axis, 1.0) or not mg._is_free(bc, Vector2(8, 6), axis, 1.0):
			continue
		# the farmhouse: the biggest house about, most of them on two floors
		# with a wing out of the back (an L round the yard)
		var fw := rng.randf_range(9.0, 11.0)
		var fe: Array[Vector3] = []
		var fplan := _plan(hc, fw, 8.0, 5.0, false, true)
		_wing_at = []
		mg._house(hc, fw, 8.0, axis, 1.0, false, 0.2, fe, false, fplan)
		_wing_at = fplan.get("built_wing", [])
		_fronts.append(hc - n * 4.0 + Vector3(0, 2.85, 0))
		var no_doors: Array[Vector3] = []
		mg._house(bc, 13.0, 10.0, axis, 1.0, false, 0.35, no_doors, true)
		var front := base - n * 2.0 + t * 1.0
		var run := frontage(front, t, 30.0, _road_dist.bind(8.0))
		if run.y - run.x > 4.0:
			_d("fence", front + t * (run.x + run.y) * 0.5, yaw_along(t), Vector3(run.y - run.x, 1.1, BuildingFences.code(BuildingFences.POST_RAIL, int(absf(base.x)) % 2)))
		for j in rng.randi_range(2, 4):
			var hp := base + n * rng.randf_range(12.0, 15.0) + t * (rng.randf_range(-4, 4))
			var hy := yaw_along(t) + rng.randf_range(-0.3, 0.3)
			_d_clear("hay", hp, hy, rng.randi_range(1, 3), 1.5)
		mg._try("crates", bc - n * 6.0 - t * 2.0, yaw_along(t), -1, {"variant": 1})
		if rng.randf() < 0.7:
			mg._try("car", base + n * 2.0 + t * 1.0, axis + PI * 0.5, -1, {"variant": 4})
		# an orchard in rows behind
		var oc := base + n * 22.0
		for r in 3:
			for c in 4:
				if rng.randf() < 0.85:
					mg._try("tree", oc + n * r * 5.0 + t * (c * 5.0 - 7.5) + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4)), 0.0, -1, {"variant": 1})
		var stand := verge_spot(base - n * 4.4 + t * 9.0, n, _road_dist.bind(8.0))
		if stand != Vector3.INF:
			_d("pole", stand, yaw_along(t), 1)
			poles.append([stand, yaw_along(t), n])
		farmsteads.append({"base": base, "t": t, "n": n})
		made += 1


## How far off a country road's middle a farm's fence and pole keep: past its
## worn edge.
const VERGE := 4.2


## A farm is squared to the build grid's angles and the road it stands on
## bends: how much of a straight fence `length` long about `mid`, along `t`,
## stays off the road (from, to, in metres from `mid`). `road` gives a point's
## distance from the nearest road.
static func frontage(mid: Vector3, t: Vector3, length: float, road: Callable) -> Vector2:
	var ends := Vector2.ZERO
	for way: float in [-1.0, 1.0]:
		var reach := 0.0
		while reach < length * 0.5 and float(road.call(mid + t * way * (reach + 0.5))) >= VERGE:
			reach += 0.5
		if way < 0.0:
			ends.x = -reach
		else:
			ends.y = reach
	return ends


## Nearer a road's middle than this is on it.
const ON_ROAD := 3.2


## The decor without the bays of fence that fell on a road, laid by yards and
## plots squared to other angles than the road's: the way through a gap is
## left, and the bay before it ends in a post of its own.
static func fences_off_roads(from: Array, road: Callable) -> Array:
	var kept := []
	for e: Array in from:
		if String(e[0]) == "fence" and float(road.call(e[1])) < ON_ROAD:
			var last: Variant = kept.back() if not kept.is_empty() else null
			if last != null and String((last as Array)[0]) == "fence":
				var size: Vector3 = (last as Array)[3]
				if int(size.z) & BuildingFences.LINKED and Defs.flat((last as Array)[1] - e[1]).length() < 2.6:
					last[3] = Vector3(size.x, size.y, int(size.z) & ~BuildingFences.LINKED)
			continue
		kept.append(e)
	return kept


## The first place from `p` back from the road (along `n`) that is off it, for
## a pole on the verge; INF where the road takes up all the verge there is.
static func verge_spot(p: Vector3, n: Vector3, road: Callable) -> Vector3:
	for step in 12:
		var at := p + n * step * 0.4
		if float(road.call(at)) >= VERGE:
			return at
	return Vector3.INF


## The parish church: on the edge of the town where one of its roads comes
## in, standing back from it with its tower to the road. From a stream of its
## own, after the town and its villages are laid out (so they stand where
## they did) and before the farms, which settle round it; a map with no room
## for it has none.
func church() -> void:
	var cr := RandomNumberGenerator.new()
	cr.seed = int(absf(center.x) * 13.0) * 7919 + int(absf(center.z) * 13.0) * 31 + 71
	var size := Vector3(8.0, 6.5, 23.0)
	# (first where its whole churchyard has room; failing that, wherever the
	# church itself has, its wall laid where it fits)
	for whole: bool in [true, false]:
		for attempt in 160:
			var poly: PackedVector3Array = main_road if cr.randf() < 0.5 else cross_road
			if poly.size() < 7:
				continue
			var i := cr.randi_range(3, poly.size() - 4)
			var p := poly[i]
			var out := cr.randf() < 0.5
			var dc := Defs.flat(p - center).length()
			if dc < reach - 6.0 or dc > reach + 70.0:
				continue
			var t := TrenchNet.snap_dir(poly[i + 2] - poly[i - 2])
			var n := _perp(t) * (1.0 if out else -1.0)
			var c := TrenchNet.snap_pos(p + n * (size.z * 0.5 + 7.5))
			var axis := atan2(n.x, n.z)
			if not Defs.in_map(c, size.z * 0.5 + 6.0) or _road_dist(c, size.z * 0.5 + 4.0) < size.z * 0.5 + 3.5:
				continue
			if whole and not mg._is_free(c + n * CHURCHYARD.z, Vector2(size.x * 0.5 + CHURCHYARD.x + 0.5, size.z * 0.5 + CHURCHYARD.y + 0.5), axis, 0.3, true, 1.5):
				continue
			var ci := BuildingMaterials.HOUSE.find("church") + BuildingMaterials.HOUSE.size() * (cr.randi() % 3)
			if mg._church(c, axis, ci, size):
				church_at = c
				var main_decor := decor
				decor = _church_decor
				_churchyard(c, axis, size, cr, whole)
				_church_decor = decor
				decor = main_decor
				return


## How far the churchyard's wall stands out from the church: x either side,
## y the mean of the front and back (from the church's middle), z how far
## its middle is behind the church's.
const CHURCHYARD := Vector3(5.0, 3.6, 0.85)


## The churchyard round the church at `c` (its tower to local -z, toward the
## road): a low stone wall round it (cover, as a garden wall is) with a gap
## in front for the path up to the west door and round to the south porch,
## rows of graves either side of the nave and behind the chancel, a dark
## conifer at each front corner.
## (Where the church was put with room for all this, `whole`, the wall is
## laid whole over whatever lie the ground has; else where it fits.) Then
## the yard is kept clear of whatever the map puts down after it.
func _churchyard(c: Vector3, axis: float, size: Vector3, cr: RandomNumberGenerator, whole: bool) -> void:
	var b := Basis(Vector3.UP, axis)
	var hx := size.x * 0.5 + CHURCHYARD.x
	var front := -size.z * 0.5 - (CHURCHYARD.y - CHURCHYARD.z)
	var back := size.z * 0.5 + CHURCHYARD.y + CHURCHYARD.z
	var at := func(x: float, z: float) -> Vector3: return c + b * Vector3(x, 0, z)
	var wall_at := func(p: Vector3, yaw: float, team: int, extra: Dictionary) -> void:
		if whole:
			mg._spawn("low_wall", p, yaw, team, extra)
		else:
			mg._try("low_wall", p, yaw, team, extra)
	# the wall: along the front either side of the gate, down the sides, across the back
	for side: float in [-1.0, 1.0]:
		var run := hx - 1.3
		var n := maxi(1, int(round(run / 3.6)))
		for i in n:
			wall_at.call(at.call(side * (1.3 + (i + 0.5) * run / n), front), axis, -1, {"size": Vector3(run / n, 1.0, 0.5), "variant": 0})
		var length := back - front
		var m := maxi(1, int(round(length / 3.8)))
		for i in m:
			wall_at.call(at.call(side * hx, front + (i + 0.5) * length / m), axis + PI * 0.5, -1, {"size": Vector3(length / m, 1.0, 0.5), "variant": 0})
	var k := maxi(1, int(round(hx * 2.0 / 3.8)))
	for i in k:
		wall_at.call(at.call(-hx + (i + 0.5) * hx * 2.0 / k, back), axis, -1, {"size": Vector3(hx * 2.0 / k, 1.0, 0.5), "variant": 0})
	# the path from the gate up to the west door, and round to the porch
	var tower := -size.z * 0.5
	_d("path", at.call(0.0, (front + tower) * 0.5), axis, Vector3(2.2, 0, tower - front + 0.3))
	# A small landing gives the west doorway a readable approach from above.
	_d("path", at.call(0.0, tower - 0.6), axis, Vector3(3.6, 0, 1.2))
	var nl := size.z - ChurchModel.TOWER - ChurchModel.CHANCEL
	var porch_z := tower + ChurchModel.TOWER + nl / maxi(1, int(round(nl / 2.8))) * 0.5
	var porch_x := -(size.x * 0.5 + 0.2 + ChurchModel.PORCH.y + 0.8)
	# (past the conifer at the front corner)
	var fork := front + 3.4
	_d("path", at.call(porch_x, (fork - 0.6 + porch_z) * 0.5), axis, Vector3(1.8, 0, porch_z - fork + 0.9))
	_d("path", at.call((porch_x - 0.1) * 0.5, fork), axis, Vector3(-porch_x - 1.1, 0, 1.8))
	# rows of graves either side of the nave (clear of the porch and its
	# path), more behind the chancel
	for side: float in [-1.0, 1.0]:
		for i in 7:
			if cr.randf() < 0.18:
				continue
			var gz := -size.z * 0.5 + 2.0 + i * 2.6
			if side < 0.0 and gz < porch_z + ChurchModel.PORCH.x * 0.5 + 0.8:
				continue
			_d("graves", at.call(side * (size.x * 0.5 + 3.4), gz), axis, cr.randi_range(2, 3))
	_d("graves", at.call(cr.randf_range(-1.0, 1.0), size.z * 0.5 + 1.5), axis, cr.randi_range(4, 6))
	for side: float in [-1.0, 1.0]:
		mg._try("tree", at.call(side * (hx - 1.6), front + 1.8), cr.randf() * TAU, -1, {"variant": 2})
	_reserve(at.call(0.0, (front + back) * 0.5), Vector2(hx, (back - front) * 0.5), axis)


## What each farmstead keeps round its yard (BuildingFarm), set out once the
## whole map is laid (so nothing laid after it lies differently, and it keeps
## clear of the hedges and woods laid since), from a stream of its own seeded
## from where the farm is: the tractor parked in the yard or behind the barn,
## a water trough at the barn's end, the plough and the harrow put away by
## it, a churn stand at the gate, a hen house and its run by the farmhouse, a
## wheelbarrow at the barn door. (In the farm's own frame: `t` along the road,
## `n` away from it, the farmhouse at -t, the barn at +t: see farms().)
func farmyards() -> void:
	# the scenery about each farm, in one pass over the map's (filed by 84 m
	# square: a farm's 42 m round touches at most four)
	var cells := {}
	var near_of: Array = []
	for fs: Dictionary in farmsteads:
		var base: Vector3 = fs.base
		var list: Array = []
		near_of.append(list)
		for cx in range(floori((base.x - 42.0) / 84.0), floori((base.x + 42.0) / 84.0) + 1):
			for cz in range(floori((base.z - 42.0) / 84.0), floori((base.z + 42.0) / 84.0) + 1):
				var key := Vector2i(cx, cz)
				if not cells.has(key):
					cells[key] = []
				(cells[key] as Array).append([base, list])
	if not cells.is_empty():
		for e: Array in decor:
			var p: Vector3 = e[1]
			var here: Variant = cells.get(Vector2i(floori(p.x / 84.0), floori(p.z / 84.0)))
			if here != null:
				for f: Array in here:
					if Defs.flat(p - (f[0] as Vector3)).length() < 42.0:
						(f[1] as Array).append(e)
	for fi in farmsteads.size():
		var fs: Dictionary = farmsteads[fi]
		var base: Vector3 = fs.base
		var t: Vector3 = fs.t
		var n: Vector3 = fs.n
		var fr := RandomNumberGenerator.new()
		fr.seed = int(absf(base.x) * 13.0) * 7919 + int(absf(base.z) * 13.0) * 31 + 977
		var near: Array = near_of[fi]
		var mine: Array = []  # [kind, pos, yaw, extra] of what's set out here
		# the tractor: a parked civilian vehicle (Structure "car", variant 5)
		if fr.randf() < 0.7:
			for spot: Vector2 in [Vector2(11.5, -0.3), Vector2(17.2, 6.0), Vector2(9.5, 13.6)]:
				var along := t if spot.y < 1.0 or spot.y > 12.0 else n
				var p := base + t * spot.x + n * spot.y
				var yaw := atan2(along.x, along.z) + (PI if fr.randf() < 0.5 else 0.0)
				if _yard_free(p, Vector2(1.1, 2.2), yaw, 0.4, near, mine):
					mg._place([Vector2(p.x, p.z), Vector2(1.0, 2.1), yaw])
					mg._late.append({"skind": "car", "pos": Vector3(p.x, world.terrain.landform.height(p), p.z), "yaw": yaw, "team": -1, "variant": 5})
					mine.append(["tractor", p, yaw, null])
					world.stat("farm_tractor")
					break
		# what stands about: [kind, chance, half size, where (t, n), x along (t or n)]
		var kit := [
			["trough", 0.8, Vector2(1.0, 0.35), [Vector2(15.6, 3.2), Vector2(15.6, 8.4), Vector2(-14.0, 3.5)], "n"],
			["plough", 0.6, Vector2(1.3, 0.6), [Vector2(16.4, 10.2), Vector2(12.5, 13.3), Vector2(5.0, 13.3)], "t"],
			["harrow", 0.5, Vector2(1.25, 0.85), [Vector2(8.5, 13.5), Vector2(16.6, 12.8), Vector2(3.0, 16.5)], "t"],
			["churn_stand", 0.55, Vector2(1.25, 0.5), [Vector2(-4.0, -3.1), Vector2(-7.0, -3.1), Vector2(4.0, -3.1)], "t"],
			["hen_house", 0.55, Vector2(1.85, 1.2), [Vector2(-15.0, 4.0), Vector2(-7.0, 16.5), Vector2(-15.0, 10.0)], "n"],
			["barrow", 0.6, Vector2(0.35, 0.75), [Vector2(3.0, 0.75), Vector2(13.4, 0.8), Vector2(-0.2, 9.0)], "-"],
		]
		for item: Array in kit:
			if fr.randf() >= float(item[1]):
				continue
			var half: Vector2 = item[2]
			var spots: Array = item[3]
			var first := fr.randi() % spots.size()
			for j in spots.size():
				var spot: Vector2 = spots[(first + j) % spots.size()]
				var p := base + t * spot.x + n * spot.y
				var yaw: float
				match String(item[4]):
					"t":
						yaw = yaw_along(t if fr.randf() < 0.5 else -t)
					"n":
						yaw = yaw_along(n if fr.randf() < 0.5 else -n)
					_:
						yaw = fr.randf() * TAU
				# (a churn stand's deck faces the road, where the lorry stops)
				if item[0] == "churn_stand":
					yaw = yaw_along(t) if Basis(Vector3.UP, yaw_along(t)).z.dot(n) > 0.0 else yaw_along(-t)
				if _yard_free(p, half, yaw, 0.15, near, mine):
					mine.append([item[0], p, yaw, fr.randi() % 4])
					world.stat("farm_" + String(item[0]))
					break
		for e: Array in mine:
			if e[0] != "tractor":
				_d(e[0], e[1], e[2], e[3])
				# (and the farms still to come keep clear of it)
				for fj in range(fi + 1, farmsteads.size()):
					if Defs.flat((e[1] as Vector3) - (farmsteads[fj].base as Vector3)).length() < 42.0:
						(near_of[fj] as Array).append(decor[-1])


## (for farmyards: whether a piece `half` across, turned `yaw`, has room at `p`:
## on level ground off the road, clear of what's built and of the scenery
## about, and of what's already been set out there)
func _yard_free(p: Vector3, half: Vector2, yaw: float, margin: float, near: Array, mine: Array) -> bool:
	if not mg._is_free(p, half, yaw, margin) or _road_dist(p, 6.0) < half.length() + 0.8:
		return false
	var inv := Basis(Vector3.UP, yaw).inverse()
	for list: Array in [near, mine]:
		for e: Array in list:
			for pt: Array in _scenery_points(e):
				var q: Vector3 = inv * Defs.flat((pt[0] as Vector3) - p)
				var r: float = pt[1]
				if absf(q.x) < half.x + r + margin and absf(q.z) < half.y + r + margin:
					return false
	return true


## (the ground a piece of scenery stands on, as points and how far round each:
## a fence bay its posts and middle, hay each bale; nothing for what lies flat
## or hangs overhead)
static func _scenery_points(e: Array) -> Array:
	var kind := String(e[0])
	if kind in FLAT_DECOR:
		return []
	var p: Vector3 = e[1]
	match kind:
		"fence":
			var ax := Basis(Vector3.UP, float(e[2])).x * float((e[3] as Vector3).x) * 0.5
			return [[p, 0.2], [p + ax, 0.2], [p - ax, 0.2]]
		"hay":
			var ax := Basis(Vector3.UP, float(e[2])).x * 1.35
			var count := int(e[3]) if e[3] != null else 1
			var out := []
			for i in count:
				out.append([p + ax * (i - (count - 1) * 0.5), 0.75])
			return out
		"tractor":
			var ax := Basis(Vector3.UP, float(e[2])).z * 1.3
			return [[p, 1.1], [p + ax, 1.1], [p - ax, 1.1]]
	if Decor.BREAKABLE.has(kind):
		var sz: Vector3 = Decor.BREAKABLE[kind][0]
		return [[p, minf(maxf(sz.x, sz.z) * 0.5, 2.0)]]
	return [[p, 0.6]]


## The posts between the square's first bollards (_square stands those 3.2 m
## apart), so its rows along the streets end up 1.6 m apart as a highway
## authority sets them: too close for a car to get between, wide enough for a
## pram. After the rest of the decor, so every older piece keeps its place and
## its look, and only where nothing stands already.
func square_posts() -> void:
	if square == Vector3.INF:
		return
	for i in 5:
		var t := -6.4 + i * 3.2
		var row_x := square + Vector3(-square_q.x * 9.6, 0, t)
		if _post_room(row_x):
			_d("bollard", row_x, Defs.yaw_of(Vector3(square_q.x, 0, 0)))
		var row_z := square + Vector3(t, 0, -square_q.z * 9.6)
		if _post_room(row_z):
			_d("bollard", row_z, Defs.yaw_of(Vector3(0, 0, square_q.z)))


## (for square_posts: room for a post at `p`, clear of what's built and of the
## scenery standing round it)
func _post_room(p: Vector3) -> bool:
	for st: Variant in world.structures_near(p, 8.0):
		var half := Vector2(st.size.x, st.size.z) * 0.5 + Vector2(0.3, 0.3)
		if Defs.point_in_obb(Vector2(p.x, p.z), Vector2(st.position.x, st.position.z), half, float(st.yaw)):
			return false
	for e: Array in decor:
		for pt: Array in _scenery_points(e):
			if Defs.flat((pt[0] as Vector3) - p).length() < float(pt[1]) + 0.3:
				return false
	return true


## A power line along each country road on the verge, pole every ~34 m.
## Out in the country, well away from the town and the villages, a few of
## its poles carry a big bird's stick nest on the crossarm (BuildingNest).
func country_power() -> void:
	var nests: Array[Vector3] = []
	for poly: Variant in [main_road, cross_road]:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var along := 0.0
		var next := 10.0
		var prev: Variant = null
		for i in range(1, poly.size()):
			var seg: float = Defs.flat(poly[i] - poly[i - 1]).length()
			along += seg
			if along < next:
				continue
			next = along + 34.0
			var t: Vector3 = Defs.flat(poly[mini(i + 1, poly.size() - 1)] - poly[maxi(i - 1, 0)]).normalized()
			var p: Vector3 = poly[i] + _perp(t) * side * 4.6
			if _kept_clear(p, 4.0):
				# (a line doesn't run across a filling station's forecourt: it
				# crosses the road ahead of it and carries on along the other side)
				side = -side
				p = poly[i] + _perp(t) * side * 4.6
				prev = null
			if rect.grow(2.0).has_point(Vector2(p.x, p.z)) or not Defs.in_map(p, 3.0) or _kept_clear(p, 4.0) or not mg._is_free(p, Vector2(0.3, 0.3), 0.0, 0.3, true):
				prev = null
				continue
			# (where the two roads cross, one's verge is the middle of the other:
			# the line goes over it to the next pole)
			if _road_dist(p, 8.0) < ON_ROAD:
				continue
			var pole := [p, yaw_along(t), _perp(t) * side]
			var nest: Variant = null
			if nest_pole(p, nests, center, hamlets):
				nest = BuildingNest.ON_POLE
			_d("pole", p, pole[1], nest)
			_reserve(p, Vector2(0.3, 0.3), 0.0)
			poles.append(pole)
			if prev != null and (prev[0] as Vector3).distance_to(p) < 46.0 and not _kept_clear(((prev[0] as Vector3) + p) * 0.5, 4.0):
				_d("wire", prev[0], prev[1], [p, pole[1]])
			prev = pole


## Whether `p` is within `grow` of a place the power line keeps off.
func _kept_clear(p: Vector3, grow: float) -> bool:
	for k: Array in keep_clear:
		var local := Basis(Vector3.UP, float(k[2])).inverse() * (p - (k[0] as Vector3))
		var half: Vector2 = k[1]
		if absf(local.x) < half.x + grow and absf(local.z) < half.y + grow:
			return true
	return false


## Whether the country pole at `p` carries a nest (and if so, notes it in
## `nests`): only out in the open country, well clear of the town (its middle
## `town`) and every village (`villages`, TownGen.hamlets), never two within sight of each other, and only a few on a map.
## Decided from where the pole stands rather than the map's generator, so
## the rest of the map comes out the same with nests or without.
static func nest_pole(p: Vector3, nests: Array[Vector3], town: Vector3, villages: Array) -> bool:
	if nests.size() >= NEST_MOST or posmod(hash(Vector2i(roundi(p.x), roundi(p.z))), 100) >= NEST_ODDS:
		return false
	if Defs.flat(p - town).length() < NEST_FROM_TOWN:
		return false
	for hm: Dictionary in villages:
		if Defs.flat(p - (hm.c as Vector3)).length() < NEST_FROM_VILLAGE:
			return false
	for q: Vector3 in nests:
		if Defs.flat(p - q).length() < NEST_APART:
			return false
	nests.append(p)
	return true


## Hedged fields along the roads: a hedge parallel to the road a little way
## off, and one running away from it, both square to the road.
func fields(k: int) -> void:
	var made := 0
	for attempt in 60 + k * 6:
		if made >= k:
			return
		var poly: PackedVector3Array = main_road if rng.randf() < 0.5 else cross_road
		var i := rng.randi_range(3, poly.size() - 4)
		var p := poly[i]
		if rect.grow(10.0).has_point(Vector2(p.x, p.z)):
			continue
		var t := TrenchNet.snap_dir(poly[i + 2] - poly[i - 2])
		var n := _perp(t) * (1.0 if rng.randf() < 0.5 else -1.0)
		var start := TrenchNet.snap_pos(p + n * rng.randf_range(9.0, 14.0))
		var len1 := int(rng.randf_range(6, 12))
		var variant := 1 if rng.randf() < 0.8 else 0
		var put := 0
		for s in len1:
			if rng.randf() < 0.13:
				continue
			var hp := start + t * (s * 4.0)
			if _road_dist(hp, 7.0) > 6.0 and mg._try("low_wall", hp, yaw_along(t), -1, {"size": Vector3(4.0, 1.0, 0.5), "variant": variant}) != null:
				put += 1
		if rng.randf() < 0.7:
			var end := start + t * ((len1 if rng.randf() < 0.5 else 0) * 4.0 - 2.0)
			for s in int(rng.randf_range(4, 10)):
				if rng.randf() < 0.12:
					continue
				var hp2 := end + n * (2.0 + s * 4.0)
				if mg._try("low_wall", hp2, yaw_along(n), -1, {"size": Vector3(4.0, 1.0, 0.5), "variant": variant}) != null:
					put += 1
		if put > 0:
			made += 1


## Abandoned cars on the verges and burnt-out armour off the road.
func roadside(cars: int, wrecks: int) -> void:
	for attempt in 30 + (cars + wrecks) * 4:
		if cars <= 0 and wrecks <= 0:
			return
		var poly: PackedVector3Array = main_road if rng.randf() < 0.5 else cross_road
		var i := rng.randi_range(3, poly.size() - 4)
		var p := poly[i]
		# (out of town: a main street ends right on its edge, and a car left on
		# the verge there would stand in the street's parking lane)
		if rect.grow(4.0).has_point(Vector2(p.x, p.z)):
			continue
		var t := Defs.flat(poly[i + 1] - poly[i - 1]).normalized()
		var n := _perp(t) * (1.0 if rng.randf() < 0.5 else -1.0)
		if cars > 0:
			if mg._try("car", p + n * 3.8, yaw_along(t) + PI * 0.5 + rng.randf_range(-0.25, 0.25), -1, {"variant": rng.randi() % 5}) != null:
				cars -= 1
		elif wrecks > 0:
			if mg._try("wreck", p + n * rng.randf_range(8.0, 14.0), rng.randf() * TAU, -1) != null:
				wrecks -= 1


## Parking bays marked out down the main streets' parking lanes, as a town
## marks its high street: runs of bays wherever a car may stand, each run with
## its blue P sign where the traffic comes to it and, a long one, its ticket
## machine on the pavement, kerb build-outs with street trees at their ends.
## About three bays in five still have the car someone left there the morning
## the fighting came, facing the way the traffic ran on its side (the odd one
## the other way), now and then one burnt out where it stood. Anywhere else a car stands in its driveway or a car park (Lots), not
## in the street, and the side streets have no parking lane. No bay is painted
## in a junction's mouth, on a zebra, across a driveway's dropped kerb, by a
## hydrant or at the bus stop. Both traffic lanes stay open past them: a lorry
## or a tank still gets down the street (a car is rough going to a driver, who
## can shove through it but would rather not; to a rifleman it's cover).
## Battles only (a mission dresses its own streets), from a stream of their
## own and after the rest of the scenery, so the map is otherwise as it was.
func kerbside() -> void:
	var kr := RandomNumberGenerator.new()
	kr.seed = int(absf(center.x) * 11.0) * 7919 + int(absf(center.z) * 11.0) * 31 + 113
	# where nobody parks: [point, how far along the kerb either way, and
	# whether across the road too]
	var keep_off: Array = []
	for e: Array in decor:
		match String(e[0]):
			"curb_crossing", "walk_crossing":
				keep_off.append([e[1], ((e[3] as Array)[0] as Vector3).x * 0.5 + 0.8, false])
			"zebra":
				keep_off.append([e[1], 6.0, true])
			"hydrant":
				keep_off.append([e[1], 2.5, false])
			"bus_stop":
				keep_off.append([e[1], 7.0, false])
	# every kerb of both main streets, from one junction's mouth to the next
	for pc: Array in pieces:
		if not pc[2]:
			continue
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		var length := a.distance_to(b)
		for s: float in [-1.0, 1.0]:
			var n := _perp(d) * s  # (s = 1: the right-hand side going along d)
			var t := _mouth(a, d, n) + kr.randf_range(0.0, 1.0)
			var t1 := length - _mouth(b, -d, n)
			var runs: Array[Vector2] = []
			while t + BAY_L <= t1:
				# as many bays as fit before the next no-parking spot, four at
				# most before the lining leaves a gap (half the time room for a
				# build-out and its tree)
				var count := 0
				while count < 4 and t + (count + 1) * BAY_L <= t1 and _kerb_free(a, d, n, t, t + (count + 1) * BAY_L, keep_off):
					count += 1
				if count == 0:
					t += 0.5
					continue
				_bay_run(a, d, n, s, t, count, kr)
				runs.append(Vector2(t, t + count * BAY_L))
				t += count * BAY_L + (BUILD_L + 0.2 if kr.randf() < 0.5 else kr.randf_range(0.6, 1.5))
			_buildouts(a, d, n, length, runs, keep_off, kr)


## The kerb build-outs at the ends of a kerb's runs of bays (`runs`, [from,
## to] along the street from `a`): the pavement brought out across the
## parking lane to the lane's line, kerbed on three sides, a street tree in
## an iron grate in each, as a high street's parking is framed. Where there's
## room: clear of the next run, a junction's corner, a zebra, a driveway, a
## hydrant and the bus stop. Most of them have their tree.
func _buildouts(a: Vector3, d: Vector3, n: Vector3, span: float, runs: Array[Vector2], keep_off: Array, kr: RandomNumberGenerator) -> void:
	# (from the end of a junction's corner, or a metre short of a bend's or
	# the town's end)
	var lo := WALK + _arm(a, n) + 0.1 if _has_dir(a, n) else 1.0
	var b := a + d * span
	var hi := span - (WALK + _arm(b, n) + 0.1 if _has_dir(b, n) else 1.0)
	var yaw_d := yaw_along(d)
	var out := signf(Basis(Vector3.UP, yaw_d).z.dot(-n))
	var depth := PARK_LANE - 0.25
	var done: Array[Vector2] = []
	for i in runs.size():
		# before the run and after it; a build-out runs on to the corner, or
		# the run before, rather than leave a sliver of the lane between
		var spans: Array[Vector2] = [Vector2(runs[i].x - 0.1 - BUILD_L, runs[i].x - 0.1), Vector2(runs[i].y + 0.1, runs[i].y + 0.1 + BUILD_L)]
		var before := runs[i - 1].y + 0.1 if i > 0 else lo
		if spans[0].x - before < 2.5:
			spans[0].x = before
		var after := runs[i + 1].x - 0.1 if i < runs.size() - 1 else hi
		if after - spans[1].y < 2.5:
			spans[1].y = after
		for sp: Vector2 in spans:
			if sp.x < lo - 0.01 or sp.y > hi + 0.01 or sp.y - sp.x < BUILD_L - 0.01 or sp.y - sp.x > BUILD_L + 2.6:
				continue
			if done.any(func(q: Vector2) -> bool: return sp.x < q.y - 0.05 and sp.y > q.x + 0.05):
				continue
			if not _kerb_free(a, d, n, sp.x, sp.y, keep_off) or kr.randf() < 0.2:
				continue
			done.append(sp)
			var length := sp.y - sp.x
			var c := a + d * (sp.x + sp.y) * 0.5 + n * (CURB + PARK_LANE - depth * 0.5)
			_d("buildout", c, yaw_d, Vector3(length, depth, out))
			world.stat("kerb_buildout")
			if kr.randf() < 0.85 and mg._is_free(c, Vector2(0.3, 0.3), 0.0, 0.1, false):
				mg._spawn("tree", c, kr.randf() * TAU, -1, {"variant": 4})
				world.stat("street_tree")


## One run of `count` bays on side `n` of the main street from `a` along `d`,
## starting `at` along it: the bays, a car in three in five, the run's P sign on
## the pavement where the traffic on this side comes to it, and on a run of
## three or more its ticket machine by the middle bay.
func _bay_run(a: Vector3, d: Vector3, n: Vector3, s: float, at: float, count: int, kr: RandomNumberGenerator) -> void:
	var yaw_d := yaw_along(d)
	# (which way across the bay, in its own frame, the traffic lane lies: its
	# marks run from the lane's line toward the kerb)
	var out := signf(Basis(Vector3.UP, yaw_d).z.dot(-n))
	var burnt_before := false
	for i in count:
		var bp := a + d * (at + (i + 0.5) * BAY_L) + n * PARK_OUT
		_d("bays", bp, yaw_d, Vector3(BAY_L, out, 1.0 if i == count - 1 else 0.0))
		world.stat("parking_bay")
		if kr.randf() >= 0.6:
			burnt_before = false
			continue
		var p := bp + d * kr.randf_range(-0.15, 0.15)
		var facing := d * s if kr.randf() < 0.85 else -d * s
		var yaw := Defs.yaw_of(facing) + kr.randf_range(-0.02, 0.02)
		# (mostly the family hatchbacks and estates a town drives, few of the
		# sporty ones: a street of those read as a rally)
		var v: int = [0, 0, 0, 1, 1, 2, 3, 4][kr.randi() % 8]
		# (now and then one burnt out, never two side by side)
		var burnt := kr.randf() < 0.07 and not burnt_before
		burnt_before = burnt
		var extra := {"variant": v + 6, "burnt": true} if burnt else {"variant": v}
		if mg._is_free(p, Vector2(1.0, 2.3), yaw, 0.15, false):
			mg._spawn("car", p, yaw, -1, extra)
			world.stat("kerb_car")
	# the sign at the end the traffic on this side reaches first, just behind
	# the kerb, its face to the oncoming cars
	var kerb := CURB + PARK_LANE + 0.18
	var start := at if s > 0.0 else at + count * BAY_L
	var sign_at := _kerb_spot(a + d * start + n * (kerb + 0.3), d, 0.9)
	if sign_at.is_finite():
		_d("sign_park", sign_at, Defs.yaw_of(-d * s))
	if count >= 3:
		var mid := _kerb_spot(a + d * (at + count * BAY_L * 0.5) + n * (kerb + 0.45), d, 1.2)
		if mid.is_finite():
			_d("pay_station", mid, Defs.yaw_of(-n))
			_reserve(mid, Vector2(0.3, 0.25), yaw_d)


## A spot on the pavement for a sign or a machine near `p`, slid along the kerb
## (`d`) up to a couple of metres clear of the furniture already there (lamps,
## poles, hydrants, bins, signs: anything standing, `r` apart); INF if none.
func _kerb_spot(p: Vector3, d: Vector3, r: float) -> Vector3:
	for slide: float in [0.0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4]:
		var q := p + d * slide
		var clear := true
		for e: Array in decor:
			var at: Vector3 = e[1]
			if absf(at.x - q.x) > r + 0.6 or absf(at.z - q.z) > r + 0.6:
				continue
			if String(e[0]) in FLAT_DECOR:
				continue
			if Defs.flat(at - q).length() < r:
				clear = false
				break
		if clear:
			return q
	return Vector3.INF


## How far from a street's end node to keep parking bays clear on side `n`
## of the street running off it along `d`: the mouth of a junction or a bend
## (and as far again as the street crossing it is wider than a side street),
## a little short of where the street runs out of town, nothing where it
## carries straight on.
func _mouth(node: Vector3, d: Vector3, n: Vector3) -> float:
	var dirs: Dictionary = node_dirs.get(_key(node), {})
	if dirs.size() >= 3 or (dirs.size() == 2 and not dirs.has(_dkey(-d))):
		return WALK + _arm(node, n) + (4.0 if _has_dir(node, n) or dirs.size() >= 3 else 2.0)
	if dirs.size() <= 1:
		return 5.0
	return 0.5


## Whether bays may be painted on side `n` between `from` and `to` along the
## main street from `a` (along `d`): clear of every no-parking spot on this
## side (or either side, for a zebra).
func _kerb_free(a: Vector3, d: Vector3, n: Vector3, from: float, to: float, keep_off: Array) -> bool:
	var kerb_reach := WALK + PARK_LANE + 2.0
	for k: Array in keep_off:
		var r: Vector3 = (k[0] as Vector3) - a
		var across := Defs.flat(r).dot(n)
		if (across < -1.0 and not k[2]) or absf(across) > kerb_reach:
			continue
		var along := Defs.flat(r).dot(d)
		if along > from - float(k[1]) and along < to + float(k[1]):
			return false
	return true


## How the town's junctions and crossings are marked, as its highways
## department marks them: a stop line across a side street's lane where it
## meets a street it gives way to (by its STOP sign), one across each main
## street's lane before the zebra at the lights, and at both ends of each zebra
## the kerb dropped flush with the road, for prams and wheelchairs, with a pad
## of blistered tactile paving behind it that a blind man's cane and feet find
## the crossing by. Every map (a mission's town has its crossings too), after
## the rest of the decor, so every older piece keeps its look (the kerbs it
## drops keep their places in the list).
func crossings() -> void:
	for pc: Variant in pieces:
		if pc[2]:
			continue
		var a: Vector3 = pc[0]
		var b: Vector3 = pc[1]
		var d := (b - a).normalized()
		for e: Variant in [[b, d], [a, -d]]:
			var node: Vector3 = e[0]
			var dir: Vector3 = e[1]
			if (node_dirs.get(_key(node), {}) as Dictionary).size() >= 3:
				# (a metre short of the kerb line of the street it meets, across
				# the lane from the crown of the road to the kerb)
				var right := dir.cross(Vector3.UP)
				_d("stop_line", node - dir * (CURB + _arm(node, right) + 1.0) + right * ROAD_HW * 0.5, yaw_along(right), ROAD_HW - 0.3)
	for d4: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var zebra := center + d4 * (7.0 + PARK_LANE)
		# the traffic coming in to the lights stops a metre and a half short of
		# the zebra's stripes (2.6 m across), its line over the traffic lane only
		var right := (-d4).cross(Vector3.UP)
		_d("stop_line", zebra + d4 * 2.8 + right * CURB * 0.5, yaw_along(right), CURB - 0.3)
		for s: float in [-1.0, 1.0]:
			var n := _perp(d4) * s
			_curb_crossing(zebra + n * (FRONT + PARK_LANE), n, d4, 3.0)
			_d("tactile", zebra + n * (CURB + PARK_LANE + 0.18 + 0.4), yaw_along(d4), Vector3(2.8, 0.0, 0.8))


## Keep the scattered scenery out of town and off the roads; hand the street
## furniture to the world.
## The military's own fences: a security fence across the back of each HQ (the
## Rebels' an improvised one),
## along the map's edge where the stores and vehicle park are, and a screen of
## mesh panels hung with scrim round the back of the town's supply dump. Put
## after the rest of the decor, so every older piece keeps its look.
func military_fences(depots: Array, dumps: Array) -> void:
	for dp: Variant in depots:
		var st: Structure = dp
		var b := Basis(Vector3.UP, st.yaw)
		var c := st.position
		# the Coalition's is put up by engineers to a standard; the Rebels' from
		# stakes, wire and whatever the town gave up
		var sec := BuildingFences.code(BuildingFences.SECURITY if st.team == Defs.ARMY else BuildingFences.IMPROVISED)
		var high := 2.4 if st.team == Defs.ARMY else 1.7
		# (only the back and its corners: the supply tracks, laid later and
		# relaid as FOBs go up, leave by the front and the sides)
		_fence_line(c + b * Vector3(-15.0, 0, 4.5), c + b * Vector3(-15.0, 0, 8.5), high, sec)
		_fence_line(c + b * Vector3(-15.0, 0, 8.5), c + b * Vector3(15.0, 0, 8.5), high, sec)
		_fence_line(c + b * Vector3(15.0, 0, 8.5), c + b * Vector3(15.0, 0, 4.5), high, sec)
	var panels := BuildingFences.code(BuildingFences.PANELS)
	for dp: Variant in dumps:
		var st: Structure = dp
		var b := Basis(Vector3.UP, st.yaw)
		var c := st.position
		_fence_line(c + b * Vector3(-3.3, 0, -0.5), c + b * Vector3(-3.3, 0, 2.5), 2.0, panels)
		_fence_line(c + b * Vector3(-3.3, 0, 2.5), c + b * Vector3(3.3, 0, 2.5), 2.0, panels)
		_fence_line(c + b * Vector3(3.3, 0, 2.5), c + b * Vector3(3.3, 0, -0.5), 2.0, panels)


## A fence from `a` to `b` in bays, left open wherever a road or track runs
## through (a fence is put up beside a road, not across it).
func _fence_line(a: Vector3, b: Vector3, height: float, c: int) -> void:
	var length := Defs.flat(b - a).length()
	var count := ceili(length / 2.2)
	var bay := length / count
	var dir := Defs.flat(b - a).normalized()
	var keep: Array[bool] = []
	for i in count:
		keep.append(_road_width_at(a + dir * ((i + 0.5) * bay)) > 1.2)
	for i in count:
		if not keep[i]:
			continue
		var linked := BuildingFences.LINKED if i < count - 1 and keep[i + 1] else 0
		_d("fence", a + dir * ((i + 0.5) * bay), yaw_along(dir), Vector3(bay, height, c | linked))


## How far `p` is from the edge of the nearest road or track of any kind
## (negative on it).
func _road_width_at(p: Vector3) -> float:
	var best := 1e9
	var q := Vector3(p.x, 0, p.z)
	for k: Variant in world.roads.size():
		var half: float = [4.5, 3.5, 3.0, 2.5][mini(k, 3)]
		for poly: Variant in world.roads[k]:
			var pts: PackedVector3Array = poly
			for i in range(0, pts.size() - 1):
				best = minf(best, Defs.dist_point_segment(q, pts[i], pts[i + 1]) - half)
	return best


## (`clear_roads` false: a mission's own ground, whose roads keep their gun
## nests and wire beside them)
func finish(build_view := true, clear_roads := true) -> void:
	mg._keep_clear([rect.get_center(), reach + 4.0])
	for hm: Variant in hamlets:
		mg._keep_clear([Vector2(hm.c.x, hm.c.z), maxf(24.0, float(hm.get("len", 0.0)) * 0.5 + 6.0)])
	for poly: Variant in world.roads[2] if clear_roads else []:
		var arr: PackedVector3Array = poly
		for k in range(0, arr.size(), 2):
			mg._keep_clear([Vector2(arr[k].x, arr[k].z), 3.6])
	_street_furniture()
	decor.append_array(_yard_decor)
	decor.append_array(_shop_decor)
	decor.append_array(_street_decor)
	decor.append_array(_church_decor)
	decor.append_array(_lane_decor)
	_yard_decor = []
	_shop_decor = []
	_street_decor = []
	_church_decor = []
	_lane_decor = []
	decor = fences_off_roads(decor, _road_dist.bind(8.0))
	if build_view:
		world.set_decor(decor, rect)


## Sparse roadside markers and loose stone, without consuming the battle's RNG.
func _road_verges() -> void:
	var scatter := RandomNumberGenerator.new()
	scatter.seed = int(world.settings.get("seed", 1)) + 48017
	for poly: PackedVector3Array in world.roads[2]:
		var next := 12.0
		var along := 0.0
		var station := 0
		for i in range(1, poly.size()):
			var start := poly[i - 1]
			var length := Defs.flat(poly[i] - start).length()
			if length < 0.01:
				continue
			var direction := Defs.flat(poly[i] - start) / length
			while next < along + length:
				var centerline := start + direction * (next - along)
				for side: float in [-1.0, 1.0]:
					var p: Vector3 = centerline + _perp(direction) * side * scatter.randf_range(3.7, 4.1)
					if rect.grow(8.0).has_point(Vector2(p.x, p.z)) or _road_dist(p, 3.4) < 3.4:
						continue
					var yaw := yaw_along(direction)
					if not mg._is_free(p, Vector2(2.6, 0.65), yaw, 0.5, false):
						continue
					_d("road_gravel", p, yaw)
					if station % 4 == 0:
						_d("road_marker", p, yaw)
				station += 1
				next += scatter.randf_range(8.0, 12.0)
			along += length
