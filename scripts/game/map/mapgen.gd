class_name MapGen
extends RefCounted
## Builds the battlefield on the server: HQs and starting FOBs at the north
## and south edges; between them a town, villages and farms on the country
## roads (TownGen), hedged fields, old trenches and woods - as much of each as
## the map's size has room for (MapDims).

var world: World
var rng: RandomNumberGenerator
var placed: Array = []  # [Vector2 center, Vector2 half, yaw] (add with _place)
var doors_shut := -1  # houses' doors: -1 some shut (most), 1 all shut, 0 all open
var clear: Array = []  # [Vector2 center, radius] (add with _keep_clear)
## The same, filed by the 16 m square their middles are in, so a look for room
## (_is_free) goes through only what's near it; the few big ones (a town, a
## yard) are looked through every time.
const GRID := 16.0
const BIG := 12.0  # (half diagonal, radius) bigger than this is filed as big
var _placed_at := {}  # Vector2i -> [placed entries]
var _placed_big: Array = []
var _clear_at := {}
var _clear_big: Array = []


func _place(e: Array) -> void:
	placed.append(e)
	if (e[1] as Vector2).length() > BIG:
		_placed_big.append(e)
		return
	var key := Vector2i(floori(e[0].x / GRID), floori(e[0].y / GRID))
	var a: Variant = _placed_at.get(key)
	if a == null:
		a = []
		_placed_at[key] = a
	a.append(e)


## Takes back the last thing placed.
func _unplace_last() -> void:
	var e: Array = placed.pop_back()
	if (e[1] as Vector2).length() > BIG:
		_placed_big.pop_back()
	else:
		(_placed_at[Vector2i(floori(e[0].x / GRID), floori(e[0].y / GRID))] as Array).pop_back()


func _keep_clear(e: Array) -> void:
	clear.append(e)
	if float(e[1]) > BIG:
		_clear_big.append(e)
		return
	var key := Vector2i(floori(e[0].x / GRID), floori(e[0].y / GRID))
	var a: Variant = _clear_at.get(key)
	if a == null:
		a = []
		_clear_at[key] = a
	a.append(e)


func _init(w: World) -> void:
	world = w
	rng = w.rng
	biome = Biomes.of(w.settings)


var biome := Biomes.VALLEY  # the country the battle's fought over (Biomes)


func generate() -> void:
	# a premade battlefield is laid out as its file says (PremadeGround)
	var premade := PremadeMap.find(String(world.settings.get("map", "")))
	if not premade.is_empty():
		await PremadeGround.lay(self, premade)
		return
	var r := world.rules
	var half := MapDims.HALF
	var k := half / 128.0  # how much bigger than the original 256 m field each way
	var area := k * k
	# nothing asks the way until the ground's laid out: the routes hear of
	# each cell it changes once, when it's done (see TerrainMap.hold_nav)
	world.terrain.hold_nav()
	var d0 := _spawn("depot", Vector3(0, 0, half - 12.0), 0.0, 0)
	var d1 := _spawn("depot", Vector3(0, 0, -(half - 12.0)), PI, 1)
	r.depots = [d0, d1]
	var fx0 := roundf(rng.randf_range(-40.0, 40.0) * k)
	var fx1 := roundf(rng.randf_range(-40.0, 40.0) * k)
	var f0 := _spawn("fob", Vector3(fx0, 0, half - 42.0), 0.0, 0, {"sname": r.next_fob_name(0), "supply": float(Defs.START_SUPPLY)})
	var f1 := _spawn("fob", Vector3(fx1, 0, -(half - 42.0)), PI, 1, {"sname": r.next_fob_name(1), "supply": float(Defs.START_SUPPLY)})
	r.register_start_fob(f0)
	r.register_start_fob(f1)
	_fobs = [f0, f1]
	for st: Variant in [d0, d1, f0, f1]:
		st.seen_mask = 3  # start locations are common knowledge
	for p: Variant in [d0.position, d1.position]:
		_keep_clear([Vector2(p.x, p.z), 26.0])
	for f: Variant in [f0, f1]:
		_keep_clear([Vector2(f.position.x, f.position.z), 30.0])
	# keep the lane between HQ and starting FOB open
	for t in 2:
		var a: Vector3 = [d0, d1][t].position
		var b: Vector3 = [f0, f1][t].position
		for i in 5:
			var p := a.lerp(b, i / 4.0)
			_keep_clear([Vector2(p.x, p.z), 10.0])

	await world._breathe("Surveying the rivers", 0.18)
	if world.abandoned:
		return
	_lay_water()
	await world._breathe("Laying out the town", 0.26)
	if world.abandoned:
		return
	# the town, its roads and everything that hangs off them (see TownGen)
	var tg := TownGen.new(self)
	tg.plan_town(TrenchNet.snap_pos(Vector3(rng.randf_range(-26, 26), 0, rng.randf_range(-8, 8))))
	world.roads[2] = tg.build_roads(d0.position, d1.position)
	_lanes(tg)
	if biome == Biomes.MARSH:
		_fen(tg)
	elif biome == Biomes.FOREST:
		_forest_lakes(tg)
	await world._breathe("Laying out the town", 0.32)
	if world.abandoned:
		return
	_roads_meet_water(tg)
	await world._breathe("Weathering the mountain ridges", 0.34)
	if world.abandoned:
		return
	var sites := [[tg.center, minf(85.0 * k, 130.0)], [d0.position, 60.0], [d1.position, 60.0], [f0.position, 55.0], [f1.position, 55.0]]
	for hamlet: Dictionary in tg.hamlets:
		sites.append([hamlet.c, 42.0])
	# Campaign routes retain the geology and woodland density they were authored against.
	world.terrain.landform.generate(int(world.settings.get("seed", 1)), world.roads, world.water, sites, String(world.settings.get("mission", "")) == "", biome)
	world.terrain.install_landform(world.terrain.landform.heights)
	# The beds use absolute heights. Carve them into the finished ground, as a joining peer does.
	world.water.carve()
	world.nav.build_boat_grid(world.water)
	world._rebuild_roads()
	await world._breathe("Laying out the town", 0.38)
	if world.abandoned:
		return
	tg.streetscape()
	tg.lots()
	tg.hamlet_houses()
	# the parish church and its yard where a road comes into the town, before
	# the farms take the land round it (a mission's town is as it was written)
	if String(world.settings.get("mission", "")) == "":
		tg.church()
	await world._breathe("Farms and fields", 0.44)
	if world.abandoned:
		return
	tg.farms(int(rng.randi_range(2, 3) * area * 0.6))
	tg.country_power()
	tg.fields(Biomes.scaled(Biomes.FIELDS, biome, int(rng.randi_range(7, 10) * area * 0.6)))
	tg.roadside(int(rng.randi_range(3, 5) * k), int(rng.randi_range(2, 3) * k))
	if String(world.settings.get("mission", "")) == "":
		_towns(tg)  # (a mission's ground is fought for on the mission's terms)
		_radar_site(tg.center, [d0.position, d1.position, f0.position, f1.position])
	tg.finish(false)
	# the ground worth fighting for, for the AI commanders
	world.key_points.append({"pos": tg.center, "kind": "town"})
	for hm: Variant in tg.hamlets:
		world.key_points.append({"pos": hm.c, "kind": "village"})
	await world._breathe("Hedges, woods and old trenches", 0.48)
	if world.abandoned:
		return
	for i in Biomes.scaled(Biomes.HEDGES, biome, int(rng.randi_range(3, 4) * area * 0.6)):
		_hedgerow()
	for i in int(rng.randi_range(1, 2) * k):
		_try("wreck", Vector3(rng.randf_range(-(half - 28.0), half - 28.0), 0, rng.randf_range(-(half - 68.0), half - 68.0)), rng.randf() * TAU, -1)
	for i in int(rng.randi_range(2, 3) * k):
		_crate_cluster(Vector3(rng.randf_range(-(half - 23.0), half - 23.0), 0, rng.randf_range(-(half - 58.0), half - 58.0)))
	# old fighting positions across the middle, where the line has run before
	for i in int(rng.randi_range(3, 5) * k):
		_old_position(Vector3(rng.randf_range(-(half - 38.0), half - 38.0), 0, rng.randf_range(-35.0, 35.0) * k))
	for i in Biomes.scaled(Biomes.WOODS, biome, int(rng.randi_range(7, 10) * area * 0.85)):
		_woods(Vector3(rng.randf_range(-(half - 13.0), half - 13.0), 0, rng.randf_range(-(half - 28.0), half - 28.0)), rng.randi_range(6, 14) if String(world.settings.get("mission", "")) != "" else rng.randi_range(12, 26))
	if biome == Biomes.FOREST:
		_forest_blocks(tg, area)
	elif biome == Biomes.DESERT:
		_oasis_trees()
	for i in int(40 * area * (0.2 if biome == Biomes.FOREST else 0.75)):
		var p := Vector3(rng.randf_range(-(half - 8.0), half - 8.0), 0, rng.randf_range(-(half - 10.0), half - 10.0))
		# Open valley ground stays meadow; isolated trees belong to sheltered mountain pockets.
		if String(world.settings.get("mission", "")) == "" and biome != Biomes.FOREST and (world.terrain.landform.height(p) < 6.0 or _habitat(p) < 0.6):
			continue
		if biome == Biomes.DESERT:
			continue  # (nothing grows tall out on the sand)
		_try("tree", p, 0.0, -1, _tree_kind())
	if String(world.settings.get("mission", "")) == "":
		if biome == Biomes.VALLEY or biome == Biomes.FOREST:
			_foothill_woods(area)
		_alpine_scatter(tg.decor, area)
		var dumps := world.rules.town_list.filter(func(t: Structure) -> bool: return t.variant == 1)
		tg.military_fences(r.depots, dumps)
		tg.kerbside()
	tg._road_verges()
	# (the farmyards' kit last of all: everything before it lies as it did;
	# the playgrounds' spring riders after it)
	tg.farmyards()
	tg.playground_riders()
	_spawn_late()
	# (the junctions' and crossings' markings last: TownGen.crossings)
	tg.crossings()
	# (and after them the square's posts between its first bollards)
	tg.square_posts()
	world.set_decor(tg.decor, tg.rect)

	world.terrain.release_nav()
	await world._breathe("Mustering the forces", 0.53)
	if world.abandoned:
		return
	# starting forces (a mission brings its own: see MissionDirector)
	if String(world.settings.get("mission", "")) != "":
		r.rebuild_network(0)
		r.rebuild_network(1)
		return
	# (a world laid out ahead of its battle doesn't know its players yet: it
	# musters them once it does, see World.ahead)
	if not world.ahead:
		muster()
	r.rebuild_network(0)
	r.rebuild_network(1)


var _fobs: Array = []  # each side's starting FOB


## Each side's starting forces, by its FOB: a pair of squads for every player
## on it, and for its AI commander.
func muster() -> void:
	var r := world.rules
	var owners := [[], []]
	var pl: Dictionary = world.settings.get("players", {})
	for id: Variant in pl:
		var t := int(pl[id].team)
		if t >= 0:
			owners[t].append(int(id))
	for t: Variant in world.settings.get("ai_teams", []):
		owners[int(t)].append(-1 - int(t))
	# a side a program commands (BotApi) musters what an AI commander would
	for t: Variant in world.settings.get("bot_sides", []):
		if not -1 - int(t) in owners[int(t)]:
			owners[int(t)].append(-1 - int(t))
	for t in 2:
		var f: Structure = _fobs[t]
		var fwd := Vector3.FORWARD if t == 0 else Vector3.BACK
		var i := 0
		for o: Variant in owners[t]:
			var side: Vector3 = Vector3.RIGHT * (i * 14.0 - (owners[t].size() - 1) * 7.0)
			# (World.START_SQUADS: the view makes their men's poses ahead)
			r.spawn_squad(World.START_SQUADS[0 if t == 0 else 2], t, o, f.position + fwd * 11.0 + side, f.position + fwd * 18.0 + side)
			r.spawn_squad(World.START_SQUADS[1 if t == 0 else 3], t, o, f.position - fwd * 10.0 + side + Vector3(4, 0, 0))
			i += 1


# --- country lanes and villages ----------------------------------------------------------

## On a big map, lanes branch off the main road to a village in each quarter
## (mirrored between the sides, so neither gets more cover to fight from);
## on the west side the lane runs on over the river to a farming village on
## the far bank (the bridge comes with it - see _roads_meet_water).
func _lanes(tg: Variant) -> void:
	var half := MapDims.HALF
	if half < 300.0:
		return
	var w: WaterMap = world.water
	var main: PackedVector3Array = tg.main_road
	var river_x := -half * 0.48
	if not w.rivers.is_empty():
		var pts: PackedVector3Array = w.rivers[0].pts
		river_x = pts[pts.size() / 2].x
	var east_x := (w.coast_x(0.0) - 70.0) if not w.coast.is_empty() else half - 90.0
	var zs := rng.randf_range(half * 0.36, half * 0.58)
	for side: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			var z: float = sz * (zs + rng.randf_range(-25.0, 25.0))
			# where the lane leaves the main road
			var j := main[0]
			for p in main:
				if absf(p.z - z) < absf(j.z - z):
					j = p
			var vx: float = lerpf(j.x, east_x if side > 0.0 else river_x, rng.randf_range(0.5, 0.62))
			var v := TrenchNet.snap_pos(Vector3(vx, 0, z + rng.randf_range(-20.0, 20.0)))
			# not in a pond
			for pd: Variant in w.ponds:
				if Defs.flat(v - pd.c).length() < float(pd.r) + 45.0:
					v.z += signf(v.z - pd.c.z) * (float(pd.r) + 50.0 - absf(v.z - pd.c.z))
			var d := Vector3(side, 0, 0)
			var pts := [j + d * 4.0]
			_wobble(pts, pts[0], v - d * 30.0)
			for o: float in [-30.0, -20.0, -7.0, 7.0, 20.0, 30.0]:
				pts.append(v + d * o)
			if side < 0.0 and not w.rivers.is_empty():
				# on across the river to a farming village on the far bank
				var v2 := TrenchNet.snap_pos(Vector3(lerpf(river_x, -half, 0.5), 0, v.z + rng.randf_range(-30.0, 30.0)))
				_wobble(pts, pts.back(), v2 - d * 30.0)
				for o: float in [-30.0, -20.0, -7.0, 7.0, 20.0, 34.0]:
					pts.append(v2 + d * o)
				tg.hamlets.append({"c": v2, "d": d})
			world.roads[2].append(_smooth(pts))
			tg.hamlets.append({"c": v, "d": d})


# --- towns -----------------------------------------------------------------------------

## The town and every village are worth holding: each gets a supply dump by
## its main street, flying the colours of whoever holds it - nobody, to begin
## with - and a name. (Their own random numbers: the rest of the map comes out
## the same with them or without.)
func _towns(tg: Variant) -> void:
	var nr := RandomNumberGenerator.new()
	nr.seed = int(world.settings.get("seed", 1)) * 7919 + 101
	var names := []
	for k in 2:
		var l: Array = (Defs.TOWN_NAMES[k] as Array).duplicate()
		for i in range(l.size() - 1, 0, -1):
			var j := nr.randi() % (i + 1)
			var t: Variant = l[i]
			l[i] = l[j]
			l[j] = t
		names.append(l)
	# the town's on its square where the flagpole stood, facing the main street;
	# its ground is the crossroads and the blocks round it
	if tg.square != Vector3.INF:
		var q: Vector3 = tg.square_q
		tg.decor.erase(tg.square_flag)
		_town_dump(tg.square + Vector3(-q.x * 7.4, 0, q.z * 2.6), Defs.yaw_of(Vector3(-q.x, 0, 0)), 1, String(names[1][0]), tg.center + q * 6.0)
	var vi := 0
	for hm: Variant in tg.hamlets:
		var spot := _dump_spot(tg, hm.c, hm.d)
		_town_dump(spot[0], float(spot[1]), 0, String(names[0][vi % names[0].size()]), hm.c)
		vi += 1


func _town_dump(p: Vector3, yaw: float, k: int, nm: String, zc: Vector3) -> Structure:
	var st := _spawn("town", p, yaw, -1, {"variant": k, "sname": nm, "zc": zc, "zr": float(Defs.TOWN_RADIUS[k])})
	st.seen_mask = 3  # everyone knows where the towns are, and who holds them
	world.rules.town_list.append(st)
	if OS.has_environment("FL_DEBUG_TOWNS"):
		print("TOWN %s %s dump=%s zone=%s r=%d" % [nm, Defs.TOWN_KINDS[k], str(p.round()), str(zc.round()), int(Defs.TOWN_RADIUS[k])])
	return st


## Where a village's dump goes: on the verge of its street, as near the
## middle as there's room, clear of the lamps and the bench, its front to the
## road (where the lorry pulls up). [pos, yaw]
func _dump_spot(tg: Variant, c: Vector3, d: Vector3) -> Array:
	var n := Vector3(-d.z, 0, d.x)
	var half := Vector2(1.8, 1.2)
	for off: float in [4.7, 6.6, 8.4]:
		for t: float in [-7.0, 7.0, 0.0, -11.0, 11.0, -24.0, 24.0, -30.0, 30.0]:
			for s: float in [1.0, -1.0]:
				var p: Vector3 = c + d * t + n * (s * off)
				var yaw := Defs.yaw_of(-n * s)
				if not _is_free(p, half, yaw, 0.3, false) or tg._road_dist(p, off) < off - 0.6:
					continue
				var crowded := false
				for e: Variant in tg.decor:
					if String(e[0]) in ["lamp", "bench", "pole", "bus_stop", "hydrant", "mailbox", "bin", "sign_town", "sign_stop"] and Defs.flat((e[1] as Vector3) - p).length() < 2.8:
						crowded = true
						break
				if not crowded:
					return [p, yaw]
	return [c + n * 4.7, Defs.yaw_of(-n)]


# --- water ---------------------------------------------------------------------------

## The sea along the east edge (a beach; a harbour where the cross road meets
## it), a river down the west flank (a bridge where the road crosses, a ford
## in each half) and a pond in each half. Symmetric enough between the sides
## that neither starts behind a moat. (The small map stays dry.)
func _lay_water() -> void:
	var w: WaterMap = world.water
	var half := MapDims.HALF
	if half < 300.0 or world.settings.get("dry", false):
		return
	w.coast = {"x": half - rng.randf_range(150.0, 172.0), "s": rng.randf() * 100.0}
	if biome == Biomes.DESERT:
		_oases()
		return
	var x0 := -half * rng.randf_range(0.44, 0.52)
	var ph := rng.randf() * TAU
	var amp := rng.randf_range(24.0, 36.0)
	var pts := PackedVector3Array()
	var z := -half - 24.0
	while z <= half + 24.0:
		pts.append(Vector3(x0 + amp * sin(z * 0.0125 + ph) + 11.0 * sin(z * 0.033 + ph * 2.0), 0, z))
		z += 10.0
	w.rivers = [{"pts": pts, "w": rng.randf_range(18.0, 24.0)}]
	for s: float in [-1.0, 1.0]:
		var fz: float = s * half * rng.randf_range(0.32, 0.55)
		var best := pts[0]
		for p in pts:
			if absf(p.z - fz) < absf(best.z - fz):
				best = p
		w.fords.append(best)
	for s: float in [-1.0, 1.0]:
		var side := 1.0 if rng.randf() < 0.5 else -1.0
		var px := rng.randf_range(90.0, 190.0) * side
		if side < 0.0:
			px = maxf(px, x0 + 80.0)
		w.ponds.append({"c": Vector3(px, 0, s * rng.randf_range(half * 0.32, half * 0.55)), "r": rng.randf_range(15.0, 24.0), "s": rng.randf() * 50.0})
	w.paint_kinds()


## A desert has no river: the sea on one side, and an oasis or two, a pool
## under the palms where a spring comes up. (Only the desert draws these.)
func _oases() -> void:
	var w: WaterMap = world.water
	var half := MapDims.HALF
	for s: float in [-1.0, 1.0]:
		if rng.randf() < 0.25:
			continue
		var px := rng.randf_range(-half * 0.6, half * 0.15)
		w.ponds.append({"c": Vector3(px, 0, s * rng.randf_range(half * 0.3, half * 0.5)), "r": rng.randf_range(11.0, 18.0), "s": rng.randf() * 50.0})
	w.paint_kinds()


## Trees round each oasis's water, thick on the bank and thinning out onto
## the sand: the one place in the desert there's shade.
func _oasis_trees() -> void:
	for pd: Dictionary in world.water.ponds:
		var c: Vector3 = pd.c
		var r := float(pd.r)
		for i in rng.randi_range(16, 24):
			var a := rng.randf() * TAU
			var d := r + 3.0 + pow(rng.randf(), 1.8) * 22.0
			_try("tree", c + Vector3(cos(a), 0.0, sin(a)) * d, 0.0, -1, {"variant": 1 if rng.randf() < 0.45 else 0})


## A fen: meres of open water ringed with reed bed, and bogs between them,
## long tongues of sodden peat lying the way the land drains. The town, the
## villages, the bases and the roads keep to the firm ground (a road crosses a
## bog on its causeway: the peat stops at its edge), so armour has a few ways
## across and the infantry all the rest. (Only a fen draws these.)
func _fen(tg: TownGen) -> void:
	var w: WaterMap = world.water
	var half := MapDims.HALF
	if half < 300.0:
		return
	var area := (half / 512.0) * (half / 512.0)
	var meres := 0
	for attempt in roundi(120 * area):
		if meres >= roundi(16 * area):
			break
		var r := rng.randf_range(14.0, 38.0)
		var c := Vector3(rng.randf_range(-half + 70.0, half - 70.0), 0, rng.randf_range(-half + 110.0, half - 110.0))
		if not _wet_ok(tg, c, r + 20.0, r + 26.0):
			continue
		w.ponds.append({"c": c, "r": r, "s": rng.randf() * 50.0})
		# (every mere has its reed bed round it)
		w.bogs.append({"c": c, "r": r + rng.randf_range(10.0, 22.0), "s": rng.randf() * 50.0, "k": rng.randf_range(1.0, 1.6), "a": rng.randf() * TAU})
		meres += 1
	var lie := rng.randf() * PI  # (the way the fen drains: its bogs run mostly one way)
	var bogs := 0
	for attempt in roundi(300 * area):
		if bogs >= roundi(46 * area):
			break
		var r := rng.randf_range(30.0, 72.0)
		var k := rng.randf_range(1.2, 2.6)
		var c := Vector3(rng.randf_range(-half + 40.0, half - 40.0), 0, rng.randf_range(-half + 80.0, half - 80.0))
		# (a road may cross a bog: it runs over on its causeway, the bog's
		# painting keeps off it)
		if not _wet_ok(tg, c, 12.0, 0.0, r * k):
			continue
		w.bogs.append({"c": c, "r": r, "s": rng.randf() * 50.0, "k": k, "a": lie + rng.randf_range(-0.5, 0.5)})
		bogs += 1
	w.paint_kinds()


## A forest's lakes: two or three, still and dark among the trees. (Only a pine
## forest draws these.)
func _forest_lakes(tg: TownGen) -> void:
	var w: WaterMap = world.water
	var half := MapDims.HALF
	if half < 300.0:
		return
	var area := (half / 512.0) * (half / 512.0)
	var lakes := 0
	for attempt in roundi(40 * area):
		if lakes >= roundi(rng.randf_range(2.0, 3.5) * area):
			break
		var r := rng.randf_range(22.0, 42.0)
		var c := Vector3(rng.randf_range(-half + 80.0, half - 80.0), 0, rng.randf_range(-half + 120.0, half - 120.0))
		if not _wet_ok(tg, c, r + 20.0, r + 30.0):
			continue
		w.ponds.append({"c": c, "r": r, "s": rng.randf() * 50.0})
		lakes += 1
	w.paint_kinds()


## Whether water or bog can lie at `c`: `road` metres clear of every road,
## `water` clear of the rivers and the other ponds (0: it may run into them),
## and well away from the town, the villages, the bases and anything kept clear.
func _wet_ok(tg: TownGen, c: Vector3, road: float, water: float, extent := -1.0) -> bool:
	var w: WaterMap = world.water
	var flat_c := Vector2(c.x, c.z)
	var reach := road if extent < 0.0 else extent  # (how far it spreads from c)
	if Defs.flat(c - tg.center).length() < 150.0 + reach * 0.5:
		return false
	for hamlet: Dictionary in tg.hamlets:
		if Defs.flat(c - (hamlet.c as Vector3)).length() < 70.0 + reach * 0.5:
			return false
	for e: Array in clear:
		if flat_c.distance_to(e[0]) < float(e[1]) + reach + 20.0:
			return false
	for group: Array in world.roads:
		for path: PackedVector3Array in group:
			for p in path:
				if Defs.flat(p - c).length() < road:
					return false
	if water > 0.0:
		for pd: Dictionary in w.ponds:
			if Defs.flat(c - (pd.c as Vector3)).length() < float(pd.r) + water:
				return false
		for river: Dictionary in w.rivers:
			for p: Vector3 in river.pts:
				if Defs.flat(p - c).length() < float(river.w) * 0.5 + water:
					return false
	if not w.coast.is_empty() and c.x > w.coast_x(c.z) - water - 40.0:
		return false
	return true


## The roads stop at the sea (with a harbour quay out into it) and cross the
## river on bridges.
func _roads_meet_water(tg: Variant) -> void:
	var w: WaterMap = world.water
	if w.is_empty():
		return
	var roads: Array = world.roads[2]
	for ri in roads.size():
		var pl: PackedVector3Array = roads[ri]
		var keep := PackedVector3Array()
		var cut := false
		for p in pl:
			if p.x > w.coast_x(p.z) - 24.0:
				cut = true
				continue
			keep.append(p)
		if cut and keep.size() >= 2:
			roads[ri] = keep
			if pl == tg.cross_road:
				tg.cross_road = keep
			# the harbour: a concrete quay out into the sea at the road's end
			var end: Vector3 = keep[keep.size() - 1]
			var shore := w.coast_x(end.z)
			var a := Vector3(shore - 8.0, 0, end.z)
			var b := Vector3(shore + 26.0, 0, end.z)
			w.bridges.append([a, b, 4.5, "quay"])
			world.key_points.append({"pos": a, "kind": "harbour"})
	# bridges: where a road runs over water, a deck from bank to bank. Which
	# kind each crossing is draws on a stream of its own, so the choice moves
	# nothing else on the map: the main road's is a concrete or a steel truss
	# bridge; each lane's a different one of an old stone arch, a farm's
	# timber trestle, or what the army threw across - a Bailey or a pontoon
	var kinds := RandomNumberGenerator.new()
	kinds.seed = hash([rng.seed, "bridges"])
	var lane_kinds: Array[String] = ["arch", "timber", "bailey", "pontoon"]
	for i in range(lane_kinds.size() - 1, 0, -1):
		var j := kinds.randi_range(0, i)
		var t := lane_kinds[i]
		lane_kinds[i] = lane_kinds[j]
		lane_kinds[j] = t
	var main_kind := "truss" if kinds.randf() < 0.5 else "bridge"
	var lanes := 0
	for pl: Variant in roads:
		var pts: PackedVector3Array = pl
		var kind := main_kind if pts == tg.cross_road else lane_kinds[lanes % lane_kinds.size()]
		var run_a := Vector3.INF
		var last := Vector3.INF
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var steps := maxi(1, int(Defs.flat(b - a).length()))
			for k in steps:
				var p := a.lerp(b, float(k) / steps)
				if w.wet_at(p):
					if run_a == Vector3.INF:
						run_a = p
					last = p
				elif run_a != Vector3.INF and Defs.flat(p - last).length() > 3.0:
					var d := Defs.flat(last - run_a).normalized()
					w.bridges.append([run_a - d * 4.0, last + d * 4.0, BridgeModels.half_width(kind), kind])
					world.key_points.append({"pos": (run_a + last) * 0.5, "kind": "bridge"})
					if kind != main_kind:
						lanes += 1
						kind = lane_kinds[lanes % lane_kinds.size()]
					run_a = Vector3.INF
	_footbridges(kinds)
	w.paint_kinds()
	_spawn_bridges()
	if OS.has_environment("FL_DEBUG_WATER"):
		print("WATER coast x=%.0f river x0=%.0f fords=%s ponds=%s bridges=%s" % [float(w.coast.x), (w.rivers[0].pts as PackedVector3Array)[60].x,
			str(w.fords), str(w.ponds.map(func(p: Variant) -> Variant: return p.c)), str(w.bridges.map(func(b: Variant) -> Variant: return [(b[0] + b[1]) * 0.5, b[3]]))])


## The bridges --scenario=bridges lays across its river, south to north (the
## footbridges at z 75 and 105, where the squad crosses).
const BRIDGE_ROW := ["bridge", "arch", "truss", "timber", "bailey", "pontoon", "foot", "suspension"]


## Every bridge the water has, put up (as WaterMap.bridges has it: each end,
## half its width, its kind).
## (the bridge scenarios) The river down x = -40 with a gentle bend, 20 m
## wide and no ford, and (unless not `with_bridge`) one road bridge over it at
## z = 0: where the bridge's middle is (x).
func _bridge_river(with_bridge := true, ford_z := INF) -> float:
	var w: WaterMap = world.water
	var pts := PackedVector3Array()
	var rz := -MapDims.HALF - 24.0
	while rz <= MapDims.HALF + 24.0:
		pts.append(Vector3(_bridge_river_x(rz), 0, rz))
		rz += 10.0
	w.rivers = [{"pts": pts, "w": 20.0}]
	if is_finite(ford_z):
		w.fords = [Vector3(_bridge_river_x(ford_z), 0, ford_z)]
	var cx := _bridge_river_x(0.0)
	if with_bridge:
		w.bridges.append([Vector3(cx + 15.0, 0, 0), Vector3(cx - 15.0, 0, 0), BridgeModels.half_width("bridge"), "bridge"])
	w.paint_kinds()
	w.carve()
	world.nav.build_boat_grid(w)
	_spawn_bridges()
	return cx


static func _bridge_river_x(z: float) -> float:
	return -40.0 + 4.0 * sin(z * 0.02)


func _spawn_bridges() -> void:
	for br: Variant in world.water.bridges:
		var a: Vector3 = br[0]
		var b: Vector3 = br[1]
		var d := Defs.flat(b - a)
		_spawn("bridge", (a + b) * 0.5, Defs.yaw_of(d), -1, {"size": Vector3(float(br[2]) * 2.0, 0, d.length()), "variant": BridgeModels.variant_of(String(br[3]))})
		_place([Vector2((a.x + b.x) * 0.5, (a.z + b.z) * 0.5), Vector2(float(br[2]) + 1.0, d.length() * 0.5 + 1.0), Defs.yaw_of(d)])


## A footbridge over the river in each half of the map, well away from the
## road bridges and the fords: the way the farms and the anglers cross, a
## way over for men on foot that no vehicle can follow. Square across the
## stream, from a few metres up one bank to a few up the other.
func _footbridges(kinds: RandomNumberGenerator) -> void:
	var w: WaterMap = world.water
	if w.rivers.is_empty():
		return
	var pts: PackedVector3Array = w.rivers[0].pts
	var half := MapDims.HALF
	var taken: Array[Vector3] = []
	taken.assign(w.fords)
	for br: Variant in w.bridges:
		if String(br[3]) != "quay":
			taken.append(((br[0] as Vector3) + (br[1] as Vector3)) * 0.5)
	for side: float in [-1.0, 1.0]:
		for attempt in 24:
			var i := kinds.randi_range(2, pts.size() - 3)
			var c: Vector3 = pts[i]
			if signf(c.z) != side or absf(c.z) > half - 70.0 or absf(c.z) < 40.0:
				continue
			var clear_v := true
			for t: Vector3 in taken:
				if absf(t.z - c.z) < 75.0:
					clear_v = false
					break
			if not clear_v:
				continue
			var along := Defs.flat(pts[i + 1] - pts[i - 1]).normalized()
			var across := Vector3(along.z, 0, -along.x)
			var ends: Array[Vector3] = []
			for s: float in [-1.0, 1.0]:
				for m in range(1, 45):
					var q: Vector3 = c + across * (s * m)
					if not w.wet_at(q):
						ends.append(q + across * (s * 3.5))
						break
			if ends.size() < 2 or Defs.flat(ends[1] - ends[0]).length() > 46.0:
				continue
			var mid := (ends[0] + ends[1]) * 0.5
			var yaw := Defs.yaw_of(ends[1] - ends[0])
			if not _is_free(ends[0], Vector2(1.2, 1.2), yaw, 0.6, true, 99.0) or not _is_free(ends[1], Vector2(1.2, 1.2), yaw, 0.6, true, 99.0):
				continue
			var kind := "suspension" if kinds.randf() < 0.5 else "foot"
			w.bridges.append([ends[0], ends[1], BridgeModels.half_width(kind), kind])
			taken.append(mid)
			break


## The defensive works, in the order --scenario=works lays them out.
const WORKS := ["sandbags", "hesco", "barricade", "concrete_wall", "wire", "tank_trap", "mines", "ammo_cache", "mg_nest", "hmg_nest", "mortar_pit", "at_post", "bunker", "watchtower", "camo_net"]


## Small hand-built test setups used by automated checks (--scenario=NAME).
func scenario(sname: String) -> void:
	var r := world.rules
	var d0 := _spawn("depot", Vector3(0, 0, 116), 0.0, 0)
	var d1 := _spawn("depot", Vector3(0, 0, -116), PI, 1)
	r.depots = [d0, d1]
	var f0 := _spawn("fob", Vector3(60, 0, 95), 0.0, 0, {"sname": r.next_fob_name(0), "supply": 2000.0})
	var f1 := _spawn("fob", Vector3(60, 0, -95), PI, 1, {"sname": r.next_fob_name(1), "supply": 2000.0})
	r.register_start_fob(f0)
	r.register_start_fob(f1)
	var a := 1 if world.settings.get("scenario_player", false) else -1
	var b := -2
	match sname:
		"motion":
			# Repeatable combat close enough to inspect skins, rifle sockets and hits.
			_spawn("tall_wall", Vector3(-4, 0, -3), 0.0, -1, {"size": Vector3(3, 2.4, 0.45)})
			_spawn("low_wall", Vector3(3, 0, -7), 0.0, -1, {"size": Vector3(4, 0.8, 0.5)})
			_spawn("crates", Vector3(-7, 0, -6), 0.25, -1)
			_house(Vector3(11, 0, -15), 7.0, 6.0, 0.0, 1.0, false, 0.0)
			var friendly := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 5), Vector3(0, 0, -3))
			var enemy := r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -22), Vector3(0, 0, -10))
			var armour: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(8, 0, 5), "yaw": 0.0})
			armour.order_stop()
			var motion_camera: Node3D = null
			if "--motion-camera" in OS.get_cmdline_user_args():
				motion_camera = load("res://tests/mocap/combat_camera.gd").new()
				world.add_child(motion_camera)
				motion_camera.setup(friendly, armour)
			world.timer(10.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(armour) and is_instance_valid(enemy) and not enemy.members.is_empty():
					armour.take_damage(140.0, enemy.members[0])
					world.fx_event([Fx.EXPLODE, armour.position + Vector3(0,1,-2), 0.35]))
			world.timer(22.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(armour):
					armour.take_damage(2000.0, null))
			world.timer(2.0, true, true).timeout.connect(func() -> void:
				if not is_instance_valid(friendly): return
				for man in friendly.alive_members():
					if man.utype == "rifleman":
						if is_instance_valid(motion_camera): motion_camera.subject = man
						man.mag = 0
						man._start_reload()
						world.stat("motion_demo_reload")
						break)
			world.timer(8.0, true, true).timeout.connect(func() -> void:
				if not is_instance_valid(friendly): return
				for man in friendly.alive_members():
					if man.utype == "rifleman":
						if is_instance_valid(motion_camera): motion_camera.subject = man
						man.take_damage(18.0, null, Vector3.RIGHT, "bullet")
						world.stat("motion_demo_hit")
						break)
			world.timer(17.0, true, true).timeout.connect(func() -> void:
				if not is_instance_valid(friendly): return
				for man in friendly.alive_members():
					if man.utype == "rifleman":
						if is_instance_valid(motion_camera): motion_camera.subject = man
						world.fx_event([Fx.EXPLODE, man.position + Vector3(0,0,-1), 1.0])
						man.take_damage(300.0, null, Vector3.BACK, "explosion")
						world.stat("motion_demo_blast")
						break)
		"stress": StressBattle.populate(world)
		"air":
			_spawn("helipad", Vector3(0, 0, 60), 0.0, 0)
			var gs: Vehicle = world.spawn("vehicle", {"vkind": "gunship", "team": 0, "owner": a, "pos": Vector3(0, 20, 50), "yaw": 0.0})
			gs.order_move(Vector3(0, 0, -20))
			world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(12, 0, 20), "yaw": 0.0}).order_move(Vector3(12, 0, -10))
			world.spawn("vehicle", {"vkind": "aa_tech", "team": 1, "owner": b, "pos": Vector3(-20, 0, -60), "yaw": PI}).order_move(Vector3(-15, 0, -45))
			world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(20, 0, -55), "yaw": PI}).order_stop()
			for i in 2:
				r.spawn_squad("fighter_cell", 1, b, Vector3(-10 + i * 20, 0, -40))
		"airdef":
			# air defence, both ways. North: a Rebel S-750 Rhea back from the line
			# and two Igla teams forward of it, under a Coalition Blackfoot (which
			# has flares) and an AC-130. South-east: a Coalition Defender and an AA
			# team under a Kajman and a Xi'an. Out west, beyond either radar: an
			# AA team by itself and an Orca, which has no flares, flying over it.
			# FL_DEBUG_AA=1 prints each launch, decoy and hit.
			world.spawn("vehicle", {"vkind": "tempest_sam", "team": 1, "owner": b, "pos": Vector3(0, 0, -240), "yaw": PI}).order_stop()
			for x: float in [-25.0, 25.0]:
				r.spawn_squad("igla_team", 1, b, Vector3(x, 0, -40))
			var bf: Vehicle = world.spawn("vehicle", {"vkind": "blackfoot", "team": 0, "owner": a, "pos": Vector3(0, 20, 110), "yaw": 0.0})
			r.spawn_squad("aa_team", 0, a, Vector3(-350, 0, 60))
			var oc: Vehicle = world.spawn("vehicle", {"vkind": "orca", "team": 1, "owner": b, "pos": Vector3(-350, 20, -110), "yaw": PI})
			world.spawn("vehicle", {"vkind": "hemtt_sam", "team": 0, "owner": a, "pos": Vector3(300, 0, 230), "yaw": 0.0}).order_stop()
			r.spawn_squad("aa_team", 0, a, Vector3(280, 0, 120))
			var kj: Vehicle = world.spawn("vehicle", {"vkind": "kajman", "team": 1, "owner": b, "pos": Vector3(280, 20, -40), "yaw": PI})
			r.support_ready = [{"ac130": 0.0}, {"xian": 0.0}]
			if not world.settings.get("static", false):
				bf.order_move(Vector3(0, 0, -20))
				oc.order_move(Vector3(-350, 0, 150))
				kj.order_move(Vector3(280, 0, 100))
				r.call_support(-1, 0, "ac130", Vector3(0, 0, -150))
				r.call_support(-2, 1, "xian", Vector3(290, 0, 170))
		"support":
			for i in 3:
				r.spawn_squad("fighter_cell", 1, b, Vector3(-12 + i * 12, 0, -30))
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 40))
			r.support_ready = [{"airstrike": 0.0, "a10": 0.0, "wipeout": 0.0, "ac130": 0.0, "blackfish": 0.0, "artillery": 0.0}, {"barrage": 0.0, "mortars": 0.0}]
			r.call_support(-1, 0, "airstrike", Vector3(0, 0, -30))
			r.call_support(-2, 1, "barrage", Vector3(30, 0, 30))
		"nuke":
			# a tactical nuclear strike (Nuke): three Rebel cells, a technical and
			# a machine-gun nest round the spot; a Coalition squad caught inside
			# the warning ring (it has to run for it) and another watching from
			# well outside. The strike is called at once and bursts ten
			# seconds later; the fallout lingers. (static: nothing is called in.)
			for i in 3:
				r.spawn_squad("fighter_cell", 1, b, Vector3(-18 + i * 18, 0, -40))
			world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(12, 0, -58), "yaw": PI}).order_stop()
			_spawn("mg_nest", Vector3(-10, 0, -22), PI, 1, {"built": true})
			r.spawn_squad("rifle_squad", 0, a, Vector3(30, 0, 30)).order_defend(Vector3(30, 0, 30), Vector3(0, 0, -1))
			r.spawn_squad("rifle_squad", 0, a, Vector3(-20, 0, 180)).order_defend(Vector3(-20, 0, 180), Vector3(0, 0, -1))
			# and a hamlet round the spot to show what it does: houses, parked
			# cars, a few vehicles and the trees about them, the near ones inside
			# the blast ring (flattened, thrown, burning), the far ones outside
			var gz := Vector3(0, 0, -40)
			for i in 8:
				var ha := TAU * (float(i) + 0.35) / 8.0
				_house(gz + Vector3(cos(ha), 0, sin(ha)) * (50.0 if i % 2 == 0 else 64.0), 8.0, 6.0, 0.0, 1.0 if sin(ha) < 0.0 else -1.0, false, 0.0)
			for i in 5:
				var ha := TAU * (float(i) + 0.1) / 5.0
				_house(gz + Vector3(cos(ha), 0, sin(ha)) * 112.0, 8.0, 6.0, 0.0, 1.0, false, 0.0)
			for i in 10:
				var ca := TAU * (float(i) + 0.8) / 10.0
				_spawn("car", gz + Vector3(cos(ca), 0, sin(ca)) * (36.0 + 7.0 * float(i % 4)), ca + 0.4 * float(i % 3), -1, {"variant": i % 4})
			for i in 26:
				var ta := TAU * (float(i) * 0.618)
				_spawn("tree", gz + Vector3(cos(ta), 0, sin(ta)) * (42.0 + float(i) * 4.0), float(i) * 1.3, -1)
			for vp: Array in [["humvee", Vector3(-44, 0, -12)], ["humvee", Vector3(40, 0, -70)], ["tank", Vector3(-30, 0, -95)]]:
				world.spawn("vehicle", {"vkind": vp[0], "team": 1, "owner": b, "pos": vp[1], "yaw": 0.7}).order_stop()
			r.upgrades[0]["c_nuke"] = true
			if not world.settings.get("static", false):
				r.call_support(-1, 0, "nuke", Vector3(0, 0, -40))
		"recon":
			# getting eyes on: a Coalition squad at a manned watchtower, three
			# Rebel cells out beyond its sight (the west one inside the tower's
			# reach only with a lookout up it), a recon pass across them, and a
			# Rebel spotter plane and drone over the Coalition; FL_DEBUG_VISION=1
			# prints what each side sees as it goes
			_spawn("watchtower", Vector3(-40, 0, 64), 0.0, 0, {"built": true})
			r.spawn_squad("rifle_squad", 0, a, Vector3(-36, 0, 60))
			r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 70))
			for p: Vector3 in [Vector3(-60, 0, -40), Vector3(0, 0, -50), Vector3(60, 0, -40)]:
				r.spawn_squad("fighter_cell", 1, b, p)
			world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(30, 0, -70), "yaw": PI}).order_stop()
			r.support_ready = [{"gryphon_recon": 0.0, "greyhawk_watch": 0.0}, {"caesar_spotter": 0.0, "fenghuang_watch": 0.0}]
			r.call_support(-1, 0, "gryphon_recon", Vector3(0, 0, -45), Vector3(1, 0, 0))
			r.call_support(-2, 1, "fenghuang_watch", Vector3(0, 0, 60))
			r.call_support(-2, 1, "caesar_spotter", Vector3(0, 0, 40))
		"paradrop":
			# airborne drops (Paradrop). A Blackfish runs in from the west and an
			# Airborne Section jumps onto the field between a farmhouse and a wood:
			# six canopies coming down on the wind, and a Rebel cell coming across
			# the fields for them once they're seen. From the east a Xi'an brings
			# a Desant Cell in over a Cheetah, which shoots it down with its men
			# still aboard. With --static nothing is called in and nobody moves
			# (tests/paradrop.test.mjs calls its own drops).
			_house(PARA_HOUSE, 9.0, 7.0, 0.0, 1.0, false, 0.0)
			_woods(Vector3(64, 0, -74), 12)
			var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(-30, 0, -150))
			world.spawn("vehicle", {"vkind": "cheetah", "team": 0, "owner": a, "pos": Vector3(190, 0, 80), "yaw": 0.0}).order_stop()
			r.support_ready = [{"blackfish_drop": 0.0}, {"xian_drop": 0.0}]
			if not world.settings.get("static", false):
				r.call_support(a, 0, "blackfish_drop", Vector3(-30, 0, -30), Vector3(1, 0, 0))
				r.call_support(b, 1, "xian_drop", Vector3(40, 0, 80), Vector3(-1, 0, 0))
				world.timer(16.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and world.winner < 0:
						world.execute_cmd(b, {"t": "assault", "squads": [cell.sid], "pos": Vector3(-30, 0, -40), "face": Vector3(0, 0, 1)}))
		"marks":
			# the stage for the selection and hover marks (UnitMarks): two rifle
			# squads and an MG team out in the open, an IFV and a tank beside
			# them, a third squad behind a house, and a Rebel cell in sight
			# across the field. Everyone holds his fire and stays put, so a
			# picture taken with --select-all or --hover keeps.
			_house(Vector3(26, 0, -6), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			var held: Array[Squad] = []
			held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 4)))
			held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(4, 0, 6)))
			held.append(r.spawn_squad("mg_team", 0, a, Vector3(-4, 0, 14)))
			held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(26, 0, -16)))
			held.append(r.spawn_squad("fighter_cell", 1, b, Vector3(-2, 0, -40)))
			for sq in held:
				for m: Soldier in sq.members:
					m.roe = Soldier.Roe.HOLD
				sq.order_stop()
			for vk: Variant in [["ifv", Vector3(-16, 0, -10)], ["tank", Vector3(14, 0, -2)]]:
				var mv: Vehicle = world.spawn("vehicle", {"vkind": vk[0], "team": 0, "owner": a, "pos": vk[1], "yaw": 0.3})
				mv.roe = Soldier.Roe.HOLD
				mv.order_stop()
		"showroom":
			var kinds := ["tank", "old_tank", "technical", "truck"]
			for i in kinds.size():
				var v: Vehicle = world.spawn("vehicle", {"vkind": kinds[i], "team": 0, "owner": a, "pos": Vector3(-14 + i * 9.0, 0, 0), "yaw": 0.4})
				v.order_stop()
			_spawn("barracks", Vector3(-20, 0, -22), 0.0, 0)
			_spawn("research", Vector3(-38, 0, -22), 0.0, 0)
			_spawn("fob", Vector3(42, 0, -34), 0.0, 0, {"sname": "Showroom"})
			_spawn("factory", Vector3(0, 0, -24), 0.0, 0)
			_spawn("medic_tent", Vector3(18, 0, -20), 0.0, 0)
			_spawn("bunker", Vector3(-22, 0, 16), 0.0, 0)
			_spawn("bunker", Vector3(-8, 0, 18), 0.0, 1)
			_spawn("hmg_nest", Vector3(5, 0, 16), 0.0, 0)
			_spawn("mortar_pit", Vector3(14, 0, 16), 0.0, 0)
			_spawn("watchtower", Vector3(24, 0, 14), 0.0, 0)
			for i in 3:
				_spawn("trench", Vector3(-12 + i * 6.0, 0, 28), 0.0, 0)
				_spawn("sandbags", Vector3(10 + i * 4.2, 0, 26), 0.0, 0, {"size": Vector3(4, 1, 0.9)})
			_spawn("wreck", Vector3(30, 0, -2), 0.7, -1, {"variant": 0})
			_spawn("wreck", Vector3(30, 0, -14), 2.1, -1, {"variant": 1})
			for i in 4:
				_spawn("tree", Vector3(-36 + i * 4.0, 0, -6 + (i % 2) * 5.0), 0.0, -1)
			_spawn("house_wall", Vector3(36, 0, 20), 0.0, -1, {"size": Vector3(6, 0, 0.4), "variant": 1})
			_spawn("house_wall", Vector3(36, 0, 28), 0.0, -1, {"size": Vector3(6, 2, 0.4)})
			_spawn("low_wall", Vector3(-30, 0, 30), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 2})
			_spawn("low_wall", Vector3(-30, 0, 24), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 0})
			_spawn("car", Vector3(-30, 0, 8), 0.5, -1, {"variant": 1})
		"wrecks":
			# a row of five tanks knocked out where they stood, then each left
			# at a later stage of its life (Leftovers): as it burnt out, shot
			# up again (battered), shot up more (gutted), blown apart, and the
			# last settling into the ground to be recycled
			var made: Array[Structure] = []
			for i in 5:
				var wv: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": i % 2, "owner": a if i % 2 == 0 else b, "pos": Vector3(-24 + i * 12.0, 0, 0), "yaw": 0.3})
				wv.brew_up_next = -1  # (the turrets stay on: the shelling throws them)
				wv.hp = 0.0
				wv.knockout.destroyed()
				for st: Structure in world.structures:
					if st.skind == StructureKind.WRECK and not st in made and not st.wreck_finish.is_empty():
						made.append(st)
			for i in made.size():
				var wr := made[i]
				match i:
					1:
						wr.take_damage(wr.max_hp * 0.45)
					2:
						wr.take_damage(wr.max_hp * 0.8)
					3:
						# (blown apart a moment later, once every player has seen it lying there)
						world.timer(2.0).timeout.connect(func() -> void:
							if not wr.gone:
								wr.take_damage(wr.max_hp * 1.1))
					4:
						world.leftovers.start(wr)
		"works":
			# every defensive work both sides can build, finished, in a row facing
			# south (the camera): the Coalition's in front, the Rebels' behind -
			# lines of the linear works, a short zig-zag of trench at the end
			for tm in 2:
				var x := -46.0
				var z := 10.0 - tm * 18.0
				for k: Variant in WORKS:
					if not tm in Defs.BUILDINGS[k].teams:
						continue
					var w: float = Defs.BUILDINGS[k].size.x
					var n := 2 if k in ["sandbags", "concrete_wall", "wire", "hesco", "barricade"] else (3 if k == "tank_trap" else 1)
					for i in n:
						x += w * 0.5 + (0.6 if k == "tank_trap" and i > 0 else 0.0)
						_spawn(k, Vector3(x, 0, z), PI, tm, {"built": true})
						if k == "camo_net":
							_spawn("car", Vector3(x, 0, z), PI * 0.8, -1, {"variant": 2})  # something to hide under it
						x += w * 0.5
					x += 3.0
				_trench_line(Vector3(x, 0, z - 1.0), Vector3(x + 16.0, 0, z - 1.0), tm)
		"cache":
			# the ammo cache and the camouflage net at work. Out of the way, a rifle
			# squad with its pouches empty beside a cache (blown up at 12 s: it
			# cooks off). At the front, a rifle squad looking at two Rebel cells
			# 34 m off - inside a man's sight, outside half of it - one under a net,
			# one in the open. FL_DEBUG_WORKS=1 prints what the Coalition sees
			# before the shooting starts, and who has filled up.
			var cache := _spawn("ammo_cache", Vector3(70, 0, 48), 0.0, 0, {"built": true})
			var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(70, 0, 52))
			for m in sq.members:
				m.mag = 0
				m.reserve = 0
			var eyes := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 12))
			_spawn("camo_net", Vector3(-6, 0, -22), 0.0, 1, {"built": true})
			var hid := r.spawn_squad("fighter_cell", 1, b, Vector3(-6, 0, -22))
			var open := r.spawn_squad("fighter_cell", 1, b, Vector3(16, 0, -22))
			for q: Variant in [eyes, hid, open]:
				q.order_defend(q.centroid(), Vector3(0, 0, -1 if q == eyes else 1))
			if OS.has_environment("FL_DEBUG_WORKS"):
				world.timer(2.5, true, true).timeout.connect(func() -> void:
					var n := [0, 0, 0, 0]  # under the net / of them seen, in the open / of them seen
					for m in hid.members + open.members:
						var k := 0 if world.terrain.net_cover(m.position) < 1.0 else 2
						n[k] += 1
						n[k + 1] += m.vis_mask & 1
					print("WORKS t=2.5 under_net=%d seen=%d  in_open=%d seen=%d" % n))
				world.timer(8.0, true, true).timeout.connect(func() -> void:
					var full := 0
					for m in sq.members:
						if is_instance_valid(m) and m.ammo_fraction() > 0.9:
							full += 1
					print("WORKS t=8 resupplied=%d/%d cache_left=%.0f" % [full, sq.members.size(), cache.supply]))
			world.timer(12.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(cache) and not cache.gone:
					cache.take_damage(9999.0))
		"guns":
			# the crew-served guns side by side, each crewed: M240B and M2HB nests,
			# PKM and DShKM nests, and a machine-gun bay of each side in a trench
			var row := [["mg_nest", 0], ["hmg_nest", 0], ["mg_nest", 1], ["hmg_nest", 1]]
			for i in row.size():
				var st := _spawn(String(row[i][0]), Vector3(-16 + i * 10.0, 0, 0), PI, int(row[i][1]), {"built": true})
				_crew(st, a if int(row[i][1]) == 0 else b)
			_trench_line(Vector3(-18, 0, 16), Vector3(18, 0, 16), 0, false)
			for i in 4:
				var sp := TrenchSpots.trench_mount_spot(world, Vector3(-13.5 + i * 9.0, 0, 16), PI)
				if sp.is_empty():
					continue
				var bay := _spawn(["mg_nest", "hmg_nest"][i % 2], sp.pos, float(sp.yaw), 0 if i < 2 else 1, {"built": true, "variant": 1})
				_crew(bay, a if i < 2 else b)
			# something for each side's guns to shoot at, out in front
			r.spawn_squad("fighter_cell", 1, b, Vector3(-10, 0, 38), Vector3(-10, 0, 46))
			r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 38), Vector3(10, 0, 46))
		"drone":
			r.spawn_squad("fpv_team", 1, b, Vector3(0, 0, -105))
			var tank: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(0, 0, 0), "yaw": 0.0})
			tank.order_stop()
			r.spawn_squad("rifle_squad", 0, a, Vector3(10, 0, 5))
		"cover":
			for i in 3:
				_spawn("low_wall", Vector3(-6 + i * 4.2, 0, -12), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			_spawn("tall_wall", Vector3(14, 0, -12), 0.0, -1, {"size": Vector3(4, 2.6, 0.5)})
			_spawn("crates", Vector3(-14, 0, -12), 0.0, -1, {"variant": 1})
			_spawn("car", Vector3(-20, 0, -12), PI * 0.5, -1, {"variant": 1})
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -6), Vector3(0, 0, -10))
			r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -60), Vector3(0, 0, -52))
		"tank":
			_spawn("low_wall", Vector3(0, 0, -20), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			_spawn("tall_wall", Vector3(4.2, 0, -20), 0.0, -1, {"size": Vector3(4, 2.6, 0.5)})
			var t2: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(2, 0, 0), "yaw": 0.0})
			t2.order_move(Vector3(2, 0, -45))
			r.spawn_squad("rpg_team", 1, b, Vector3(-30, 0, -50))
			r.spawn_squad("fighter_cell", 1, b, Vector3(20, 0, -55))
		"modern_armour":
			# the US Army's and the Russian Army's current armour meet across
			# open ground: each side's tanks in front, its carriers and armoured
			# cars behind, all driving for the far side, so they fight it out
			# in the middle (and the camera has every new model in one field)
			var sides := [
				[["m1a2_sepv3", -14.0, 0.0], ["tank", 14.0, 0.0], ["stryker_dragoon", -24.0, 16.0], ["ifv", 0.0, 14.0], ["stryker", 24.0, 16.0], ["jltv", -8.0, 30.0], ["humvee", 10.0, 30.0]],
				[["t90m", -14.0, 0.0], ["t72b3", 14.0, 0.0], ["bmp3", -24.0, 16.0], ["btr82a", 24.0, 16.0], ["bmp3", 0.0, 14.0], ["tigr", -8.0, 30.0], ["tigr", 10.0, 30.0]]]
			for tm in 2:
				var side := 1.0 if tm == 0 else -1.0
				for e: Array in sides[tm]:
					var at := Vector3(float(e[1]) * side, 0, side * (75.0 + float(e[2])))
					var mv: Vehicle = world.spawn("vehicle", {"vkind": String(e[0]), "team": tm, "owner": a if tm == 0 else b, "pos": at, "yaw": 0.0 if tm == 0 else PI})
					if not world.settings.get("static", false):
						mv.order_move(Vector3(at.x, 0, -side * 60.0))
		"convoy":
			# a column of four driving down a dirt road and on across the field: the
			# dust it raises and leaves hanging along its route by day, its
			# headlights in the night's damp air after dark (--set=mood:night)
			var track := PackedVector3Array()
			for i in 30:
				track.append(Vector3(0, 0, 150 - i * 12.0))
			world.roads[2] = [track]
			world._rebuild_roads()
			var kinds := ["humvee", "ifv", "ifv", "humvee"]
			for i in kinds.size():
				var cv: Vehicle = world.spawn("vehicle", {"vkind": kinds[i], "team": 0, "owner": a, "pos": Vector3(0, 0, 50 + i * 16.0), "yaw": 0.0})
				if not world.settings.get("static", false):
					cv.order_move(Vector3(0, 0, -140))
		"mounted":
			# two IFVs halted with men aboard: one its own mech team, the other an MG
			# team and an AT team. Unless static, the first drops a fire team and the
			# second only its AT team; the rest stay aboard. A fighter cell watches
			# from the far hedge.
			var ifv1: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(-8, 0, 0), "yaw": 0.0})
			ifv1.embark_new_squad()
			var ifv2: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(8, 0, 0), "yaw": 0.0})
			for k: String in ["mg_team", "at_team"]:
				var mq: Squad = r.spawn_squad(k, 0, a, ifv2.position)
				for m in mq.members:
					ifv2.board(m)
			for v: Variant in [ifv1, ifv2]:
				v.order_stop()
				v.keep_aboard = true  # (halted, a carrier would let them out at once)
			r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -110), Vector3(0, 0, -100))
			if not world.settings.get("static", false):
				var at_sid: int = ifv2.passengers[ifv2.passengers.size() - 1].sid
				world.timer(3.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(ifv1) and not ifv1.gone:
						ifv1.dismount(2))
				world.timer(6.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(ifv2) and not ifv2.gone:
						ifv2.dismount(0, at_sid))
		"defense":
			# Carry the protective line across both flank emplacements.
			for i in 7:
				_spawn("trench", Vector3(-18 + i * 6.0, 0, -10), 0.0, 0)
			_spawn("hmg_nest", Vector3(-20, 0, -7), 0.0, 0)
			_spawn("mortar_pit", Vector3(0, 0, 14), 0.0, 0)
			var bk := _spawn("bunker", Vector3(18, 0, -7), 0.0, 0)
			_spawn("at_post", Vector3(6, 0, -3), 0.0, 0)
			r.spawn_squad("rifle_squad", 0, a, Vector3(-4, 0, 0), Vector3(-3, 0, -10))
			var sq2 := r.spawn_squad("rifle_squad", 0, a, Vector3(14, 0, 4))
			sq2.order_enter(bk)
			r.spawn_squad("mg_team", 0, a, Vector3(-18, 0, -2))
			r.spawn_squad("mortar_team", 0, a, Vector3(3, 0, 17))
			r.spawn_squad("at_team", 0, a, Vector3(7, 0, 1))
			for i in 3:
				r.spawn_squad("fighter_cell", 1, b, Vector3(-25 + i * 25, 0, -95), Vector3(-25 + i * 25, 0, -18))
			var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(35, 0, -100), "yaw": PI})
			tech.order_move(Vector3(15, 0, -25))
			var otk: Vehicle = world.spawn("vehicle", {"vkind": "old_tank", "team": 1, "owner": b, "pos": Vector3(-35, 0, -105), "yaw": PI})
			otk.order_move(Vector3(-10, 0, -28))
		"trenches":
			# a Rebel trench system: zig-zag front line, a second line, communication
			# trenches between them, MG nests and a bunker; a Coalition armoured assault
			_trench_line(Vector3(-36, 0, -28), Vector3(36, 0, -28), 1)
			_trench_line(Vector3(-24, 0, -52), Vector3(24, 0, -52), 1)
			_trench_line(Vector3(-12, 0, -28), Vector3(-12, 0, -52), 1, false)
			_trench_line(Vector3(12, 0, -28), Vector3(12, 0, -52), 1, false)
			# a gun bay in the front line, and a sandbagged .50 behind it
			var bay2 := TrenchSpots.trench_mount_spot(world, Vector3(-22, 0, -28), PI)
			if not bay2.is_empty():
				_spawn("mg_nest", bay2.pos, float(bay2.yaw), 1, {"variant": 1})
			_spawn("hmg_nest", Vector3(24, 0, -33), PI, 1)
			_spawn("bunker", Vector3(0, 0, -58), PI, 1)
			# A rear communication route reaches the dugout entrance and its stores.
			_trench_line(Vector3(6, 0, -52), Vector3(6, 0, -64), 1, false)
			_trench_line(Vector3(6, 0, -64), Vector3(0, 0, -64), 1, false)
			_spawn("ammo_cache", Vector3(-8, 0, -61), PI, 1)
			_spawn("camo_net", Vector3(-8, 0, -61), PI, 1)
			_spawn("sandbags", Vector3(-8, 0, -57), 0.15, 1)
			_spawn("tank_trap", Vector3(-25, 0, -13), 0.3, 1)
			_spawn("tank_trap", Vector3(26, 0, -13), -0.4, 1)
			_spawn("wire", Vector3(-15, 0, -16), 0.0, 1)
			_spawn("wire", Vector3(-8, 0, -15), 0.0, 1)
			_spawn("wire", Vector3(8, 0, -16), 0.0, 1)
			world.terrain.tick(1 << 30)
			for i in 3:
				var dq := r.spawn_squad("fighter_cell" if i != 1 else "rpg_team", 1, b, Vector3(-20 + i * 20, 0, -40))
				dq.order_defend(Vector3(-20 + i * 20, 0, -28), Vector3(0, 0, 1))
			var pq := r.spawn_squad("pkm_team", 1, b, Vector3(4, 0, -48))
			pq.order_defend(Vector3(4, 0, -52), Vector3(0, 0, 1))
			if not world.settings.get("static", false):
				for i in 2:
					var tk: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(-14 + i * 28, 0, 70), "yaw": 0.0})
					tk.order_assault(Vector3(-14 + i * 28, 0, -30))
				for i in 2:
					var ifv: Vehicle = world.spawn("vehicle", {"vkind": "ifv", "team": 0, "owner": a, "pos": Vector3(-6 + i * 12, 0, 80), "yaw": 0.0})
					ifv.embark_new_squad()
					ifv.order_assault(Vector3(-6 + i * 12, 0, -22))
				for i in 2:
					var aq := r.spawn_squad("rifle_squad", 0, a, Vector3(-10 + i * 20, 0, 82))
					aq.order_assault(Vector3(-10 + i * 20, 0, -30), Vector3(0, 0, -1))
		"attack":
			# a deliberate attack: two rifle squads and a gun team against a
			# fighter cell holding a walled farmyard
			for i in 3:
				_spawn("low_wall", Vector3(-8 + i * 4.2, 0, -40), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			_spawn("sandbags", Vector3(6, 0, -41), 0.0, 1)
			_spawn("low_wall", Vector3(-12, 0, -44), PI * 0.5, -1, {"size": Vector3(4, 1, 0.5)})
			for i in 5:
				_try("tree", Vector3(-34 + i * 3.0, 0, -12 - i * 4.0), 0.0, -1)
				_try("tree", Vector3(30 + i * 2.0, 0, -6 - i * 5.0), 0.0, -1)
			_spawn("crates", Vector3(-24, 0, 6), 0.4, -1, {"variant": 1})
			_spawn("low_wall", Vector3(18, 0, 8), 0.0, -1, {"size": Vector3(4, 1, 0.5), "variant": 1})
			var dq1 := r.spawn_squad("fighter_cell", 1, b, Vector3(-4, 0, -44))
			dq1.order_defend(Vector3(-2, 0, -42), Vector3(0, 0, 1))
			var sqa := []
			for i in 2:
				sqa.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-10 + i * 20, 0, 30)))
			sqa.append(r.spawn_squad("mg_team", 0, a, Vector3(0, 0, 34)))
			if not world.settings.get("static", false):
				var ids := []
				for sq: Variant in sqa:
					ids.append(sq.sid)
				world.execute_cmd(a, {"t": "assault", "squads": ids, "pos": Vector3(-2, 0, -42), "face": Vector3(0, 0, -1)})
		"mgsection":
			# a machine-gun section halts 70 m from a fighter cell crossing
			# open ground: the gunner carries the gun onto the sandbags beside
			# his place, sets it up and opens fire on his own, and the cell is
			# pinned flat in the grass
			_spawn("sandbags", Vector3(4, 0, 30), 0.0, 0, {"size": Vector3(4, 1, 0.9)})
			r.spawn_squad("fighter_cell", 1, b, Vector3(40, 0, -36), Vector3(14, 0, -36))
			var gun := r.spawn_squad("mg_section", 0, a, Vector3(0, 0, 40))
			if not world.settings.get("static", false):
				gun.order_defend(Vector3(0, 0, 34), Vector3(0, 0, -1))
		"snipers":
			# a sniper pair lying up at the edge of a wood, and an enemy patrol
			# - a fighter cell and its PKM - crossing the field 90 m off: the
			# sniper picks the gunner and the leader first, and nobody over
			# there can tell where the shots are coming from
			for i in 7:
				_try("tree", Vector3(-14 + i * 4.5, 0, 52 + (i % 2) * 3.0), 0.0, -1)
			var pair := r.spawn_squad("sniper_team", 0, a, Vector3(0, 0, 48))
			pair.order_defend(Vector3(0, 0, 47), Vector3(0, 0, -1))
			r.spawn_squad("fighter_cell", 1, b, Vector3(-40, 0, -42), Vector3(40, 0, -42))
			r.spawn_squad("pkm_team", 1, b, Vector3(-46, 0, -44), Vector3(34, 0, -44))
		"solo":
			# one squad attacks on its own: fire team Alpha fixes, Bravo flanks
			_spawn("sandbags", Vector3(0, 0, -36), 0.0, 1)
			_spawn("low_wall", Vector3(-6, 0, -36), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			for i in 5:
				_try("tree", Vector3(-26 + i * 3.0, 0, -6 - i * 5.0), 0.0, -1)
			var dq2 := r.spawn_squad("fighter_cell", 1, b, Vector3(-2, 0, -39))
			dq2.order_defend(Vector3(-2, 0, -37), Vector3(0, 0, 1))
			var sq2 := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30))
			if not world.settings.get("static", false):
				world.execute_cmd(a, {"t": "assault", "squads": [sq2.sid], "pos": Vector3(-2, 0, -37), "face": Vector3(0, 0, -1)})
		"gunnery":
			# a tank on a gunnery range: enemy men standing, kneeling and lying
			# still in the open at 25, 45, 65 and 120 m up the field, each on a
			# bearing of his own (nobody shelters behind the man in front), for
			# the gun and the coax laid on them by hand (tests/pilot.test.mjs)
			var gun: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(0, 0, 0), "yaw": 0.0})
			gun.order_stop()
			var post := Soldier.Post
			var poses := [post.STAND, post.CROUCH, post.PRONE]
			var ranges := [25.0, 45.0, 65.0, 120.0]
			for ri in ranges.size():
				for pi in poses.size():
					var bearing := deg_to_rad(-33.0 + (ri * 3 + pi) * 6.0)
					var at := Vector3(sin(bearing), 0, -cos(bearing)) * float(ranges[ri])
					world.spawn("soldier", {"utype": "fighter", "team": 1, "owner": b, "pos": at, "yaw": 0.0,
						"name": "G%d%d" % [ri, pi], "dpose": [poses[pi], Soldier.Act.IDLE, 0, 0.0]})
		"mgfire":
			# mounted machine guns at work: a Humvee's .50 and a strike car's
			# minigun on the left, a technical's DShK across the field, each
			# laid on men frozen in the open and behind sandbags and a low
			# wall 40-80 m off, so the guns keep firing (frozen men don't die)
			# and their rounds strike earth, sand and stone (gunfire footage)
			var hv2: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(-8, 0, 0), "yaw": 0.0})
			hv2.order_stop()
			var qm: Vehicle = world.spawn("vehicle", {"vkind": "qilin_mg", "team": 0, "owner": a, "pos": Vector3(8, 0, 0), "yaw": 0.0})
			qm.order_stop()
			var tq: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(40, 0, -60), "yaw": -PI / 2.0})
			tq.order_stop()
			for i in 3:
				_spawn("sandbags", Vector3(-10 + i * 4.2, 0, -50), 0.0, 1, {"size": Vector3(4, 1, 0.9)})
			_spawn("low_wall", Vector3(10, 0, -64), 0.0, -1, {"size": Vector3(6, 1, 0.5)})
			var mp := Soldier.Post
			var spots := [[Vector3(-8, 0, -52), mp.CROUCH], [Vector3(-2, 0, -52), mp.CROUCH], [Vector3(10, 0, -66), mp.CROUCH],
				[Vector3(-16, 0, -44), mp.STAND], [Vector3(20, 0, -78), mp.PRONE], [Vector3(2, 0, -40), mp.PRONE]]
			for i in spots.size():
				world.spawn("soldier", {"utype": "fighter", "team": 1, "owner": b, "pos": spots[i][0], "yaw": 0.0,
					"name": "M%d" % i, "dpose": [spots[i][1], Soldier.Act.IDLE, 0, 0.0]})
			# and the technical's targets: men of ours frozen by the cars
			for i in 2:
				world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(-2 + i * 4.0, 0, -6), "yaw": 0.0,
					"name": "N%d" % i, "dpose": [mp.CROUCH, Soldier.Act.IDLE, 0, 0.0]})
		"lineup":
			# every kind of man on foot, side by side and standing easy: the
			# Coalition's in a row in front, the Rebels' behind (how each job
			# is dressed and what he carries, for screenshots)
			var post2 := Soldier.Post
			var act2 := Soldier.Act
			var rows2 := [["rifleman", "mg_gunner", "at_soldier", "aa_soldier", "engineer", "medic", "mortar_gunner", "commander"],
				["fighter", "pkm", "rpg", "igla", "digger", "r_medic", "r_mortar", "fpv_op"]]
			for team in 2:
				var row: Array = rows2[team]
				for i in row.size():
					world.spawn("soldier", {"utype": row[i], "team": team, "owner": a if team == 0 else b, "pos": Vector3(-8.75 + i * 2.5, 0, 4.0 - team * 4.0),
						"yaw": 0.0, "name": "L%d%d" % [team, i], "dpose": [post2.STAND, act2.IDLE, 0, 0.0]})
		"poses":
			# animation gallery: every stance frozen in a row, three-quarter view
			var posts := Soldier.Post
			var act := Soldier.Act
			var rows := [
				[[posts.STAND, act.IDLE, 0, 0.0], [posts.STAND, act.SHOOT, 0, 0.0], [posts.STAND, act.RELOAD, 0, 0.0], [posts.STAND, act.WALK, 0, 1.6], [posts.STAND, act.RUN, 0, 4.8], [posts.STAND, act.THROW, 0, 0.0]],
				[[posts.CROUCH, act.IDLE, 0, 0.0], [posts.CROUCH, act.SHOOT, 0, 0.0], [posts.CROUCH, act.WALK, 0, 1.5], [posts.LEAN_L, act.SHOOT, 0, 0.0], [posts.LEAN_R, act.SHOOT, 0, 0.0], [posts.CROUCH, act.RELOAD, 0, 0.0]],
				[[posts.PRONE, act.IDLE, 0, 0.0], [posts.PRONE, act.SHOOT, 0, 0.0], [posts.PRONE, act.CRAWL, 0, 1.0], [posts.STAND, act.IDLE, 2, 0.0], [posts.STAND, act.IDLE, 2, 0.0], [posts.STAND, act.IDLE, 2, 0.0]],
				[[posts.STAND, act.SHOOT, 0, 0.0, Soldier.F_OVERWALL], [posts.STAND, act.IDLE, 0, 0.0, Soldier.F_OVERWALL], [posts.PRONE, act.CRAWL, 0, 0.75], [posts.CROUCH, act.IDLE, 0, 0.0], [posts.STAND, act.SHOOT, 0, 0.0, Soldier.F_OVERWALL], [posts.PRONE, act.CRAWL, 0, 0.75, 0, 0, 1.57]],
			]
			# a low wall in front of the over-the-wall men
			for wx: float in [-7.5, -4.5, 4.5]:
				_spawn("low_wall", Vector3(wx, 0, 8.0 - 0.75), 0.0, -1, {"size": Vector3(2.6, 1, 0.5)})
			# fighting from cover, each man behind a wall of the height he's posed
			# for: kneeling over it, ducked behind it, standing over a chest-high
			# one, prone behind a low one, firing blind, reloading down behind it
			var overwall := Soldier.F_OVERWALL
			var cov := [[posts.CROUCH, act.SHOOT, 0, 0.0, overwall, 0.92, 1], [posts.CROUCH, act.IDLE, 0, 0.0, 0, 0.92, 1], [posts.STAND, act.SHOOT, 0, 0.0, overwall, 1.32, 1],
				[posts.PRONE, act.SHOOT, 0, 0.0, overwall, 0.48, 1], [posts.CROUCH, act.SHOOT, 0, 0.0, 0, 1.0, 2], [posts.CROUCH, act.RELOAD, 0, 0.0, 0, 1.0, 1]]
			for ci in cov.size():
				var c: Array = cov[ci]
				var h: float = c[5]
				var z := 16.0
				_spawn("low_wall", Vector3(-7.5 + ci * 3.0, 0, z - Cover.offset(h) - 0.25), 0.0, -1, {"size": Vector3(2.4, h - 0.08, 0.5)})
				var code := clampi(int(round(h / 0.04)), 1, 63) | (int(c[6]) << 6)
				world.spawn("soldier", {"utype": "rifleman", "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, z), "yaw": 0.0,
					"name": "C%d" % ci, "dpose": [c[0], c[1], c[2], c[3], c[4], code]})
			# gaits (walk, jog, sprint, crouched walk, low rush, walking while
			# firing off to the side) and the grenade reflexes (kick, lying on
			# it, cooking it standing and kneeling, the throw)
			var gaits := [
				[[posts.STAND, act.WALK, 0, 1.5], [posts.STAND, act.RUN, 0, 3.4], [posts.STAND, act.RUN, 0, 5.3], [posts.CROUCH, act.WALK, 0, 1.6], [posts.CROUCH, act.RUN, 0, 3.6], [posts.STAND, act.SHOOT, 0, 1.5, Soldier.F_SHOOTING, 0, 1.4]],
				[[posts.STAND, act.KICK, 0, 0.0], [posts.PRONE, act.SMOTHER, 0, 0.0], [posts.STAND, act.COOK, 0, 0.0], [posts.CROUCH, act.COOK, 0, 0.0], [posts.STAND, act.THROW, 0, 0.0], [posts.CROUCH, act.SHOOT, 0, 1.2, Soldier.F_SHOOTING, 0, -1.4]],
			]
			for gi in gaits.size():
				for ci: Variant in gaits[gi].size():
					world.spawn("soldier", {"utype": "rifleman", "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, -8.0 - gi * 4.0), "yaw": 2.3, "name": "G%d%d" % [gi, ci], "dpose": gaits[gi][ci]})
			for ri in rows.size():
				var row: Array = rows[ri]
				for ci in row.size():
					var ut := "rifleman" if ri != 1 or ci != 2 else "mg_gunner"
					world.spawn("soldier", {"utype": ut, "team": 0 if ci % 2 == 0 else 1, "owner": a, "pos": Vector3(-7.5 + ci * 3.0, 0, -4.0 + ri * 4.0), "yaw": 2.3 if ri < 3 else 0.35, "name": "P%d%d" % [ri, ci], "dpose": row[ci]})
		"roster":
			# every vehicle both sides can field, facing each other across the
			# middle: ground vehicles push in, artillery stays back and shoots,
			# helicopters and drones fly over (a test of every behaviour)
			var cols := [0, 0]
			for k: Variant in Defs.VEHICLES:
				var d: Dictionary = Defs.VEHICLES[k]
				var tm := int(d.team)
				if tm < 0 or tm > 1 or d.get("auto", false):
					continue
				if String(d.base) == "boat" and (d.size as Vector3).z > 25.0:
					continue  # (a warship won't fit a 12 m slot, nor sit on dry land: see the fleet scenario)
				var side := 1.0 if tm == 0 else -1.0
				var i: int = cols[tm]
				cols[tm] = i + 1
				var x := -96.0 + float(i % 17) * 12.0
				var z := side * (40.0 + float(i / 17) * 14.0)
				var owner := a if tm == 0 else b
				var v: Vehicle = world.spawn("vehicle", {"vkind": k, "team": tm, "owner": owner, "pos": Vector3(x, 0, z), "yaw": 0.0 if tm == 0 else PI})
				v.heli_home = f0 if tm == 0 else f1
				v.embark_new_squad()
				if String(d.base) == "arty":
					continue
				if d.get("air", false):
					v.order_move(Vector3(x * 0.5, 0, -side * 30.0))
				else:
					v.order_assault(Vector3(x * 0.6, 0, side * 6.0))
		"alley":
			# two houses across a narrow alley with a car parked in it under the
			# eaves, a gun team holding the houses and a rifle squad out in the
			# street, all one side's: the light probes' shade on men indoors and in
			# the open, and on wet paint and glass the sky can't reach (--mood=rain)
			_house(Vector3(0, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_house(Vector3(0, 0, -38.5), 8.0, 6.0, 0.0, -1.0, false, 0.0)
			_spawn("car", Vector3(1.0, 0, -34.25), PI * 0.5, -1, {"variant": 1})
			var gq := r.spawn_squad("mg_team", 0, a, Vector3(0, 0, -30))
			gq.order_defend(Vector3(0, 0, -30), Vector3(0, 0, 1))
			var rq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -20))
			rq.order_defend(Vector3(0, 0, -20), Vector3(0, 0, 1))
			# and an AT team put in the alley's shade, a squad out in the sun at its mouth
			var aq := r.spawn_squad("at_team", 0, a, Vector3(-2.5, 0, -34.25))
			for i in aq.members.size():
				aq.members[i].position = Vector3(-3.0 + i * 1.6, 0, -34.25)
			var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-12, 0, -34.25))
			sq.order_move(Vector3(-12, 0, -34.25), Vector3(-1, 0, 0), 0, false)
		"lean":
			for i in 3:
				_spawn("tall_wall", Vector3(-14 + i * 14.0, 0, -10), 0.0, -1, {"size": Vector3(6, 2.6, 0.5)})
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0), Vector3(0, 0, -6))
			r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -55), Vector3(0, 0, -45))
		"heli":
			var pad := _spawn("helipad", Vector3(30, 0, 100), 0.0, 0, {"built": true})
			pad.queue_item(a, "heli")
			f0.supply = 100.0
		"tunnel":
			var t1 := _spawn("tunnel", Vector3(-20, 0, -60), 0.0, 1, {"built": true})
			var t2 := _spawn("tunnel", Vector3(30, 0, 10), 0.0, 1, {"built": true})
			var sq := r.spawn_squad("fighter_cell", 1, b, Vector3(-20, 0, -50))
			sq.order_enter(t1)
			# the scenario may be torn down before it fires
			world.timer(12.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(r) and is_instance_valid(t1) and is_instance_valid(t2) and not t1.gone and not t2.gone:
					r.tunnel_exit(t1, t2, b))
		"grenade":
			for i in 2:
				_spawn("low_wall", Vector3(-2 + i * 4.2, 0, -16), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0), Vector3(0, 0, -6))
			r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -40), Vector3(0, 0, -20))
		"sling":
			# sling loads: a Mohawk picks up a Humvee and carries it 150 m; a
			# Taru does the same with a BTR
			var mh := world.spawn("vehicle", {"vkind": "mohawk", "team": 0, "owner": a, "pos": Vector3(-20, 0, 40), "yaw": PI})
			var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(-20, 0, 10), "yaw": PI})
			var tr_v := world.spawn("vehicle", {"vkind": "taru_lift", "team": 1, "owner": b, "pos": Vector3(170, 0, -60), "yaw": 0.0})
			var bt := world.spawn("vehicle", {"vkind": "btr", "team": 1, "owner": b, "pos": Vector3(170, 0, -30), "yaw": 0.0})
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					mh.order_sling(hv)
					tr_v.order_sling(bt))
				world.timer(16.0, true, true).timeout.connect(func() -> void:
					mh.order_move(Vector3(-60, 0, -120))
					tr_v.order_move(Vector3(220, 0, 60)))
				for k in 10:
					world.timer(4.0 + k * 5.0, true, true).timeout.connect(func() -> void:
						if OS.has_environment("FL_DEBUG_SLING"):
							print("SLING t=%.0f mohawk=%s ph=%d humvee=%s btr=%s" % [world.time, mh.position.snapped(Vector3.ONE * 0.1), mh.lift_phase, hv.position.snapped(Vector3.ONE * 0.1), bt.position.snapped(Vector3.ONE * 0.1)]))
		"fastrope":
			# fast-roping: a Ghost Hawk puts its rifle squad down the ropes into
			# a walled yard among trees, where it couldn't land; an Orca's
			# fighter cell is sent in by the Rebel commander, to go down the
			# ropes short of a hut and attack it; and a Hummingbird is shot
			# down with the first of its fire team on the ropes
			var yard := Vector3(-20, 0, -50)
			for i in 4:
				var out := Defs.dir_of(i * PI * 0.5)
				_spawn("tall_wall", yard + out * 9.0, i * PI * 0.5, -1, {"size": Vector3(14, 2.6, 0.5)})
				_try("tree", yard + out * 13.0 + out.cross(Vector3.UP) * 6.0, 0.0, -1)
				_try("tree", yard + out * 14.0 - out.cross(Vector3.UP) * 5.0, 0.0, -1)
			var gh := world.spawn("vehicle", {"vkind": "ghosthawk", "team": 0, "owner": a, "pos": Vector3(-20, 0, 60), "yaw": 0.0})
			gh.embark_new_squad()
			var hut := Vector3(190, 0, 70)
			_house(hut, 8.0, 6.0, 0.0, 1.0, false, 0.0)
			var oc := world.spawn("vehicle", {"vkind": "orca", "team": 1, "owner": b, "pos": Vector3(190, 0, -70), "yaw": PI})
			oc.embark_new_squad()
			var hb := world.spawn("vehicle", {"vkind": "hummingbird", "team": 0, "owner": a, "pos": Vector3(-150, 0, 60), "yaw": 0.0})
			hb.embark_new_squad()
			if not world.settings.get("static", false):
				var hit := func(again: Callable) -> void:
					if not is_instance_valid(world) or not is_instance_valid(hb) or hb.gone or hb.hp <= 0.0:
						return
					if hb.fast_rope.on_rope.size() >= 2:
						hb.take_damage(hb.max_hp * 2.0, null)
					else:
						world.timer(0.25, true, true).timeout.connect(again.bind(again))
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					hb.order_rope(Vector3(-150, 0, -20))
					hit.call(hit)
					gh.order_rope(yard)
					if b < 0:
						CommanderAI.new(world, 1).air.air_assault([oc], hut, Vector3(0, 0, 1))
					else:
						oc.order_rope(hut - Vector3(0, 0, CommanderAir.ROPE_SHORT), hut))
				for k in 10:
					world.timer(4.0 + k * 4.0, true, true).timeout.connect(func() -> void:
						if OS.has_environment("FL_DEBUG_ROPE"):
							print("ROPE t=%.0f ghosthawk=%s ph=%d aboard=%d on_rope=%d orca=%s ph=%d aboard=%d" % [world.time, gh.position.snapped(Vector3.ONE * 0.1), gh.lift_phase, gh.passengers.size(), gh.fast_rope.on_rope.size(), oc.position.snapped(Vector3.ONE * 0.1), oc.lift_phase, oc.passengers.size()]))
		"bridges":
			# every kind of bridge, side by side over one river from south to
			# north: a rifle squad crosses where the footbridges are, a humvee
			# and a tank are sent over at the same place and must go round
			# by a road bridge (no vehicle sets a wheel on a footbridge)
			var w: WaterMap = world.water
			var bend := func(z: float) -> float: return -40.0 + 4.0 * sin(z * 0.02)
			var pts := PackedVector3Array()
			var rz := -MapDims.HALF - 24.0
			while rz <= MapDims.HALF + 24.0:
				pts.append(Vector3(bend.call(rz), 0, rz))
				rz += 10.0
			w.rivers = [{"pts": pts, "w": 20.0}]
			for i in BRIDGE_ROW.size():
				var bz := -105.0 + i * 30.0
				var cx: float = bend.call(bz)
				var kind: String = BRIDGE_ROW[i]
				w.bridges.append([Vector3(cx + 15.0, 0, bz), Vector3(cx - 15.0, 0, bz), BridgeModels.half_width(kind), kind])
			w.paint_kinds()
			w.carve()
			world.nav.build_boat_grid(w)
			_spawn_bridges()
			var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-4, 0, 82), Vector3(-30, 0, 78))
			var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(8, 0, 66), "yaw": -PI * 0.5})
			var tk := world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(8, 0, 88), "yaw": -PI * 0.5})
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					sq.order_move(Vector3(-80, 0, 75), Vector3(-1, 0, 0))
					hv.order_move(Vector3(-78, 0, 68))
					tk.order_move(Vector3(-82, 0, 86)))
		"bridge_down":
			# one road bridge over a river with no ford: bombed at the start, it
			# drops its middle into the water and the humvee parked on it goes in
			# too, and the rifle squad sent over is stuck on the near bank;
			# engineers mend it and the squad crosses. Up the river, a second
			# engineer team throws a field bridge across, and a humvee drives
			# over it.
			var bend := func(z: float) -> float: return _bridge_river_x(z)
			var cx := _bridge_river()
			var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 12), Vector3(-30, 0, 6))
			var fixers := r.spawn_squad("engineer_team", 0, a, Vector3(-2, 0, -12))
			var layers := r.spawn_squad("engineer_team", 0, a, Vector3(-8, 0, 66))
			var lost := world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(cx - 6.0, 0.06, 0.0), "yaw": -PI * 0.5})
			var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(8, 0, 80), "yaw": -PI * 0.5})
			lost.order_stop()
			var span: Structure = null
			for st: Structure in world.structures:
				if st.skind == StructureKind.BRIDGE:
					span = st
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					# (a stick of heavy bombs across the eastern span)
					for k in 9:
						world.combat.explode(Vector3(cx + 3.0 + (k % 3 - 1) * 1.5, 0.5, (k / 3 - 1) * 1.5), {"dmg": 220.0, "radius": 3.0, "struct_mult": 3.0, "size": 2.0, "team": -1}))
				world.timer(2.5, true, true).timeout.connect(func() -> void:
					sq.order_move(Vector3(-80, 0, 2), Vector3(-1, 0, 0))
					r.try_place(a, 0, "field_bridge", Vector3(bend.call(75.0), 0, 75.0), PI * 0.5, [layers]))
				world.timer(14.0, true, true).timeout.connect(func() -> void:
					fixers.order_work(span))
				world.timer(45.0, true, true).timeout.connect(func() -> void:
					sq.order_move(Vector3(-80, 0, 2), Vector3(-1, 0, 0))
					hv.order_move(Vector3(-80, 0, 76)))
		"bridge_blow":
			# the same river and road bridge: Coalition engineers go out onto it,
			# lay charges under its middle, pull back up the road with the rifle
			# squad covering them, and blow it
			var cx := _bridge_river()
			var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-2, 0, -12))
			var cover := r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 10), Vector3(-30, 0, 6))
			cover.order_defend(Vector3(-16, 0, 8), Vector3(-1, 0, 0))
			var span: Structure = null
			for st: Structure in world.structures:
				if st.skind == StructureKind.BRIDGE:
					span = st
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					eng.order_demolish(span))
			if OS.has_environment("FL_DEBUG_BRIDGE"):
				print("BRIDGEBLOW bridge at x=%.1f" % cx)
		"bridge_seize":
			# the same road bridge, rigged by the Rebels and left to fire later:
			# a Coalition engineer team rushes over it ahead of a rifle squad,
			# finds the charges under the deck and cuts them away, and the
			# squad follows them over a bridge that stays up
			_bridge_river()
			var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-4, 0, -4))
			var sq := r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 12))
			var span: Structure = null
			for st: Structure in world.structures:
				if st.skind == StructureKind.BRIDGE:
					span = st
			span.charge = 1.0
			span.charge_team = 1
			span.armed = true
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					eng.order_move(Vector3(-70, 0, -2), Vector3(-1, 0, 0))
					sq.order_move(Vector3(-76, 0, 6), Vector3(-1, 0, 0)))
		"stone_ford":
			# the river with no bridge, only a ford: a humvee splashes across
			# it at a wader's pace, then Coalition engineers pave it with stone
			# from the FOB by the bank, and the humvee comes back over at
			# nearly its pace on the road
			var cx := _bridge_river(false, 0.0)
			_spawn("fob", Vector3(10, 0, 30), 0.0, 0, {"sname": r.next_fob_name(0), "built": true})
			var eng := r.spawn_squad("engineer_team", 0, a, Vector3(-6, 0, -8))
			var hv: Vehicle = world.spawn("vehicle", {"vkind": "humvee", "team": 0, "owner": a, "pos": Vector3(cx + 30.0, 0, 0), "yaw": -PI * 0.5})
			hv.order_stop()
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					hv.order_move(Vector3(cx - 30.0, 0, 0)))
				world.timer(30.0, true, true).timeout.connect(func() -> void:
					r.try_place(a, 0, "stone_ford", Vector3(cx, 0, 0), 0.0, [eng]))
				world.timer(100.0, true, true).timeout.connect(func() -> void:
					hv.order_move(Vector3(cx + 30.0, 0, 0)))
		"bridge_ai":
			# the Coalition's commander holding the river: his engineers rig the
			# road bridge to blow while it's quiet, and when a Rebel cell comes
			# down the far bank for it he fires it in their faces, a rifle squad
			# covering the bank. When the Rebels have pulled back and it's been
			# quiet a while, he has it mended. (Only his bridge work runs: the squads
			# are the scenario's, CommanderBridges.tick.)
			_bridge_river()
			_spawn("barracks", Vector3(40, 0, 70), 0.0, 0, {"built": true})  # (his base is up: CommanderBridges.tick)
			# (and a FOB by the river: the crossing is on his side of the map)
			_spawn("fob", Vector3(30, 0, 24), 0.0, 0, {"sname": r.next_fob_name(0), "built": true})
			r.spawn_squad("engineer_team", 0, a, Vector3(-8, 0, -10))
			r.spawn_squad("engineer_team", 0, a, Vector3(36, 0, 60))  # (the base's builders)
			var cover := r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, 10), Vector3(-30, 0, 6))
			cover.order_defend(Vector3(-18, 0, 8), Vector3(-1, 0, 0))
			var cells := [r.spawn_squad("fighter_cell", 1, b, Vector3(-200, 0, -6))]
			if not world.settings.get("static", false):
				world.timer(2.0, true, true).timeout.connect(func() -> void:
					for c: Squad in cells:
						c.order_move(Vector3(20, 0, 0), Vector3(1, 0, 0)))
				world.timer(80.0, true, true).timeout.connect(func() -> void:
					for c: Squad in cells:
						c.order_move(Vector3(-240, 0, 0), Vector3(-1, 0, 0)))
				if a < 0:
					var cmdr := CommanderAI.new(world, 0)
					var look := func(again: Callable) -> void:
						if is_instance_valid(world) and world.winner < 0:
							cmdr.bridges.tick(cmdr._my_squads())
							world.timer(2.0, true, true).timeout.connect(again.bind(again))
					world.timer(2.0, true, true).timeout.connect(look.bind(look))
		"bridge_cross":
			# the same river with no bridge over it: the Coalition's commander,
			# meaning to attack across it, finds no way over and has his
			# engineers throw a field bridge across from the FOB by the bank.
			# (Only his crossing runs: the squads are the scenario's,
			# CommanderBridges.cross_river.)
			_bridge_river(false)
			_spawn("fob", Vector3(0, 0, 30), 0.0, 0, {"sname": r.next_fob_name(0), "supply": 600.0, "built": true})
			r.spawn_squad("engineer_team", 0, a, Vector3(-6, 0, 22))
			if not world.settings.get("static", false) and a < 0:
				var cmdr := CommanderAI.new(world, 0)
				var look := func(again: Callable) -> void:
					if is_instance_valid(world) and world.winner < 0:
						cmdr.bridges.cross_river(cmdr._my_squads(), Vector3(-170, 0, 30))
						world.timer(2.0, true, true).timeout.connect(again.bind(again))
				world.timer(2.0, true, true).timeout.connect(look.bind(look))
		"naval":
			# boats on the sea: a Coalition RHIB lands a squad on the coast the
			# Rebels hold, its patrol ship covering it; Rebel boats come out to fight
			_lay_water()
			var w: WaterMap = world.water
			w.carve()
			world.nav.build_boat_grid(w)
			var dz := 70.0
			var dk := _spawn("dock", Vector3(w.coast_x(dz) - 9.0, 0, dz), -PI * 0.5, 0, {"built": true})
			if OS.has_environment("FL_DEBUG_WATER"):
				print("NAVALSC dock=%s rhib_at=%s" % [dk.position, Vector3(w.coast_x(dz) + 30.0, 0, dz - 10.0)])
				# (the beach as it's cut, up from the waterline: the ground, and the ground before the sea was cut into it)
				var cut := ""
				for up in range(0, 22, 2):
					var q := Vector3(w.coast_x(-45.0) - up, 0, -45.0)
					cut += " %d:%.2f/%.2f" % [up, world.ground_y(q) - WaterMap.LEVEL, world.terrain.landform.height(q) - WaterMap.LEVEL]
				print("NAVALSC beach above the sea (m up the sand: cut/uncut)" + cut)
			dk.built = true
			var rh := world.spawn("vehicle", {"vkind": "rhib", "team": 0, "owner": a, "pos": world.nav.nearest_boat(Vector3(w.coast_x(dz) + 30.0, 0, dz - 10.0)), "yaw": PI})
			var rq := r.spawn_squad("rifle_squad", 0, a, Vector3(w.coast_x(dz) - 20.0, 0, dz))
			for m in rq.members:
				rh.board(m)
			world.spawn("vehicle", {"vkind": "patrol_ship", "team": 0, "owner": a, "pos": world.nav.nearest_boat(Vector3(w.coast_x(30.0) + 60.0, 0, 30.0)), "yaw": PI})
			var sb := world.spawn("vehicle", {"vkind": "speedboat_hmg", "team": 1, "owner": b, "pos": world.nav.nearest_boat(Vector3(w.coast_x(-90.0) + 50.0, 0, -90.0)), "yaw": 0.0})
			var mb := world.spawn("vehicle", {"vkind": "motorboat", "team": 1, "owner": b, "pos": world.nav.nearest_boat(Vector3(w.coast_x(-110.0) + 30.0, 0, -110.0)), "yaw": 0.0})
			var bq := r.spawn_squad("fighter_cell", 1, b, Vector3(w.coast_x(-30.0) - 18.0, 0, -30.0))
			bq.order_defend(Vector3(w.coast_x(-30.0) - 18.0, 0, -30.0), Vector3(1, 0, 0))
			if not world.settings.get("static", false):
				world.timer(2.0, true, true).timeout.connect(func() -> void:
					# the beach up the coast from the Rebels' cell, under the patrol
					# ship's guns: an open boat run in on the cell itself is shot to
					# pieces by its rifles before it touches the sand (a raid lands
					# away from them too: NavalAI._launch)
					rh.order_move(Vector3(w.coast_x(40.0) - 4.0, 0, 40.0))
					sb.order_assault(Vector3(w.coast_x(40.0) + 40.0, 0, 40.0))
					mb.order_assault(Vector3(w.coast_x(20.0) + 25.0, 0, 20.0)))
		"fleet":
			# the warships (Warship): a Coalition battleship and cruiser with a
			# torpedo boat ahead of them steam down the coast; CSAT's cruiser
			# and two torpedo boats come up it to meet them. Ashore a Rebel
			# fighter cell holds the beach the Coalition's scouts can see, for
			# the big ships' guns. A torpedo action and a bombardment.
			_lay_water()
			var fw: WaterMap = world.water
			fw.carve()
			world.nav.build_boat_grid(fw)
			var sea := func(z: float, off: float) -> Vector3:
				return world.nav.nearest_boat(Vector3(fw.coast_x(z) + off, 0, z), 60.0)
			var fleet := [["battleship", 0, 230.0, 75.0], ["cruiser", 0, 150.0, 70.0], ["torpedo_boat", 0, 80.0, 60.0],
				["cruiser_csat", 1, -230.0, 75.0], ["torpedo_boat_csat", 1, -140.0, 55.0], ["torpedo_boat_csat", 1, -170.0, 95.0]]
			var ships := []
			for f: Array in fleet:
				var tm := int(f[1])
				ships.append(world.spawn("vehicle", {"vkind": f[0], "team": tm, "owner": a if tm == 0 else b, "pos": sea.call(float(f[2]), float(f[3])), "yaw": 0.0 if tm == 0 else PI}))
			# the beach: a Rebel cell dug in on it, a Coalition scout team on
			# the headland up the coast who can see them
			var bz := -20.0
			var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(fw.coast_x(bz) - 22.0, 0, bz))
			cell.order_defend(Vector3(fw.coast_x(bz) - 22.0, 0, bz), Vector3(1, 0, 0))
			var scouts := r.spawn_squad("recon_team" if Defs.SQUADS.has("recon_team") else "rifle_squad", 0, a, Vector3(fw.coast_x(60.0) - 30.0, 0, 60.0))
			scouts.order_defend(Vector3(fw.coast_x(60.0) - 30.0, 0, 60.0), Vector3(0, 0, -1))
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					for v: Vehicle in ships:
						if is_instance_valid(v) and not v.gone:
							v.order_assault(sea.call(-60.0 if v.team == 0 else 40.0, 70.0)))
		"navy":
			# the AI's navies on their own (NavalAI): each side has a dock and
			# a FOB full of supply beside it, the sea branch researched, and
			# only its admiral thinking. What it builds and how it fights them.
			_lay_water()
			var nw: WaterMap = world.water
			nw.carve()
			world.nav.build_boat_grid(nw)
			for tm in 2:
				var z := 150.0 * (1.0 if tm == 0 else -1.0)
				_spawn("dock", Vector3(nw.coast_x(z) - 9.0, 0, z), -PI * 0.5, tm, {"built": true})
				_spawn("fob", Vector3(nw.coast_x(z) - 45.0, 0, z), 0.0, tm, {"sname": r.next_fob_name(tm), "supply": 6000.0, "built": true})
				for k: String in Defs.UPGRADES:
					var u: Dictionary = Defs.UPGRADES[k]
					if String(u.get("branch", "")) == "sea" and tm in u.teams and not world.rules.has_upgrade(tm, k):
						world.rules.apply_upgrade(tm, k)
			if not world.settings.get("static", false):
				var admirals := [CommanderAI.new(world, 0), CommanderAI.new(world, 1)]
				var think := func(again: Callable) -> void:
					if not is_instance_valid(world) or world.winner >= 0:
						return
					for c: CommanderAI in admirals:
						var sup := 0
						for st: Structure in c._my_structs("fob", true):
							sup += int(st.supply)
						NavalAI.produce(c, sup, 0)
						var boats := []
						for v: Vehicle in world.vehicles:
							if v.team == c.team and not v.gone and v.is_boat():
								boats.append(v)
						NavalAI.tick(c, boats)
					world.timer(1.0, true, true).timeout.connect(again.bind(again))
				world.timer(1.0, true, true).timeout.connect(think.bind(think))
		"tactics":
			# a rifle squad sent 120 m up to hold a hamlet, with the enemy
			# reported about: it bounds there by teams and clears the houses
			doors_shut = 1
			_house(Vector3(-6, 0, -82), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_house(Vector3(9, 0, -84), 7.0, 6.0, 0.0, 1.0, false, 0.0)
			doors_shut = -1
			for i in 4:
				_try("tree", Vector3(-30 + i * 2.5, 0, -40 - i * 4.0), 0.0, -1)
			_spawn("low_wall", Vector3(14, 0, -45), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			var tq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -2))
			var tm := r.spawn_squad("mg_team", 0, a, Vector3(6, 0, 0))
			for q2: Variant in [tq, tm]:
				q2.alert_t = 1.0  # shots heard up ahead
				q2.heard.append([Vector3(-20, 0, -110), 1.0])
			if not world.settings.get("static", false):
				world.timer(1.5, true, true).timeout.connect(func() -> void:
					tq.alert_t = world.time
					tm.alert_t = world.time
					tq.order_defend(Vector3(0, 0, -80), Vector3(0, 0, -1))
					tm.order_defend(Vector3(14, 0, -76), Vector3(0, 0, -1)))
		"town":
			# a village between the lines, nobody's yet, its dump half full: a rifle
			# squad goes up and takes it, then the village lorry runs the supply to
			# FOB Alpha - until a Rebel cell comes to take it back
			for i in 3:
				_house(Vector3(-24 + i * 13.0, 0, -32), 8.0, 6.0, 0.0, -1.0, false, 0.0)
			_house(Vector3(-16, 0, -6), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			var tn := _town_dump(Vector3(4.7, 0, -19), Defs.yaw_of(Vector3(-1, 0, 0)), 0, "Testvale", Vector3(0, 0, -19))
			tn.supply = 100.0
			var road := PackedVector3Array()
			for i in 26:
				road.append(Vector3(0, 0, 100 - i * 9.0))
			world.roads[2] = [road]
			world._rebuild_roads()
			var tq := r.spawn_squad("rifle_squad", 0, a, Vector3(-6, 0, 40))
			var rq := r.spawn_squad("fighter_cell", 1, b, Vector3(10, 0, -150))
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					tq.order_defend(Vector3(0, 0, -19), Vector3(0, 0, -1)))
				world.timer(75.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(r) and is_instance_valid(world) and world.winner < 0:
						world.execute_cmd(b, {"t": "assault", "squads": [rq.sid], "pos": Vector3(0, 0, -19), "face": Vector3(0, 0, 1)}))
		"flares":
			# a night attack (main.gd plays it at night): a rifle squad holds a line
			# of walls with a mortar team behind it; two fighter cells creep up out
			# of the dark. Men see a short way at night, so the first the squad
			# knows is the muzzle flashes; then the commander has the mortar put
			# star shells up over them, and in the flares' light the cells are
			# seen - and shot - as far off as by day. One cell starts 52 m out:
			# by day the squad would see it from the walls; at night only a flare
			# shows it (tests/flares.test.mjs).
			for i in 5:
				_spawn("low_wall", Vector3(-8 + i * 4.1, 0, -4), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			_woods(Vector3(-34, 0, -36), 9)
			_house(Vector3(26, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			for i in 4:
				_try("tree", Vector3(-4 + i * 7.0, 0, -70 - i * 2.5), 0.0, -1)
			var line := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -1))
			var mortar := r.spawn_squad("mortar_team", 0, a, Vector3(4, 0, 46))
			var near := r.spawn_squad("fighter_cell", 1, b, Vector3(-6, 0, -52))
			var far := r.spawn_squad("fighter_cell", 1, b, Vector3(16, 0, -125))
			if not world.settings.get("static", false):
				world.timer(1.0, true, true).timeout.connect(func() -> void:
					line.order_defend(Vector3(0, 0, -2), Vector3(0, 0, -1))
					mortar.order_defend(Vector3(4, 0, 46), Vector3(0, 0, -1)))
				world.timer(4.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and world.winner < 0:
						world.execute_cmd(b, {"t": "assault", "squads": [near.sid, far.sid], "pos": Vector3(0, 0, -2), "face": Vector3(0, 0, 1)}))
				if a < 0:
					# the Coalition's commander, for its fire missions only: the
					# squads are the scenario's (CommanderIllumination.illuminate)
					var cmdr := CommanderAI.new(world, 0)
					var look := func(again: Callable) -> void:
						if is_instance_valid(world) and world.winner < 0:
							cmdr.illumination.illuminate(cmdr._my_squads())
							world.timer(2.0, true, true).timeout.connect(again.bind(again))
					world.timer(2.0, true, true).timeout.connect(look.bind(look))
		"fire":
			# what burns and how it spreads: a wood, a hedgerow, a crate dump, parked
			# cars, a watchtower and a house, a fighter cell dug in among them. The
			# edge of the wood, the hedge and the crates are alight from the start,
			# and a rifle squad comes up to find the cell burnt out of its cover.
			_woods(Vector3(-22, 0, -30), 12)
			for i in 6:
				_spawn("low_wall", Vector3(-4 + i * 4.1, 0, -18), 0.0, -1, {"size": Vector3(4, 1, 0.9), "variant": 1})
			var cr := _spawn("crates", Vector3(12, 0, -26), 0.3, -1, {"variant": 1})
			_spawn("crates", Vector3(15, 0, -23.5), -0.2, -1, {"variant": 0})
			_spawn("car", Vector3(20, 0, -29), PI * 0.5, -1, {"variant": 1})
			_spawn("car", Vector3(24, 0, -29.5), PI * 0.5, -1, {"variant": 3})
			_spawn("watchtower", Vector3(5, 0, -33), 0.0, 1)
			_house(Vector3(32, 0, -44), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(-14, 0, -26))
			cell.order_defend(Vector3(-14, 0, -24), Vector3(0, 0, 1))
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30), Vector3(0, 0, 0))
			# the upwind edge of the wood: the wind carries it through the trees
			var trees: Array = world.structures.filter(func(st: Variant) -> bool: return st.skind == StructureKind.TREE)
			trees.sort_custom(func(p: Variant, q: Variant) -> bool: return p.position.dot(Fires.WIND) < q.position.dot(Fires.WIND))
			for i in mini(2, trees.size()):
				world.fires.ignite(trees[i], 0.6)
			for st in world.structures:
				if st.skind == StructureKind.LOW_WALL and st.position.x < 0.0:
					world.fires.ignite(st, 0.5)
				if st.skind == StructureKind.ROOF:
					world.fires.ignite(st, 0.4)
			world.fires.ignite(cr, 0.8)
			world.fires.start_patch(Vector3(2, 0, -24), 2.5, 22.0, 0)
		"burn":
			# what fire and destruction do, set going on cue: a tank knocked out
			# with its magazine whole (it burns and cooks off), a technical
			# brewing up on the grass (its fuel runs out burning), a house's
			# roof alight with another house downwind of it (firebrands), and a
			# third house that loses a wall (it comes down in its dust), and a
			# truck parked downwind of the tank (the heat off the wreck sets it going)
			var tank: Vehicle = world.spawn("vehicle", {"vkind": "old_tank", "team": 1, "owner": b, "pos": Vector3(-10, 0, -10), "yaw": 0.4})
			tank.brew_up_next = -1
			world.spawn("vehicle", {"vkind": "fia_truck", "team": 1, "owner": b, "pos": Vector3(-10, 0, -10) + Fires.WIND * 7.0, "yaw": 0.4})
			var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(12, 0, -12), "yaw": -0.3})
			_house(Vector3(-6, 0, -40), 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
			_house(Vector3(-6, 0, -40) + Fires.WIND * 15.0, 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
			_house(Vector3(22, 0, -36), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 30), Vector3(0, 0, 0))
			var cue := func(secs: float, f: Callable) -> void:
				world.timer(secs, true, false, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and world.winner < 0:
						f.call())
			cue.call(1.0, func() -> void:
				if is_instance_valid(tank) and not tank.gone:
					tank.take_damage(tank.max_hp * 1.2, null)
				if is_instance_valid(tech) and not tech.gone:
					tech.take_damage(tech.max_hp * 1.2, null))
			for st in world.structures:
				if st.skind == StructureKind.ROOF and Defs.flat(st.position - Vector3(-6, 0, -40)).length() < 4.0:
					world.fires.ignite(st, 0.8)
			# (and two rockets burst on its face either side, holing it)
			cue.call(2.5, func() -> void:
				for at: Vector3 in [Vector3(26.6, 1.5, -35.6), Vector3(19.4, 1.8, -32.6)]:
					world.combat.explode(at, {"dmg": 110.0, "radius": 4.0, "struct_mult": 2.0, "size": 1.0, "team": -1})
				# (and a mortar bomb comes down through the roof of the house downwind)
				var inside: Vector3 = Vector3(-6, 0, -40) + Fires.WIND * 15.0 + Vector3(1.2, 0.3, 1.0)
				world.combat.explode(inside, {"dmg": 150.0, "radius": 4.0, "struct_mult": 2.0, "size": 1.3, "team": -1}))
			cue.call(4.0, func() -> void:
				for st in world.structures:
					if st.skind == StructureKind.HOUSE_WALL and not st.gone and Defs.flat(st.position - Vector3(22, 0, -33)).length() < 3.0:
						st.take_damage(st.hp + 1.0, null)
						break)
		"shelling":
			# what a minute's shelling does to a field, to look at: a barrage
			# walks across a meadow between a wood and a farm wall, field-gun
			# shells with heavy shells and mortar bombs among them, more than two
			# hundred, and a napalm drop burns the far corner. By the end the
			# middle is turned right over, the holes running together, the edges
			# spattered with thrown earth and the grass there buried
			# (shell_landed in the counters; BattleScars draws it)
			_woods(Vector3(-46, 0, -20), 10)
			for i: int in 6:
				_spawn("low_wall", Vector3(30, 0, -36 + i * 4.1), PI * 0.5, -1, {"size": Vector3(4, 1, 0.5)})
			var shells := 220
			var fired := [0]
			var salvo := func(again: Callable) -> void:
				if not is_instance_valid(world) or world.winner >= 0 or fired[0] >= shells:
					return
				for k: int in 4:
					var t := float(fired[0]) / float(shells)
					# (the barrage's aim walks forward as it goes, and wanders)
					var aim := Vector3(-4.0 + 8.0 * sin(t * 5.0), 0, -34.0 + 40.0 * t)
					var at := aim + Vector3(world.rng.randfn(0.0, 9.0), 0, world.rng.randfn(0.0, 7.0))
					var roll := world.rng.randf()
					var size := 2.4 if roll < 0.15 else (1.0 if roll < 0.45 else 1.5)
					at.y = world.ground_y(at)
					world.combat.explode(at, {"dmg": 80.0 * size, "radius": 3.0 + 2.0 * size, "size": size, "team": -1})
					world.stat("shell_landed")
					fired[0] += 1
				world.timer(0.8, true, true).timeout.connect(again.bind(again))
			world.timer(1.0, true, true).timeout.connect(salvo.bind(salvo))
			# (on the flank the barrage doesn't reach, so its burnt ground stays to be seen)
			world.timer(40.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(world) and world.winner < 0:
					for at: Vector3 in [Vector3(22, 0, 2), Vector3(25, 0, 9), Vector3(19, 0, 13)]:
						at.y = world.ground_y(at)
						world.combat.explode(at, {"dmg": 60.0, "radius": 6.0, "size": 2.2, "vfx": "fuel", "team": -1}))
		"smoke":
			# every kind of smoke and dust side by side, set off on cue, to look
			# at: from the left a hand grenade's burst, a mortar bomb's and a
			# heavy shell's on open ground, a house whose roof is alight and
			# whose end wall comes down, a technical brewing up, and a smoke
			# grenade's screen. A rifle squad stands well back.
			var tech: Vehicle = world.spawn("vehicle", {"vkind": "technical", "team": 1, "owner": b, "pos": Vector3(16, 0, -20), "yaw": -0.3})
			_house(Vector3(2, 0, -24), 8.0, 6.0, 0.0, 1.0, false, 0.0, [], false, {"pitched": true})
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 40), Vector3(0, 0, 0))
			for st in world.structures:
				if st.skind == StructureKind.ROOF:
					world.fires.ignite(st, 0.8)
			var cue := func(secs: float, f: Callable) -> void:
				world.timer(secs, true, false, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and world.winner < 0:
						f.call())
			var burst := func(at: Vector3, dmg: float, size: float) -> void:
				world.combat.explode(at, {"dmg": dmg, "radius": 2.0 + size * 2.5, "size": size, "team": -1})
			cue.call(1.0, func() -> void:
				if is_instance_valid(tech) and not tech.gone:
					tech.take_damage(tech.max_hp * 1.2, null)
				world.spawn("projectile", {"ptype": ProjectileKind.SMOKE, "team": 0, "pos": Vector3(30, 0.2, -18), "vel": Vector3.ZERO, "fuse": 0.0}))
			cue.call(2.0, burst.bind(Vector3(-14, 0, -18), 150.0, 1.3))
			cue.call(3.0, burst.bind(Vector3(-24, 0, -22), 300.0, 2.5))
			cue.call(4.0, burst.bind(Vector3(-32, 0, -16), 60.0, 0.5))
			cue.call(3.5, func() -> void:
				# the house's east end wall comes down
				for st in world.structures:
					if st.skind == StructureKind.HOUSE_WALL and not st.gone and absf(st.position.x - 6.0) < 0.5:
						st.take_damage(st.hp + 1.0, null)
						break)
			cue.call(9.0, burst.bind(Vector3(-14, 0, -18), 150.0, 1.3))
		"breach":
			# a fighter cell holed up in a house (doors shut); a rifle squad sent to clear it
			doors_shut = 1
			_house(Vector3(0, 0, -30), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_house(Vector3(14, 0, -32), 7.0, 6.0, 0.0, 1.0, false, 0.0)
			doors_shut = -1
			var hq := r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -30))
			hq.order_defend(Vector3(0, 0, -30), Vector3(0, 0, 1))
			for i in 3:
				_spawn("low_wall", Vector3(-8 + i * 4.2, 0, -8), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			for i in 4:
				_try("tree", Vector3(-16 + i * 1.5, 0, -14 - i * 3.0), 0.0, -1)
			var sqb := []
			for i in 2:
				sqb.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-8 + i * 16, 0, 2)))
			sqb.append(r.spawn_squad("mg_team", 0, a, Vector3(0, 0, 4)))
			if not world.settings.get("static", false):
				var ids2 := []
				for sq: Variant in sqb:
					ids2.append(sq.sid)
				world.execute_cmd(a, {"t": "assault", "squads": ids2, "pos": Vector3(0, 0, -30), "face": Vector3(0, 0, -1)})
		"towers":
			# high places to fight from (Vantage): the parish church's tower, a
			# clock tower, a water tower and a radar mast, hedges across the
			# ground beyond them. A Coalition squad is sent up the clock tower; a
			# gun team holding by the water tower puts its gunner up it of its own
			# accord, and a squad holding behind a flat-roofed house puts a man up
			# the ladder on its back wall. A Rebel cell lies out past the hedges, further than a man on
			# the ground sees, but not a man up the clock tower.
			_church(Vector3(-42, 0, 14), 0.0, BuildingMaterials.HOUSE.find("church"), Vector3(8.0, 6.5, 23.0))
			var ct := _spawn("clocktower", Vector3(0, 0, 20), 0.0, -1, {"size": Vector3(Vantage.CLOCK_W + 0.3, 21.0, Vantage.CLOCK_W + 0.3), "variant": 1})
			_spawn("water_tower", Vector3(30, 0, 30), 0.0, -1, {"size": Vector3(5.6, 13.7, 5.6)})
			_spawn("radar", Vector3(44, 0, -6), 0.0, -1, {"size": Vector3(5.6, 17.0, 5.6)})
			for i in 7:
				_spawn("low_wall", Vector3(-36 + i * 12, 0, -14), 0.0, -1, {"size": Vector3(11, 1.0, 0.9), "variant": 1})
			# a two-storey house with a flat roof and a ladder up its back wall
			_house(Vector3(-14, 0, 44), 8.0, 7.0, 0.0, 1.0, false, 0.0, [], false, {"storeys": 2, "flat": true})
			_spawn("roof_ladder", Vector3(-14, 0, 44), 0.0, -1, {"size": Vector3(8.0, BuildingStoreys.GROUND + BuildingStoreys.STOREY, 7.0)})
			var up := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 36))
			var gun := r.spawn_squad("mg_team", 0, a, Vector3(32, 0, 40))
			# and a squad holding behind the house: one of its men goes up the ladder
			var yard := r.spawn_squad("rifle_squad", 0, a, Vector3(-12, 0, 56))
			yard.order_defend(Vector3(-12, 0, 56), Vector3(0, 0, -1))
			gun.order_defend(Vector3(32, 0, 38), Vector3(0, 0, -1))
			var far := r.spawn_squad("fighter_cell", 1, b, Vector3(6, 0, -76))
			far.order_defend(Vector3(6, 0, -76), Vector3(0, 0, 1))
			if not world.settings.get("static", false):
				world.execute_cmd(a, {"t": "enter", "squads": [up.sid], "target": ct.eid})
		"church":
			# a fighter cell holed up in the parish church (its doors shut); two
			# rifle squads and a gun team sent to clear it, one squad coming up
			# the road to the west door under the tower, the other round to the
			# south porch
			doors_shut = 1
			var cc := Vector3(0, 0, -40)
			_church(cc, PI, BuildingMaterials.HOUSE.find("church"), Vector3(8.0, 6.5, 23.0))
			doors_shut = -1
			var cell2 := r.spawn_squad("fighter_cell", 1, b, cc + Vector3(0, 0, -1))
			cell2.order_defend(cc, Vector3(0, 0, 1))
			for i in 3:
				_spawn("low_wall", Vector3(-6 + i * 4.2, 0, -12), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			for i in 3:
				_try("tree", Vector3(22 + i * 1.5, 0, -14 - i * 2.5), 0.0, -1)
			var sqc := [r.spawn_squad("rifle_squad", 0, a, Vector3(-2, 0, 4)), r.spawn_squad("rifle_squad", 0, a, Vector3(26, 0, 0)),
				r.spawn_squad("mg_team", 0, a, Vector3(8, 0, 6))]
			if not world.settings.get("static", false):
				# each squad its own way in
				world.execute_cmd(a, {"t": "assault", "squads": [sqc[0].sid, sqc[2].sid], "pos": cc + Vector3(0, 0, 14), "face": Vector3(0, 0, -1)})
				world.execute_cmd(a, {"t": "assault", "squads": [sqc[1].sid], "pos": cc + Vector3(10, 0, 5), "face": Vector3(-1, 0, 0)})
		"storeys":
			# a house on two floors with a wing out of the back (as the town
			# plans the bigger ones), and a charge that blows in one of its
			# front walls: the floor above comes down with the roof over it,
			# the wing, on one floor, stands
			var plan := {"storeys": 2, "wing": [0, 2, 4.4, false], "seed": 7}
			var ent: Array[Vector3] = []
			_house(Vector3(0, 0, -30), 11.2, 8.0, 0.0, 1.0, false, 0.0, ent, false, plan)
			_spawn_late()
			r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 10))
			r.spawn_squad("fighter_cell", 1, b, Vector3(0, 0, -160))
			world.timer(3.0, true, true).timeout.connect(func() -> void:
				if is_instance_valid(world):
					world.combat.explode(Vector3(-4.2, 0.6, -34.6), {"dmg": 500.0, "radius": 1.6, "struct_mult": 3.0, "size": 1.2, "team": -1}))
		"hidden":
			# men out of the camera's sight (UnitSilhouette): a rifle squad and a
			# tank waiting behind two houses, an MG team under the trees of a
			# wood, and a Rebel cell behind a third house, seen from the side by
			# an AT team out on the flank. Everyone holds his fire, so the
			# picture keeps.
			_house(Vector3(-14, 0, -20), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_house(Vector3(-30, 0, -18), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_house(Vector3(24, 0, -53), 8.0, 6.0, 0.0, 1.0, false, 0.0)
			_woods(Vector3(14, 0, -22), 30)
			var held: Array[Squad] = []
			held.append(r.spawn_squad("rifle_squad", 0, a, Vector3(-14, 0, -26.5)))
			held.append(r.spawn_squad("mg_team", 0, a, Vector3(14, 0, -22)))
			held.append(r.spawn_squad("at_team", 0, a, Vector3(54, 0, -60)))
			held.append(r.spawn_squad("fighter_cell", 1, b, Vector3(24, 0, -61)))
			for sq in held:
				for m: Soldier in sq.members:
					m.roe = Soldier.Roe.HOLD
				sq.order_stop()
			var held_tank: Vehicle = world.spawn("vehicle", {"vkind": "tank", "team": 0, "owner": a, "pos": Vector3(-30, 0, -25), "yaw": 0.0})
			held_tank.roe = Soldier.Roe.HOLD
			held_tank.order_stop()
		"gdrill":
			# grenade drill: frags with all sorts of fuses land among a squad
			# crowded round a wounded man (the reflexes, over and over)
			_spawn("low_wall", Vector3(8, 0, -2), 0.0, -1, {"size": Vector3(4, 1, 0.5)})
			var gq := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, 0))
			gq.order_defend(Vector3(0, 0, 0), Vector3(0, 0, -1))
			for di in 2:
				var tm: Soldier = world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(1.2 - di * 2.4, 0, 0.6), "yaw": 0.0, "name": "W%d" % di})
				tm.call_deferred("_go_down")
			for gi in 14:
				world.timer(4.0 + gi * 4.5, true, true).timeout.connect(func() -> void:
					if not is_instance_valid(world) or world.winner >= 0:
						return
					# by one of the wounded if any are still lying there, else among the squad
					var c := Vector3.INF
					var hurt := []
					var up := []
					for s in world.soldiers:
						if s.team == 0 and s.life == Soldier.Life.DOWNED:
							hurt.append(s)
						elif s.team == 0 and s.life == Soldier.Life.ALIVE:
							up.append(s)
					if not hurt.is_empty():
						c = hurt[world.rng.randi() % hurt.size()].position
					elif not up.is_empty():
						c = up[world.rng.randi() % up.size()].position
					else:
						return
					var off := Vector3(world.rng.randf_range(-1.5, 1.5), 0, world.rng.randf_range(-1.5, 1.5))
					world.spawn("projectile", {"ptype": ProjectileKind.FRAG, "team": 1, "pos": c + off + Vector3(0, 0.3, 0), "vel": Vector3(0, 0.5, 0), "thrower": 0,
						"fuse": world.rng.randf_range(1.2, 3.4)}))
		"aps":
			# active protection: a Slammer UP (charges all round) and, well out of
			# its sight, a T-140 Angara (charges across the way its turret faces),
			# each holding its fire while rockets and missiles come at it from the
			# front, the flank, the rear and above, one at a time and in volleys.
			# Two men stand where no man should, by the Slammer's flank; an ammo
			# truck comes up at the end and reloads it. (static: no rounds are
			# fired, the truck stays where it is.)
			var sl: Vehicle = world.spawn("vehicle", {"vkind": "slammer_up", "team": 0, "owner": a, "pos": Vector3(-20, 0, 0), "yaw": 0.0})
			var an: Vehicle = world.spawn("vehicle", {"vkind": "angara", "team": 1, "owner": b, "pos": Vector3(150, 0, 0), "yaw": PI})
			var at_truck: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_ammo", "team": 0, "owner": a, "pos": Vector3(-20, 0, 60), "yaw": 0.0})
			for tk: Vehicle in [sl, an, at_truck]:
				tk.order_stop()
				tk.set_standing("roe", 2)
				# (their smoke dischargers are empty, so neither crew answers a
				# launch with a wall of smoke and a dash for cover: each sits where
				# it is and its protection is all that's between it and the round)
				tk.smoke_left = 0
			for bi in 2:
				world.spawn("soldier", {"utype": "rifleman", "team": 0, "owner": a, "pos": Vector3(-27.5, 0, 1.0 - bi * 2.0), "yaw": PI * 0.5, "name": "B%d" % bi})
			if not world.settings.get("static", false):
				# [when, what, whose, from, at whom]
				var shots := [
					[3.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # head on: shot down
					[6.0, "rocket", 1, Vector3(-75, 1.6, 0), sl],  # a pair from the flank: the first is shot down,
					[6.3, "rocket", 1, Vector3(-75, 1.6, 2), sl],  # the second is on the armour before the next charge is up
					[10.0, "atgm", 1, Vector3(-20, 1.6, 95), sl],  # a missile over the back deck: all round, and up
					[14.0, "recoilless", 1, Vector3(20, 1.6, 40), sl],  # the last charge
					[16.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # and nothing left for this one
					[34.0, "rocket", 1, Vector3(-20, 1.6, -55), sl],  # reloaded: shot down
					[4.0, "rocket", 0, Vector3(150, 1.6, 55), an],  # head on: shot down
					[8.0, "rocket", 0, Vector3(150, 1.6, -55), an],  # from behind, where it has nothing
					[12.0, "atgm", 0, Vector3(150, 1.6, 95), an],  # diving on the roof: nothing there either
				]
				for sh: Array in shots:
					world.timer(float(sh[0]), true, true).timeout.connect(func() -> void:
						var tgt: Vehicle = sh[4]
						if not is_instance_valid(world) or not is_instance_valid(tgt) or tgt.gone:
							return
						var from: Vector3 = sh[3]
						from.y += world.ground_y(from)
						var aim := tgt.center_point()
						var kind := String(sh[1])
						var dir := (aim - from).normalized()
						if kind == "atgm":
							world.spawn("projectile", {"ptype": kind, "team": int(sh[2]), "pos": from, "vel": (dir + Vector3(0, 0.3, 0)).normalized() * 26.0, "thrower": 0, "tgt": tgt.eid, "target": aim})
						else:
							world.spawn("projectile", {"ptype": kind, "team": int(sh[2]), "pos": from, "vel": dir * (90.0 if kind == "recoilless" else 60.0), "thrower": 0}))
				world.timer(18.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and is_instance_valid(at_truck) and not at_truck.gone:
						at_truck.order_move(Vector3(-20, 0, 9)))
		"firemission":
			# fire missions to watch being aimed and coming down: a Coalition
			# mortar pit, a mortar team and a self-propelled howitzer behind a
			# hedge of trees, and across the valley a Rebel trench line, a bunker
			# behind it and men in the open on its flank. Unless static, a
			# commander (FireMissionDemo) lays the 155s open over the field, the
			# howitzer converged on the bunker and a linear sheaf on the trench.
			_woods(Vector3(-70, 0, 60), 9)
			_woods(Vector3(75, 0, 45), 7)
			_woods(Vector3(-60, 0, -125), 8)
			_trench_line(Vector3(-30, 0, -88), Vector3(30, 0, -88), 1)
			_spawn("bunker", Vector3(8, 0, -112), PI, 1)
			_spawn("sandbags", Vector3(-48, 0, -66), 0.2, 1)
			var pit := _spawn("mortar_pit", Vector3(0, 0, 40), 0.0, 0)
			r.spawn_squad("rifle_squad", 0, a, Vector3(4, 0, 44))
			r.spawn_squad("mortar_team", 0, a, Vector3(-22, 0, 36))
			var how: Vehicle = world.spawn("vehicle", {"vkind": "scorcher", "team": 0, "owner": a, "pos": Vector3(34, 0, 62), "yaw": 0.0})
			how.order_stop()
			how.set_standing("roe", 2)
			world.terrain.tick(1 << 30)
			for i in 3:
				var dq := r.spawn_squad("fighter_cell", 1, b, Vector3(-20 + i * 20, 0, -94))
				dq.order_defend(Vector3(-20 + i * 20, 0, -88), Vector3(0, 0, 1))
			var fq := r.spawn_squad("fighter_cell", 1, b, Vector3(-50, 0, -70))
			fq.order_defend(Vector3(-50, 0, -70), Vector3(0, 0, 1))
			if not world.settings.get("static", false):
				var demo := FireMissionDemo.new()
				demo.setup(world, pit, how, fq)
				world.add_child(demo)
		"cram":
			# counter-rocket, artillery and mortar guns: a Praetorian gun truck
			# guards a squad's position while the Rebels' off-map mortars, the
			# Coalition's own 155s turned on it (a drill), a rocket barrage and a
			# rocket truck's ripple come down on it, until its drums are empty and
			# an ammo truck comes up; across the field a Kashtan guards a fighter
			# cell against a mortar barrage of its own. (static: nothing is fired
			# but what a test orders; the rocket truck is in range of the position.)
			var gun: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_cram", "team": 0, "owner": a, "pos": Vector3(0, 0, 12), "yaw": 0.0})
			var kash: Vehicle = world.spawn("vehicle", {"vkind": "tempest_cram", "team": 1, "owner": b, "pos": Vector3(170, 0, -150), "yaw": PI})
			var ammo: Vehicle = world.spawn("vehicle", {"vkind": "hemtt_ammo", "team": 0, "owner": a, "pos": Vector3(0, 0, 80), "yaw": 0.0})
			var mrl: Vehicle = world.spawn("vehicle", {"vkind": "zamak_mrl", "team": 1, "owner": b, "pos": Vector3(-60, 0, -190), "yaw": PI})
			for cv: Vehicle in [gun, kash, ammo, mrl]:
				cv.order_stop()
				cv.set_standing("roe", 2)
			var held := r.spawn_squad("rifle_squad", 0, a, Vector3(0, 0, -6))
			held.order_defend(Vector3(0, 0, -6), Vector3(0, 0, -1))
			var cell := r.spawn_squad("fighter_cell", 1, b, Vector3(170, 0, -135))
			cell.order_defend(Vector3(170, 0, -135), Vector3(0, 0, 1))
			if not world.settings.get("static", false):
				# [when, which support, whose, where]
				var fire := [
					[3.0, "mortars", 1, Vector3(0, 0, -8)],
					[6.0, "mortars", 0, Vector3(170, 0, -132)],
					[14.0, "artillery", 1, Vector3(0, 0, -18)],
					[26.0, "barrage", 1, Vector3(0, 0, -22)],
				]
				for fm: Array in fire:
					world.timer(float(fm[0]), true, true).timeout.connect(func() -> void:
						if is_instance_valid(world) and world.winner < 0:
							world.rules._launch(String(fm[1]), int(fm[2]), fm[3], Vector3(0, 0, 1) if int(fm[2]) == 1 else Vector3(0, 0, -1)))
				for mt: float in [36.0, 44.0]:
					world.timer(mt, true, true).timeout.connect(func() -> void:
						if is_instance_valid(world) and is_instance_valid(mrl) and not mrl.gone:
							mrl.fire_queue.append(Vector3(0, 0, -16))
							mrl.arty_t = minf(mrl.arty_t, world.time))
				world.timer(56.0, true, true).timeout.connect(func() -> void:
					if is_instance_valid(world) and is_instance_valid(ammo) and not ammo.gone:
						ammo.order_move(Vector3(6, 0, 22)))
		_:
			push_error("Unknown scenario: %s" % sname)
	r.rebuild_network(0)
	r.rebuild_network(1)


## A machine gunner for a scenario's emplacement, already on the gun.
func _crew(st: Structure, owner: int) -> void:
	var ut := "pkm" if st.team == 1 else "mg_gunner"
	var s: Soldier = world.spawn("soldier", {"utype": ut, "team": st.team, "owner": owner, "pos": st.mount_pos() * Vector3(1, 0, 1), "yaw": st.yaw})
	s.start_man(st)


func _trench_line(a: Vector3, b: Vector3, team: int, zig := true) -> void:
	for it: Variant in TrenchNet.layout(a, b, zig):
		_spawn("trench", it[0], it[1], team, {"size": Vector3(it[2], 3.0, 3.2)})


func _spawn(kind: String, pos: Vector3, yaw: float, team: int, extra := {}) -> Structure:
	pos.y += world.terrain.landform.height(pos)
	var props := {"skind": kind, "pos": pos, "yaw": yaw, "team": team}
	props.merge(extra, true)
	var st: Structure = world.spawn("structure", props)
	_place([Vector2(pos.x, pos.z), st.foot, yaw])
	return st


func _foot_of(kind: String, extra: Dictionary) -> Vector2:
	if extra.has("size"):
		var s: Vector3 = extra.size
		return Vector2(s.x * 0.5, s.z * 0.5)
	match kind:
		"wreck":
			return Vector2(1.9, 3.3)
		"car":
			return Vector2(1.0, 2.2)
		"crates":
			return Vector2(1.3, 0.7)
		"tree":
			return Vector2(0.6, 0.6)
	if Defs.BUILDINGS.has(kind):
		var s2: Vector2 = Defs.BUILDINGS[kind].size
		return s2 * 0.5
	return Vector2(1, 1)


func _is_free(pos: Vector3, half: Vector2, yaw: float, margin := 0.6, use_clear := true, ground_tolerance := 0.35) -> bool:
	if not Defs.in_map(pos, 6.0):
		return false
	if not world.terrain.landform.fits(pos, half, yaw, ground_tolerance):
		return false
	if not world.water.is_empty():
		# not in the water, nor on a bridge
		var b := Basis(Vector3.UP, yaw)
		for o: Vector3 in [Vector3.ZERO, Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, -half.y)]:
			var q: Vector3 = pos + b * o
			if world.water.wet_at(q) or world.water.on_deck(q) or world.terrain.deform_at(q) < -0.3:
				return false
	var c := Vector2(pos.x, pos.z)
	if use_clear:
		var hl := half.length()
		for cl: Variant in _clear_big:
			if c.distance_to(cl[0]) < cl[1] + hl:
				return false
		# (the rest are no bigger than BIG: only those filed within reach can be in the way)
		var reach := hl + BIG + 1.0
		for gx in range(floori((c.x - reach) / GRID), floori((c.x + reach) / GRID) + 1):
			for gz in range(floori((c.y - reach) / GRID), floori((c.y + reach) / GRID) + 1):
				var a: Variant = _clear_at.get(Vector2i(gx, gz))
				if a == null:
					continue
				for cl: Variant in a:
					if c.distance_to(cl[0]) < cl[1] + hl:
						return false
	var h := half + Vector2(margin, margin)
	for p: Variant in _placed_big:
		if c.distance_to(p[0]) > h.length() + p[1].length() + 1.0:
			continue
		if Defs.obb_overlap(c, h, yaw, p[0], p[1], p[2]):
			return false
	var reach2 := h.length() + BIG + 2.0
	for gx in range(floori((c.x - reach2) / GRID), floori((c.x + reach2) / GRID) + 1):
		for gz in range(floori((c.y - reach2) / GRID), floori((c.y + reach2) / GRID) + 1):
			var a: Variant = _placed_at.get(Vector2i(gx, gz))
			if a == null:
				continue
			for p: Variant in a:
				if c.distance_to(p[0]) > h.length() + p[1].length() + 1.0:
					continue
				if Defs.obb_overlap(c, h, yaw, p[0], p[1], p[2]):
					return false
	return true


func _try(kind: String, pos: Vector3, yaw: float, team: int, extra := {}) -> Structure:
	if kind == "tree" and world.terrain.landform.height(pos) > world.terrain.landform.peak * 0.58 and world.terrain.landform.peak > 1.0:
		return null
	if kind == "tree" and String(world.settings.get("mission", "")) == "":
		var altitude := world.terrain.landform.height(pos) / maxf(1.0, world.terrain.landform.peak)
		var slope := world.terrain.slope_at(pos)
		var soil := _habitat(pos)
		if altitude > lerpf(0.43, 0.57, soil) or slope > 0.95 or (slope > 0.5 and soil < 0.5):
			return null
		if (altitude > 0.18 or slope > 0.28) and int(extra.get("variant", 0)) != 1:
			extra = extra.duplicate()
			extra["variant"] = 2
	var half := _foot_of(kind, extra)
	var tree_slope := kind == "tree" and String(world.settings.get("mission", "")) == ""
	if not _is_free(pos, half, yaw, 0.6, true, 0.7 if tree_slope else 0.35):
		return null
	return _spawn(kind, pos, yaw, team, extra)


func _wobble(pts: Array, a: Vector3, b: Vector3) -> void:
	var d := b - a
	var n := int(d.length() / 28.0)
	var side := d.normalized().cross(Vector3.UP)
	for k in range(1, n + 1):
		var t := float(k) / (n + 1)
		pts.append(a.lerp(b, t) + side * rng.randf_range(-7.0, 7.0))


## Catmull-Rom through the control points, a point every ~3 m.
func _smooth(pts: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	var n := pts.size()
	for i in n - 1:
		var p0: Vector3 = pts[maxi(i - 1, 0)]
		var p1: Vector3 = pts[i]
		var p2: Vector3 = pts[i + 1]
		var p3: Vector3 = pts[mini(i + 2, n - 1)]
		var k := maxi(1, int(p1.distance_to(p2) / 3.0))
		for j in k:
			var t := float(j) / k
			var t2 := t * t
			var t3 := t2 * t
			var p := 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)
			p.x = clampf(p.x, -(MapDims.HALF - 1.0), MapDims.HALF - 1.0)
			p.z = clampf(p.z, -(MapDims.HALF + 6.0), MapDims.HALF + 6.0)
			out.append(Vector3(p.x, 0, p.z))
	out.append(pts[n - 1])
	return out


## A roofless house of wall sections, its front (door) towards the street.
## Returns false if there's no room.
## (`barn`: a farm's barn, weatherboarded under a sheet roof with a bare
## floor; it draws the same random numbers as a house.)
## `plan` (TownGen._plan) makes more of it: "storeys" 2 for a floor over the
## ground floor (drawn with the roof: BuildingStoreys), "wing" [first bay,
## bays, depth, flat] for a wing out of the back over whole bays of the back
## wall, its walls and roof drawn from the plan's own "seed". Where the wing
## went is left in it as "built_wing" [centre, half size, yaw], so the yard
## keeps clear of it.
## A house in a terrace (TownGen._terrace: "terrace" in its plan) stands
## shoulder to shoulder with its neighbours: it takes up no more than its own
## width, its door is in its front, and "party" (1: the -x end, 2: the +x end)
## says which of its ends it shares. The neighbour already built there has
## laid that wall ("shared": it isn't laid twice); an end it shares with the
## next one along is laid blind, no window or door in it. Its roof is told
## (Structure party), so the storeys over it are blind there too and the roof
## has a gable on it, not a hip.
func _house(c: Vector3, w: float, d: float, axis: float, street_side: float, yard := true, ruin_p := 0.35, entrances: Array[Vector3] = [], barn := false, plan := {}) -> bool:
	var half := Vector2(w * 0.5 + 0.3, d * 0.5 + 0.3)
	var terrace: bool = plan.get("terrace", false)
	if terrace:
		half = Vector2(w * 0.5, d * 0.5 + 0.1)
		if not _is_free(c, Vector2(w * 0.5 - 0.1, d * 0.5 + 0.1), axis, 0.0):
			return false
	elif not _is_free(c, half, axis, 1.0):
		return false
	var party: int = plan.get("party", 0)
	var shared: int = plan.get("shared", 0)
	var b := Basis(Vector3.UP, axis)
	# the wing: the bays of the back wall it spans are laid as they always
	# were (the same random numbers), only out at its far end; its sides, its
	# floor and its roof come after everything else on the map, so nothing
	# else is numbered differently
	var wing: Array = plan.get("wing", [])
	var bays := maxi(1, int(round(w / 2.8)))
	var bay := w / bays
	var wk0 := 0
	var wk := 0
	var wd := 0.0
	var wc := c
	if not wing.is_empty() and street_side > 0.0 and not barn:
		wk0 = wing[0]
		wk = wing[1]
		wd = wing[2]
		wc = c + b * Vector3(-w * 0.5 + (wk0 + wk * 0.5) * bay, 0, d * 0.5 + wd * 0.5)
		if wk < 1 or wk0 + wk > bays or wd < 2.0 or not _is_free(wc, Vector2(wk * bay * 0.5 + 0.3, wd * 0.5 + 0.3), axis, 0.6):
			wk = 0
	var color := rng.randi() % Structure.HOUSE_COLORS.size()
	if barn:
		# (the weatherboarded material, in one of its three colours)
		color = BuildingMaterials.HOUSE.size() - 1 + BuildingMaterials.HOUSE.size() * (color % 3)
	else:
		# which of its material's three colours (BuildingMaterials.house_color),
		# from a stream of its own seeded from where the house is, so the map's
		# random numbers stay as they were
		var paint := RandomNumberGenerator.new()
		paint.seed = int(absf(c.x) * 13.0) * 7919 + int(absf(c.z) * 13.0) * 31 + 7
		color += BuildingMaterials.HOUSE.size() * (paint.randi() % 3)
	plan["color"] = color  # (for what dresses the house from outside: a shop's fascia)
	var ruined := rng.randf() < ruin_p
	# the door: in the front, mostly, else in one end (drawn here, before the
	# floor, so a barn's floor knows where it is: what's in a barn keeps clear
	# of its doorway)
	var door_side := 0 if street_side > 0 else 1
	if rng.randf() < 0.3:
		door_side = 2 + rng.randi() % 2
	# a shop's front is its windows and its door, all on the street (decided
	# after the draws above, so the map's random numbers stay as they were)
	var shopfront: bool = plan.get("shop", false) and street_side > 0.0 and not barn
	if shopfront or terrace:
		door_side = 0
	# (a ruin's floor is marked, so it's drawn with the roof fallen in on it;
	# a barn's, so it's bare and strewn with straw, and fitted out as a barn)
	# (a shop's, so it's fitted out as one: TownGen._plan)
	var fp := {"size": Vector3(w, 0.06, d), "variant": 1 if ruined else (2 if barn else (3 if plan.get("shop", false) else 0))}
	if (barn or plan.get("shop", false)) and not ruined:
		fp["entry"] = door_side
	_spawn("floor", c, axis, -1, fp)
	_unplace_last()
	_place([Vector2(c.x, c.z), half, axis])
	if wk > 0:
		_place([Vector2(wc.x, wc.z), Vector2(wk * bay * 0.5 + 0.3, wd * 0.5 + 0.3), axis])
		plan["built_wing"] = [Vector2(wc.x, wc.z), Vector2(wk * bay * 0.5, wd * 0.5), axis]
	# four walls: front faces the street
	var sides := [
		[Vector3(0, 0, -d * 0.5), w, 0.0],
		[Vector3(0, 0, d * 0.5), w, 0.0],
		[Vector3(-w * 0.5, 0, 0), d - 0.4, PI * 0.5],
		[Vector3(w * 0.5, 0, 0), d - 0.4, PI * 0.5],
	]
	# every wall stands at the house's own level (its middle's ground, as the
	# floor and roof do), so on a slope none pokes up through the roof; the
	# foundation under each (Structure) fills the downhill side
	var level := world.terrain.landform.height(c)
	for si in 4:
		var s: Array = sides[si]
		var length: float = s[1]
		var segs := maxi(1, int(round(length / 2.8)))
		var seg_len := length / segs
		var door_i := rng.randi() % segs if si == door_side else -1
		# (an end shared with a neighbour: laid once, by whichever is built first)
		var end_bit := 1 if si == 2 else (2 if si == 3 else 0)
		if (shared & end_bit) != 0:
			continue
		var blind := (party & end_bit) != 0
		for k in segs:
			var local_off := (k + 0.5) * seg_len - length * 0.5
			var lp: Vector3 = s[0] + (Vector3(local_off, 0, 0) if s[2] == 0.0 else Vector3(0, 0, local_off))
			if si == 1 and k >= wk0 and k < wk0 + wk:
				lp.z += wd  # (out at the wing's far end)
			var wp: Vector3 = c + b * lp
			# turned so the wall's local +z faces out of the house (the model
			# dresses that face: sills, frames, shutters, the door step)
			var yaw: float = axis + s[2] + (PI if si == 0 or si == 2 else 0.0)
			if ruined and rng.randf() < 0.3:
				if rng.randf() < 0.6:
					# (its size.y the house's colour index one up: the heap
					# is of what the house was built of, see Structure._rubble_of)
					world.spawn("structure", {"skind": "rubble", "pos": wp, "yaw": yaw + rng.randf_range(-0.2, 0.2), "size": Vector3(seg_len * 0.9, float(color) + 1.0, 1.2)})
				continue
			var variant := 0
			if k == door_i:
				variant = 2
				entrances.append(wp)
			elif seg_len > 2.0 and rng.randf() < 0.5:
				variant = 1
			if blind:
				variant = 0
			if shopfront and si == 0 and variant != 2:
				variant = 3  # (a display window: see Structure)
				world.stat("shop_window")
			if si == 1 and wk > 0 and k == wk0 + (wk >> 1):
				# the wing's back door, out to the garden (a way in for whoever
				# clears it, as the front door is for the house)
				variant = 2
				entrances.append(wp)
			# most front doors are shut (decided from where it stands: the map's
			# random numbers stay as they were)
			var shut := variant == 2 and (doors_shut == 1 or (doors_shut < 0 and posmod(int(absf(wp.x) * 7.3 + absf(wp.z) * 13.1), 10) < 7))
			# (a ruin's lamps are long out; a shop's walls are fitted out as a
			# shop's inside)
			var wall := {"skind": "house_wall", "pos": Vector3(wp.x, level, wp.z), "yaw": yaw, "variant": variant, "size": Vector3(seg_len, float(color), 0.4), "door": shut, "dark": ruined}
			if plan.get("shop", false) and not barn:
				wall["shop"] = true
			# (the long walls run across the corners: their end bays close and
			# dress them; where a wing stands out from the back, the bays at the
			# ends of its far wall close its corners instead. Wall +x runs with
			# the house's on the back, against it on the front. An end it
			# shares in a terrace is no corner: the front runs on into the
			# next house's.)
			if si < 2:
				var ends := 0
				if si == 1 and k >= wk0 and k < wk0 + wk:
					if k == wk0:
						ends |= 1
					if k == wk0 + wk - 1:
						ends |= 2
				else:
					if k == 0 and (party & 1) == 0:
						ends |= 1 if si == 1 else 2
					if k == segs - 1 and (party & 2) == 0:
						ends |= 2 if si == 1 else 1
				if ends > 0:
					wall["ends"] = ends
			world.spawn("structure", wall)
	# a roof on every house still standing: tiled and pitched, or flat (over
	# a storey above the ground floor, where it has one)
	var flat := false
	var roof_id := 0
	if not ruined:
		flat = plan.get("flat", false) or (rng.randf() < 0.4 and not plan.get("pitched", false))
		var eaves := BuildingStoreys.GROUND + (BuildingStoreys.STOREY * (int(plan.get("storeys", 1)) - 1) if not barn else 0.0)
		var roof := {"skind": "roof", "pos": c, "yaw": axis, "size": Vector3(w, eaves, d), "variant": color * 2 + (1 if flat and not barn else 0)}
		if party > 0:
			roof["party"] = party
		roof_id = world.spawn("structure", roof).eid
		# a ladder up the back wall to a flat roof, now and then (Vantage):
		# with the late pieces, so nothing else's numbering moves
		if flat and not barn and String(world.settings.get("scenario", "")) == "" and Vantage.roof_gets_ladder(c, eaves, w, d):
			_late.append({"skind": "roof_ladder", "pos": c, "yaw": axis, "size": Vector3(w, eaves, d)})
	if not ruined and int(plan.get("storeys", 1)) > 1 and not barn:
		world.stat("house_two_storeys")
	if wk > 0:
		world.stat("house_wing")
		_wing(c, b, axis, w, d, wk0, wk, bays, wd, level, color, ruined, flat or bool(wing[3]), int(plan.get("seed", 0)), roof_id)
	if rng.randf() < 0.5:
		var ip := c + b * Vector3(rng.randf_range(-w * 0.25, w * 0.25), 0, rng.randf_range(-d * 0.2, d * 0.2))
		var crate_yaw := axis + rng.randf_range(-0.4, 0.4)
		# Shops and barns already have fitted stock and equipment. A separate
		# solid cover crate here could intersect their shelving or hay stacks.
		# Still draw its placement so later map generation keeps the same seed.
		if ruined or (not barn and not plan.get("shop", false)):
			world.spawn("structure", {"skind": "crates", "pos": ip, "yaw": crate_yaw, "variant": 0})
	if ruined and rng.randf() < 0.6:
		var ip2 := c + b * Vector3(rng.randf_range(-w * 0.25, w * 0.25), 0, rng.randf_range(-d * 0.25, d * 0.25))
		world.spawn("structure", {"skind": "rubble", "pos": ip2, "yaw": rng.randf() * TAU, "size": Vector3(2.2, 0, 1.4)})
	# yard wall behind the house
	if yard and rng.randf() < 0.55:
		var back := -street_side
		var yc := c + b * Vector3(0, 0, back * (d * 0.5 + 5.0))
		var segs2 := int(w / 4.0)
		for k in segs2:
			if rng.randf() < 0.25:
				continue
			var lp2 := Vector3((k + 0.5) * 4.0 - segs2 * 2.0, 0, 0)
			_try("low_wall", yc + b * lp2, axis, -1, {"size": Vector3(4.0, 1.0, 0.5), "variant": 0 if rng.randf() < 0.7 else 2})
	return true



## What's spawned after everything else on the map (a house's wing: see
## _house), so all the rest keeps the numbers, and the looks, it had.
var _late: Array[Dictionary] = []


func _spawn_late() -> void:
	for props in _late:
		world.spawn("structure", props)
	_late.clear()


## A house's wing out of its back over bays `k0` to `k0 + n` of the back wall
## (each `bay` long, of `bays`), `wd` deep: its side walls (from the corner of
## the house where it's flush with an end, else from the back wall), its
## floor and its roof (flat, or pitched like the house's: its looks from the
## house's roof, `roof_id`), all at the house's `level`. Its far end is the
## bays it spans, already laid by _house.
func _wing(c: Vector3, b: Basis, axis: float, w: float, d: float, k0: int, n: int, bays: int, wd: float, level: float, color: int, ruined: bool, flat: bool, rng_seed: int, roof_id: int) -> void:
	var pr := RandomNumberGenerator.new()
	pr.seed = rng_seed
	var bay := w / bays
	var x0 := -w * 0.5 + k0 * bay
	var x1 := x0 + n * bay
	for e in 2:
		var x := x0 if e == 0 else x1
		var flush := (e == 0 and k0 == 0) or (e == 1 and k0 + n == bays)
		var z0 := d * 0.5 - 0.2 if flush else d * 0.5 + 0.2
		var z1 := d * 0.5 + wd - 0.2
		var length := z1 - z0
		var segs := maxi(1, int(round(length / 2.8)))
		var seg_len := length / segs
		var yaw := axis + PI * 0.5 + (PI if e == 0 else 0.0)
		for k in segs:
			var wp := c + b * Vector3(x, 0, z0 + (k + 0.5) * seg_len)
			if ruined and pr.randf() < 0.3:
				if pr.randf() < 0.6:
					_late.append({"skind": "rubble", "pos": Vector3(wp.x, level, wp.z), "yaw": yaw + pr.randf_range(-0.2, 0.2), "size": Vector3(seg_len * 0.9, float(color) + 1.0, 1.2)})
				continue
			var variant := 1 if seg_len > 2.0 and pr.randf() < 0.5 else 0
			_late.append({"skind": "house_wall", "pos": Vector3(wp.x, level, wp.z), "yaw": yaw, "variant": variant, "size": Vector3(seg_len, float(color), 0.4), "door": false, "dark": ruined})
	var wc := c + b * Vector3((x0 + x1) * 0.5, 0, d * 0.5 + wd * 0.5)
	_late.append({"skind": "floor", "pos": Vector3(wc.x, level, wc.z), "yaw": axis, "team": -1, "size": Vector3(x1 - x0, 0.06, wd), "variant": 1 if ruined else 0})
	if not ruined:
		_late.append({"skind": "roof", "pos": Vector3(wc.x, level, wc.z), "yaw": axis, "size": Vector3(x1 - x0, BuildingStoreys.GROUND, wd), "variant": color * 2 + (1 if flat else 0), "look": roof_id})


## A parish church at `c` (its length `size.z` along `axis`, its west tower
## to -z): the tower (Structure "church", its ground stage the west porch),
## the nave and the chancel built as a house is - a floor (variant 3:
## flagstones, pews, the pulpit, the altar), house walls in the church's
## stone (`ci`) laid by ChurchModel.walls with a door at the west end,
## under the tower, and one in the south side, and a roof each that draws
## the walls on up to the eaves; the south porch's dwarf walls are low walls.
## Men go in by either door and fight from the windows, and the roofs lift
## off for them as a house's does. False if there's no room.
func _church(c: Vector3, axis: float, ci: int, size: Vector3) -> bool:
	var half := Vector2(size.x * 0.5 + ChurchModel.PORCH.y + 0.5, size.z * 0.5 + 0.6)
	if not _is_free(c, half, axis, 0.6):
		return false
	var b := Basis(Vector3.UP, axis)
	var level := world.terrain.landform.height(c)
	var at := func(z: float) -> Vector3:
		var p: Vector3 = c + b * Vector3(0, 0, z)
		return Vector3(p.x, level, p.z)
	var z0 := -size.z * 0.5
	var tw := ChurchModel.TOWER
	var cl := ChurchModel.CHANCEL
	var nl := size.z - tw - cl
	var cw := size.x - 2.4
	world.spawn("structure", {"skind": "church", "pos": at.call(z0 + tw * 0.5), "yaw": axis, "size": Vector3(tw, ChurchModel.TOWER_H, tw), "variant": ci})
	for body: Array in [[z0 + tw + nl * 0.5, size.x, nl, size.y - 0.3, false], [size.z * 0.5 - cl * 0.5, cw, cl, size.y - 1.5, true]]:
		var bc: Vector3 = at.call(body[0])
		world.spawn("structure", {"skind": "floor", "pos": bc, "yaw": axis, "size": Vector3(body[1], 0.06, body[2]), "variant": 3})
		for e: Array in ChurchModel.walls(body[1], body[2], body[4]):
			var p: Vector2 = e[0]
			var wp := bc + b * Vector3(p.x, 0, p.y)
			# its doors shut, as most houses' are (or as the scenario has them)
			var shut := int(e[3]) == 2 and doors_shut != 0 and (doors_shut == 1 or posmod(int(absf(wp.x) * 7.3 + absf(wp.z) * 13.1), 10) < 7)
			world.spawn("structure", {"skind": "house_wall", "pos": Vector3(wp.x, level, wp.z), "yaw": axis + float(e[1]), "variant": e[3],
				"size": Vector3(e[2], float(ci), 0.4), "door": shut})
			# the south porch's dwarf walls, either side of its mouth
			var porch := ChurchModel.porch_plan(e)
			if not porch.is_empty():
				var pb := Basis(Vector3.UP, float(porch[1]))
				for sx: float in [-1.0, 1.0]:
					var q: Vector2 = porch[0]
					var pp := bc + b * (Vector3(q.x, 0, q.y) + pb * Vector3(sx * (ChurchModel.PORCH.x * 0.5 - 0.25), 0, 0))
					world.spawn("structure", {"skind": "low_wall", "pos": Vector3(pp.x, level, pp.z), "yaw": axis + float(porch[1]) + PI * 0.5, "team": -1,
						"size": Vector3(ChurchModel.PORCH.y, 0.9, 0.5), "variant": 0})
		world.spawn("structure", {"skind": "roof", "pos": bc, "yaw": axis, "size": Vector3(body[1], body[3], body[2]), "variant": ci * 2})
	_place([Vector2(c.x, c.z), half - Vector2(0.3, 0.3), axis])
	world.stat("church")
	return true


## A radar mast on the highest open ground clear of the town and the bases
## (Vantage: a man up it sees across the valley). Its own generator, so the
## rest of the map lies as it did.
func _radar_site(town: Vector3, bases: Array) -> void:
	var rr := RandomNumberGenerator.new()
	rr.seed = int(world.settings.get("seed", 1)) * 6151 + 313
	var half := MapDims.HALF
	var best := Vector3.INF
	var best_h := -INF
	for i in 80:
		var p := TrenchNet.snap_pos(Vector3(rr.randf_range(-(half - 40.0), half - 40.0), 0, rr.randf_range(-(half - 70.0), half - 70.0)))
		if Defs.flat(p - town).length() < 110.0:
			continue
		var near_base := false
		for b: Vector3 in bases:
			if Defs.flat(p - b).length() < 70.0:
				near_base = true
				break
		if near_base:
			continue
		var h := world.terrain.landform.height(p)
		if h > best_h and _is_free(p, Vector2(3.2, 3.2), 0.0, 0.6, true, 0.9):
			best_h = h
			best = p
	if best == Vector3.INF:
		return
	_spawn("radar", best, TrenchNet.snap_yaw(rr.randf() * TAU), -1, {"size": Vector3(5.6, 17.0, 5.6)})
	world.stat("radar_site")


func _hedgerow() -> void:
	# field walls run on the same 1 m / 45 degree grid as everything built
	var p := TrenchNet.snap_pos(Vector3(rng.randf_range(-(MapDims.HALF - 18.0), MapDims.HALF - 18.0), 0, rng.randf_range(-(MapDims.HALF - 53.0), MapDims.HALF - 53.0)))
	var yaw := TrenchNet.snap_yaw(rng.randf() * PI)
	if rng.randf() < 0.6:
		yaw = 0.0 if rng.randf() < 0.5 else PI * 0.5
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	var n := rng.randi_range(4, 10)
	var variant := 1 if rng.randf() < 0.55 else 0
	for i in n:
		if rng.randf() < 0.12:
			continue
		var c := p + dir * (i - n * 0.5) * 4.0
		_try("low_wall", c, yaw, -1, {"size": Vector3(4.0, 1.0, 0.5), "variant": variant})


func _crate_cluster(c: Vector3) -> void:
	for i in rng.randi_range(1, 4):
		var p := c + Vector3(rng.randf_range(-3, 3), 0, rng.randf_range(-3, 3))
		_try("crates", p, rng.randf() * TAU, -1, {"variant": rng.randi() % 2})


func _old_position(c: Vector3) -> void:
	c = TrenchNet.snap_pos(c)
	var yaw := TrenchNet.snap_yaw(rng.randf_range(-0.4, 0.4) + (0.0 if rng.randf() < 0.7 else PI * 0.5))
	var dir := Vector3(cos(yaw), 0, -sin(yaw))
	if rng.randf() < 0.5:
		var n := rng.randi_range(2, 4)
		var items := TrenchNet.layout(c, c + dir * n * 6.0, rng.randf() < 0.6)
		for it: Variant in items:
			if not _is_free(it[0], Vector2(float(it[2]) * 0.5 + TrenchNet.HALF_W, 1.6), it[1]):
				return
		for it: Variant in items:
			_spawn("trench", it[0], it[1], -1, {"size": Vector3(it[2], 3.0, 3.2)})
	else:
		for i in rng.randi_range(2, 4):
			_try("sandbags", c + dir * i * 4.2, yaw, -1)
		_try("sandbags", c - dir * 2.5 + dir.cross(Vector3.UP) * 2.0, yaw + PI * 0.5, -1)


## Connected conifer stands establish the scale of cliffs without filling the valley roads.
func _foothill_woods(area: float) -> void:
	var remaining := mini(6, ceili(area * 3.0))
	var budget := remaining * 32
	for attempt in int(80 * area):
		if remaining <= 0 or budget <= 0:
			break
		var c := Vector3(rng.randf_range(-MapDims.HALF + 45, MapDims.HALF - 45), 0, rng.randf_range(-MapDims.HALF + 45, MapDims.HALF - 45))
		var h := world.terrain.landform.height(c)
		var slope := world.terrain.slope_at(c)
		if h < 6.0 or h > world.terrain.landform.peak * 0.54 or slope < 0.12 or slope > 0.85 or _habitat(c) < 0.45:
			continue
		var along := _contour(c)
		var planted := 0
		for tree in mini(32, budget):
			var angle := rng.randf() * TAU
			var radius := sqrt(rng.randf()) * 36.0
			var p := c + along * cos(angle) * radius + along.cross(Vector3.UP) * sin(angle) * radius * 0.45
			if _try("tree", p, 0.0, -1, {"variant": 2}) != null:
				planted += 1
				budget -= 1
		if planted >= 12:
			world.key_points.append({"pos": c, "kind": "woods"})
			remaining -= 1


## The farmhouse of the "paradrop" scenario (a drop called onto its roof must
## come down round it: tests/paradrop.test.mjs).
const PARA_HOUSE := Vector3(-10, 0, -66)


func _woods(c: Vector3, n: int) -> void:
	var alpine := String(world.settings.get("mission", "")) == "" and world.terrain.landform.peak > 1.0
	if n >= 9 and not alpine:
		world.key_points.append({"pos": c, "kind": "woods"})
	var planted := 0
	var along := _contour(c) if alpine else Vector3.RIGHT
	for i in n:
		var p := c + along * rng.randf_range(-28 if alpine else -11, 28 if alpine else 11) + along.cross(Vector3.UP) * rng.randf_range(-11, 11)
		if alpine and _habitat(p) < 0.38:
			continue
		if biome == Biomes.STEPPE and _habitat(p) < 0.55:
			continue  # (on the steppe trees grow only down in the gullies, out of the wind)
		if _try("tree", p, 0.0, -1, _tree_kind()) != null:
			planted += 1
	if alpine and planted >= 9:
		world.key_points.append({"pos": c, "kind": "woods"})


## The pine forest itself: great unbroken stands, crown to crown, over half
## the country, broken by clearings, the fields and the town's ground, with a
## ragged edge where they meet the open (one noise, so the stands have shape:
## a stand is a block of forest, not a scatter of trees).
func _forest_blocks(tg: TownGen, area: float) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = rng.randi()
	noise.frequency = 1.0 / 260.0
	noise.fractal_octaves = 3
	var town := tg.rect.grow(45.0)
	var step := 7.5
	var budget := int(5200 * area)
	var half := MapDims.HALF - 10.0
	var z := -half
	while z < half and budget > 0:
		var x := -half
		while x < half and budget > 0:
			# (anywhere in its cell: no rows to see from above)
			var p := Vector3(x + rng.randf_range(-3.75, 3.75), 0.0, z + rng.randf_range(-3.75, 3.75))
			x += step
			var n := noise.get_noise_2d(p.x, p.z)
			# (thinning out over the last few metres of a stand's edge)
			if n < -0.08 or (n < 0.0 and rng.randf() > (n + 0.08) / 0.08):
				continue
			if town.has_point(Vector2(p.x, p.z)):
				continue
			var k: int = world.terrain.base[world.terrain.idx_of(p)]
			if k != TerrainMap.GROUND and k != TerrainMap.MUD and k != TerrainMap.WOODS:
				continue
			if _try("tree", p, 0.0, -1, _tree_kind()) != null:
				budget -= 1
		z += step


## What kind of tree a wood plants in this country: as everywhere (a third of
## them pines, by each tree's id), but in the pine forest nearly all are tall
## forest spruces, whose crowns close overhead, with the odd birch or oak.
## (Elsewhere it draws nothing, so the valley's woods come out as they
## always have.)
func _tree_kind() -> Dictionary:
	if biome != Biomes.FOREST:
		return {}
	return {"variant": 3 if rng.randf() < Biomes.FOREST_PINES else 0}


func _contour(p: Vector3) -> Vector3:
	var land := world.terrain.landform
	var along := Vector3(land.height(p + Vector3.FORWARD * 8) - land.height(p + Vector3.BACK * 8), 0, land.height(p + Vector3.RIGHT * 8) - land.height(p + Vector3.LEFT * 8))
	return along.normalized() if along.length_squared() > 0.01 else Vector3.RIGHT


## Bowls retain soil and moisture; exposed convex ribs support less vegetation.
static func habitat(slope: float, concavity: float, aspect: float) -> float:
	return clampf(0.52 + concavity * 0.045 + aspect * 0.18 - slope * 0.14, 0.0, 1.0)


func _habitat(p: Vector3) -> float:
	var land := world.terrain.landform
	var north := land.height(p + Vector3(0, 0, -24))
	var south := land.height(p + Vector3(0, 0, 24))
	var east := land.height(p + Vector3(24, 0, 0))
	var west := land.height(p + Vector3(-24, 0, 0))
	var concavity := (north + south + east + west) * 0.25 - land.height(p)
	return habitat(world.terrain.slope_at(p), concavity, clampf((north - south) / 48.0, -1.0, 1.0))


## Low, passable scrub and stones use the replicated, chunk-batched dressing list.
static func alpine_dressing(altitude: float, slope: float, moisture: float) -> String:
	if altitude > 0.7 or slope > 1.1:
		return ""
	if altitude > 0.46 or slope > 0.48 or moisture < 0.35:
		return "alpine_stones"
	return "alpine_scrub"


func _alpine_scatter(entries: Array, area: float) -> void:
	var scatter := RandomNumberGenerator.new()
	scatter.seed = int(world.settings.get("seed", 1)) + 8317
	var budget := mini(1200, int(area * 65))
	for attempt in budget * 5:
		if budget <= 0:
			break
		var p := Vector3(scatter.randf_range(-MapDims.HALF + 8, MapDims.HALF - 8), 0, scatter.randf_range(-MapDims.HALF + 8, MapDims.HALF - 8))
		var h := world.terrain.landform.height(p)
		var patch := _habitat(p)
		if h < 2.0 or scatter.randf() > 0.25 + patch * 0.65 or not _is_free(p, Vector2(0.35, 0.35), 0.0, 1.8):
			continue
		var kind := alpine_dressing(h / maxf(1.0, world.terrain.landform.peak), world.terrain.slope_at(p), patch)
		if kind == "":
			continue
		p.y = h - 0.08
		entries.append([kind, p, scatter.randf() * TAU, scatter.randf_range(0.7, 1.4)])
		budget -= 1
