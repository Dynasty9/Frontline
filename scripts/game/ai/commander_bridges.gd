class_name CommanderBridges
extends RefCounted
## The AI commander's bridges and river crossings. On our side of the map its
## engineers rig the bridges near our bases to blow, fire them in the enemy's
## face and mend them once he's gone; and where a river cuts the way to what
## we mean to attack, they throw a field bridge across it. Everything here is
## orders through the commander's command net (CommanderAI._cmd).

## How near our bases a bridge has to be (and nearer ours than the enemy's:
## on our side of the map) for us to look after it: blow it in the enemy's
## face, mend it when it's ours to use again.
const BRIDGE_WATCH := 500.0
## Seen this near a bridge, on the far side from us, the enemy is coming over it.
const BRIDGE_THREAT := 120.0
## A fallen bridge is mended once no enemy has been seen this near it for this long.
const BRIDGE_QUIET := 30.0
## Seconds between sending engineers out to rig bridges.
const BRIDGE_RIG_GAP := 120.0
## Seconds between looks at the way to the enemy for a river in it (a route
## across the map is a long search).
const CROSS_EVERY := 30.0
## A road round that's this much longer than the straight line is no road.
const CROSS_DETOUR := 1.6
## A way found is taken as still there, while the bridges stand as they did
## and it runs between the same places, for up to this long: a route across
## the map is a 15-30 ms search, and it was made every half minute.
const CROSS_KEEP := 300.0

var ai: CommanderAI
var world: World
var team := 0
## When each fallen bridge near us last had the enemy about it (eid -> time).
var _bridge_hot := {}
## When engineers were last sent to rig a bridge: a team called away to the
## base's work isn't sent straight back out.
var _bridge_rig_t := -1e9
## When the way to the enemy was last looked at for a river in it.
var _cross_t := -1e9
## The last way found to the enemy (CROSS_KEEP): what it ran between and
## the bridges as they stood, and when.
var _way_key := ""
var _way_t := -1e9


func _init(commander: CommanderAI) -> void:
	ai = commander
	world = commander.world
	team = commander.team


## Engineers sent to blow a bridge (Squad.order_demolish), still at it.
static func blowing(sq: Squad) -> bool:
	var st := sq.build_target as Structure
	return st != null and st.skind == StructureKind.BRIDGE and st.can_demolish()


## The bridges on our side of the map, near our bases, as a commander holding
## a river line uses them. Once the base is up (a barracks built) and there
## are engineers to spare from it, they rig each in turn to blow (one team at
## a time, two minutes apart) and leave the charges held, a reserved demolition: the work takes them
## half a minute and more, too long to start with the enemy already in rifle
## range. When the enemy comes at a rigged bridge from the far side (his
## armour, or a few of his men, seen close by) it's fired, unless our own men
## are still on it. One the enemy's coming at that isn't rigged yet is blown
## outright if engineers are free. One that's down, with no enemy about it for
## a while, is mended, so our own side can use it again.
func tick(sqs: Array) -> void:
	if ai.skill < 0.5:
		return  # (a green commander doesn't think of it)
	var engs := _engineers(sqs)
	var settled := not ai._my_structs("barracks", true).is_empty()
	var spare := _spare(engs)
	var rigging := false
	for sq: Variant in engs:
		rigging = rigging or blowing(sq)
	for st: Structure in world.bridge_structures:
		if st.gone or st.variant == BridgeModels.QUAY or not st.built:
			continue
		var home_p: Variant = _home_of(st)
		if home_p == null:
			continue
		var th := _threat(st, home_p)
		var staffed := false
		for sq: Variant in engs:
			if sq.build_target == st:
				staffed = true
		if st.can_demolish():
			rigging = _demolition(st, engs, th, staffed, settled and spare and not rigging) or rigging
			continue
		if st.wrecked:
			_mend(st, engs, th, staffed)


## What the enemy is doing about a bridge: how many of his (an armoured
## vehicle counting three) are coming at it from the far side, and whether
## our own are still on it.
class _Threat:
	var coming := 0
	var friends := false


## Our engineer squads with at least two men left.
func _engineers(sqs: Array) -> Array:
	var engs := []
	for sq: Variant in sqs:
		if ai._is_engineer_squad(sq) and sq.alive_members().size() >= 2:
			engs.append(sq)
	return engs


## Engineers to spare for bridges: a second team to keep the base building,
## or nothing of the base's waiting on the one there is.
func _spare(engs: Array) -> bool:
	var spare := engs.size() >= 2
	if not spare and not engs.is_empty():
		spare = true
		for st: Variant in ai._my_structs():
			if st.needs_work() and st.skind != StructureKind.DEPOT:
				spare = false
				break
	return spare


## The FOB nearest a bridge we look after (BRIDGE_WATCH, on our side of the
## map), or null when it isn't ours to look after.
func _home_of(st: Structure) -> Variant:
	var home := 1e9
	var home_p := Vector3.ZERO
	for f: Variant in world.rules.fobs(team):
		var d := Defs.flat(f.position - st.position).length()
		if d < home:
			home = d
			home_p = f.position
	home = minf(home, ai._dist_from(team, st.position))
	if home > BRIDGE_WATCH or home >= ai._dist_from(1 - team, st.position):
		return null
	return home_p


## Who's about a bridge (_Threat), with home_p our side of it.
func _threat(st: Structure, home_p: Vector3) -> _Threat:
	var th := _Threat.new()
	var along := Basis(Vector3.UP, st.yaw) * Vector3(0, 0, 1)
	var ours := signf(along.dot(home_p - st.position))
	var span := st.size.z * 0.5 + 2.0
	for s in world.soldiers_near(st.position, BRIDGE_THREAT):
		if s.life != Soldier.Life.ALIVE:
			continue
		if s.team == team:
			th.friends = th.friends or Defs.flat(s.position - st.position).length() < span
		elif s.team >= 0 and s.visible_to_team(team):
			th.coming += 1 if signf(along.dot(s.position - st.position)) != ours else 0
	for v in world.vehicles_near(st.position, BRIDGE_THREAT):
		if v.gone or v.is_air():
			continue
		if v.team == team:
			th.friends = th.friends or Defs.flat(v.position - st.position).length() < span
		elif v.team >= 0 and v.visible_to_team(team):
			th.coming += 3 if signf(along.dot(v.position - st.position)) != ours else 0
	return th


## A standing bridge: fire it if it's rigged and the enemy's coming over it,
## blow it outright if it isn't, or (may_rig: the base settled, engineers to
## spare and none rigging already) send a team to rig it while it's quiet.
## True if a team was sent to rig it.
func _demolition(st: Structure, engs: Array, th: _Threat, staffed: bool, may_rig: bool) -> bool:
	var ours_armed: bool = st.armed and st.charge_team == team
	if th.coming >= 3 and ours_armed:
		if not th.friends:
			world.stat("ai_bridge_fire")
			ai._cmd({"t": "detonate", "target": st.eid})
	elif th.coming >= 3 and not staffed and st.fuse_t < 0.0:
		var best := _nearest_free(engs, st.position, 200.0)
		if best:
			world.stat("ai_bridge_blow")
			ai._cmd({"t": "demolish", "squads": [best.sid], "target": st.eid})
	elif may_rig and not ours_armed and not staffed and th.coming == 0 \
			and world.time - _bridge_rig_t > BRIDGE_RIG_GAP:
		var rigger := _nearest_free(engs, st.position, BRIDGE_WATCH)
		if rigger:
			_bridge_rig_t = world.time
			world.stat("ai_bridge_rig")
			ai._cmd({"t": "demolish", "squads": [rigger.sid], "target": st.eid, "hold": true})
			return true
	return false


## A fallen bridge: mended once the enemy's been gone from it a while.
func _mend(st: Structure, engs: Array, th: _Threat, staffed: bool) -> void:
	if th.coming > 0 or ai._enemy_near(st.position, BRIDGE_THREAT * 0.5):
		_bridge_hot[st.eid] = world.time
		return
	if staffed or world.time - float(_bridge_hot.get(st.eid, -1e9)) < BRIDGE_QUIET:
		return
	var fixer := _nearest_free(engs, st.position, BRIDGE_WATCH)
	if fixer:
		world.stat("ai_bridge_mend")
		ai._cmd({"t": "work", "squads": [fixer.sid], "target": st.eid})


## The way from our front FOB to where we mean to attack cut by a river (its
## bridges down, or none near): his engineers throw a field bridge across at
## the narrowest place near the FOB that heads the right way, as an army
## brings up its bridging train for an assault crossing. One at a time, and
## only when the base can spare the supply.
func cross_river(sqs: Array, goal: Vector3) -> void:
	if ai.skill < 0.5 or world.time - _cross_t < CROSS_EVERY or world.water == null or world.water.is_empty():
		return
	_cross_t = world.time
	var cost := int(Defs.BUILDINGS.field_bridge.cost)
	if world.rules.supply_total(team) < cost + ai.economy.fob_reserve():
		return
	for st: Structure in world.bridge_structures:
		if st.team == team and not st.built:
			return  # (one going up already)
	var engs := []
	for sq: Variant in sqs:
		if ai._is_engineer_squad(sq):
			engs.append(sq)
	var front := ai._front_fob()
	if engs.is_empty() or front == null:
		return
	if _way_open(front, goal):
		return
	var site := _crossing_site(front, goal)
	if site.is_empty():
		return
	world.stat("ai_field_bridge")
	ai.economy.place("field_bridge", site[0], site[1], engs)


## Whether there's a way on foot from our front FOB to the goal no river cuts
## (or it's too near to matter): a road round no more than CROSS_DETOUR
## longer than the straight line that gets there. Kept for CROSS_KEEP while
## nothing on the river changes.
func _way_open(front: Structure, goal: Vector3) -> bool:
	var from := world.nav.nearest_walkable(front.position, true)
	var straight := Defs.flat(goal - from).length()
	if straight < 150.0:
		return true
	var key := _way_between(front, goal)
	if key == _way_key and world.time - _way_t < CROSS_KEEP:
		return true  # (there was a way, and nothing on the river has changed)
	# (the hierarchy's way, not every cell of it: the whole route across the
	# map was 20-40 ms in the commander's first look at the battle)
	var way := world.nav.way_length(from, goal, true, team)
	var length: float = way[0]
	if length >= 0.0:
		var end_gap := Defs.flat((way[1] as Vector3) - goal).length()
		if length < straight * CROSS_DETOUR and end_gap < 40.0:
			_way_key = key
			_way_t = world.time
			return true  # (there's a way)
	_way_key = ""
	return false


## The narrowest water near the FOB, the crossing that leads most nearly
## towards the goal: [position, yaw] of a field bridge there, or [] if
## there's nowhere to put one.
##
## A spot's score is its distance to the goal plus twice its span, so the
## distance alone is the least it can score. Trying the spots nearest the goal
## first, the search stops once none left could beat the best found, rather
## than working out the narrowest way across at every spot round the FOB (with
## the walk across each, 30 ms in one tick). A tie goes to the spot met first
## ring by ring, as it always has.
func _crossing_site(front: Structure, goal: Vector3) -> Array:
	var spots: Array[Vector3] = []
	var gaps: Array[float] = []
	var r := 24.0
	while r < Defs.FOB_EXPAND_RADIUS + 30.0:
		for k in 24:
			var p := front.position + Defs.dir_of(k * TAU / 24.0) * r
			if world.terrain.base[world.terrain.idx_of(p)] != TerrainMap.WATER:
				continue  # (from the deep water out: a span from the shallows runs along the bank)
			spots.append(p)
			gaps.append(Defs.flat(goal - p).length())
		r += 12.0
	var order: Array[int] = []
	for i in spots.size():
		order.append(i)
	order.sort_custom(func(a: int, b: int) -> bool: return gaps[a] < gaps[b] or (gaps[a] == gaps[b] and a < b))
	var best_i := -1
	var best_yaw := 0.0
	var best_score := INF
	for i: int in order:
		if gaps[i] > best_score:
			break  # (a span only adds to that: nothing further off can do better)
		var p := spots[i]
		var y := BuildSites.field_bridge_yaw(world, p)
		if y == INF or world.placement_error(team, "field_bridge", p, y) != "":
			continue
		var sp := BuildSites.field_bridge_span(world, p, y)
		var score := Defs.flat(goal - p).length() + float(sp[1]) * 2.0
		if score < best_score or (score == best_score and i < best_i):
			best_score = score
			best_i = i
			best_yaw = y
	if best_i < 0:
		return []
	return [spots[best_i], best_yaw]


## What a way to the enemy runs between, and the bridges as they stand:
## while these are the same, so is the way.
func _way_between(front: Structure, goal: Vector3) -> String:
	var parts := PackedStringArray([str(front.eid), str(floori(goal.x / 32.0)), str(floori(goal.z / 32.0))])
	for st: Structure in world.bridge_structures:
		if not st.gone:
			parts.append("%d%s%s" % [st.eid, "b" if st.built else "", "w" if st.wrecked else ""])
	return ",".join(parts)


## The nearest engineers within reach not already on a job of their own.
func _nearest_free(engs: Array, p: Vector3, reach: float) -> Squad:
	var best: Squad = null
	var bd := reach
	for sq: Squad in engs:
		if is_instance_valid(sq.build_target) and not sq.build_target.gone:
			var job := sq.build_target as Structure
			if (job != null and job.needs_work()) or blowing(sq):
				continue
		var d := Defs.flat(sq.centroid() - p).length()
		if d < bd:
			bd = d
			best = sq
	return best
