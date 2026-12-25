class_name NavalAI
extends RefCounted
## The AI commander's navy. Once it has a factory and the map has a coast it
## builds a Boat Dock on its own stretch of shore, and keeps a gunboat or two
## and a transport there:
##   - gunboats go after whatever of the enemy it can see near the water (men
##     on the beach, boats, trucks on the coast road) and otherwise patrol the
##     water off the front;
##   - the transport runs raids: it picks up an idle squad at the shore, takes
##     it round by water and lands it on a beach on the enemy's flank, near
##     whatever the commander is attacking, then comes back for more.
## Boats live on the water nav (Nav.find_boat_path); everything here is
## orders through the same command interface a player uses.

const TICK := 5.0


static func armed(v: Vehicle) -> bool:
	return String(v.vdef.get("mg", "")) != "" or v.vdef.get("cannon", false)


static func transport(v: Vehicle) -> bool:
	return v.seats() > 0


# --- the dock ---------------------------------------------------------------------------

static func dock_wanted(c: CommanderAI, sup: int) -> bool:
	var w: WaterMap = c.world.water
	if w.coast.is_empty() or not c._my_structs("dock").is_empty() or c._my_structs("factory").is_empty():
		return false
	return c.world.time > 420.0 and sup > int(Defs.BUILDINGS.dock.cost) + 60 + c.economy.fob_reserve()


const SHORE_STEP := 12  # metres between the places looked at along the shore


## How many places along our stretch of the coast dock_spot looks at.
static func shore_spots() -> int:
	return maxi(0, ceili((int(MapDims.HALF - 70.0) - int(MapDims.HALF * 0.12)) / float(SHORE_STEP)))


## A spot on our stretch of the coast, the jetty out into the sea: the best of
## `count` places along it, the `from`th on, and the `best` of those before
## them. [pos, yaw, how far along from our front FOB], or [] if none will do.
static func dock_spot(c: CommanderAI, from: int, count: int, best: Array) -> Array:
	var w: WaterMap = c.world.water
	var front: Structure = c._front_fob()
	var yaw := -PI * 0.5  # front (the jetty) to the east: the sea
	for i in range(from, mini(from + count, shore_spots())):
		var z := float(int(MapDims.HALF * 0.12) + i * SHORE_STEP) * (1.0 if c.team == 0 else -1.0)
		var p := TrenchNet.snap_pos(Vector3(w.coast_x(z) - 10.0, 0, z))
		var err: String = c.world.placement_error(c.team, "dock", p, yaw)
		if err != "":
			continue
		var d: float = absf(z - (front.position.z if front else z)) + c.rng.randf() * 10.0
		if best.is_empty() or d < float(best[2]):
			best = [p, yaw, d]
	return best


# --- production -----------------------------------------------------------------------------

## What to hold back from the barracks for the first boat out of an idle dock.
static func saving(c: CommanderAI) -> int:
	for dk: Structure in c._my_structs("dock", true):
		if not dk.queue.is_empty():
			return 0
		for v in c.world.vehicles:
			if v.team == c.team and not v.gone and v.is_boat():
				return 0
		var k := _pick(c, true)
		if k == "":
			k = _pick(c, false)
		return int(Defs.VEHICLES[k].cost) if k != "" else 0
	return 0


## Queues boats at idle docks; returns the supply spent.
static func produce(c: CommanderAI, sup: int, saving_v: int) -> int:
	var spent := 0
	for dk: Structure in c._my_structs("dock", true):
		if not dk.queue.is_empty():
			continue
		var n_arm := 0
		var n_tr := 0
		for v in c.world.vehicles:
			if v.team != c.team or v.gone or not v.is_boat():
				continue
			if armed(v):
				n_arm += 1
			if transport(v):
				n_tr += 1
		var want := ""
		if n_arm < 1 + int(c.world.time / 1000.0) + (1 if _big_enemy(c) else 0):
			want = _pick(c, true, sup - spent - saving_v)
		if want == "" and n_tr < 1 and c.world.time > 520.0:
			want = _pick(c, false)
		if want != "" and sup - spent >= int(Defs.VEHICLES[want].cost) + saving_v:
			c._cmd({"t": "train", "building": dk.eid, "item": want})
			spent += int(Defs.VEHICLES[want].cost)
	return spent


## The best boat the side can build, armed (a gunboat) or a transport. A
## warship it can't afford with `sup` (and a little over) isn't the best it
## can build: it builds what it can rather than save for ever. Against an
## enemy cruiser or battleship, with no torpedo boat of its own yet, the
## torpedo boat comes first: guns don't sink them, torpedoes do.
static func _pick(c: CommanderAI, gun: bool, sup := 1 << 30) -> String:
	var best := ""
	var bs := -1.0
	var torpedo_wanted := gun and _big_enemy(c) and not _have(c, "torpedo", 3000.0)
	for k: String in Defs.BUILDINGS.dock.produces[c.team]:
		if c.world.rules.tier_needed(c.team, k) != "":
			continue
		var d: Dictionary = Defs.VEHICLES[k]
		var is_armed := String(d.get("mg", "")) != "" or d.has("torpedo")
		if gun and not is_armed:
			continue
		if not gun and int(d.get("seats", 0)) == 0:
			continue
		if gun and int(d.cost) > sup + 120 and int(d.cost) > 400:
			continue
		var s := float(d.hp) if gun else float(d.get("seats", 0)) * 50.0 + (30.0 if is_armed else 0.0)
		if torpedo_wanted and d.has("torpedo") and float(d.hp) < 3000.0:
			s += 1e5
		if s > bs:
			bs = s
			best = k
	return best


## A warship of theirs has been seen on our water: a cruiser or a battleship.
static func _big_enemy(c: CommanderAI) -> bool:
	for v: Vehicle in c.world.vehicles:
		if v.team != c.team and v.team >= 0 and not v.gone and v.is_boat() and float(v.vdef.hp) >= 3000.0 and v.visible_to_team(c.team):
			return true
	return false


## One of our boats carries this weapon (its vdef has the key), one smaller
## than `max_hp` if given (a torpedo boat, not a cruiser's tubes).
static func _have(c: CommanderAI, what: String, max_hp := INF) -> bool:
	for v: Vehicle in c.world.vehicles:
		if v.team == c.team and not v.gone and v.is_boat() and v.vdef.has(what) and float(v.vdef.hp) < max_hp:
			return true
	return false


# --- at sea ------------------------------------------------------------------------------------

static func tick(c: CommanderAI, boats: Array) -> void:
	if c.world.time < float(c.get_meta("naval_t", 0.0)):
		return
	c.set_meta("naval_t", c.world.time + TICK)
	var roles: Dictionary = c.get_meta("boat_roles", {})
	# one boat that can carry men runs the raids (the unarmed one if there is
	# one); the rest are gunboats
	var ferry: Vehicle = null
	for v: Vehicle in boats:
		if not v.gone and transport(v) and (ferry == null or (armed(ferry) and not armed(v)) or (armed(ferry) == armed(v) and v.eid < ferry.eid)):
			ferry = v
	for v: Vehicle in boats:
		if v.gone:
			continue
		if v == ferry:
			_raid(c, v, roles)
		else:
			_patrol(c, v, roles)
	for id: Variant in roles.keys():
		if c.world.entity(int(id)) == null:
			roles.erase(id)
	c.set_meta("boat_roles", roles)


## A gunboat: after anything of theirs it can see near the water, else off
## the front on patrol.
static func _patrol(c: CommanderAI, v: Vehicle, roles: Dictionary) -> void:
	var w: World = c.world
	if v.vdef.has("torpedo") and v.torp_left == 0 and not v.vdef.has("art"):
		# a torpedo boat with her tubes empty is no use out there: back to the
		# dock to load again (Warship._dock_tick), then out
		_home(c, v, roles, "rearm")
		return
	if String(roles.get(v.eid, {}).get("role", "")) == "rearm" and v.torp_left < Warship.torpedoes(v):
		return
	var best := _nearest_by_water(c, v)
	var r: Dictionary = roles.get(v.eid, {})
	var bv := best as Vehicle
	if best and v.vdef.has("art") and not (bv and bv.is_boat()):
		# a warship doesn't close the beach to fight what's on it: her guns
		# reach far inland (VehicleArtillery.tick); she stands off, broadside on,
		# out of the reach of anything ashore, and lets them work
		var off := w.nav.nearest_boat(Vector3(w.water.coast_x(best.position.z) + 70.0, 0, best.position.z), 60.0) if not w.water.coast.is_empty() else Vector3.INF
		if off != Vector3.INF and (String(r.get("role", "")) != "bombard" or w.time - float(r.get("t", 0.0)) > 40.0):
			v.order_move(off)
			roles[v.eid] = {"role": "bombard", "t": w.time}
			w.stat("ai_ship_bombard")
		return
	if best:
		# (a torpedo boat stands off at her tubes' reach; a gunboat closes to its guns')
		var standoff := 35.0 if not v.vdef.has("torpedo") else 160.0
		var spot: Vector3 = w.nav.nearest_boat(best.position + Defs.flat(v.position - best.position).normalized() * standoff, 45.0)
		if spot != Vector3.INF and (String(r.get("role", "")) != "hunt" or w.time - float(r.get("t", 0.0)) > 15.0):
			v.order_assault(spot)
			roles[v.eid] = {"role": "hunt", "t": w.time}
			w.stat("ai_boat_hunt")
		return
	if v.path_i < v.path.size() and w.time - float(r.get("t", 0.0)) < 50.0:
		return
	var cand := _patrol_spot(c, v)
	if cand != Vector3.INF:
		v.order_assault(cand)
		roles[v.eid] = {"role": "patrol", "t": w.time}


## The nearest enemy `v` can see within 260 m that's near enough the water
## for her guns (not in the air, not inland): null if none.
static func _nearest_by_water(c: CommanderAI, v: Vehicle) -> Entity:
	var w: World = c.world
	var best: Entity = null
	var bd := 260.0
	for e: Entity in w.units_near(v.position, 260.0):
		if e.team == c.team or e.team < 0 or e.gone or not e.visible_to_team(c.team):
			continue
		var es := e as Soldier
		if es and es.life != Soldier.Life.ALIVE:
			continue
		var ev := e as Vehicle
		if ev and ev.is_air():
			continue
		var wp: Vector3 = w.nav.nearest_boat(e.position, 45.0)
		if wp == Vector3.INF:
			continue  # inland: out of reach of its guns
		var d := Defs.flat(e.position - v.position).length()
		if d < bd:
			bd = d
			best = e
	return best


## Where to patrol: off the front, on the stretch of water level with our
## front line (on the coast, else the river). INF if nowhere.
static func _patrol_spot(c: CommanderAI, v: Vehicle) -> Vector3:
	var w: World = c.world
	var front: Structure = c._front_fob()
	var ed: Vector3 = c._enemy_dir()
	var z: float = (front.position.z if front else 0.0) + ed.z * c.rng.randf_range(30.0, 110.0)
	var cand := Vector3.INF
	if not w.water.coast.is_empty():
		cand = w.nav.nearest_boat(Vector3(w.water.coast_x(z) + c.rng.randf_range(25.0, 70.0), 0, z), 60.0)
	var path: PackedVector3Array = w.nav.find_boat_path(v.position, cand) if cand != Vector3.INF else PackedVector3Array()
	if path.is_empty() and not w.water.rivers.is_empty():
		# (it's on the river)
		var best_p := Vector3.INF
		var pts: PackedVector3Array = w.water.rivers[0].pts
		for p in pts:
			if best_p == Vector3.INF or absf(p.z - z) < absf(best_p.z - z):
				best_p = p
		cand = w.nav.nearest_boat(best_p, 30.0)
	return cand


## A transport: load an idle squad at the shore, land it on the enemy's flank.
static func _raid(c: CommanderAI, v: Vehicle, roles: Dictionary) -> void:
	var w: World = c.world
	var r: Dictionary = roles.get(v.eid, {"role": "idle", "t": 0.0})
	var phase := String(r.get("role", "idle"))
	match phase:
		"idle":
			_raid_pick(c, v, roles, r)
		"pickup":
			_raid_board(c, v, roles, r)
		"raid":
			_raid_land(c, v, roles, r)
		"home":
			_home(c, v, roles, "idle")
			roles[v.eid] = {"role": "idle", "t": w.time + c.rng.randf_range(150.0, 260.0)}


## Idle at the dock: pick a reserve squad near the water to take on a raid,
## and go for it.
static func _raid_pick(c: CommanderAI, v: Vehicle, roles: Dictionary, r: Dictionary) -> void:
	var w: World = c.world
	if w.time < float(r.get("t", 0.0)):
		return
	var pick := _raid_squad(c, v)
	if pick == null:
		roles[v.eid] = {"role": "idle", "t": w.time + 30.0}
		return
	var pickup: Vector3 = w.nav.nearest_boat(pick.centroid(), 220.0, w.nav.water_body(v.position))
	if pickup == Vector3.INF or w.nav.find_boat_path(v.position, pickup).is_empty():
		roles[v.eid] = {"role": "idle", "t": w.time + 60.0}
		return
	c.roles[pick.sid] = {"role": "raid", "t": w.time}
	v.order_move(pickup)
	roles[v.eid] = {"role": "pickup", "t": w.time, "sq": pick.sid}
	w.stat("ai_raid_pickup")


## The squad to take: a reserve squad of riflemen or the like near enough
## to the water to walk down to it (and few enough to fit), the nearest
## counting her run to fetch them. Null if none.
static func _raid_squad(c: CommanderAI, v: Vehicle) -> Squad:
	var w: World = c.world
	var pick: Squad = null
	var pd := 300.0
	# a reserve squad: one doing nothing, out at an outpost, or - if
	# there are plenty - one of the squads garrisoning the FOBs
	var garrisons := 0
	for sq: Squad in w.squads.values():
		if sq.team == c.team and sq.owner == c.peer and String(c.roles.get(sq.sid, {}).get("role", "")) == "garrison":
			garrisons += 1
	var ok_roles := ["idle", "outpost", "garrison"] if garrisons >= 3 else ["idle", "outpost"]
	for sq: Squad in w.squads.values():
		if sq.team != c.team or sq.owner != c.peer or sq.plan != null or sq.drill != "" or not sq.kind in ["rifle_squad", "fighter_cell", "mech_team", "mech_cell", "at_team", "rpg_team", "mg_team", "pkm_team"]:
			continue  # (riflemen and the like: the engineers have building to do)
		if not String(c.roles.get(sq.sid, {}).get("role", "idle")) in ok_roles or sq.alive_members().size() < 3 or sq.alive_members().size() > v.seats() + 2:
			continue
		var wp: Vector3 = w.nav.nearest_boat(sq.centroid(), 200.0, w.nav.water_body(v.position))
		if wp == Vector3.INF:
			continue
		var d := Defs.flat(sq.centroid() - wp).length() + Defs.flat(wp - v.position).length() * 0.2
		if d < pd:
			pd = d
			pick = sq
	return pick


## Off the beach for them: they board, and once they're aboard (or it's
## taken long enough) she's away; too long and the raid's off.
static func _raid_board(c: CommanderAI, v: Vehicle, roles: Dictionary, r: Dictionary) -> void:
	var w: World = c.world
	var sq: Squad = w.squads.get(int(r.sq))
	if sq == null or not sq.has_alive_members():
		roles[v.eid] = {"role": "home", "t": w.time}
		return
	if v.path_i >= v.path.size() and absf(v.speed) < 0.8 and String(r.get("boarding", "")) == "":
		sq.order_board(v)
		r["boarding"] = "yes"
		roles[v.eid] = r
	var aboard := 0
	for s: Variant in v.passengers:
		if is_instance_valid(s) and not s.gone:
			aboard += 1
	var left := sq.alive_members().size()  # (still ashore: the ones aboard are hidden)
	if aboard > 0 and (left == 0 or w.time - float(r.t) > 110.0):
		_launch(c, v, roles, sq)
	elif w.time - float(r.t) > 170.0:
		c.roles[sq.sid] = {"role": "idle", "t": w.time}
		roles[v.eid] = {"role": "home", "t": w.time}


## On the raid: putting them ashore, then home for the next lot.
static func _raid_land(c: CommanderAI, v: Vehicle, roles: Dictionary, r: Dictionary) -> void:
	var w: World = c.world
	if v.passengers.is_empty():
		# they're ashore: back to the dock for the next lot
		roles[v.eid] = {"role": "home", "t": w.time}
		w.stat("ai_raid_landed")
	elif v.path_i >= v.path.size() and absf(v.speed) < 0.5 and w.time - float(r.t) > 20.0:
		v.dismount()


## Away with them: to a beach near something worth hitting - what we're
## attacking, or an enemy FOB or village near the water - not right under
## his guns; the men go in on it once ashore.
static func _launch(c: CommanderAI, v: Vehicle, roles: Dictionary, sq: Squad) -> void:
	var w: World = c.world
	var body: int = w.nav.water_body(v.position)
	var goals: Array[Vector3] = []
	if c.attack_target and not c.attack_target.gone:
		goals.append(c.attack_target.position)
	for f: Structure in w.rules.fobs(1 - c.team):
		goals.append(f.position)
	for kp: Dictionary in w.key_points:
		goals.append(kp.pos)
	var front: Structure = c._front_fob()
	var best := Vector3.INF
	var tgt := Vector3.INF
	var bs := 1e9
	for g in goals:
		var land: Vector3 = w.nav.nearest_boat(g, 200.0, body)
		if land == Vector3.INF:
			continue
		var s := Defs.flat(land - g).length() + (Defs.flat(g - front.position).length() * 0.3 if front else 0.0)
		for e: Entity in w.units_near(land, 45.0):
			if e.team != c.team and e.team >= 0 and e.visible_to_team(c.team):
				s += 60.0  # not straight into them
		if s < bs and not w.nav.find_boat_path(v.position, land).is_empty():
			bs = s
			best = land
			tgt = g
	if best == Vector3.INF:
		# nowhere to go: put them back ashore
		v.dismount()
		c.roles[sq.sid] = {"role": "idle", "t": w.time}
		roles[v.eid] = {"role": "home", "t": w.time}
		return
	v.order_move(best)
	v.assault_dest = tgt  # (the men go in on it once ashore: see Vehicle.dismount)
	c.roles[sq.sid] = {"role": "attack", "t": w.time}
	roles[v.eid] = {"role": "raid", "t": w.time}
	w.stat("ai_raid_launch")


## Back to lie off our dock (`role` what she's doing there).
static func _home(c: CommanderAI, v: Vehicle, roles: Dictionary, role: String) -> void:
	var w: World = c.world
	if String(roles.get(v.eid, {}).get("role", "")) == role and v.path_i < v.path.size():
		return
	var docks: Array = c._my_structs("dock", true)
	if not docks.is_empty():
		var dk: Structure = docks[0]
		var spot: Vector3 = w.nav.nearest_boat(dk.position + dk.front_dir() * (dk.size.z * 0.5 + 18.0 + float((v.vdef.size as Vector3).z) * 0.3), 50.0)
		if spot != Vector3.INF:
			v.order_move(spot)
			if role == "rearm":
				w.stat("ai_boat_rearm")
	roles[v.eid] = {"role": role, "t": w.time}
