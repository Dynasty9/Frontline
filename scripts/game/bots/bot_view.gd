class_name BotView
extends RefCounted
## A side's battle as an outside program commanding it sees it, and the orders
## it may give (docs/AI_BENCHMARK.md). BotApi serves it to programs connected
## to a running game; the AI benchmark's bots play through it.
##
## A side a bot commands has no AI commander (Net.start_game: "bot_sides"):
## the bot commands it as one would have, through World.execute_cmd as peer
## -1 - team: its squads, vehicles, buildings, supply and fire support, with
## the squads' and crews' own drills doing the fighting under them. Only the
## commander changes; everything below him is the same game for everyone, and
## the battle runs at its own pace whatever the bot does.
##
## It sees what its side sees (each entity's vis_mask: the fog of war a player
## has), plus the enemy buildings it has seen before (a commander's map keeps
## them marked) and where the enemy's HQ stands (known from the start, as the
## AI commanders know it).

## Orders a bot may give: everything a commander gives his forces. Taking
## a vehicle's controls by hand, chat, co-commander delegation and the
## observer's show support aren't commanding a side, so they're left out.
const ORDERS := ["move", "assault", "defend", "attack", "stop", "retreat", "dismount", "stance", "roe", "prio", "pop_smoke",
	"build", "build_many", "fire_mission", "work", "enter", "board", "throw", "support", "train", "research", "cancel",
	"rally", "sling", "rope", "unit"]
## At most this many orders in one act (a commander's net carries only so much).
const MAX_ORDERS := 40

## Per side: enemy buildings seen, eid -> what was last seen of it.
var _seen: Array = [{}, {}]


## Puts a bot's name on the after-action report for side `team`.
static func name_side(w: World, team: int, bot_name: String) -> void:
	var rec: Variant = w.battle.players.get(-1 - team)
	if rec is Dictionary and bot_name != "":
		rec.name = bot_name.left(60)


## The battle as side `team` sees it.
func observe(w: World, team: int) -> Dictionary:
	var r := w.rules
	var enemy := 1 - team
	var mine := _own_structures(w, team)
	var hq: Structure = r.depots[team]
	var ehq: Structure = r.depots[enemy]
	return {"t": snappedf(w.time, 0.1), "winner": w.winner, "team": team, "side": Defs.TEAM_NAMES[team], "map_half": MapDims.HALF,
		"supply": r.supply_total(team), "income": r.income(team), "hq": (_xz(hq.position) as Variant) if hq else null,
		"enemy_hq": (_xz(ehq.position) as Variant) if ehq else null, "upgrades": r.upgrades[team].keys(),
		"squads": _own_squads(w, team), "vehicles": _own_vehicles(w, team), "structures": mine, "towns": _towns(r), "support": _support(r, team),
		"enemy": {"soldiers": _seen_soldiers(w, team), "vehicles": _seen_vehicles(w, team), "structures": _seen[team].values()}}


static func _own_squads(w: World, team: int) -> Array:
	var squads := []
	for sq: Squad in w.squads.values():
		if sq.team != team or sq.members.is_empty():
			continue
		var alive: Array = sq.alive_members()
		if alive.is_empty():
			continue
		var riding := 0
		for m: Soldier in alive:
			if is_instance_valid(m.riding):
				riding = m.riding.eid
				break
		squads.append({"id": sq.sid, "kind": sq.kind, "men": alive.size(), "of": sq.members.size(), "pos": _xz(sq.centroid()),
			"order": sq.order, "goal": _xz(sq.order_pos), "drill": sq.drill, "morale": roundi(sq.morale), "riding": riding,
			"building": sq.build_target.eid if is_instance_valid(sq.build_target) and not sq.build_target.gone else 0})
	return squads


static func _own_vehicles(w: World, team: int) -> Array:
	var vehicles := []
	for v in w.vehicles:
		if v.team != team or v.gone or v.hp <= 0.0:
			continue
		vehicles.append({"id": v.eid, "kind": v.vkind, "hp": roundi(v.hp), "max_hp": roundi(v.max_hp), "pos": _xz(v.position),
			"pax": v.passengers.size(), "auto": v.is_auto()})
	return vehicles


## This side's buildings; the enemy's it can see now are noted in _seen.
func _own_structures(w: World, team: int) -> Array:
	var enemy := 1 - team
	var mine := []
	var seen_now := {}
	for st in w.structures:
		if st.gone or st.skind in BotView._SCENERY or st.skind == StructureKind.TOWN:
			continue
		if st.team == team:
			var d := {"id": st.eid, "kind": st.skind, "built": st.built, "progress": snappedf(st.progress, 0.01), "hp": roundi(st.hp),
				"pos": _xz(st.position), "wrecked": st.wrecked}
			if st.skind == StructureKind.FOB:
				d["supply"] = int(st.supply)
				d["name"] = st.sname
			if not st.queue.is_empty():
				d["queue"] = st.queue.map(func(q: Dictionary) -> String: return String(q.item))
			mine.append(d)
		elif st.team == enemy and st.visible_to_team(team):
			seen_now[st.eid] = true
			_seen[team][st.eid] = {"id": st.eid, "kind": st.skind, "pos": _xz(st.position), "built": st.built, "wrecked": st.wrecked,
				"hp": roundi(st.hp), "seen_t": snappedf(w.time, 0.1)}
	# a building seen before stays on the map until it's seen gone
	for eid: Variant in _seen[team].keys():
		var e: Entity = w.entities.get(eid)
		if (e == null or e.gone) and not seen_now.has(eid) and _could_see(w, team, _seen[team][eid].pos):
			_seen[team].erase(eid)
	return mine


static func _seen_soldiers(w: World, team: int) -> Array:
	var enemy := 1 - team
	var foes := []
	for s in w.soldiers:
		if s.team == enemy and s.life in [Soldier.Life.ALIVE, Soldier.Life.DOWNED] and s.visible_to_team(team):
			foes.append({"id": s.eid, "type": s.utype, "pos": _xz(s.position), "squad": s.sid})
	return foes


static func _seen_vehicles(w: World, team: int) -> Array:
	var enemy := 1 - team
	var foe_veh := []
	for v in w.vehicles:
		if v.team == enemy and not v.gone and v.hp > 0.0 and v.visible_to_team(team):
			foe_veh.append({"id": v.eid, "kind": v.vkind, "pos": _xz(v.position), "hp": roundi(v.hp)})
	return foe_veh


static func _towns(r: Rules) -> Array:
	var towns := []
	for tn: Variant in r.towns():
		towns.append({"id": tn.eid, "name": tn.sname, "pos": _xz(tn.zone_c if tn.zone_c != Vector3.INF else tn.position),
			"r": snappedf(tn.zone_r, 0.1), "owner": tn.team})
	return towns


static func _support(r: Rules, team: int) -> Array:
	var support := []
	for k: Variant in Defs.supports_for(team):
		support.append({"kind": k, "cost": int(Defs.SUPPORT[k].cost), "ready_in": maxi(0, ceili(r.support_left(team, k)))})
	return support


## Whether side `team` has eyes on a spot now (any of its men or vehicles
## within 60 m): a building it marked there and can't see has gone.
func _could_see(w: World, team: int, xz: Array) -> bool:
	var p := Vector3(float(xz[0]), 0.0, float(xz[1]))
	for s in w.soldiers_near(p, 60.0):
		if s.team == team and s.life == Soldier.Life.ALIVE:
			return true
	return false


## Gives side `team`'s orders, in turn, and says what came of each.
static func act(w: World, team: int, orders: Array) -> Array:
	var out := []
	for i in orders.size():
		if i >= MAX_ORDERS:
			out.append(_fail("more than %d orders in one act" % MAX_ORDERS))
		else:
			out.append(_act_one(w, team, orders[i]))
	return out


static func _fail(error: String) -> Dictionary:
	return {"ok": false, "error": error}


## Checks one order, gives it, and says what came of it.
static func _act_one(w: World, team: int, o: Variant) -> Dictionary:
	var peer := -1 - team
	if not o is Dictionary:
		return _fail("an order is an object: {t: ..., ...}")
	var d: Dictionary = o.duplicate(true)
	var t := String(d.get("t", ""))
	if not t in ORDERS:
		return _fail("unknown order %s (one of %s)" % [t, ", ".join(ORDERS)])
	for k: String in ["team", "peer"]:
		d.erase(k)
	var bad := _bad_fields(d)
	if bad != "":
		return _fail(bad)
	# places come as [x, z] (or {v3: ...}, as the test port has them)
	for k: String in ["pos", "face", "dir", "assault"]:
		if d.get(k) is Array:
			d[k] = _v3(d[k])
	if d.get("items") is Array:
		d["items"] = (d["items"] as Array).map(func(it: Variant) -> Variant: return [_v3(it[0])] + it.slice(1) if it is Array and not it.is_empty() and it[0] is Array else it)
	var res := {"ok": true}
	var sqs: Array = UnitOrders.squads_of(w, peer, d.get("squads", []))
	var vehs: Array = UnitOrders.vehicles_of(w, peer, d.get("vehicles", []))
	if d.has("squads") or d.has("vehicles"):
		res["squads"] = sqs.size()
		res["vehicles"] = vehs.size()
		if sqs.is_empty() and vehs.is_empty() and not t in ["fire_mission"]:
			return _fail("none of those squads or vehicles are yours to command")
	if d.has("pos") and not d.pos is Vector3:
		return _fail("pos is [x, z]")
	var st: Variant = w.entities.get(int(d.get("building", 0)))
	var err := _before(w, team, t, d, st, res)
	if err != "":
		return _fail(err)
	var supply0 := w.rules.supply_total(team)
	var n0 := w.structures.size()
	var q0: int = st.queue.size() if st is Structure else 0
	w.log_input(peer, d)
	w.execute_cmd(peer, d)
	match t:
		"build":
			if w.structures.size() <= n0:
				return _fail("not placed (not enough supply near it, or outside the build radius of a FOB)")
		"train", "research":
			if st.queue.size() <= q0:
				return _fail("not queued (queue full, not enough supply at a FOB near it, research needed first, or not made there)")
		"support":
			if w.rules.supply_total(team) >= supply0:
				return _fail("not called (cooldown, or not enough supply)")
	return res


## What an order can be checked for before it's given ("" if it's fine): a
## building's ground, a queue's building. A build's "search" is settled here,
## into d's pos (and res's).
static func _before(w: World, team: int, t: String, d: Dictionary, st: Variant, res: Dictionary) -> String:
	match t:
		"build":
			# "search": R - anywhere within R m of pos that will take it
			# (spot: the same search for everyone)
			if d.has("search") and d.get("pos") is Vector3:
				var found: Variant = spot(w, team, String(d.get("kind", "")), d.pos, float(d.get("yaw", 0.0)), clampf(float(d.search), 3.0, 60.0))
				d.erase("search")
				if found == null:
					return "nowhere within that search of pos takes it"
				d["pos"] = _v3(found)
				res["pos"] = found
			return w.placement_error(team, String(d.get("kind", "")), d.get("pos", Vector3.INF), float(d.get("yaw", 0.0)))
		"train", "research":
			if not st is Structure or st.team != team:
				return "building %s isn't one of yours" % str(d.get("building"))
	return ""


## What's wrong with an order's fields, as far as can be told before it's
## given ("" if nothing): unit lists are lists of ids, ids are numbers, names
## are text. A program's mistake gets a reason back instead of reaching the
## game as nonsense.
static func _bad_fields(d: Dictionary) -> String:
	for k: String in ["squads", "vehicles"]:
		if d.has(k) and not (d[k] is Array and (d[k] as Array).all(func(x: Variant) -> bool: return x is float or x is int)):
			return "%s is a list of ids" % k
	for k: String in ["building", "target", "vehicle", "squad", "soldier", "v", "n"]:
		if d.has(k) and not (d[k] is float or d[k] is int):
			return "%s is an id" % k
	for k: String in ["kind", "item"]:
		if d.has(k) and not d[k] is String:
			return "%s is text" % k
	return ""


## Somewhere near `near` that side `team` may put a building of `kind` (a
## ring search outwards, the same for every bot): [x, z], or null.
static func spot(w: World, team: int, kind: String, near: Vector3, yaw: float, rmax: float) -> Variant:
	if w.placement_error(team, kind, near, yaw) == "":
		return _xz(near)
	var step := 3.0
	var r := step
	while r <= rmax:
		var n := maxi(8, int(TAU * r / step))
		for i in n:
			var a := TAU * i / n
			var p := Vector3(snappedf(near.x + cos(a) * r, 0.5), 0.0, snappedf(near.z + sin(a) * r, 0.5))
			if w.placement_error(team, kind, p, yaw) == "":
				return _xz(p)
		r += step
	return null


## How a battle stands for the benchmark's ruling when time runs out before
## either side has lost every FOB: FOBs standing, then towns held, then the
## worth of what each side destroyed less what it lost (BattleStats).
static func score(w: World) -> Dictionary:
	var out := []
	for t in 2:
		var standing := 0
		for f: Structure in w.rules.fobs(t):
			if not f.wrecked:
				standing += 1
		var s: Dictionary = w.battle.sides[t] if t < w.battle.sides.size() else {}
		out.append({"fobs": standing, "towns": w.rules.towns(t).size(), "val_killed": int(s.get("val_killed", 0)),
			"val_lost": int(s.get("val_lost", 0)), "kills": int(s.get("kills", 0)), "lost": int(s.get("lost", 0))})
	return {"t": snappedf(w.time, 0.1), "winner": w.winner, "sides": out, "leader": ruling(out)}


## Which side a battle that ran out of time goes to (-1: a draw).
static func ruling(sides: Array) -> int:
	for key: String in ["fobs", "towns"]:
		if int(sides[0][key]) != int(sides[1][key]):
			return 0 if int(sides[0][key]) > int(sides[1][key]) else 1
	var m0 := int(sides[0].val_killed) - int(sides[0].val_lost)
	var m1 := int(sides[1].val_killed) - int(sides[1].val_lost)
	if m0 != m1:
		return 0 if m0 > m1 else 1
	return -1


## The rules a bot plays by, for side `team`: what it can build, train,
## research and call in, and what each costs.
static func rules(team: int) -> Dictionary:
	var squads := {}
	for k: Variant in Defs.SQUADS:
		var d: Dictionary = Defs.SQUADS[k]
		if int(d.team) == team and int(d.cost) > 0:
			squads[k] = {"name": d.name, "cost": d.cost, "time": d.time, "members": d.members, "desc": d.desc}
	var vehicles := {}
	for k: Variant in Defs.VEHICLES:
		var d: Dictionary = Defs.VEHICLES[k]
		if int(d.team) == team and int(d.cost) > 0 and not d.get("campaign", false):
			vehicles[k] = {"name": d.name, "cost": d.cost, "time": d.time, "hp": d.hp, "speed": d.speed, "desc": d.desc,
				"needs": Defs.unlocked_by(team, k)}
	var buildings := {}
	for k: Variant in Defs.BUILD_MENU[team]:
		var d: Dictionary = Defs.BUILDINGS[k]
		var b := {"name": d.name, "cost": d.cost, "time": d.time, "size": [d.size.x, d.size.y], "desc": d.desc}
		if d.has("produces"):
			b["produces"] = d.produces[team]
		buildings[k] = b
	var research := {}
	for k: Variant in Defs.UPGRADES:
		var d: Dictionary = Defs.UPGRADES[k]
		if team in d.get("teams", [0, 1]):
			research[k] = {"name": d.get("name", k), "cost": d.get("cost", 0), "time": d.get("time", 0), "requires": Defs.requires_of(k),
				"unlocks": d.get("unlocks", []), "desc": d.get("desc", "")}
	var support := {}
	for k: Variant in Defs.supports_for(team):
		var d: Dictionary = Defs.SUPPORT[k]
		support[k] = {"name": d.name, "cost": d.cost, "cooldown": d.cooldown, "first_at": Defs.support_from(k), "r": d.get("r", 14.0), "desc": d.desc}
	return {"team": team, "side": Defs.TEAM_NAMES[team], "squads": squads, "vehicles": vehicles, "buildings": buildings,
		"research": research, "support": support, "orders": ORDERS, "max_orders": MAX_ORDERS,
		"build_radius": Defs.BUILD_RADIUS, "fob_expand_radius": Defs.FOB_EXPAND_RADIUS, "fob_min_spacing": Defs.FOB_MIN_SPACING}


const _SCENERY := ["tree", "floor"]


## [x, z] or [x, y, z] as a place on the ground (y is the ground's: 0).
static func _v3(a: Variant) -> Variant:
	if a is Array and a.size() in [2, 3] and (a as Array).all(func(x: Variant) -> bool: return x is float or x is int):
		return Vector3(float(a[0]), 0.0, float(a[-1])) if a.size() == 2 else Vector3(float(a[0]), float(a[1]), float(a[2]))
	return a


static func _xz(p: Vector3) -> Array:
	return [snappedf(p.x, 0.1), snappedf(p.z, 0.1)]
