class_name CommanderEconomy
extends RefCounted
## The AI commander's base building: it keeps its engineers on the unfinished
## sites, plans what to build next at each FOB (the base, defences, trenches,
## obstacles, nets over the heavy weapons), pushes out new FOBs and a dock when
## it's time, and holds supply back for the next FOB while one is due.
## Everything here is orders through the commander's command net
## (CommanderAI._cmd).

var ai: CommanderAI
var world: World
var team := 0
var expand_t := 150.0  # when the next FOB may go down
var obstacle_t := 240.0  # when the next wire, mines or tank traps go out
## This look's plan, worked through over the ticks after it (carry_on), with
## how far that has got: the next thing on it, how much of that has been
## looked for, and what's been found and is still to be put down.
var _plan := []
var _next := 0
var _tried := 0
var _dock_best := []
var _site := []  # [kind, where, facing]
var _line := []  # a trench line's pieces


func _init(commander: CommanderAI) -> void:
	ai = commander
	world = commander.world
	team = commander.team


## A look at the bases: keeps the sites staffed and draws up what to build
## next. carry_on does the building.
func look(sqs: Array) -> void:
	_plan = []
	_next = 0
	_tried = 0
	_site = []
	_line = []
	var fobs: Array = world.rules.fobs(team)
	if fobs.is_empty():
		return
	var engs := _engineers(sqs)
	var unfinished := _staff_sites(engs)
	if engs.is_empty() or unfinished >= 2:
		return
	var sup: int = world.rules.supply_total(team)  # (spending draws on every FOB: see Rules.spend)
	var t := world.time
	# (new ground, then a dock, come before anything at the bases there are)
	if t > expand_t and sup > 300 and fobs.size() < 3 + int(MapDims.HALF / 128.0):  # (more ground, more bases)
		_plan.append([EXPAND])
	if NavalAI.dock_wanted(ai, sup):
		_plan.append([DOCK])
	_plan.append_array(_build_plan(fobs, fobs[0], ai._front_fob(), sup, t))


const EXPAND := "expand"
const DOCK := "dock"
const SPOTS := 7  # places tried in a tick, of a building's SPOTS_TRIED
const SPOTS_TRIED := 20
const SHORE_SPOTS := 24  # and along the shore for a dock
const TRENCHES := 1  # pieces of a trench line put down in a tick (1 ms each)


## The next step of the plan, a tick each: a look for somewhere to put one
## thing on it, or putting down what the last step found. True once there's no
## more to do: something has been put down, or nothing can be. (A look and the
## building it ended in were 5 to 7 ms of one tick, the commander's worst.)
func carry_on(sqs: Array) -> bool:
	var engs := _engineers(sqs)
	if engs.is_empty():
		return true
	if not _site.is_empty():
		place(String(_site[0]), _site[1], float(_site[2]), engs)
		return true
	if not _line.is_empty():
		_dig_on(engs)
		return _line.is_empty()
	var sup: int = world.rules.supply_total(team)
	while _next < _plan.size():
		var p: Array = _plan[_next]
		_next += 1
		if p.size() > 1 and not is_instance_valid(p[1]):
			continue  # (it has gone since)
		if _look_for(p, sup):
			return false
	return true


func _engineers(sqs: Array) -> Array:
	var engs := []
	for sq: Variant in sqs:
		if ai._is_engineer_squad(sq):
			engs.append(sq)
	return engs


## What's held back for the next FOB while one is due (more bases mean more
## supply trucks: whoever expands first pulls ahead).
func fob_reserve() -> int:
	return 260 if _expansion_due() else 0


## Time for another FOB: one more every five minutes or so, up to what the
## map has room for.
func _expansion_due() -> bool:
	var n: int = world.rules.fobs(team).size()
	return world.time > expand_t and n < 3 + int(MapDims.HALF / 128.0) and n < 2 + int(world.time / 360.0)


## Keeps unfinished sites and damaged buildings staffed: a free engineer
## squad goes to each one nobody is working on. Returns how many need work.
func _staff_sites(engs: Array) -> int:
	var unfinished := []
	for st: Variant in ai._my_structs():
		if st.needs_work() and st.skind != StructureKind.DEPOT:
			unfinished.append(st)
	for st: Variant in unfinished:
		var staffed := false
		for sq: Variant in engs:
			if sq.build_target == st:
				staffed = true
		if staffed:
			continue
		var best: Squad = null
		var bd := 1e9
		for sq: Variant in engs:
			if sq.build_target != null and not sq.build_target.gone and (sq.build_target.needs_work() or CommanderBridges.blowing(sq)):
				continue
			var d: float = Defs.flat(sq.centroid() - st.position).length()
			if d < bd:
				bd = d
				best = sq
		if best:
			ai._cmd({"t": "work", "squads": [best.sid], "target": st.eid})
	return unfinished.size()


## What the engineers could build next, most wanted first: [kind, the
## structure it goes by, the nearest and farthest it may stand from it].
func _build_plan(fobs: Array, main: Structure, front: Structure, sup: int, t: float) -> Array:
	var plan := []
	if ai._my_structs("barracks").is_empty():
		plan.append(["barracks", main, 12.0, 30.0])
	elif ai._my_structs("medic_tent").is_empty() and t > 70.0:
		plan.append(["medic_tent", main, 10.0, 28.0])
	elif ai._my_structs("factory").is_empty() and (t > 220.0 or sup > 500):
		plan.append(["factory", main, 14.0, 36.0])
	elif team == Defs.REBELS and _count_near(front, "tunnel", 40.0) == 0 and ai._my_structs("tunnel").size() < fobs.size() + 1 and t > 120.0:
		plan.append(["tunnel", front, 10.0, 30.0])
	elif ai._my_structs("research").is_empty() and t > 330.0 and sup > 300:
		plan.append(["research", main, 12.0, 34.0])
	elif ai._my_structs("helipad").is_empty() and not ai._my_structs("factory").is_empty() and t > 450.0 and sup > 350:
		plan.append(["helipad", main, 14.0, 36.0])
	var enemy_armor := false
	for v in world.vehicles:
		if v.team != team and v.team >= 0 and v.vkind != "truck" and v.visible_to_team(team):
			enemy_armor = true
	for f: Variant in fobs:
		if _count_near(f, "sandbags", 24.0) < 4 and t > 40.0:
			plan.append(["sandbags", f, 9.0, 20.0])
		# chest-high walls across the front: HESCO for the Coalition, the Rebels
		# whatever they can drag together
		var wall := "hesco" if team == Defs.ARMY else "barricade"
		if _count_near(f, wall, 26.0) < 3 and t > (140.0 if team == Defs.ARMY else 90.0):
			plan.append([wall, f, 10.0, 20.0])
		if f == front and _count_near(f, "ammo_cache", 45.0) < 1 and t > 200.0:
			plan.append(["ammo_cache", f, 14.0, 26.0])
		if _count_near(f, "mg_nest", 30.0) < 1 and t > 100.0:
			plan.append(["mg_nest", f, 9.0, 18.0])
		if _count_near(f, "trench", 34.0) < 6 and t > 110.0:
			plan.append(["trench_line", f, 17.0, 0.0])
		if _count_near(f, "hmg_nest", 30.0) < 1 and t > 170.0:
			plan.append(["hmg_nest", f, 9.0, 18.0])
		if f == front and _count_near(f, "mortar_pit", 35.0) < 1 and t > 240.0:
			plan.append(["mortar_pit", f, 8.0, 18.0])
		if f == front and _count_near(f, "bunker", 30.0) < 1 and t > 320.0:
			plan.append(["bunker", f, 10.0, 22.0])
		if enemy_armor and _count_near(f, "at_post", 35.0) < 1:
			plan.append(["at_post", f, 10.0, 22.0])
		if _count_near(f, "watchtower", 30.0) < 1 and t > 260.0:
			plan.append(["watchtower", f, 8.0, 18.0])
	# nets over the heavy weapons, so the enemy's eyes and his aircraft have
	# to come close to find them
	if t > 260.0:
		for st: Variant in ai._my_structs("mortar_pit", true) + ai._my_structs("at_post", true) + ai._my_structs("hmg_nest", true):
			if _count_near(st, "camo_net", 2.5) == 0:
				plan.append(["camo_net_over", st, 0.0, 0.0])
				break
	if team == Defs.REBELS and front and t > 200.0 and ai._my_structs("tunnel").size() < 2 + maxi(0, fobs.size() - 1) and _count_near(front, "tunnel", 30.0) > 0:
		plan.append(["tunnel", front, 45.0, 66.0])
	if t > obstacle_t and front:
		obstacle_t = t + ai.rng.randf_range(80.0, 140.0)
		plan.append([["wire", "mines", "tank_trap"][ai.rng.randi() % 3], front, 18.0, 34.0])
	return plan


## Looks for somewhere to put the thing on the plan `p` is, if it can be
## afforded: into _site or _line. False if there was no call to look (so the
## next can be looked at in the same tick).
func _look_for(p: Array, sup: int) -> bool:
	match String(p[0]):
		EXPAND:
			var spot := _expansion_spot()
			if spot == Vector3.INF:
				expand_t = world.time + 30.0
			else:
				expand_t = world.time + ai.expand_mult * ai.rng.randf_range(120.0, 200.0)
				_site = ["fob", spot, Defs.yaw_of(ai._enemy_dir())]
		DOCK:
			_look_along_shore()
		"trench_line":
			if sup <= 150 + fob_reserve():
				return false
			_mark_line(p[1], float(p[2]))
		"camo_net_over":
			if sup <= int(Defs.BUILDINGS.camo_net.cost) + 60 + fob_reserve():
				return false
			var under: Structure = p[1]
			if world.placement_error(team, "camo_net", under.position, under.yaw) == "":
				world.stat("ai_camo_net")
				_site = ["camo_net", under.position, under.yaw]
		_:
			var def: Dictionary = Defs.BUILDINGS[p[0]]
			if not team in def.teams or sup < int(def.cost) + 40 + fob_reserve():
				return false
			var anchor: Structure = p[1]
			var pos := _find_spot(String(p[0]), anchor.position, float(p[2]), float(p[3]))
			if pos != Vector3.INF:
				# square to the front like everything else on the build grid
				_site = [String(p[0]), pos, TrenchNet.snap_yaw(Defs.yaw_of(ai._enemy_dir()))]
			elif _tried < SPOTS_TRIED:
				_next -= 1  # (the rest of the places to try, next tick)
				return true
			_tried = 0
	return true


## A stretch of our shore looked over for the dock; the best place on all of
## it once that's done.
func _look_along_shore() -> void:
	if _tried == 0:
		_dock_best = []
	_dock_best = NavalAI.dock_spot(ai, _tried, SHORE_SPOTS, _dock_best)
	_tried += SHORE_SPOTS
	if _tried < NavalAI.shore_spots():
		_next -= 1
		return
	_tried = 0
	if not _dock_best.is_empty():
		_site = ["dock", _dock_best[0], _dock_best[1]]


## Marks out a zig-zag fire trench across the FOB's front, and a communication
## trench running back from its middle, where there's room for a line at all.
func _mark_line(f: Structure, dist: float) -> void:
	var fwd := ai._enemy_dir()
	var side := fwd.cross(Vector3.UP)
	var c := f.position + fwd * (dist + ai.rng.randf_range(-2.0, 3.0))
	var half := ai.rng.randf_range(13.0, 18.0)
	var items := []
	for it: Variant in TrenchNet.layout(c - side * half, c + side * half, true, 6.0, 9):
		if world.placement_error(team, "trench", it[0], it[1]) == "":
			items.append(it)
	if items.size() < 3:
		return
	var mid := TrenchNet.snap_pos(c)
	for it: Variant in TrenchNet.layout(mid, mid - fwd * (dist - 8.0), false, 6.0, 2):
		if world.placement_error(team, "trench", it[0], it[1]) == "":
			items.append(it)
	_line = items


## The next pieces of the line marked out, from its far end back: each order
## sets the diggers on the first piece in it, so the last leaves them at the
## head of the line.
func _dig_on(engs: Array) -> void:
	var c: Vector3 = _line[0][0]
	var best: Squad = null
	for sq: Variant in engs:
		if CommanderBridges.blowing(sq) and engs.size() > 1:
			continue  # (rigging a bridge: another team digs)
		if best == null or Defs.flat(sq.centroid() - c).length() < Defs.flat(best.centroid() - c).length():
			best = sq
	var from := maxi(0, _line.size() - TRENCHES)
	ai._cmd({"t": "build_many", "kind": "trench", "items": _line.slice(from), "squads": [best.sid] if best else []})
	_line.resize(from)


func _count_near(f: Structure, kind: String, r: float) -> int:
	if f == null:
		return 0
	var n := 0
	for st: Variant in world.structures_near(f.position, r):
		if st.team == team and st.skind == kind:
			n += 1
	return n


func place(kind: String, pos: Vector3, yaw: float, engs: Array) -> void:
	var best: Squad = null
	var bd := 1e9
	for sq: Variant in engs:
		if sq.build_target != null and not sq.build_target.gone and (sq.build_target.needs_work() or CommanderBridges.blowing(sq)):
			continue
		var d: float = Defs.flat(sq.centroid() - pos).length()
		if d < bd:
			bd = d
			best = sq
	if best == null and not engs.is_empty():
		best = engs[0]
	ai._cmd({"t": "build", "kind": kind, "pos": pos, "yaw": yaw, "squads": [best.sid] if best else []})


## A place for a `kind` between rmin and rmax of `center`, or INF: SPOTS places
## are tried, going on from the last call's (_tried).
func _find_spot(kind: String, center: Vector3, rmin: float, rmax: float) -> Vector3:
	var fwd := ai._enemy_dir()
	# machine guns go into the trench line when there is one: a bay facing the enemy
	if _tried == 0 and kind in ["mg_nest", "hmg_nest"]:
		var cands := []
		for st: Variant in world.structures_near(center, rmax + 6.0):
			if st.skind == StructureKind.TRENCH and st.team == team and st.built and absf(Defs.dir_of(st.yaw).dot(fwd)) < 0.5:
				cands.append(st)
		ai._shuffle(cands)
		for st: Variant in cands:
			var spot: Dictionary = TrenchSpots.trench_mount_spot(world, st.position, Defs.yaw_of(fwd))
			if spot.is_empty():
				continue
			var taken := false
			for o: Variant in world.structures_near(spot.pos, 9.0):
				if o.skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST]:
					taken = true
					break
			if not taken and world.placement_error(team, kind, spot.pos, float(spot.yaw)) == "":
				return spot.pos
	for i in mini(SPOTS, SPOTS_TRIED - _tried):
		_tried += 1
		var a := ai.rng.randf_range(-PI, PI)
		if kind in ["sandbags", "hesco", "barricade", "ammo_cache", "mg_nest", "hmg_nest", "wire", "mines", "tank_trap", "watchtower", "trench", "bunker", "at_post"] or rmin >= 40.0:
			a = ai.rng.randf_range(-1.1, 1.1)
		elif kind in ["barracks", "factory", "medic_tent", "research", "mortar_pit"]:
			a = ai.rng.randf_range(PI * 0.5, PI * 1.5)
		var dir := fwd.rotated(Vector3.UP, a)
		var p := center + dir * ai.rng.randf_range(rmin, rmax)
		var yaw := TrenchNet.snap_yaw(Defs.yaw_of(fwd))
		p = TrenchNet.snap_foot(p, kind, yaw)
		if world.placement_error(team, kind, p, yaw) == "":
			return p
	return Vector3.INF


func _expansion_spot() -> Vector3:
	var front := ai._front_fob()
	if front == null:
		return Vector3.INF
	var fwd := ai._enemy_dir()
	# a town we hold out beyond our bases gets a FOB beside it, on our side of
	# it: its lorry has a short run, and the men holding it a base at their backs
	for tn: Variant in world.rules.towns(team):
		if ai._dist_from(team, tn.zone_c) < 110.0 or Defs.flat(tn.zone_c - front.position).dot(fwd) > 60.0:
			continue
		for i in 10:
			var bdir := (-fwd).rotated(Vector3.UP, ai.rng.randf_range(-1.2, 1.2))
			var bp: Vector3 = tn.zone_c + bdir * ai.rng.randf_range(tn.zone_r * 0.6, tn.zone_r + 25.0)
			bp = Vector3(snappedf(bp.x, 0.5), 0, snappedf(bp.z, 0.5))
			if world.placement_error(team, "fob", bp, Defs.yaw_of(fwd)) == "" and not ai._enemy_near(bp, 40.0):
				world.stat("ai_town_fob")
				return bp
	for i in 24:
		var dir := fwd.rotated(Vector3.UP, ai.rng.randf_range(-0.9, 0.9))
		var p := front.position + dir * ai.rng.randf_range(60.0, 105.0)
		p.x = clampf(p.x, -MapDims.HALF + 23.0, MapDims.HALF - 23.0)
		p = Vector3(snappedf(p.x, 0.5), 0, snappedf(p.z, 0.5))
		if world.placement_error(team, "fob", p, Defs.yaw_of(fwd)) == "" and not ai._enemy_near(p, 40.0):
			return p
	return Vector3.INF
