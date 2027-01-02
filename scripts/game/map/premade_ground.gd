class_name PremadeGround
extends RefCounted
## Lays a premade battlefield (PremadeMap) out on the server, in the order
## MapGen.generate lays a generated one: the HQs, the water, the roads and
## their bridges, the ground under them, the town and villages, the
## countryside, the forces. Everything placed comes from the map's file;
## what's left to chance draws on the map's own seed, not the battle's, so
## the place is the same whichever battle is fought on it.


static func lay(mg: MapGen, def: Dictionary) -> void:
	var world := mg.world
	var r := world.rules
	var half := MapDims.HALF
	var k := half / 128.0
	var area := k * k
	# the map's own random numbers: the battle's are left for the battle
	var own := RandomNumberGenerator.new()
	own.seed = int(def.get("seed", 1))
	mg.rng = own
	world.terrain.hold_nav()
	# the HQs at their edges and the starting FOBs ahead of them: the south's
	# as the file has them, the north's its pair
	var mirror := bool(def.get("mirror", false))
	var hq := Vector3(float(def.get("hq_x", 0.0)), 0, half - 12.0)
	var fob := PremadeMap.v3(def.get("fob", [0.0, half - 42.0]))
	var d0 := mg._spawn("depot", hq, 0.0, 0)
	var d1 := mg._spawn("depot", _other(hq, mirror), PI, 1)
	r.depots = [d0, d1]
	var f0 := mg._spawn("fob", fob, 0.0, 0, {"sname": r.next_fob_name(0), "supply": float(Defs.START_SUPPLY)})
	var f1 := mg._spawn("fob", _other(fob, mirror), PI, 1, {"sname": r.next_fob_name(1), "supply": float(Defs.START_SUPPLY)})
	r.register_start_fob(f0)
	r.register_start_fob(f1)
	mg._fobs = [f0, f1]
	for st: Structure in [d0, d1, f0, f1]:
		st.seen_mask = 3
	for p: Vector3 in [d0.position, d1.position]:
		mg._keep_clear([Vector2(p.x, p.z), 26.0])
	for f: Structure in [f0, f1]:
		mg._keep_clear([Vector2(f.position.x, f.position.z), 30.0])
	for t in 2:
		var a: Vector3 = [d0, d1][t].position
		var b: Vector3 = [f0, f1][t].position
		for i in 5:
			var p := a.lerp(b, i / 4.0)
			mg._keep_clear([Vector2(p.x, p.z), 10.0])

	await world._breathe("Surveying the rivers", 0.18)
	if world.abandoned:
		return
	_water(mg, def)
	await world._breathe("Laying out the town", 0.26)
	if world.abandoned:
		return
	# the towns: the first is the map's town proper (its countryside, its
	# villages, its church); any more are districts of their own street grids
	var towns: Array[TownGen] = []
	var roads := []
	# (where the roads end: a city keeps the streets they come in to)
	var ends: Array[Vector3] = []
	for rd: Dictionary in def.get("roads", []):
		var rp: PackedVector2Array = rd.pts
		for q: Vector2 in [rp[0], rp[rp.size() - 1]]:
			ends.append(Vector3(q.x, 0, q.y))
	for td: Dictionary in def.get("towns", []):
		var t := TownGen.new(mg)
		t.taper = bool(td.get("taper", true))
		var tb: Array = td.get("blocks", [1, 1])
		t.plan_grid(TrenchNet.snap_pos(Vector3(td.c.x, 0, td.c.y)), Vector2i(int(tb[0]), int(tb[1])), td.get("drop", []), ends)
		roads.append_array(t.grid_roads())
		towns.append(t)
	var tg: TownGen = towns[0] if not towns.is_empty() else TownGen.new(mg)
	if towns.is_empty():
		# (no town: nothing is the town's, and its square is nowhere near)
		tg.center = Vector3(0, 0, half * 4.0)
		tg.rect = Rect2(0, half * 4.0, 0, 0)
	var main := PackedVector3Array()
	var cross := PackedVector3Array()
	var kinds := []  # each road's bridge kind, by its place in roads
	for i in roads.size():
		kinds.append(String(def.get("street_bridge", "bridge")))
	for rd: Dictionary in def.get("roads", []):
		var pts := []
		for p: Vector2 in rd.pts:
			pts.append(Vector3(p.x, 0, p.y))
		var line: PackedVector3Array = PackedVector3Array(pts) if bool(rd.get("straight", false)) else mg._smooth(pts)
		roads.append(line)
		kinds.append(String(rd.get("bridge", "bridge")))
		match String(rd.get("role", "lane")):
			"main":
				if main.is_empty():
					main = line
			"cross":
				if cross.is_empty():
					cross = line
	tg.main_road = main if not main.is_empty() else (roads[0] as PackedVector3Array)
	tg.cross_road = cross if not cross.is_empty() else tg.main_road
	for v: Dictionary in def.get("villages", []):
		var d: Vector2 = v.get("d", Vector2.RIGHT)
		var hm := {"c": TrenchNet.snap_pos(Vector3(v.c.x, 0, v.c.y)), "d": Vector3(d.x, 0, d.y).normalized()}
		if v.has("len"):
			hm["len"] = float(v.len)
		tg.hamlets.append(hm)
	world.roads[2] = roads
	_bridges(mg, def, kinds)
	await world._breathe("Weathering the mountain ridges", 0.34)
	if world.abandoned:
		return
	var sites := [[d0.position, 60.0], [d1.position, 60.0], [f0.position, 55.0], [f1.position, 55.0]]
	for t: TownGen in towns:
		sites.append([t.center, t.reach + 30.0])
	for hm: Dictionary in tg.hamlets:
		sites.append([hm.c, maxf(42.0, float(hm.get("len", 0.0)) * 0.5 + 20.0)])
	for st: Dictionary in def.get("stops", []):
		# (a filling station or a store stands on ground levelled for it)
		if String(st.get("kind", "fuel")) != "billboard":
			sites.append([Vector3(st.c.x, 0, st.c.y), 30.0])
	var shapes := []
	for sh: Dictionary in def.get("relief", []):
		shapes.append(sh)
	world.terrain.landform.generate_premade(int(def.get("seed", 1)), shapes, float(def.get("detail", 0.6)), world.roads, world.water, sites)
	world.terrain.install_landform(world.terrain.landform.heights)
	world.water.carve()
	world.nav.build_boat_grid(world.water)
	world._rebuild_roads()
	await world._breathe("Laying out the town", 0.38)
	if world.abandoned:
		return
	for t: TownGen in towns:
		t.streetscape()
		t.lots()
	tg.hamlet_houses()
	if not towns.is_empty() and bool(def.get("church", true)):
		tg.church()
	await world._breathe("Farms and fields", 0.44)
	if world.abandoned:
		return
	# (the filling stations and stores first: the farms settle round them)
	RoadsideStops.lay(tg, def.get("stops", []), int(def.get("seed", 1)))
	tg.farms(int(def.get("farms", 0)))
	tg.country_power()
	tg.fields(int(def.get("fields", 0)))
	tg.roadside(int(def.get("roadside_cars", 0)), int(def.get("roadside_wrecks", 0)))
	_towns(mg, towns, tg, def)
	for rp: Dictionary in def.get("radar", []):
		mg._spawn("radar", TrenchNet.snap_pos(Vector3(rp.c.x, 0, rp.c.y)), TrenchNet.snap_yaw(float(rp.get("yaw", 0.0))), -1, {"size": Vector3(5.6, 17.0, 5.6)})
		world.stat("radar_site")
	tg.finish(false)
	var rect := tg.rect
	for t: TownGen in towns:
		if t != tg:
			t.finish(false)
			tg.decor.append_array(t.decor)
			t.decor = []
			rect = rect.merge(t.rect)
		world.key_points.append({"pos": t.center, "kind": "town"})
	for hm: Dictionary in tg.hamlets:
		world.key_points.append({"pos": hm.c, "kind": "village"})
	await world._breathe("Hedges, woods and old trenches", 0.48)
	if world.abandoned:
		return
	for hd: Dictionary in def.get("hedges", []):
		_hedge(mg, Vector3(hd.a.x, 0, hd.a.y), Vector3(hd.b.x, 0, hd.b.y), int(hd.get("variant", 1)))
	for e: Dictionary in def.get("patchwork", []):
		_patchwork(mg, tg, e)
	for e: Dictionary in def.get("wrecks", []):
		mg._try("wreck", Vector3(e.c.x, 0, e.c.y), float(e.get("yaw", own.randf() * TAU)), -1)
	for e: Dictionary in def.get("cars", []):
		mg._try("car", Vector3(e.c.x, 0, e.c.y), float(e.get("yaw", 0.0)), -1, {"variant": own.randi() % 5})
	for e: Dictionary in def.get("crates", []):
		mg._crate_cluster(Vector3(e.c.x, 0, e.c.y))
	for e: Dictionary in def.get("positions", []):
		mg._old_position(Vector3(e.c.x, 0, e.c.y))
	for e: Dictionary in def.get("woods", []):
		_wood(mg, Vector3(e.c.x, 0, e.c.y), int(e.get("n", 14)), float(e.get("r", 14.0)))
	# the rest of the open country farmed: fields to the hedges and roads
	if def.has("farmland"):
		_farmland(mg, tg, towns, def)
	# lone trees over the open ground, as a generated map has them
	for i in int(float(def.get("trees", 30)) * area * 0.75):
		var p := Vector3(own.randf_range(-(half - 8.0), half - 8.0), 0, own.randf_range(-(half - 10.0), half - 10.0))
		if mg._habitat(p) < 0.5:
			continue
		mg._try("tree", p, 0.0, -1)
	mg._foothill_woods(area * float(def.get("foothill_woods", 1.0)))
	mg._alpine_scatter(tg.decor, area)
	var dumps := world.rules.town_list.filter(func(t: Structure) -> bool: return t.variant == 1)
	tg.military_fences(r.depots, dumps)
	for t: TownGen in towns:
		t.kerbside()
		if t != tg:
			tg.decor.append_array(t.decor)
			t.decor = []
	tg._road_verges()
	tg.farmyards()
	tg.playground_riders()
	mg._spawn_late()
	for t: TownGen in towns:
		t.crossings()
		t.square_posts()
		if t != tg:
			tg.decor.append_array(t.decor)
			t.decor = []
	world.set_decor(tg.decor, rect)
	world.terrain.release_nav()
	await world._breathe("Mustering the forces", 0.53)
	if world.abandoned:
		return
	if not world.ahead:
		mg.muster()
	r.rebuild_network(0)
	r.rebuild_network(1)


## A mission's own ground dressed as a premade place (Holdout's Ostrevo
## Bend): the mission has laid its bases and its roads; this lays the file's
## water and the bridges where those roads cross it (`kinds`: each road's
## bridge), its own streets, its hills under them (graded round `sites`,
## [centre, radius]), and its woods, hedges, old positions and houses.
static func dress(mg: MapGen, def: Dictionary, kinds: Array, sites: Array) -> void:
	var world := mg.world
	# the place's own streets, beside the mission's roads
	var all_kinds := kinds.duplicate()
	for rd: Dictionary in def.get("roads", []):
		var pts := []
		for p: Vector2 in rd.pts:
			pts.append(Vector3(p.x, 0, p.y))
		world.roads[2].append(PackedVector3Array(pts) if bool(rd.get("straight", false)) else mg._smooth(pts))
		all_kinds.append(String(rd.get("bridge", "bridge")))
	_water(mg, def)
	_bridges(mg, def, all_kinds)
	var shapes := []
	for sh: Dictionary in def.get("relief", []):
		shapes.append(sh)
	world.terrain.landform.generate_premade(int(def.get("seed", 1)), shapes, float(def.get("detail", 0.5)), world.roads, world.water, sites)
	world.terrain.install_landform(world.terrain.landform.heights, false)
	world.water.carve()
	world.nav.build_boat_grid(world.water)
	world._rebuild_roads()
	for hd: Dictionary in def.get("hedges", []):
		_hedge(mg, Vector3(hd.a.x, 0, hd.a.y), Vector3(hd.b.x, 0, hd.b.y), int(hd.get("variant", 1)))
	for e: Dictionary in def.get("positions", []):
		mg._old_position(Vector3(e.c.x, 0, e.c.y))
	for e: Dictionary in def.get("woods", []):
		_wood(mg, Vector3(e.c.x, 0, e.c.y), int(e.get("n", 14)), float(e.get("r", 14.0)))
	# odd houses where the file puts them
	for e: Dictionary in def.get("houses", []):
		mg._house(Vector3(e.c.x, 0, e.c.y), float(e.get("w", 8.0)), float(e.get("depth", 6.0)), float(e.get("yaw", 0.0)), 1.0, false, 0.1)
	# and its streets of houses, built as a village's are, yards and all
	if def.has("villages"):
		# (on random numbers of their own: the mission's draws go on as before)
		var theirs := mg.rng
		var own := RandomNumberGenerator.new()
		own.seed = int(def.get("seed", 1)) + 17
		mg.rng = own
		var tg := TownGen.new(mg)
		tg.center = Vector3(0, 0, MapDims.HALF * 4.0)
		var rect := Rect2()
		for v: Dictionary in def.villages:
			var d: Vector2 = v.get("d", Vector2.RIGHT)
			var hm := {"c": TrenchNet.snap_pos(Vector3(v.c.x, 0, v.c.y)), "d": Vector3(d.x, 0, d.y).normalized(), "len": float(v.get("len", 34.0))}
			tg.hamlets.append(hm)
			var half := float(hm.len) * 0.5 + 20.0
			var r := Rect2(v.c.x - half, v.c.y - half, half * 2.0, half * 2.0)
			rect = r if rect.size == Vector2.ZERO else rect.merge(r)
		tg.rect = rect
		tg.reach = 0.0
		tg.hamlet_houses()
		tg.finish(false, false)
		world.set_decor(tg.decor, rect)
		mg.rng = theirs


## A mission's ground farmed as its file says ("farmland"), once the mission
## has put down everything of its own: fields only where none of it stands.
static func farm(mg: MapGen, def: Dictionary, sites: Array = []) -> void:
	if not def.has("farmland"):
		return
	var world := mg.world
	var tg := TownGen.new(mg)
	tg.decor = world.decor.duplicate()
	_farmland(mg, tg, [] as Array[TownGen], def, sites)
	world.set_decor(tg.decor, world.town_rect)


## The sea, the rivers, the fords and the ponds, as the file draws them.
static func _water(mg: MapGen, def: Dictionary) -> void:
	var w: WaterMap = mg.world.water
	if def.has("coast"):
		w.coast = {"x": float(def.coast.x), "s": float(def.coast.get("s", 0.0))}
		if bool(def.get("mirror", false)):
			w.coast["mirror"] = true
	for rv: Dictionary in def.get("rivers", []):
		var pts := PackedVector3Array()
		var line: PackedVector2Array = rv.pts
		for p: Vector2 in line:
			pts.append(Vector3(p.x, 0, p.y))
		w.rivers.append({"pts": _dense(pts, 10.0), "w": float(rv.w)})
	for f: Dictionary in def.get("fords", []):
		w.fords.append(Vector3(f.c.x, 0, f.c.y))
	for pd: Dictionary in def.get("ponds", []):
		w.ponds.append({"c": Vector3(pd.c.x, 0, pd.c.y), "r": float(pd.get("r", 18.0)), "s": float(pd.get("s", 0.0))})
	w.paint_kinds()


## A line with a point every `step` metres or so along it (a river's banks
## are drawn segment by segment: a long straight one is cut up as a
## generated river's is).
static func _dense(pts: PackedVector3Array, step: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in pts.size() - 1:
		var n := maxi(1, int(pts[i].distance_to(pts[i + 1]) / step))
		for j in n:
			out.append(pts[i].lerp(pts[i + 1], float(j) / n))
	out.append(pts[pts.size() - 1])
	return out


## Where a road runs over the water, a bridge of the kind the file gives that
## road, bank to bank; the quays and footbridges where the file puts them.
static func _bridges(mg: MapGen, def: Dictionary, kinds: Array) -> void:
	var world := mg.world
	var w: WaterMap = world.water
	var roads: Array = world.roads[2]
	if not w.is_empty():
		for ri in roads.size():
			var pts: PackedVector3Array = roads[ri]
			var kind := String(kinds[ri])
			var run_a := Vector3.INF
			var last := Vector3.INF
			for i in pts.size() - 1:
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[i + 1]
				var steps := maxi(1, int(Defs.flat(b - a).length()))
				for s in steps:
					var p := a.lerp(b, float(s) / steps)
					if w.wet_at(p):
						if run_a == Vector3.INF:
							run_a = p
						last = p
					elif run_a != Vector3.INF and Defs.flat(p - last).length() > 3.0:
						var d := Defs.flat(last - run_a).normalized()
						w.bridges.append([run_a - d * 4.0, last + d * 4.0, BridgeModels.half_width(kind), kind])
						world.key_points.append({"pos": (run_a + last) * 0.5, "kind": "bridge"})
						run_a = Vector3.INF
			# (a road that ends on the far bank, as a bridge's own short road does)
			if run_a != Vector3.INF and not w.wet_at(pts[pts.size() - 1]):
				var d2 := Defs.flat(last - run_a).normalized()
				w.bridges.append([run_a - d2 * 4.0, last + d2 * 4.0, BridgeModels.half_width(kind), kind])
				world.key_points.append({"pos": (run_a + last) * 0.5, "kind": "bridge"})
	for q: Dictionary in def.get("quays", []):
		# (out from the shore into the sea, as a generated map's harbour is)
		var shore := w.coast_x(q.c.y)
		var a := Vector3(shore - 8.0, 0, q.c.y)
		w.bridges.append([a, Vector3(shore + 58.0, 0, q.c.y), float(q.get("hw", 4.5)), "quay"])
		world.key_points.append({"pos": a, "kind": "harbour"})
	for fb: Dictionary in def.get("footbridges", []):
		var kind := String(fb.get("kind", "foot"))
		w.bridges.append([Vector3(fb.a.x, 0, fb.a.y), Vector3(fb.b.x, 0, fb.b.y), BridgeModels.half_width(kind), kind])
	w.paint_kinds()
	mg._spawn_bridges()
	if OS.has_environment("FL_DEBUG_WATER"):
		print("PREMADE bridges=%s" % str(w.bridges.map(func(b: Array) -> Array: return [((b[0] as Vector3) + (b[1] as Vector3)) * 0.5, Defs.flat((b[1] as Vector3) - (b[0] as Vector3)).length(), b[3]])))


## The town and every village are worth holding, each with its supply dump
## and the name the file gives it.
static func _towns(mg: MapGen, towns: Array[TownGen], tg: TownGen, def: Dictionary) -> void:
	var tds: Array = def.get("towns", [])
	for i in towns.size():
		var t: TownGen = towns[i]
		if t.square == Vector3.INF:
			continue
		var q: Vector3 = t.square_q
		t.decor.erase(t.square_flag)
		mg._town_dump(t.square + Vector3(-q.x * 7.4, 0, q.z * 2.6), Defs.yaw_of(Vector3(-q.x, 0, 0)), 1, String((tds[i] as Dictionary).get("name", def.name)), t.center + q * 6.0)
	var vs: Array = def.get("villages", [])
	for i in tg.hamlets.size():
		var hm: Dictionary = tg.hamlets[i]
		var spot := mg._dump_spot(tg, hm.c, hm.d)
		mg._town_dump(spot[0], float(spot[1]), 0, String((vs[i] as Dictionary).get("name", "Village")), hm.c)


## The other side's copy of a point on the south's half (PremadeMap.turned).
static func _other(p: Vector3, mirror: bool) -> Vector3:
	return Vector3(p.x, 0, -p.z) if mirror else -p


## A field wall or hedge from a to b, 4 m a section, the odd gap in it.
static func _hedge(mg: MapGen, a: Vector3, b: Vector3, variant: int) -> void:
	var d := Defs.flat(b - a)
	var n := maxi(1, int(d.length() / 4.0))
	var yaw := TownGen.yaw_along(d.normalized())
	for i in n:
		if mg.rng.randf() < 0.1:
			continue
		mg._try("low_wall", TrenchNet.snap_pos(a.lerp(b, (i + 0.5) / n)), yaw, -1, {"size": Vector3(4.0, 1.0, 0.5), "variant": variant})


## Hedged fields: a block of farmland `size` across round c, cut into fields
## about `cell` metres a side by hedges, each with a gap for the tractor.
## The lines are nudged a little so it reads as fields, not a grid.
static func _patchwork(mg: MapGen, tg: TownGen, e: Dictionary) -> void:
	var c := Vector3(e.c.x, 0, e.c.y)
	var size: Vector2 = PremadeMap.v2(e.get("size", [240.0, 160.0]))
	var cell := float(e.get("cell", 70.0))
	var variant := int(e.get("variant", 1))
	var nx := maxi(1, roundi(size.x / cell))
	var nz := maxi(1, roundi(size.y / cell))
	var xs: Array[float] = []
	var zs: Array[float] = []
	for i in nx + 1:
		xs.append(c.x - size.x * 0.5 + size.x * i / nx + (mg.rng.randf_range(-8.0, 8.0) if i > 0 and i < nx else 0.0))
	for j in nz + 1:
		zs.append(c.z - size.y * 0.5 + size.y * j / nz + (mg.rng.randf_range(-8.0, 8.0) if j > 0 and j < nz else 0.0))
	for i in nx + 1:
		for j in nz:
			_field_side(mg, Vector3(xs[i], 0, zs[j]), Vector3(xs[i], 0, zs[j + 1]), variant)
	for j in nz + 1:
		for i in nx:
			_field_side(mg, Vector3(xs[i], 0, zs[j]), Vector3(xs[i + 1], 0, zs[j]), variant)
	# and in each field what's growing in it this year
	for i in nx:
		for j in nz:
			_crop(mg, tg, Vector3((xs[i] + xs[i + 1]) * 0.5, 0, (zs[j] + zs[j + 1]) * 0.5), Vector2(xs[i + 1] - xs[i], zs[j + 1] - zs[j]))


## The open country between the towns, villages, woods and roads put down
## to fields (the file's "farmland": how big a field runs, "cell" metres, how
## many of their sides are hedged, "hedges", and how many are left to a copse,
## "copses"), as a farmed country is: first the long fields every road is
## lined with, running back from its verge, then the rest of the open ground
## in fields turned to the nearest road's line, edge to edge, so that
## between them there's only their hedges and gateways. Laid over one side's
## half and turned (or mirrored) onto the other's, so the cover and the open
## ground are fair (a mission's own ground, "paired": false, is farmed whole).
## A field anything else stands in, or a road or water crosses, is left out.
static func _farmland(mg: MapGen, tg: TownGen, towns: Array[TownGen], def: Dictionary, sites: Array = []) -> void:
	var fl: Dictionary = def.farmland
	var f := {
		"mg": mg, "tg": tg, "def": def,
		"cell": float(fl.get("cell", 85.0)),
		"hedged": float(fl.get("hedges", 0.7)),
		"copses": float(fl.get("copses", 0.08)),
		"paired": bool(fl.get("paired", true)),
		"mirror": String(def.get("symmetry", "rotate")) == "mirror",
		"occ": {},
		"keep_out": [] as Array[Rect2],
		"laid": 0,
	}
	var rng := RandomNumberGenerator.new()
	rng.seed = int(def.get("seed", 1)) * 7 + 4513
	f["rng"] = rng
	var keep_out: Array[Rect2] = f.keep_out
	for t: TownGen in towns:
		keep_out.append(t.rect.grow(25.0))
	for hm: Dictionary in tg.hamlets:
		var hc: Vector3 = hm.c
		keep_out.append(Rect2(hc.x - 50.0, hc.z - 50.0, 100.0, 100.0))
	# (a mission's own places, [centre, radius]: its bases and outposts)
	for st: Array in sites:
		var sc: Vector3 = st[0]
		var sr: float = float(st[1]) + 20.0
		keep_out.append(Rect2(sc.x - sr, sc.z - sr, sr * 2.0, sr * 2.0))
	var cell: float = f.cell
	# (the fields the file draws itself, its "patchwork", are there already)
	for e: Array in tg.decor:
		if String(e[0]) == "crop":
			var ec: Vector3 = e[1]
			var ed: Vector3 = e[3]
			_mark(f, Vector2(ec.x, ec.z), Vector2(ed.x, ed.z) * 0.5 + Vector2(3.0, 3.0), float(e[2]))
	# the fields along the roads: a strip each side every 45-110 m, a farm's
	# frontage, back from the verge a field or two deep
	var roads: Array = mg.world.roads[2]
	for poly: Variant in roads:
		var pts: PackedVector3Array = poly
		var along := 0.0
		var length := 0.0
		for i in pts.size() - 1:
			length += Defs.flat(pts[i + 1] - pts[i]).length()
		while along < length - 30.0:
			var w := minf(rng.randf_range(0.55, 1.25) * cell, length - along)
			var mid := _along(pts, along + w * 0.5)
			var tv: Vector2 = mid[1]
			var at: Vector2 = mid[0]
			for side: float in [-1.0, 1.0]:
				var nv := Vector2(-tv.y, tv.x) * side
				var depth := rng.randf_range(1.3, 2.6) * cell
				var cuts: Array[float] = [depth]
				if depth >= cell * 1.8 and rng.randf() >= 0.4:
					cuts[0] = depth * rng.randf_range(0.4, 0.6)
					cuts.append(depth - cuts[0])
				var start := 9.0
				for dk: float in cuts:
					var c := at + nv * (start + dk * 0.5)
					var yaw := atan2(-tv.y, tv.x) + rng.randf_range(-0.04, 0.04)
					if not _try_field(f, c, Vector2(w * 0.5, dk * 0.5), yaw):
						# (a shallower or a narrower one, if the whole won't go)
						var fitted := false
						for shrink: Vector2 in [Vector2(1.0, 0.6), Vector2(0.6, 1.0), Vector2(0.6, 0.6), Vector2(1.0, 0.35)]:
							var hs2 := Vector2(w * 0.5 * shrink.x, dk * 0.5 * shrink.y)
							if _try_field(f, at + nv * (start + hs2.y), hs2, yaw):
								fitted = true
								break
						if not fitted:
							break
					start += dk
			along += w
	# then the rest, turned to the nearest road, a pass of whole fields and a
	# pass of smaller ones into the gaps they left
	var half := MapDims.HALF - 10.0
	for pass_i: int in 3:
		var step: float = cell * float([1.0, 0.6, 0.38][pass_i])
		var z := -half if not bool(f.paired) else -step * 0.5
		while z < half:
			var x := -half
			while x < half:
				var c := Vector2(x, z) + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)) * step
				var tv := _road_heading(roads, c)
				var yaw := atan2(-tv.y, tv.x) + rng.randf_range(-0.08, 0.08)
				var hs := Vector2(rng.randf_range(0.5, 0.75), rng.randf_range(0.4, 0.6)) * step
				if not _try_field(f, c, hs, yaw):
					_try_field(f, c, hs * 0.6, yaw)
				x += step
			z += step
	mg.world.stats["farmland_fields"] = f.laid


## The point `s` metres along the polyline and its heading there: [point, unit direction] (x, z).
static func _along(pts: PackedVector3Array, s: float) -> Array:
	var left := s
	for i in pts.size() - 1:
		var a := Vector2(pts[i].x, pts[i].z)
		var b := Vector2(pts[i + 1].x, pts[i + 1].z)
		var seg := (b - a).length()
		if left <= seg or i == pts.size() - 2:
			return [a.lerp(b, clampf(left / maxf(seg, 0.001), 0.0, 1.0)), (b - a).normalized()]
		left -= seg
	return [Vector2(pts[0].x, pts[0].z), Vector2.RIGHT]


## The heading of the road nearest c (x, z): fields are laid out to it.
static func _road_heading(roads: Array, c: Vector2) -> Vector2:
	var best := INF
	var dir := Vector2.RIGHT
	for poly: Variant in roads:
		var pts: PackedVector3Array = poly
		for i in pts.size() - 1:
			var a := Vector2(pts[i].x, pts[i].z)
			var b := Vector2(pts[i + 1].x, pts[i + 1].z)
			var d := Geometry2D.get_closest_point_to_segment(c, a, b).distance_squared_to(c)
			if d < best and a != b:
				best = d
				dir = (b - a).normalized()
	return dir


## A field (centre c, half sides hs, turned by yaw: its x along its
## length) laid if it and its twin can be: its crop, or a copse, and its
## hedges. False where it can't go.
static func _try_field(f: Dictionary, c: Vector2, hs: Vector2, yaw: float) -> bool:
	if hs.x < 14.0 or hs.y < 14.0:
		return false
	var paired: bool = f.paired
	if paired and c.y < 0.0:
		return false
	var mg: MapGen = f.mg
	var tc := PremadeMap.turned(c, bool(f.mirror)) if paired else c
	var tyaw := yaw if not paired else (yaw + PI if not bool(f.mirror) else -yaw)
	var both: Array = [[c, yaw], [tc, tyaw]] if paired else [[c, yaw]]
	var steep := false
	for one: Array in both:
		if not _farmable(f, one[0], hs, float(one[1])):
			return false
		steep = steep or bool(f.steep)
	if paired and _obb_overlap(c, hs, yaw, tc, hs, tyaw):
		return false
	var rng: RandomNumberGenerator = f.rng
	var copse := rng.randf() < float(f.copses)
	var kind := _pick_crop(rng)
	if steep and kind != PASTURE:
		kind = MEADOW if kind == WHEAT else PASTURE
	var rows_across := rng.randf() < 0.2
	var hedge_sides: Array[int] = []
	for k: int in 4:
		if rng.randf() < float(f.hedged):
			hedge_sides.append(k)
	var gate := rng.randf_range(0.2, 0.8)
	var hedge_trees := rng.randf() < 0.75
	for one: Array in both:
		var oc: Vector2 = one[0]
		var oy: float = one[1]
		_mark(f, oc, hs, oy)
		if copse:
			_copse(mg, oc, hs, oy, clampi(int(hs.x * hs.y * 4.0 / 80.0), 10, 60))
		else:
			_lay_crop(mg, f.tg, oc, hs, oy, kind, rows_across)
		var ax := Vector2(cos(oy), -sin(oy))
		var az := Vector2(sin(oy), cos(oy))
		var corners: Array[Vector2] = [oc - ax * hs.x - az * hs.y, oc + ax * hs.x - az * hs.y, oc + ax * hs.x + az * hs.y, oc - ax * hs.x + az * hs.y]
		for k: int in hedge_sides:
			var a2: Vector2 = corners[k]
			var b2: Vector2 = corners[(k + 1) & 3]
			_field_hedge(mg, Vector3(a2.x, 0, a2.y), Vector3(b2.x, 0, b2.y), gate, hedge_trees)
		f.laid = int(f.laid) + 1
	return true


static func _obb_overlap(a: Vector2, ah: Vector2, ay: float, b: Vector2, bh: Vector2, by: float) -> bool:
	return a.distance_to(b) < ah.length() + bh.length() and Geometry2D.intersect_polygons(_obb(a, ah, ay), _obb(b, bh, by)).size() > 0


static func _obb(c: Vector2, hs: Vector2, yaw: float) -> PackedVector2Array:
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	return PackedVector2Array([c - ax * hs.x - az * hs.y, c + ax * hs.x - az * hs.y, c + ax * hs.x + az * hs.y, c - ax * hs.x + az * hs.y])


## The 4 m squares a laid field covers, marked so no other overlaps it.
static func _mark(f: Dictionary, c: Vector2, hs: Vector2, yaw: float) -> void:
	var occ: Dictionary = f.occ
	for key: Vector2i in _cells(c, hs + Vector2(1.0, 1.0), yaw):
		occ[key] = true


static func _cells(c: Vector2, hs: Vector2, yaw: float) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	var r := hs.length()
	for gz: int in range(floori((c.y - r) / 4.0), ceili((c.y + r) / 4.0) + 1):
		for gx: int in range(floori((c.x - r) / 4.0), ceili((c.x + r) / 4.0) + 1):
			var d := Vector2(gx * 4.0 + 2.0, gz * 4.0 + 2.0) - c
			if absf(d.dot(ax)) <= hs.x and absf(d.dot(az)) <= hs.y:
				out.append(Vector2i(gx, gz))
	return out


## Whether the field can be farmed: on the map, no other field under it, no
## town or village, no road through it, no water, nor a steep bank, nothing
## built in it, nor a wood.
static func _farmable(f: Dictionary, c: Vector2, hs: Vector2, yaw: float) -> bool:
	var mg: MapGen = f.mg
	var tg: TownGen = f.tg
	var world := mg.world
	var occ: Dictionary = f.occ
	for key: Vector2i in _cells(c, hs - Vector2(1.0, 1.0), yaw):
		if occ.has(key):
			return false
	var box := Rect2(c - Vector2.ONE * hs.length(), Vector2.ONE * hs.length() * 2.0)
	var keep_out: Array[Rect2] = f.keep_out
	var ax := Vector2(cos(yaw), -sin(yaw))
	var az := Vector2(sin(yaw), cos(yaw))
	# (a field on a hillside is grazed or cut for hay: too steep to plough)
	f["steep"] = false
	for fx: float in [-1.0, -0.66, -0.33, 0.0, 0.33, 0.66, 1.0]:
		for fz: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var q2 := c + ax * fx * (hs.x - 2.0) + az * fz * (hs.y - 2.0)
			var q := Vector3(q2.x, 0, q2.y)
			if not Defs.in_map(q, 6.0) or world.water.wet_at(q) or tg._road_dist(q, 8.0) < 6.0:
				return false
			var slope := world.terrain.slope_at(q)
			if slope > 0.45:
				return false
			if slope > 0.25:
				f.steep = true
			for k: Rect2 in keep_out:
				if k.intersects(box) and k.has_point(q2):
					return false
	var trees := 0
	for st: Structure in world.structures_near(Vector3(c.x, 0, c.y), hs.length() + 2.0):
		var d := Vector2(st.position.x, st.position.z) - c
		if absf(d.dot(ax)) > hs.x + 1.0 or absf(d.dot(az)) > hs.y + 1.0:
			continue
		if st.skind == StructureKind.TREE:
			# (a hedgerow tree on its edge is the field's own)
			if absf(d.dot(ax)) < hs.x - 4.0 and absf(d.dot(az)) < hs.y - 4.0:
				trees += 1
		elif st.skind != StructureKind.LOW_WALL:
			return false
	return trees <= 6


## A field's crop laid (Decor "crop", FieldMap paints it into the ground):
## its rows along its length, or now and then across it. Its ground is
## reserved too, but for a pasture's, where a tree may stand.
static func _lay_crop(mg: MapGen, tg: TownGen, c: Vector2, hs: Vector2, yaw: float, kind: int, rows_across: bool) -> void:
	var inner := hs - Vector2(1.5, 1.5)
	var c3 := Vector3(c.x, 0, c.y)
	if rows_across:
		tg._d("crop", c3, yaw + PI * 0.5, Vector3(inner.y * 2.0, kind, inner.x * 2.0))
	else:
		tg._d("crop", c3, yaw, Vector3(inner.x * 2.0, kind, inner.y * 2.0))
	if kind != PASTURE and kind != MEADOW:
		mg._place([c, inner, yaw])
	mg.world.stat("field_crop")


## A farm's copse filling the field: `n` trees, its edge ragged.
static func _copse(mg: MapGen, c: Vector2, hs: Vector2, yaw: float, n: int) -> void:
	var ax := Vector3(cos(yaw), 0, -sin(yaw))
	var az := Vector3(sin(yaw), 0, cos(yaw))
	var inner := hs - Vector2(4.0, 4.0)
	for i in n:
		var u := Vector2(mg.rng.randf_range(-1.0, 1.0), mg.rng.randf_range(-1.0, 1.0))
		u *= lerpf(1.0, 0.75, mg.rng.randf()) if u.length() > 0.8 else 1.0
		mg._try("tree", Vector3(c.x, 0, c.y) + ax * u.x * inner.x + az * u.y * inner.y, 0.0, -1)


static func _field_hedge(mg: MapGen, a: Vector3, b: Vector3, gate: float, trees: bool) -> void:
	var g := a.lerp(b, gate)
	var d := Defs.flat(b - a).normalized()
	_hedgerow(mg, a, g - d * 4.0, 1)
	_hedgerow(mg, g + d * 4.0, b, 1)
	if not trees:
		return
	var n := int(Defs.flat(b - a).length() / 13.0)
	for i in n:
		if mg.rng.randf() < 0.55:
			mg._try("tree", a.lerp(b, (i + 0.5) / n) + Vector3(-d.z, 0, d.x) * 2.5, 0.0, -1)


## Whether anything but a tree or a hedge already stands within `half` of c
## (a farm, a village's houses, a position).
static func _built_on(mg: MapGen, c: Vector3, half: Vector2) -> bool:
	for st: Structure in mg.world.structures_near(c, half.length()):
		if st.skind in [StructureKind.TREE, StructureKind.LOW_WALL]:
			continue
		var d := st.position - c
		if absf(d.x) < half.x + 2.0 and absf(d.z) < half.y + 2.0:
			return true
	return false


## What a field has in it (Decor "crop"): its ground the crop's colour, from
## its headland in (a tractor's turn of grass inside the hedge), its rows one
## way or the other. Some fields are left to grass and the stock, and so is
## one a road, a stream or a steep bank runs through.
const PLOUGHED := 1
const WHEAT := 2
const GREEN := 3
const STUBBLE := 4
const RAPESEED := 5
const MEADOW := 6
const PASTURE := 7
const CROP_ODDS := [[PASTURE, 0.1], [MEADOW, 0.08], [PLOUGHED, 0.2], [WHEAT, 0.27], [GREEN, 0.15], [STUBBLE, 0.13], [RAPESEED, 0.07]]


static func _pick_crop(rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	for k: Array in CROP_ODDS:
		roll -= float(k[1])
		if roll <= 0.0:
			return int(k[0])
	return PASTURE


static func _crop(mg: MapGen, tg: TownGen, c: Vector3, size: Vector2) -> void:
	var half := size * 0.5 - Vector2(3.5, 3.5)
	if half.x < 8.0 or half.y < 8.0:
		return
	var roll := mg.rng.randf()
	var kind := PASTURE
	for k: Array in CROP_ODDS:
		roll -= float(k[1])
		if roll <= 0.0:
			kind = int(k[0])
			break
	var rows_x := mg.rng.randf() < 0.5
	var world := mg.world
	var lf := world.terrain.landform
	for fx: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
		for fz: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
			var p := c + Vector3(fx * half.x, 0, fz * half.y)
			if world.water.wet_at(p) or tg._road_dist(p, 8.0) < 7.0 or world.terrain.slope_at(p) > 0.22:
				return
	if absf(lf.height(c + Vector3(half.x, 0, 0)) - lf.height(c - Vector3(half.x, 0, 0))) > 9.0 or _built_on(mg, c, half):
		return
	# (the rows along the field's longer side, as a farmer drills it, or now
	# and then across)
	var along_x := (size.x >= size.y) == rows_x or mg.rng.randf() < 0.25
	var yaw := 0.0 if along_x else PI * 0.5
	var dims := Vector3(half.x * 2.0, kind, half.y * 2.0) if along_x else Vector3(half.y * 2.0, kind, half.x * 2.0)
	tg._d("crop", c, yaw, dims)
	# (no lone tree stands in a field under the plough)
	if kind != PASTURE and kind != MEADOW:
		mg._place([Vector2(c.x, c.z), half, 0.0])
	world.stat("field_crop")


## One side of a field: a hedge with a gateway somewhere along it and the odd
## tree, or now and then none at all where two fields were thrown together.
static func _field_side(mg: MapGen, a: Vector3, b: Vector3, variant: int) -> void:
	if mg.rng.randf() < 0.12:
		return
	var gate := mg.rng.randf_range(0.2, 0.8)
	var g := a.lerp(b, gate)
	var d := Defs.flat(b - a).normalized()
	_hedgerow(mg, a, g - d * 4.0, variant)
	_hedgerow(mg, g + d * 4.0, b, variant)
	# hedgerow trees, grown up out of it here and there: from afar it's the
	# trees that draw the fields
	var side := Vector3(-d.z, 0, d.x) * 2.5
	var n := int(Defs.flat(b - a).length() / 11.0)
	for i in n:
		if mg.rng.randf() < 0.65:
			mg._try("tree", a.lerp(b, (i + 0.5) / n) + side, 0.0, -1)


## An unbroken field hedge from a to b: 4 m sections end to end from a whole
## metre (the build grid), each checked a little short of its length so the
## one before doesn't stop it.
static func _hedgerow(mg: MapGen, a: Vector3, b: Vector3, variant: int) -> void:
	var d := Defs.flat(b - a)
	var n := int(d.length() / 4.0)
	if n < 1:
		return
	var dir := d.normalized()
	var yaw := TownGen.yaw_along(dir)
	var start := TrenchNet.snap_pos(a)
	var extra := {"size": Vector3(4.0, 1.0, 0.5), "variant": variant}
	for i in n:
		var p := start + dir * (4.0 * i + 2.0)
		if mg._is_free(p, Vector2(1.8, 0.25), yaw, 0.0):
			mg._spawn("low_wall", p, yaw, -1, extra)


## A stand of trees round c, `n` of them over about `r` metres.
static func _wood(mg: MapGen, c: Vector3, n: int, r: float) -> void:
	var planted := 0
	for i in n * 2:
		if planted >= n:
			break
		var a := mg.rng.randf() * TAU
		var p := c + Vector3(cos(a), 0, sin(a)) * sqrt(mg.rng.randf()) * r
		if mg._try("tree", p, 0.0, -1, {"variant": 2} if mg.world.terrain.landform.height(p) > 18.0 else {}) != null:
			planted += 1
	if planted >= 9:
		mg.world.key_points.append({"pos": c, "kind": "woods"})
