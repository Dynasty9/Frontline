class_name BuildSites
extends RefCounted
## Where a building may go up: the rules a placement is checked against (the
## ground, the water, what already stands there, the supply roads, the FOBs to
## build from), and where a field bridge or a stone ford would run. Shared by
## the client's placement ghost and the server's validation (World.placement_error).
## The ghost asks every frame and an AI's engineers several times in one tick, so
## the FOBs are looked up in World's own short lists: walking every tree and wall
## on the map to find them took up to 13 ms a time.


## Why `team` can't put up a `kind` at `pos` facing `yaw`, or "" if it can.
## anywhere: as god mode puts one down, with no FOB to build from, no supply
## road to keep clear and no other FOB to keep its distance from (the ground,
## the water and what already stands there still count).
static func error(w: World, team: int, kind: String, pos: Vector3, yaw: float, anywhere := false) -> String:
	if not Defs.BUILDINGS.has(kind):
		return "Unknown building."
	var def: Dictionary = Defs.BUILDINGS[kind]
	if not team in def.teams:
		return "Your side can't build that."
	if not Defs.in_map(pos, 8.0):
		return "Too close to the map edge."
	if kind == "field_bridge":
		return _field_bridge_error(w, team, pos, yaw)
	if kind == "stone_ford":
		return _stone_ford_error(w, team, pos)
	var half: Vector2 = def.size * 0.5
	if kind == "trench":
		half.x += TrenchNet.HALF_W
		half.y = maxf(half.y, 2.0)
	if not w.terrain.landform.fits(pos, half, yaw):
		return "The ground is too steep or uneven to build here."
	var why := _water_error(w, team, kind, pos, yaw, half, anywhere)
	if why == "":
		why = _blocked_error(w, kind, pos, yaw, half)
	if why != "" or anywhere:
		return why
	why = _supply_road_error(w, team, kind, pos, half)
	if why != "":
		return why
	if kind == "fob":
		return _fob_spot_error(w, team, pos)
	if kind == "dock" or kind in Defs.FIELD_DEFENCES:
		return ""  # a dock's own rules (the shore, our half) were checked with the water
	return _fob_reach_error(w, team, pos)


## Keeps a footprint (`half` its half size) out of the water; a dock instead
## sits on the shore facing open water, on our own half unless `anywhere`.
static func _water_error(w: World, team: int, kind: String, pos: Vector3, yaw: float, half: Vector2, anywhere: bool) -> String:
	if w.water.is_empty():
		return "There's no water on this map." if kind == "dock" else ""
	var b := Basis(Vector3.UP, yaw)
	for o: Vector3 in [Vector3.ZERO, Vector3(half.x, 0, half.y), Vector3(-half.x, 0, half.y), Vector3(half.x, 0, -half.y), Vector3(-half.x, 0, -half.y)]:
		var q: Vector3 = pos + b * o
		if w.water.wet_at(q) or w.water.on_deck(q):
			return "Can't build in the water." if kind != "dock" else "A dock stands on the shore, its jetty out over the water."
	if kind != "dock":
		return ""
	# its jetty runs out over open water in front of it
	var f := Defs.dir_of(yaw)
	var wet_near := false
	var deep := false
	for k in range(int(half.y) + 1, int(half.y) + 28, 3):
		var q: Vector3 = pos + f * float(k)
		if float(k) <= half.y + 12.0 and w.water.wet_at(q):
			wet_near = true
		if w.water.deep_at(q):
			deep = true
			break
	if not (wet_near and deep):
		return "A dock must face open water: put it on the shore with its front to the sea or the river."
	if not anywhere and ((team == 0 and pos.z < -40.0) or (team == 1 and pos.z > 40.0)):
		return "Build docks on your own half of the map."
	return ""


## What already standing there would be in the way of a `kind` with half size `half`.
static func _blocked_error(w: World, kind: String, pos: Vector3, yaw: float, half: Vector2) -> String:
	var c := Vector2(pos.x, pos.z)
	var clear := Defs.clear_of(kind)
	for st: Variant in w.structures_near(pos, 16.0 + clear + Defs.PAD_CLEAR):
		if st.skind == StructureKind.FLOOR or (kind == "trench" and st.skind == StructureKind.TRENCH) or (st.skind == StructureKind.TRENCH and kind in ["mg_nest", "hmg_nest"]):
			continue
		# a net goes up over whatever's to be hidden, and anything can go in under one
		if kind == "camo_net" or st.skind == StructureKind.CAMO_NET:
			if kind == "camo_net" and st.skind == StructureKind.CAMO_NET and Defs.flat(st.position - pos).length() < 3.0:
				return "There's a net here already."
			continue
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
		# a helipad keeps a ring round its pad clear, whichever goes up first:
		# nothing is built inside it, nor the pad laid where its ring takes in
		# something already standing (each footprint grown by its own ring)
		var st_clear := Defs.clear_of(st.skind)
		if clear + st_clear > 0.0 and Defs.obb_overlap(c, half - Vector2(0.12 - clear, 0.12 - clear), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12 - st_clear, 0.12 - st_clear), st.yaw):
			return "A helipad needs %d m clear all round: %s is too close." % [roundi(Defs.PAD_CLEAR), st.display_name()]
	return ""


## Keeps most buildings off `team`'s own supply roads (field works, mines,
## wire, nets and FOBs may go on them).
static func _supply_road_error(w: World, team: int, kind: String, pos: Vector3, half: Vector2) -> String:
	if kind in ["mines", "wire", "trench", "sandbags", "fob", "camo_net"] or team < 0 or team > 1:
		return ""
	var fp := Vector3(pos.x, 0, pos.z)
	for poly: Variant in w.roads[team]:
		var pts: PackedVector3Array = poly
		for i in range(pts.size() - 1):
			if Defs.dist_point_segment(fp, Defs.flat(pts[i]), Defs.flat(pts[i + 1])) < half.length() + 3.0:
				return "That would block your own supply road."
	return ""


## A new FOB keeps its distance from every other one, and goes up near one of
## `team`'s own (a town you hold is a foothold too).
static func _fob_spot_error(w: World, team: int, pos: Vector3) -> String:
	for st in w.fob_structures:
		if Defs.flat(st.position - pos).length() < Defs.FOB_MIN_SPACING:
			return "Too close to another FOB."
	for st in w.owned_structures:
		if st.team == team and st.built and st.skind in [StructureKind.FOB, StructureKind.DEPOT, StructureKind.TOWN] \
				and Defs.flat(st.position - pos).length() < Defs.FOB_EXPAND_RADIUS:
			return ""
	return "A new FOB must be within %d m of one of yours, or of a town you hold." % int(Defs.FOB_EXPAND_RADIUS)


## Everything else is built from a working FOB of `team`'s close by.
static func _fob_reach_error(w: World, team: int, pos: Vector3) -> String:
	for st in w.fob_structures:
		if st.team == team and st.built and not st.wrecked and Defs.flat(st.position - pos).length() < Defs.BUILD_RADIUS:
			return ""
	return "Must be within %d m of a working FOB." % int(Defs.BUILD_RADIUS)


## The longest field bridge engineers can throw across (m): a Bailey's
## longest single span, a pontoon bridge as many boats as a company carries.
const FIELD_BRIDGE_MAX := 60.0


## Where a field bridge laid across the water at `pos` would run, `yaw` the way
## across: [its middle, its length], from a couple of metres up one bank to a
## couple up the other; [] if there's no bank within reach either way, or the
## way across meets a bridge already there. Given `shorter_than`, also [] for
## any span that would come out at least that long, found without walking all
## of it: along a river the water runs on for the full reach either way.
static func field_bridge_span(w: World, pos: Vector3, yaw: float, shorter_than: float = INF) -> Array:
	if w.water.is_empty() or not w.water.wet_at(pos):
		return []
	var f := Defs.dir_of(yaw)
	var reach := PackedFloat32Array()
	# (the ground and deck cells read straight off the maps, as wet_at and
	# on_deck would: the AI tries two dozen ways across at each of a few
	# dozen spots, walking each half a metre at a time)
	var base := w.terrain.base
	var deck := w.water.deck
	var decked := not deck.is_empty()
	var n := TerrainMap.N
	var h := TerrainMap.H
	for sd: float in [-1.0, 1.0]:
		# (wet still this far out, this side's reach is longer than 2 m more,
		# and the other side's at least 2.5 m: the span is already too long)
		var other := 2.5 if reach.is_empty() else reach[0]
		var too_far := shorter_than - 2.0 - other
		var d := 0.0
		var dry := -1.0
		while d < FIELD_BRIDGE_MAX:
			d += 0.5
			var q := pos + f * (sd * d)
			var i := clampi(floori(q.z + h), 0, n - 1) * n + clampi(floori(q.x + h), 0, n - 1)
			if decked and deck[i] == 1:
				return []
			var b := base[i]
			if b != TerrainMap.WATER and b != TerrainMap.SHALLOW:
				dry = d
				break
			if d >= too_far:
				return []
		if dry < 0.0:
			return []
		reach.append(dry + 2.0)
	var length := reach[0] + reach[1]
	if length > FIELD_BRIDGE_MAX:
		return []
	var mid := pos + f * ((reach[1] - reach[0]) * 0.5)
	return [Vector3(mid.x, 0.0, mid.z), length]


## The way across the water at `pos` a field bridge is shortest (square
## across the stream), as a yaw; INF if there's no way across here.
static func field_bridge_yaw(w: World, pos: Vector3) -> float:
	var best := INF
	var best_len := INF
	for i in 24:
		var y := i * PI / 24.0
		var sp := field_bridge_span(w, pos, y, best_len - 0.01)
		if not sp.is_empty() and float(sp[1]) < best_len - 0.01:
			best_len = sp[1]
			best = y
	return best


static func _field_bridge_error(w: World, team: int, pos: Vector3, yaw: float) -> String:
	if w.water.is_empty() or not w.water.wet_at(pos):
		return "A field bridge goes across water: click on the river where it's to cross."
	var sp := field_bridge_span(w, pos, yaw)
	if sp.is_empty():
		return "Too wide to bridge here (%d m at most), or there's a bridge in the way." % int(FIELD_BRIDGE_MAX)
	var mid: Vector3 = sp[0]
	var half := Vector2(3.5, float(sp[1]) * 0.5)
	# (over the river, not along its edge: somewhere under it the water's deep)
	var deep := false
	var i := -half.y
	while i <= half.y and not deep:
		deep = w.terrain.base[w.terrain.idx_of(mid + Defs.dir_of(yaw) * i)] == TerrainMap.WATER
		i += 1.0
	if not deep:
		return "A field bridge goes across the river, not along its edge."
	if not Defs.in_map(mid, 8.0 + half.y):
		return "Too close to the map edge."
	var c := Vector2(mid.x, mid.z)
	for st: Structure in w.structures_near(mid, half.y + 16.0):
		if st.skind == StructureKind.FLOOR:
			continue
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
	# (from a bank you hold: a working FOB near one end of it)
	for st in w.fob_structures:
		if st.team == team and st.built and not st.wrecked:
			for e: float in [-1.0, 1.0]:
				if Defs.flat(st.position - (mid + Defs.dir_of(yaw) * (e * half.y))).length() < Defs.FOB_EXPAND_RADIUS:
					return ""
	return "One end must be within %d m of a working FOB." % int(Defs.FOB_EXPAND_RADIUS)


## How far from a ford a click still means that ford.
const FORD_REACH := 18.0


## The natural ford nearest `pos` (within FORD_REACH), and the stone ford
## engineers would lay on it: [its middle, its yaw (square across the
## stream), its length from bank to bank with an apron up each], or [] if
## there's no ford here.
static func stone_ford_at(w: World, pos: Vector3) -> Array:
	if w.water.is_empty():
		return []
	var best := Vector3.INF
	var bd := FORD_REACH
	for f: Vector3 in w.water.fords:
		var d := Defs.flat(f - pos).length()
		if d < bd:
			bd = d
			best = f
	if best == Vector3.INF:
		return []
	var y := field_bridge_yaw(w, best)
	if y == INF:
		return []
	var sp := field_bridge_span(w, best, y)
	return [sp[0], y, float(sp[1]) + 4.0]


static func _stone_ford_error(w: World, team: int, pos: Vector3) -> String:
	var sf := stone_ford_at(w, pos)
	if sf.is_empty():
		return "A stone ford is laid on a ford: click where the river is shallow enough to wade."
	var mid: Vector3 = sf[0]
	var yaw: float = sf[1]
	var half := Vector2(float(Defs.BUILDINGS.stone_ford.size.x) * 0.5, float(sf[2]) * 0.5)
	if not Defs.in_map(mid, 8.0 + half.y):
		return "Too close to the map edge."
	var c := Vector2(mid.x, mid.z)
	for st: Structure in w.structures_near(mid, half.y + 16.0):
		if st.skind == StructureKind.FLOOR:
			continue
		if st.skind == StructureKind.STONE_FORD and Defs.flat(st.position - mid).length() < 1.0:
			return "This ford is paved already." if st.built else "This ford is being paved already."
		if Defs.obb_overlap(c, half - Vector2(0.12, 0.12), yaw, Vector2(st.position.x, st.position.z), st.foot - Vector2(0.12, 0.12), st.yaw):
			return "Blocked by %s." % st.display_name()
	for st in w.fob_structures:
		if st.team == team and st.built and not st.wrecked \
				and Defs.flat(st.position - mid).length() < Defs.FOB_EXPAND_RADIUS + half.y:
			return ""
	return "The ford must be within %d m of a working FOB." % int(Defs.FOB_EXPAND_RADIUS)

