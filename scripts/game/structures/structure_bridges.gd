class_name StructureBridges
extends RefCounted
## What a bridge or a stone ford does as a structure: its deck on the water
## map as it's built and blown, routes changed when it's cut or opened, the
## demolition charges engineers lay on it (fuse, firing, wire cutting), and
## where men stand to work on it. Its state stays on the Structure (it's
## replicated with it); these are the rules, as static functions of it.
##
## Engineers pave a natural ford (Defs "stone_ford"): quarry stone tipped into
## the river where it's shallow enough to wade until it stands out of the
## water, and graded into a firm bed, an apron of it up each bank where the
## wheels churn. Nothing bogs down on the bottom any more, so vehicles cross
## at nearly their pace on the road: the Irish bridge of a farm track,
## or an assault force's own hard crossing. Stone tipped in the river can't be
## blown away, so it's anybody's once it's down.

## The fuse: long enough for the men who lit it to get off the spans.
const FUSE := 10.0
## Held charges fired from the bank: no one's out there to get clear.
const FIRE_DELAY := 2.0
## Seconds an engineer on the deck takes to find the charges and cut their
## leads: wire and fuse cord cut with pliers, the packs levered off the
## girders into the river.
const CUT_TIME := 4.0


## How high a stone ford's bed stands: a hand's breadth clear of the river, so
## its stones are dry on top and the water laps at their sides.
const FORD_TOP := WaterMap.LEVEL + 0.2


## (every peer) A finished stone ford's bed on the ground's heights: what the
## wheels and boots on it stand on. A client still laying out its ground does
## this once the river has been cut into it (ClientLoad._ground_done).
static func raise_ford(st: Structure) -> void:
	if not st.ford_laid or st.world.client_load._ground_task >= 0:
		return
	st.world.terrain.raise_ford(st.position, st.yaw, Vector2(st.size.x, st.size.z) * 0.5, FORD_TOP)


## (every peer) A finished stone ford marks the cells under it as paved, the
## same everywhere, from its replicated place and size: the routes and the
## going there change with them.
static func ford_check(st: Structure) -> void:
	if st.skind != StructureKind.STONE_FORD or st.ford_laid or not st.built or st.world == null or st.world.terrain == null:
		return
	st.ford_laid = true
	var tm: TerrainMap = st.world.terrain
	var cells := PackedInt32Array()
	var ax := Vector2(cos(st.yaw), -sin(st.yaw))
	var az := Vector2(sin(st.yaw), cos(st.yaw))
	var hx := st.size.x * 0.5
	var hz := st.size.z * 0.5
	var r := Vector2(hx, hz).length() + 1.0
	var map_h := TerrainMap.H
	var n := TerrainMap.N
	for z in range(maxi(0, floori(st.position.z - r + map_h)), mini(n - 1, floori(st.position.z + r + map_h)) + 1):
		for x in range(maxi(0, floori(st.position.x - r + map_h)), mini(n - 1, floori(st.position.x + r + map_h)) + 1):
			var d := Vector2(x - map_h + 0.5 - st.position.x, z - map_h + 0.5 - st.position.z)
			if absf(d.dot(ax)) > hx or absf(d.dot(az)) > hz:
				continue
			var i := z * n + x
			if tm.base[i] == TerrainMap.WATER:
				continue  # (past the ford's edge: deep water stays deep)
			tm.ford[i] = 1
			cells.append(i)
	StructureBridges.raise_ford(st)
	tm.refresh_cells(cells)
	tm.version += 1
	st.world.stat("ford_paved")
	if st.world.atmo and st.world.atmo.grass and not st.world.building:
		st.world.atmo.grass.request_rebuild(0.2)  # (the reeds under it are buried)


static func bridge_look(st: Structure) -> int:
	return StructureBridges.stage_of_bridge(st) * 100 + (10 if st.built else clampi(int(st.progress * 10.0), 0, 9))


static func stage_of_bridge(st: Structure) -> int:
	if st.variant == BridgeModels.QUAY:
		return 0
	return 2 if not st.built else (1 if st.wrecked else 0)


## The deck on the water map made to match the bridge (on every peer). With
## `force`, laid or lifted afresh whatever it was: once a peer has laid out its
## water, which paints every one of the map's own bridges as standing.
static func sync_deck(st: Structure, force := false) -> void:
	if st.skind != StructureKind.BRIDGE or st.variant == BridgeModels.QUAY or st.world == null or st.world.water == null:
		return
	var want := StructureBridges.stage_of_bridge(st)
	if want == st.deck_stage and not force:
		return
	var w: WaterMap = st.world.water
	if w.deck.is_empty():
		return  # (a peer still to lay out its water: it comes back here when it has)
	st.deck_stage = want
	var half := Vector2(st.size.x * 0.5, st.size.z * 0.5)
	if want == 2:
		w.set_deck(st.position, half, st.yaw, false)
	else:
		w.set_deck(st.position, half, st.yaw, true)
		if want == 1:
			w.set_deck(st.position, Vector2(half.x, st.size.z * BridgeModels.GAP), st.yaw, false)
	if OS.has_environment("FL_DEBUG_BRIDGE"):
		print("BRIDGE %s eid=%d stage=%d deck=%s t=%.1f" % ["host" if st.srv else "client", st.eid, want, StructureBridges.deck_line(st), st.world.time])


## (diagnostics, tests) The deck along the bridge's middle line, a metre at a
## time from its -z end: "#" where the water map has a deck, "." where not.
static func deck_line(st: Structure) -> String:
	var out := ""
	var b := Basis(Vector3.UP, st.yaw)
	for i in int(st.size.z):
		out += "#" if st.world.water.on_deck(st.position + b * Vector3(0, 0, i + 0.5 - st.size.z * 0.5)) else "."
	return out


## (every peer) Whatever about the bridge has changed since it was last looked
## at: its parts (what's solid, what's cover), its deck, its model.
static func bridge_check(st: Structure) -> void:
	if st._bridge_stage < 0:
		return
	var stage := StructureBridges.stage_of_bridge(st)
	if stage != st._bridge_stage:
		st._bridge_stage = stage
		if st.world.nav:
			st.world.nav.remove_structure(st)
		st._define_parts()
		if st.world.nav:
			st.world.nav.add_structure(st)
		if st.body:
			st.remove_child(st.body)
			st.body.queue_free()
			st.body = null
		if st.built and (st.srv or (st.world.has_view and st.view_active)):
			st._make_body()
		StructureBridges.sync_deck(st)
		st.world.terrain.structure_changed(st, true)
		st._compute_cover_pts()
		if st.srv and stage != 0:
			StructureBridges.reroute(st)
	if st.world.has_view and st.model != null and StructureBridges.bridge_look(st) != st.bridge_shown:
		st._rebuild_model()


## (server) Brought down: the middle spans drop into the river, and whatever
## was on them goes in too.
static func bridge_down(st: Structure) -> void:
	st.wrecked = true
	st.charge = 0.0
	st.armed = false
	st.net_dirty = true
	st.hp = 0.0
	st.world.stat("bridge_down")
	var b := Basis(Vector3.UP, st.yaw)
	var gap := st.size.z * BridgeModels.GAP
	var col := BridgeModels.color_of(st.variant)
	for k: float in [-0.6, 0.0, 0.6]:
		st.world.fx_event([Fx.DEBRIS, st.position + b * Vector3(0, 0.6, k * gap), col, 14])
	st.world.fx_event([Fx.COLLAPSE, st.position, Vector3(st.size.x * 0.5, 1.5, gap), st.yaw, col])
	# who was on the spans that fell: the men go into the water with them (and
	# swim for the bank: Soldier._alive), a vehicle goes to the bottom
	var inv := b.inverse()
	var fell := func(p: Vector3) -> bool:
		var l := inv * (p - st.position)
		return absf(l.x) < st.size.x * 0.5 + 0.3 and absf(l.z) < gap + 0.5
	for s: Soldier in st.world.soldiers_near(st.position, gap + st.size.x):
		if s.life == Soldier.Life.ALIVE or s.life == Soldier.Life.DOWNED:
			if fell.call(s.position):
				s.take_damage(st.world.rng.randf_range(25.0, 60.0), null, Vector3.DOWN, "explosion")
	for v: Vehicle in st.world.vehicles_near(st.position, gap + st.size.x):
		if not v.gone and not v.is_air() and not v.is_boat() and fell.call(v.position):
			v.into_river()
	st.world.send_msg(-1, "alert", "The %s at %s is down." % [st.display_name().to_lower(), Defs.grid_ref(st.position)], st.position)
	StructureBridges.bridge_check(st)


## Is this bridge rigged to blow by side `t`, waiting for the word?
static func armed_for(st: Structure, t: int) -> bool:
	if st.srv:
		return st.armed and st.charge_team == t and st.fuse_t < 0.0
	return st._armed_seen and t == st.world.local_team


## Can engineers blow this bridge? A standing one (a quay is the harbour wall).
static func can_demolish(st: Structure) -> bool:
	return st.skind == StructureKind.BRIDGE and st.built and not st.wrecked and not st.gone and st.variant != BridgeModels.QUAY


## (server) An engineer's work laying charges on the bridge. Another side's
## half-laid charges are pulled off first (they're found, and cut away).
## When they're all set the fuse is lit, unless they're to be held for the
## enemy (`hold`): then they're armed, to fire on the word (fire_charges).
## True while there's more to lay.
static func add_charge(st: Structure, amount: float, by_team: int, hold := false) -> bool:
	if not StructureBridges.can_demolish(st) or st.fuse_t >= 0.0 or (st.armed and st.charge_team == by_team):
		return false
	if by_team != st.charge_team:
		st.charge = 0.0
		st.armed = false
		st.charge_team = by_team
	st.charge = minf(1.0, st.charge + amount / BridgeModels.charge_time(st.variant))
	if st.charge < 1.0:
		return true
	if hold:
		st.armed = true
		st.world.stat("bridge_rigged")
		st.world.send_msg(by_team, "info", "The %s at %s is rigged to blow." % [st.display_name().to_lower(), Defs.grid_ref(st.position)], st.position)
		return false
	st.fuse_t = FUSE
	st.world.stat("bridge_charged")
	st.world.send_msg(by_team, "info", "Charges set on the %s at %s. Firing in %d seconds." % [st.display_name().to_lower(), Defs.grid_ref(st.position), int(FUSE)], st.position)
	return false


## (server) The held charges fired: the bridge goes in a moment.
static func fire_charges(st: Structure, by_team: int) -> bool:
	if not st.armed or st.charge_team != by_team or st.fuse_t >= 0.0 or not StructureBridges.can_demolish(st):
		return false
	st.armed = false
	st.fuse_t = FIRE_DELAY
	st.world.stat("bridge_fired")
	return true


## (server) The fuse burning down, and the charges going off.
static func fuse_tick(st: Structure, dt: float) -> void:
	if st.charge > 0.0 and st.charge_team >= 0:
		StructureBridges.cut_tick(st, dt)
	if st.fuse_t < 0.0:
		return
	if not StructureBridges.can_demolish(st):
		st.fuse_t = -1.0  # (brought down some other way first)
		st.charge = 0.0
		st.armed = false
		return
	st.fuse_t -= dt
	if st.fuse_t > 0.0:
		return
	st.fuse_t = -1.0
	st.charge = 0.0
	st.world.stat("bridge_demolished")
	StructureBridges.bridge_down(st)
	# the charges on the piers under the middle spans: their blast and their
	# splinters, for whoever was still out there
	var b := Basis(Vector3.UP, st.yaw)
	var gap := st.size.z * BridgeModels.GAP
	for k: float in [-0.5, 0.5]:
		st.world.combat.explode(st.position + b * Vector3(0, 0.3, k * gap), {"dmg": 140.0, "radius": 5.0, "size": 1.6, "team": -1})


## (server) The other side's engineers out on a bridge with charges on it,
## laid or being laid: they find them and cut them away, the way the men who
## rushed the Remagen bridge went under the deck with pliers for the firing
## leads. Anyone can see charges strapped under a deck from on it; it takes an
## engineer to know which wire to cut. A lit fuse can be beaten the same way
## if he's out there in time.
static func cut_tick(st: Structure, dt: float) -> void:
	st.cut_look -= dt
	if st.cut_look > 0.0:
		return
	var step := 0.5 - st.cut_look
	st.cut_look = 0.5
	var cutter: Soldier = null
	var inv := Basis(Vector3.UP, st.yaw).inverse()
	for s: Soldier in st.world.soldiers_near(st.position, st.size.z * 0.5 + 2.0):
		if s.life != Soldier.Life.ALIVE or s.team < 0 or s.team == st.charge_team or s.riding != null \
				or not s.udef.get("engineer", false):
			continue
		var l := inv * (s.position - st.position)
		if absf(l.x) < st.size.x * 0.5 + 0.5 and absf(l.z) < st.size.z * 0.5:
			cutter = s
			break
	if cutter == null:
		st.cut_t = 0.0
		return
	st.cut_t += step
	if st.cut_t < CUT_TIME:
		return
	var what := st.display_name().to_lower()
	var at := Defs.grid_ref(st.position)
	st.world.stat("bridge_charges_cut")
	st.world.send_msg(cutter.team, "info", "Our engineers cut the charges off the %s at %s." % [what, at], st.position)
	st.world.send_msg(st.charge_team, "alert", "The enemy have cut our charges on the %s at %s." % [what, at], st.position)
	cutter.say("Leads cut! Bridge is safe!", true)
	st.charge = 0.0
	st.charge_team = -1
	st.armed = false
	st.fuse_t = -1.0
	st.cut_t = 0.0


## Where an engineer lays his charges: on the deck over the middle spans, on
## the side he comes from.
static func charge_spot(st: Structure, from: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var b := Basis(Vector3.UP, st.yaw)
	var end := 1.0 if (b * Vector3(0, 0, 1)).dot(from - st.position) > 0.0 else -1.0
	var gap := st.size.z * BridgeModels.GAP
	return st.position + b * Vector3(rng.randf_range(-0.3, 0.3) * st.size.x, 0, end * rng.randf_range(0.3, 0.8) * gap)


## Where the men who set the charges wait for them to go: up the road from the
## end they came from, well clear of the spans.
static func charge_cover(st: Structure, from: Vector3) -> Vector3:
	var b := Basis(Vector3.UP, st.yaw)
	var end := 1.0 if (b * Vector3(0, 0, 1)).dot(from - st.position) > 0.0 else -1.0
	return st.world.nav.nearest_walkable(st.position + b * Vector3(0, 0, end * (st.size.z * 0.5 + 14.0)))


## (server) The bridge is shut (a span down, or not up yet): everyone whose
## route on still runs over its middle plans another now, the way a driver
## told the bridge is out turns off for the next one, rather than driving on
## to the brink and sitting there till he finds out for himself. (Their
## watchdogs would get them there in the end, a few seconds stuck later.)
static func reroute(st: Structure) -> void:
	var inv := Basis(Vector3.UP, st.yaw).inverse()
	var hx := st.size.x * 0.5 + 1.0
	var hz := st.size.z * BridgeModels.GAP + 1.0
	var over := func(pts: PackedVector3Array, from: int) -> bool:
		for i in range(maxi(from - 1, 0), pts.size() - 1):
			var a := inv * (pts[i] - st.position)
			var d := inv * (pts[i + 1] - st.position) - a
			# (the leg against the gap's box, in the bridge's own frame)
			var t0 := 0.0
			var t1 := 1.0
			for ax: int in [0, 2]:
				var lo: float = -hx if ax == 0 else -hz
				var hi: float = -lo
				var o: float = a[ax]
				var dd: float = d[ax]
				if absf(dd) < 0.0001:
					if o < lo or o > hi:
						t0 = 2.0
					continue
				var u := (lo - o) / dd
				var v := (hi - o) / dd
				t0 = maxf(t0, minf(u, v))
				t1 = minf(t1, maxf(u, v))
			if t0 <= t1:
				return true
		return false
	for s: Soldier in st.world.soldiers:
		if s.life != Soldier.Life.ALIVE or s.path_i >= s.path.size() or not over.call(s.path, s.path_i):
			continue
		st.world.stat("bridge_reroute")
		var g := s.path[s.path.size() - 1]
		s.path = PackedVector3Array()
		s.go_to(g, s.goal_kind, s.move_mode)
	for v: Vehicle in st.world.vehicles:
		if v.gone or v.is_air() or v.is_boat() or v.path_i >= v.path.size() or not over.call(v.path, v.path_i):
			continue
		st.world.stat("bridge_reroute")
		v.reroute()


## (server) Mended: the spans are back across.
static func bridge_up(st: Structure) -> void:
	st.wrecked = false
	st.hp = st.max_hp
	st.net_dirty = true
	st.world.stat("bridge_repaired")
	st.world.send_msg(-1, "info", "The %s at %s is open again." % [st.display_name().to_lower(), Defs.grid_ref(st.position)], st.position)
	StructureBridges.bridge_check(st)


## Where an engineer works on a bridge: on the bank at the end nearest him,
## beside the deck (a fallen span is mended, and a new one launched, from the
## bank).
static func bridge_work_spot(st: Structure, from: Vector3, rng: RandomNumberGenerator) -> Vector3:
	var b := Basis(Vector3.UP, st.yaw)
	var along := b * Vector3(0, 0, 1)
	var end := 1.0 if along.dot(from - st.position) > 0.0 else -1.0
	if not st.built:
		end = -1.0  # (a new bridge goes out from the bank it's launched from)
	var p := st.position + b * Vector3(rng.randf_range(-0.5, 0.5) * st.size.x, 0, end * (st.size.z * 0.5 + 1.5))
	return st.world.nav.nearest_walkable(p)
