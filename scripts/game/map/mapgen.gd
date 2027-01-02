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


## Small hand-built test setups used by automated checks (--scenario=NAME):
## TestScenarios lays them out.
func scenario(sname: String) -> void:
	TestScenarios.new(self).lay_out(sname)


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
		if plan.get("rendered", false):
			color -= color % BuildingMaterials.HOUSE.size()  # (mud and plaster, never brick: a desert village)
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
