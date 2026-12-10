class_name Squad
extends RefCounted
## Server-side squad brain: shares enemy knowledge, plans rescues with
## covering fire and smoke, hands out build jobs and checks for surrender.

var world: World
var sid := 0
var team := 0
var owner := 0
var kind := ""
var members: Array[Soldier] = []
var known := {}  # eid -> {"e": Entity, "pos": Vector3, "t": float}
var _combat_cache_t := -1.0
var _combat_cache := false
var _centroid_t := -1.0
var _centroid := Vector3.ZERO
var _briefing_t := -1.0
var _briefing: Array = []
var _buildings_t := -1.0
var _building_contacts: Array = []
var heard: Array = []  # [pos, t] gunfire from unseen shooters
var order := SquadOrder.HOLD
var order_pos := Vector3.ZERO
var order_n := 0  # bumped every time a commander (player or AI) gives this squad an order
var shown_order := ""  # what the order looks like on the map, when that differs from `order`
var facing := Vector3.FORWARD
var cover_fire_until := 0.0
var cover_fire_pos := Vector3.ZERO
var think_t := 0.0
var smoked := {}  # wounded eid -> time
var build_target: Entity = null
var tunnel_exit_pos := Vector3.INF
var fire_queue: Array = []  # mortar team fire mission: [[pos, kind], ...]
var bound_team := 0  # attack-move: which fire team is bounding forward
var bound_t := 0.0
var contact_t := -99.0
var alert_t := -99.0  # the last time the squad knew of (or heard) an enemy
# command and cohesion
var leader = null  # untyped: the man may be freed
var travel := false  # long move: the leader leads, the rest keep their place in the group
var travel_mode := 0
var final_slots := {}  # eid -> where each man ends up
var plan = null  # AttackPlan this squad is part of (untyped: shared between squads)
var breach_by: Soldier = null  # the man clearing a house for the squad (see SoldierBrain)
# battle drills and morale (see SquadBrain)
var morale := -1.0  # 0-100 (set from the side's base on the first tick)
var _keep_up: Structure = null  # (go_up) the tower its men stay up as the order's given
var vantage_t := 0.0  # (AI) when it next looks for a tower to put a man up (Vantage.squad_tick)
var vet := 0  # its rank: 0 green .. Veterancy.TOP (Veterancy)
var vet_xp := 0.0  # (host) the experience it has earned
var _in_fight := false  # (host) in a firefight since it was last quiet (Veterancy.XP_FIGHT when it comes out)
var drill := ""  # under way: "contact", "displace", "dugout", "withdraw", "rout", "nuke" (or "")
var nuke_cd := 0.0  # not back out of a nuclear strike zone before this (SquadBrain.nuke_tick)
var drill_t := 0.0
var drill_pos := Vector3.ZERO
var halt_dest := Vector3.ZERO  # where a move was going when contact stopped it
var halt_face := Vector3.FORWARD
var halt_mode := 0
var move_mode_ord := 0  # the pace of the last move order
var known_at_order := {}  # enemies already known when the move began
var impacts: Array = []  # [pos, time]: shells and bombs landing near us
var last_cas_t := -99.0
var displace_cd := 0.0
var pre_order: Array = []  # what it was doing before it displaced: [order, pos, facing, mode]
var dugout_cd := 0.0
var dugout_spots := {}  # eid -> where each man was before he went down the dugout
var dugout_st = null  # the trench section whose dugout it is sheltering in (Structure)
var dugout_held := false  # sent below by its commander: it stays there until told otherwise
var ammo_t := 0.0
var bt_path := ""
var bt_cd := {}
var ambush := false  # defending and not yet seen: holding fire till they're close
var ambush_t := 0.0  # the first volley (until then)
var fired_on_t := -99.0  # the last round at any of its men (frees "return fire": Soldier.may_fire)
var _rank := {}  # eid -> his place in the marching formation (see _march_offset)
var _shape := "wedge"  # the marching formation: "wedge", "tight" or "column"
var _shape_vote := ""  # the shape the ground called for last time (it changes on a second call)
var _leap := {}  # eid -> [cover point, until]: veering to cover on the march (see _soft_leap)
var _leap_next := {}  # eid -> not before (each man's own interval)
# how it moves and makes ground its own (see Tactics)
var technique := ""  # "" travelling, "bound" bounding overwatch
var ow_team := 0  # bounding: which fire team is moving (the other covers it)
var ow_t := 0.0
var ow_rbf_t := 0.0  # recon by fire: not before
var then_defend: Array = []  # [pos, face]: a hold order, once it's got there as a squad
var cleared := {}  # house (floor) eid -> when it was cleared
var clearing := {}  # house (floor) eid -> when a pair was sent to clear it (till it's called clear)
var bt_clear: Array = []
var clear_call: Array = []  # [man, time, house]: he calls "Clear!" once he's had a look
var ambush_plan = null  # AmbushPlan it's carrying out (untyped: may be dropped)
var halt_then: Array = []

const SUPPRESS_SECS := 25.0  # how long a squad laid on an area keeps firing on it (s)

const CALLSIGNS := [["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"],
	["Lion", "Hawk", "Wolf", "Viper", "Scorpion", "Falcon", "Jackal", "Cobra"]]


static func callsign_of(team_i: int, sq_id: int) -> String:
	var names: Array = CALLSIGNS[1 if team_i == 1 else 0]
	return "%s %d" % [names[sq_id % names.size()], sq_id / names.size() + 1]


func callsign() -> String:
	return callsign_of(team, sid)


## The squad leader: takes the orders, leads the way, picks the spot. When he
## goes down the next man steps up.
func get_leader() -> Soldier:
	if leader != null and is_instance_valid(leader) and not leader.gone and leader.life == Soldier.Life.ALIVE and leader.squad == self:
		return leader
	var had := leader != null
	leader = null
	for m in members:
		if not m.gone and m.life == Soldier.Life.ALIVE and not m.is_bearer() and m.task in ["", SoldierTask.RETREAT]:
			leader = m
			break
	if leader and had:
		world.stat("leader_succession")
		if team == 1:
			leader.say(_pick(Barks.NEW_LEADER[1]), true)
		else:
			leader.say(_pick(Barks.NEW_LEADER[0]), true)
	return leader


func display_name() -> String:
	if Defs.SQUADS.has(kind):
		return Defs.SQUADS[kind].name
	return "Squad"


func add(s: Soldier) -> void:
	if s in members:
		return
	members.append(s)
	_centroid_t = -1.0
	s.squad = self
	s.sid = sid
	if world.battle:
		world.battle.squad_grew(self)
	if order_pos == Vector3.ZERO:
		order_pos = s.position


func remove(s: Soldier) -> void:
	members.erase(s)
	_centroid_t = -1.0
	if s.squad == self:
		s.squad = null
		s.sid = 0


func alive_members() -> Array[Soldier]:
	var out: Array[Soldier] = []
	for m in members:
		if is_instance_valid(m) and not m.gone and m.life == Soldier.Life.ALIVE:
			out.append(m)
	return out


func has_alive_members() -> bool:
	for m in members:
		if is_instance_valid(m) and not m.gone and m.life == Soldier.Life.ALIVE:
			return true
	return false


func centroid() -> Vector3:
	if _centroid_t == world.time:
		return _centroid
	var c := Vector3.ZERO
	var n := 0
	for m in members:
		if is_instance_valid(m) and not m.gone and m.life != Soldier.Life.DEAD and m.life != Soldier.Life.HIDDEN:
			c += m.position
			n += 1
	_centroid_t = world.time
	_centroid = order_pos if n == 0 else c / n
	return _centroid


# --- knowledge ------------------------------------------------------------------------

func report(e: Entity) -> void:
	if e == null or e.gone:
		return
	if not known.has(e.eid):
		_briefing_t = -1.0
		_buildings_t = -1.0
	known[e.eid] = {"e": e, "pos": e.position, "t": world.time}
	_combat_cache_t = world.time
	_combat_cache = true


func report_pos(p: Vector3) -> void:
	# The first shot wakes the squad immediately. Sustained fire updates the
	# shared briefing on its normal cadence instead of restarting every man.
	if _briefing.is_empty():
		_briefing_t = -1.0
	_combat_cache_t = -1.0
	heard.append([p, world.time])
	if heard.size() > 8:
		heard.pop_front()


func in_combat() -> bool:
	if _combat_cache_t == world.time:
		return _combat_cache
	_combat_cache_t = world.time
	_combat_cache = false
	for k in known.values():
		if world.time - float(k.t) < 8.0:
			_combat_cache = true
			return true
	_combat_cache = not heard.is_empty() and world.time - float(heard.back()[1]) < 6.0
	return _combat_cache


## On a war footing: part of a planned attack, assaulting or defending, or
## enemies about lately. Men at a halt take a knee and watch their sectors
## instead of standing about.
func tactical() -> bool:
	return plan != null or order in _ORDERS_ALERT or world.time - alert_t < 60.0


## Nearby men watch the same avenues of approach. A separated man assesses
## his own position; individual sight and weapon checks remain independent.
func sector_threats(origin: Vector3) -> Array:
	var center := centroid()
	if origin.distance_squared_to(center) > 25.0 * 25.0:
		return threat_points(origin, 3)
	if _briefing_t < 0.0 or world.time - _briefing_t >= 0.25:
		_briefing = threat_points(center, 3)
		_briefing_t = world.time
	return _briefing


## The leader shares which contacts occupy buildings. Each breacher still
## checks his own route, doorway, ammunition and whether another man went first.
func building_contacts() -> Array:
	if _buildings_t >= 0.0 and world.time - _buildings_t < 0.75:
		return _building_contacts
	_buildings_t = world.time
	_building_contacts.clear()
	for k in known.values():
		var e = k.e
		if not is_instance_valid(e) or not (e is Soldier) or e.gone or e.life != Soldier.Life.ALIVE or world.time - float(k.t) > 25.0:
			continue
		var house := SoldierBrain.house_at(world, e.position)
		if house:
			_building_contacts.append([e, house])
	return _building_contacts


func threat_points(origin: Vector3, n: int) -> Array:
	var arr := []
	if n <= 0:
		return arr
	for k: Dictionary in known.values():
		if world.time - float(k.t) > 15.0:
			continue
		var e: Entity = k.e
		if e.gone:
			continue
		if e is Soldier and e.life != Soldier.Life.ALIVE:
			continue
		var p: Vector3 = k.pos
		var diff := p - origin
		_insert_threat(arr, n, diff.x * diff.x + diff.z * diff.z, p)
	for h in heard:
		if world.time - float(h[1]) < 8.0:
			var diff: Vector3 = h[0] - origin
			_insert_threat(arr, n, diff.x * diff.x + diff.z * diff.z + 400.0, h[0])
	var out := []
	for i in mini(n, arr.size()):
		if arr[i][0] > 120.0 * 120.0:
			break
		out.append(arr[i][1] + Vector3(0, 1.5, 0))
	return out


func _insert_threat(out: Array, n: int, distance: float, point: Vector3) -> void:
	if distance > 120.0 * 120.0 or (out.size() >= n and distance >= float(out.back()[0])):
		return
	var at := out.size()
	while at > 0 and float(out[at - 1][0]) > distance:
		at -= 1
	out.insert(at, [distance, point])
	if out.size() > n:
		out.pop_back()


func last_known_near(p: Vector3, r: float, max_age: float) -> Dictionary:
	var best := {}
	var bd := r
	for k in known.values():
		if world.time - float(k.t) > max_age:
			continue
		var e: Entity = k.e
		if e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
			continue
		var d := Defs.flat(k.pos - p).length()
		if d < bd:
			bd = d
			best = k
	return best


func _nearest_threat(p: Vector3, r: float) -> Dictionary:
	var best := {}
	var bd := r
	for k in known.values():
		if world.time - float(k.t) > 10.0:
			continue
		var e: Entity = k.e
		if e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
			continue
		var d := Defs.flat(k.pos - p).length()
		if d < bd:
			bd = d
			best = k
	return best


# --- orders --------------------------------------------------------------------------------

## Slots around `center`, each man snapped to the best cover within a few metres.
func formation(center: Vector3, face: Vector3, n: int, wide := false) -> Array:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var out := []
	for sl in world.terrain.slots(center, face, n, wide):
		# a fighting position stays exactly where it is (it's beside a wall
		# by design); anything else is nudged onto open ground
		var fp: bool = sl.size() > 2 and not (sl[2] as Dictionary).is_empty()
		var p: Vector3 = sl[0] if fp else world.nav.nearest_walkable(sl[0])
		if not fp and world.terrain.trench[world.terrain.idx_of(p)] > 0:
			p = world.onto_fire_step(p, face)
		out.append(p)
	if stamp:
		world.detail("squad formation", stamp)
	return out


## A squad told to hold a trench line mans it (see World.trench_spots).
func trench_spots(pos: Vector3, face: Vector3, n: int) -> Array:
	return world.trench_spots(pos, face, n)


## Any squad-wide order pulls individually commanded men back into the squad.
func _regroup() -> void:
	if drill == SquadDrill.DUGOUT:
		# a new order: everybody up the dugout stairs first, so it reaches them
		for m in members:
			if is_instance_valid(m) and not m.gone and m.life == Soldier.Life.HIDDEN and m.hidden_reason == "dugout":
				m.leave_dugout()
	plan = null
	shown_order = ""
	travel = false
	drill = ""
	ambush = false
	technique = ""
	then_defend = []
	if ambush_plan != null:
		ambush_plan.done = true
		ambush_plan = null
	for m in members:
		m.detached = false
		# a man up a tower comes down for the new order (unless it's to go up it)
		if m.perch >= 0 and m.task == SoldierTask.MAN and m.mounted != _keep_up:
			m._clear_task()


func _assign(slots: Array, mems: Array) -> Array:
	var out := []
	var free := slots.duplicate()
	for m in mems:
		var bi := 0
		var bd := 1e9
		for i in free.size():
			var d: float = Defs.flat(free[i] - m.position).length()
			if d < bd:
				bd = d
				bi = i
		out.append(free[bi])
		free.remove_at(bi)
	return out


## tactical: it may choose to bound (see Tactics) rather than travel.
func order_move(pos: Vector3, face: Vector3, mode := 0, tactical_v := true) -> void:
	_regroup()
	order = SquadOrder.MOVE
	order_pos = pos
	facing = face if face.length() > 0.1 else Defs.flat(pos - centroid()).normalized()
	if facing.length() < 0.1:
		facing = Vector3.FORWARD
	build_target = null
	move_mode_ord = mode
	known_at_order = known.duplicate()
	var mems := []
	for m in members:
		if m.can_take_orders():
			mems.append(m)
	if mems.is_empty():
		return
	# sent into a trench: onto its fire step, along the bays that face the
	# way they were told, rather than spread in a ring round the spot (most
	# of which is the open ground either side of it)
	var spots := world.trench_spots_at(pos, facing, mems.size())
	if spots.size() < mems.size():
		spots.append_array(formation(pos, facing, mems.size() - spots.size()))
	var slots := _assign(spots, mems)
	final_slots.clear()
	for i in mems.size():
		final_slots[mems[i].eid] = slots[i]
	if tactical_v and Tactics.bounding_wanted(self, pos, mode):
		Tactics.start_bounding(self)
		return
	var ld := get_leader()
	travel = ld != null and ld in mems and mems.size() > 1 and Defs.flat(pos - centroid()).length() > 26.0
	travel_mode = mode
	if travel:
		# the leader heads for his spot; the others fall in on him in a
		# marching formation (see _follow_tick)
		ld.cmd_move(final_slots[ld.eid], mode, facing)
		_rank.clear()
		_leap.clear()
		var head := _travel_heading(ld)
		var side := head.cross(Vector3.UP)
		var followers := mems.duplicate()
		followers.erase(ld)
		_shape = _ground_shape(ld.position, head)
		_shape_vote = _shape
		var places := []
		for k in followers.size():
			var o := _march_offset(_shape, k)
			places.append(ld.position + side * o.x - head * o.y)
		# Each takes the place nearest him, so nobody runs across the group to
		# reach his (and keeps that rank, whatever shape the ground calls for).
		var free := range(places.size())
		for m in followers:
			var bi := 0
			var bd := INF
			for j in free.size():
				var dq: float = Defs.flat(places[free[j]] - m.position).length_squared()
				if dq < bd:
					bd = dq
					bi = j
			_rank[m.eid] = free[bi]
			free.remove_at(bi)
		_follow_tick()
	else:
		for i in mems.size():
			mems[i].cmd_move(slots[i], mode, facing)
	var sayer: Soldier = ld if ld else mems[0]
	sayer.say(_pick(Barks.MOVE) if owner >= 0 else _pick(Barks.MOVE_TO) % Defs.grid_ref(pos), true)


## Followers can receive the new order before the leader takes the first step.
func _travel_heading(ld: Soldier) -> Vector3:
	var target: Vector3 = ld.path[ld.path_i] if ld.path_i < ld.path.size() else final_slots.get(ld.eid, order_pos)
	var to := Defs.flat(target - ld.position)
	return to.normalized() if to.length_squared() > 0.01 else facing


## Travelling in formation, as Company of Heroes squads march: every half
## second each man re-aims for his place, taken not from where the leader
## is but from where he'll be a couple of seconds on along his route, turned
## to the way he'll be heading then. So the men keep up with him rather than
## trail him, and swing round a bend together.
## - The shape suits the ground under the leader's feet: a wide wedge in the
##   open, a tight one among walls and houses, a staggered column on a road.
## - A place behind a wall or a building isn't run for: he takes the nearest
##   point to it he can reach from the leader's way (a short search, only
##   when the straight line's blocked), so the squad squeezes through a gap
##   and opens out again past it.
## - Each man's pace is nudged by how far ahead or behind his place he is,
##   along the line of march, so the shape holds without the stop-start of
##   men breaking into a run and halting; the leader eases off for laggards.
## - Each drifts a little about his place, so they don't march like a drill.
func _follow_tick() -> void:
	var ld := get_leader()
	if ld == null:
		travel = false
		return
	var goal: Vector3 = final_slots.get(ld.eid, order_pos)
	if Defs.flat(goal - ld.position).length() < 9.0 or (not ld.is_moving() and ld.goal_kind != MoveGoal.SLOT):
		travel = false
		for m in members:
			if m != ld and m.can_take_orders() and not m.detached and final_slots.has(m.eid):
				m.follow_to(final_slots[m.eid], travel_mode, facing)
		return
	var head := _travel_heading(ld)
	var side := head.cross(Vector3.UP)
	# where he'll be in two seconds, and which way he'll be facing
	var ahead := _leader_ahead(ld, clampf(ld._speed() * 2.0, 4.0, 12.0))
	var fp: Vector3 = ahead[0]
	var fh: Vector3 = ahead[1]
	var fs := fh.cross(Vector3.UP)
	var shape := _ground_shape(fp, fh)
	if shape != _shape:
		if shape == _shape_vote:
			_shape = shape  # (twice running: not just a doorway or a patch of road)
		_shape_vote = shape
	else:
		_shape_vote = shape
	world.stat("march_" + _shape)
	var max_behind := 0.0
	var leaping := 0
	for k in _leap:
		if world.time < float(_leap[k][1]):
			leaping += 1
	var followers := 0
	for m in members:
		if m != ld and m.can_take_orders() and not m.detached and _rank.has(m.eid):
			followers += 1
	for m in members:
		if m == ld or not m.can_take_orders() or m.detached or not _rank.has(m.eid):
			continue
		var o := _march_offset(_shape, int(_rank[m.eid])) + _drift_of(m.eid)
		var ideal := fp + fs * o.x - fh * o.y
		var tgt := _reachable_place(fp, ideal)
		var leap := _soft_leap(m, ideal, fh, leaping < maxi(1, followers / 3))
		if leap != Vector3.INF:
			# veering to the cover: most of the way to it, a little slower,
			# but never stopping (the squad's on the move)
			if not _leap.has(m.eid) or float(_leap[m.eid][1]) <= world.time:
				leaping += 1
			tgt = tgt.lerp(leap, 0.8)
		# his pace: by how far he's ahead of (or behind) his place round the
		# leader as he stands now, along the way the leader's going
		var now := ld.position + side * o.x - head * o.y
		var along := Defs.flat(m.position - now).dot(head)
		max_behind = maxf(max_behind, -along)
		var lag := Defs.flat(tgt - m.position).length()
		var mode := travel_mode
		if lag > 14.0:
			mode = 2
		elif lag > 9.0:
			mode = maxi(travel_mode, 1)
		m.set_pace(clampf(1.0 - 0.1 * along, 0.75, 1.3) * (0.9 if leap != Vector3.INF else 1.0))
		m.follow_to(tgt, mode, facing, 1.5)
	# don't run off and leave them: ease off for a laggard, walk for a straggler
	ld.move_mode = 0 if max_behind > 14.0 else travel_mode
	ld.set_pace(clampf(1.0 - 0.04 * maxf(0.0, max_behind - 4.0), 0.7, 1.0))


## Soft leapfrogging, as Company of Heroes squads move (Jurney): on the
## march a man now and then veers off his place to a bit of cover close by
## it - a wall, sandbags, a car - and on past it back into his place, never
## stopping. It's what a soldier does crossing ground where he might be shot
## at, and it makes the squad look awake. The cover he's making for, or INF.
## Ahead of him along the march and in plain reach only; a third of the
## squad at most at once (`may`), and each man not again for 9 to 15 s (his
## own interval, from who he is: no draw on the battle's random numbers).
func _soft_leap(m: Soldier, place: Vector3, head: Vector3, may: bool) -> Vector3:
	var cur: Array = _leap.get(m.eid, [])
	if not cur.is_empty() and world.time < float(cur[1]):
		var q: Vector3 = cur[0]
		if Defs.flat(q - m.position).length() > 1.6 and Defs.flat(q - m.position).dot(head) > -1.0:
			return q
		_leap.erase(m.eid)  # (got there, or it's fallen behind him: back to his place)
		return Vector3.INF
	if not may or world.time < float(_leap_next.get(m.eid, 0.0)):
		return Vector3.INF
	_leap_next[m.eid] = world.time + 9.0 + fmod(float(m.eid) * 2.7183, 6.0)
	var found := Cover.best_near(world, place, 6.0, place + head * 40.0, [])
	if found.is_empty():
		return Vector3.INF
	var q2: Vector3 = found[0]
	var rel := Defs.flat(q2 - m.position)
	if rel.dot(head) < 1.0 or rel.length() > 9.0 or not world.nav._line_free(m.position, q2, false):
		return Vector3.INF
	_leap[m.eid] = [q2, world.time + 4.0]
	world.stat("march_leapfrog")
	return q2


## How far a man has wandered off his exact place in the formation (up to
## 0.8 m): a slow, smooth wander of his own, worked out from who he is and
## the clock (so it takes nothing from the battle's random numbers, and a
## seed replays it exactly).
func _drift_of(eid: int) -> Vector2:
	var t := world.time * 0.35
	var a := float(eid) * 1.618
	return Vector2(sin(t + a) + 0.5 * sin(t * 2.3 + a * 3.1), cos(t * 0.8 + a * 2.0) + 0.5 * sin(t * 1.7 + a * 0.7)) * 0.55


## Where the leader will be `dist` metres on along his route, and the way
## he'll be heading there.
func _leader_ahead(ld: Soldier, dist: float) -> Array:
	var p := Defs.flat(ld.position)
	var dir := _travel_heading(ld)
	var left := dist
	for i in range(ld.path_i, ld.path.size()):
		var q := Defs.flat(ld.path[i])
		var seg := q - p
		var l := seg.length()
		if l < 0.01:
			continue
		dir = seg / l
		if l >= left:
			return [p + dir * left, dir]
		left -= l
		p = q
	return [p, dir]


## The marching formation's places behind the leader, as (to his right,
## behind him) in metres: the k-th man's, k counting from 0.
static func _march_offset(shape: String, k: int) -> Vector2:
	var row := k / 2 + 1
	var hand := -1.0 if k % 2 == 0 else 1.0
	match shape:
		"column":
			# a staggered file, both sides of the road in turn
			return Vector2(hand * 1.2, (k + 1) * 2.4)
		"tight":
			return Vector2(hand * row * 1.4, row * 2.0)
	return Vector2(hand * row * 2.8, row * 2.3)


## The formation the ground at p (heading `dir`) calls for: a staggered
## column on a road, a tight wedge where walls, houses or steep ground hem
## it in, a wide wedge in the open.
func _ground_shape(p: Vector3, dir: Vector3) -> String:
	var t: TerrainMap = world.terrain
	if t.base[t.idx_of(p)] == TerrainMap.ROAD and t.base[t.idx_of(p + dir * 6.0)] == TerrainMap.ROAD:
		return "column"
	var blocked := 0
	for k in 12:
		var a := k * TAU / 12.0
		if world.nav.kind_at(p + Vector3(cos(a), 0, sin(a)) * 5.0) == Nav.SOLID:
			blocked += 1
	return "tight" if blocked >= 3 else "wedge"


## The place to make for: `ideal` if the leader's way reaches it in a
## straight line, otherwise the nearest point to it a short search from
## `from` reaches (64 cells: the far side of a long wall is out of reach,
## and so he stays on the leader's side of it).
func _reachable_place(from: Vector3, ideal: Vector3) -> Vector3:
	var nav: Nav = world.nav
	if nav.walkable(ideal) and nav._line_free(from, ideal, false):
		return ideal
	var g: NavRaster = nav.inf
	var start := nav.cell_of(from)
	var aim := nav.cell_of(ideal)
	if g.is_point_solid(start):
		return from
	var best := start
	var bd := Vector2(start - aim).length_squared()
	var seen := {start: true}
	var open: Array[Vector2i] = [start]
	var steps := 0
	while not open.is_empty() and steps < 64:
		# (greedy: always on from the open cell nearest the place)
		var bi := 0
		var bo := INF
		for i in open.size():
			var dq := Vector2(open[i] - aim).length_squared()
			if dq < bo:
				bo = dq
				bi = i
		var c: Vector2i = open[bi]
		open.remove_at(bi)
		steps += 1
		if bo < bd:
			bd = bo
			best = c
			if c == aim:
				break
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var q := Vector2i(c.x + dx, c.y + dz)
				if seen.has(q) or g.is_point_solid(q):
					continue
				if dx != 0 and dz != 0 and (g.is_point_solid(Vector2i(c.x + dx, c.y)) or g.is_point_solid(Vector2i(c.x, c.y + dz))):
					continue
				seen[q] = true
				open.append(q)
	return ideal if best == aim else nav.center(best)


## A standing order for every man in it (Soldier.set_standing): his stance
## or his fire discipline, until it's changed.
func set_standing(kind_v: String, value: int) -> void:
	for m in members:
		if is_instance_valid(m) and not m.gone and m.life != Soldier.Life.DEAD:
			m.set_standing(kind_v, value)
	var lead := get_leader()
	if lead and lead.life == Soldier.Life.ALIVE:
		if kind_v == "roe":
			lead.say(["Weapons free!", "Return fire only - don't start it.", "Hold your fire! Nobody shoots."][clampi(value, 0, 2)], true)
		elif value != Soldier.Stance.AUTO:
			lead.say(["", "Get down! Stay down.", "Keep low.", "On your feet."][clampi(value, 0, 3)], true)


## The fire discipline it's under (its leader's: the men are told together).
func roe() -> int:
	var lead := get_leader()
	return lead.roe if lead else Soldier.Roe.FREE


func order_attack(t: Entity) -> void:
	_regroup()
	order = SquadOrder.ATTACK
	var c := centroid()
	var d := Defs.flat(t.position - c)
	var dist := d.length()
	var stand := 35.0 if not (t is Structure) else 30.0
	var pos := t.position - d.normalized() * minf(dist, stand) if dist > stand else c
	order_pos = pos
	facing = d.normalized() if dist > 0.1 else facing
	var mems := []
	for m in members:
		if m.can_take_orders():
			mems.append(m)
	if mems.is_empty():
		return
	var slots := _assign(formation(pos, facing, mems.size()), mems)
	for i in mems.size():
		mems[i].cmd_attack(t, slots[i])
	mems[0].say(_pick(Barks.ENGAGE), true)


func order_stop() -> void:
	_regroup()
	order = SquadOrder.HOLD
	order_pos = centroid()
	for m in members:
		m.cmd_stop()


func order_retreat() -> void:
	var f: Structure = world.rules.nearest_fob(team, centroid())
	if f == null:
		return
	_regroup()
	order = SquadOrder.MOVE
	shown_order = "retreat"
	order_pos = f.position
	facing = Defs.flat(centroid() - f.position).normalized()
	var i := 0
	for m in members:
		var off := Vector3(cos(i * 1.3), 0, sin(i * 1.3)) * 4.0
		m.cmd_retreat(world.nav.nearest_walkable(f.position + off))
		i += 1
	if not members.is_empty():
		members[0].say("Fall back! Fall back!", true)


func order_work(t: Entity) -> void:
	_regroup()
	order = SquadOrder.BUILD
	build_target = t
	order_pos = t.position
	for m in members:
		if m.can_take_orders():
			m.hold_pos = t.position
			m.start_build(t)
	if not members.is_empty():
		members[0].say(_pick(Barks.BUILD), true)


## Has the squad a living engineer (who can blow a bridge)?
func has_engineer() -> bool:
	for m in alive_members():
		if m.udef.get("engineer", false):
			return true
	return false


## Charges being laid to be held, not fired (Structure.add_charge's hold).
var demolish_hold := false


## Engineers out onto a bridge to blow it: they lay charges under its middle
## spans and, when they're set, everyone pulls back up the road while the fuse
## burns (Structure.add_charge). Only engineers know the work; the rest of the
## squad waits at the end of the bridge.
func order_demolish(st: Structure, hold := false) -> void:
	_regroup()
	demolish_hold = hold
	order = SquadOrder.BUILD
	build_target = st
	order_pos = st.position
	var any := false
	for m in members:
		if not m.can_take_orders():
			continue
		m.hold_pos = st.position
		if m.udef.get("engineer", false):
			m.start_demolish(st)
			any = true
		else:
			m.go_to(world.nav.nearest_walkable(st.charge_cover(m.position)), "slot", 1)
	if any:
		world.stat("bridge_charging")
		members[0].say(_pick(Barks.RIG), true)


## The charges are set (or there's no bridge left to set them on): everyone off
## the spans and up the road, and down in cover till it goes.
func on_charges_set(st: Structure) -> void:
	if build_target != st:
		return
	build_target = null
	if st == null or not is_instance_valid(st):
		order = SquadOrder.HOLD
		return
	for m in alive_members():
		if m.task == SoldierTask.DEMOLISH:
			m._clear_task()
	var back := st.charge_cover(centroid())
	order_move(back, Defs.flat(st.position - back).normalized(), 1)
	if st.armed and not members.is_empty():
		members[0].say(_pick(Barks.RIGGED), true)
	elif st.fuse_t >= 0.0 and not members.is_empty():
		members[0].say(_pick(Barks.BLOW), true)


## Everyone who fits climbs into a friendly vehicle; it carries them until
## it's told to dismount (or arrives where it's sent).
func order_board(v: Vehicle) -> void:
	_regroup()
	order = SquadOrder.MOVE
	order_pos = v.position
	var free := v.seats_free()
	var n := 0
	for m in alive_members():
		if n >= free:
			break
		if m.can_take_orders():
			m.order_board(v)
			n += 1
	if n > 0:
		members[0].say(_pick(Barks.MOUNT), true)


func order_enter(st: Structure) -> void:
	_keep_up = st if Vantage.is_vantage(st) else null
	_regroup()
	_keep_up = null
	if st.skind == StructureKind.TRENCH:
		if TrenchNet.has_dugout(st):
			SquadBrain.shelter(self, st, true)
		return
	if st.skind == StructureKind.TUNNEL:
		order = SquadOrder.TUNNEL
		for m in members:
			m.order_tunnel(st)
		return
	if st.skind == StructureKind.BUNKER:
		order = SquadOrder.MOVE
		order_pos = st.position
		facing = st.front_dir()
		for m in members:
			m.cmd_garrison(st)
		if not members.is_empty():
			members[0].say(_pick(Barks.BUNKER), true)
		return
	if Vantage.is_vantage(st):
		go_up(st, Vantage.room(st, team))
		if not members.is_empty():
			members[0].say(_pick(Barks.TOWER), true)
		return
	if st.is_mount():
		var best: Soldier = null
		var bd := 1e9
		var pref := st.mount_pref()
		for m in alive_members():
			var d: float = Defs.flat(m.position - st.position).length()
			if m.utype in pref:
				d -= 20.0
			if d < bd and m.can_take_orders():
				bd = d
				best = m
		var face := st.front_dir()
		order_move(st.position - face * 2.0, face, 0)
		if best:
			best.start_man(st)
			st.gunner = best
		return
	if st.needs_work():
		order_work(st)
	else:
		order_move(st.position, facing, 0)


## Up a tower (Vantage): `n` men climb it, the best shots first (the gunner,
## then the riflemen); the rest hold its foot.
func go_up(st: Structure, n: int) -> void:
	var men := alive_members().filter(func(m: Soldier) -> bool: return m.can_take_orders() and m.mounted != st)
	men.sort_custom(func(a: Soldier, b: Soldier) -> bool:
		var pa := Vantage.climber(a)
		var pb := Vantage.climber(b)
		return pa > pb or (pa == pb and a.eid < b.eid))
	var up := men.slice(0, mini(n, men.size()))
	var rest := men.slice(up.size())
	var foot := Vantage.foot(st)
	var face := Defs.flat(st.position - centroid())
	order = SquadOrder.MOVE
	order_pos = foot
	facing = face.normalized() if face.length() > 0.5 else st.front_dir()
	final_slots.clear()
	if not rest.is_empty():
		var slots := _assign(formation(foot, facing, rest.size()), rest)
		for i in rest.size():
			final_slots[rest[i].eid] = slots[i]
			(rest[i] as Soldier).cmd_move(slots[i], 0, facing)
	for m: Soldier in up:
		m.start_man(st)
	world.stat("vantage_ordered")


## Hold an area: spread out along a shallow arc facing `face`, every man in the
## best cover he can find there, and stay put instead of chasing.
func order_defend(pos: Vector3, face: Vector3, direct := false) -> void:
	if not direct and Defs.flat(pos - centroid()).length() > 45.0 and drill == "":
		# a long way off: get there as a squad first, then spread out
		order_move(pos, face, 0)
		then_defend = [pos, face]
		return
	_regroup()
	order = SquadOrder.DEFEND
	order_pos = pos
	facing = face if face.length() > 0.1 else Defs.flat(pos - centroid()).normalized()
	if facing.length() < 0.1:
		facing = Vector3.FORWARD
	build_target = null
	var mems := []
	for m in members:
		if m.can_take_orders():
			mems.append(m)
	if mems.is_empty():
		return
	var spots := trench_spots(pos, facing, mems.size())
	if spots.size() < mems.size():
		spots.append_array(formation(pos, facing, mems.size() - spots.size(), true))
	var slots := _assign(spots, mems)
	for i in mems.size():
		mems[i].cmd_move(slots[i], 0, facing)
		mems[i].leash = 7.0
	# a fresh position the enemy doesn't know about: let them come close
	ambush = not in_combat()
	mems[0].say(_pick(Barks.HOLD), true)


## Attack-move: push towards `pos` in bounds, one fire team dashing from cover
## to cover while the other watches; on contact everyone goes to ground and
## fights it out, then the advance carries on. At the objective they dig in.
func order_assault(pos: Vector3, face: Vector3, deliberate := true) -> void:
	_regroup()
	order = SquadOrder.ASSAULT
	order_pos = pos
	facing = face if face.length() > 0.1 else Defs.flat(pos - centroid()).normalized()
	if facing.length() < 0.1:
		facing = Vector3.FORWARD
	build_target = null
	bound_team = 0
	bound_t = 0.0
	contact_t = -99.0
	for m in members:
		if m.can_take_orders():
			m.forced_target = null
	# a squad of four or more plans a proper attack: one fire team fixes, the other flanks
	if deliberate:
		plan = AttackPlan.make(world, [self], pos, facing)
		if plan != null:
			return
	_next_bound()
	var lead := alive_members()
	if not lead.is_empty():
		lead[0].say(_pick(Barks.ADVANCE), true)


func _next_bound(leg_max := 14.0) -> void:
	var mems := []
	for m in members:
		if m.can_take_orders() and not m.detached:
			mems.append(m)
	if mems.is_empty():
		return
	var c := centroid()
	var to := Defs.flat(order_pos - c)
	var leg := minf(to.length(), leg_max)
	var dest := c + to.normalized() * leg if to.length() > 0.5 else order_pos
	var group := []
	for i in mems.size():
		if mems.size() <= 2 or i % 2 == bound_team:
			group.append(mems[i])
	var slots := _assign(formation(dest, facing, group.size()), group)
	for i in group.size():
		group[i].cmd_move(slots[i], 1, facing)
	bound_team = 1 - bound_team
	bound_t = world.time + 12.0
	if group.size() > 0 and mems.size() > 2 and world.rng.randf() < 0.35:
		group[0].say(_pick(Barks.BOUND), false)


## Fire and movement: in contact the squad keeps closing in short rushes, one
## fire team dashing to the next cover while the other keeps the enemy's heads
## down. It only goes to ground when it's pinned or badly cut up.
func _assault_logic() -> void:
	if order != SquadOrder.ASSAULT:
		return
	if plan != null:
		plan.tick()
		return
	var alive := alive_members()
	if alive.is_empty():
		return
	var contact := in_combat()
	if contact:
		contact_t = world.time
	var supp := 0.0
	for m in alive:
		supp += m.supp_value()
	supp /= alive.size()
	if contact and (supp > 55.0 or alive.size() * 2 < members.size()):
		# pinned or bleeding: hold here, return fire, wait for support
		if world.time > bound_t:
			bound_t = world.time + 5.0
			if world.rng.randf() < 0.3:
				alive[0].say(_pick(Barks.SQUAD_PINNED), true)
		return
	var c := centroid()
	if Defs.flat(order_pos - c).length() < 7.0:
		order_defend(order_pos, facing)
		return
	var moving := false
	for m in alive:
		if not m.detached and m.goal_kind == MoveGoal.SLOT and m.is_moving():
			moving = true
			break
	if moving and world.time < bound_t:
		return
	if contact:
		# the covering team lays down fire on what we know while the others rush
		cover_fire_pos = order_pos
		var near: Dictionary = _nearest_threat(c, 90.0)
		if not near.is_empty():
			cover_fire_pos = near.pos
		cover_fire_until = world.time + 6.0
	_next_bound(9.0 if contact else 14.0)


func has_mortar() -> bool:
	for m in alive_members():
		if int(m.udef.get("mortar", 0)) > 0:
			return true
	return false


## A machine gun among its men (a section's tripod gun, or a team's LMG).
func has_mg() -> bool:
	for m in alive_members():
		if m.utype in Soldier.MG_TYPES:
			return true
	return false


## Laid on an area (F with a machine-gun squad): every man fires on it for
## SUPPRESS_SECS whether or not anyone is seen there - a treeline, a house, a
## hedge they went to ground behind - the gun sweeping its beaten zone. They
## fire from where they are (from where they halt, if they're on the move).
func order_suppress(p: Vector3) -> void:
	var until := world.time + SUPPRESS_SECS
	ambush = false  # (an order to open fire)
	var gun: Soldier = null
	for m in alive_members():
		if m.wdef.is_empty() or m.cur_weapon().has("aim"):
			continue
		m.cf_pos = p
		m.cf_until = until
		if m.utype in Soldier.MG_TYPES and gun == null:
			gun = m
	if gun == null:
		return
	world.stat("mg_suppress_order")
	var reach := float(gun.cur_weapon().range) * 1.1
	if Defs.flat(p - gun.position).length() > reach:
		world.send_msg(team, "info", "%s: out of the gun's range (%d m) - move them closer." % [display_name(), int(reach)], gun.position)
	gun.remark(Personality.SUPPRESS, Barks.SUPPRESS, true)


func order_fire_mission(p: Vector3, kind_v: String) -> void:
	if kind_v == "suppress":
		order_suppress(p)
		return
	if not has_mortar():
		return
	fire_queue.clear()
	# (star shells go up two at a time, one after the other as the first burns)
	for i in 2 if kind_v == "illum" else 4:
		fire_queue.append([p, kind_v])
	for m in alive_members():
		if int(m.udef.get("mortar", 0)) > 0:
			m.say("Fire mission, %s. Copy!" % {"smoke": "smoke", "illum": "illum"}.get(kind_v, "HE"), true)
			m.mortar_cd = 0.0
			break


func order_throw(p: Vector3, kind_v: String) -> void:
	var best: Soldier = null
	var bd := 1e9
	for m in alive_members():
		if not m.can_take_orders():
			continue
		if kind_v == "smoke" and m.smokes <= 0 or kind_v == "frag" and m.frags <= 0:
			continue
		var d: float = Defs.flat(m.position - p).length()
		if d < bd:
			bd = d
			best = m
	if best:
		best.cmd_throw(p, kind_v)


func on_member_down(s: Soldier) -> void:
	SquadBrain.casualty(self, s)
	if s.life == Soldier.Life.DOWNED:
		for m in alive_members():
			if Defs.flat(m.position - s.position).length() < 30.0:
				m.say(Personality.named(m.line(Personality.MAN_DOWN, Barks.MAN_DOWN), s.sname), true)
				break
	elif s.life == Soldier.Life.DEAD:
		# killed outright beside them: it stays with the men who saw it
		var spoken: Soldier = null
		for m in alive_members():
			if Defs.flat(m.position - s.position).length() < 14.0 and m.on_buddy_killed(s, spoken != null) and spoken == null:
				spoken = m
		world.remember(team, Personality.M_LOST, spoken if spoken else s, s.sname)


func on_build_done(t: Entity) -> void:
	if build_target == t:
		build_target = null
		order = SquadOrder.HOLD
		for m in alive_members():
			if m.task == SoldierTask.BUILD:
				return
		if not members.is_empty():
			members[0].say(_pick(Barks.BUILT))


# --- tick ---------------------------------------------------------------------------------

func tick(dt: float) -> void:
	think_t -= dt
	if think_t > 0.0:
		return
	think_t = 0.5
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var keep: Array[Soldier] = []
	for m in members:
		if is_instance_valid(m) and not m.gone and m.squad == self:
			keep.append(m)
	members = keep
	var any := false
	for m in members:
		if m.life == Soldier.Life.ALIVE or m.life == Soldier.Life.DOWNED or m.life == Soldier.Life.HIDDEN:
			any = true
			break
	if not any:
		# wiped out: struck off. It lets go of its dead (their bodies are
		# cleared away in time, and freed) and of any plan it was part of, so
		# whatever still holds the squad - an attack the squads beside it carry
		# on with, ordering every squad in it when it ends - finds nobody here.
		if plan != null:
			world.stat("plan_squad_lost")
		for m in members:
			m.squad = null
		members = []
		plan = null
		if ambush_plan != null:
			ambush_plan.done = true
			ambush_plan = null
		world.remove_squad(self)
		return
	for id in known.keys():
		var k: Dictionary = known[id]
		if world.time - float(k.t) > 20.0 or k.e.gone:
			known.erase(id)
			_combat_cache_t = -1.0
	if not known.is_empty() or (not heard.is_empty() and world.time - float(heard.back()[1]) < 10.0):
		alert_t = world.time
	get_leader()
	if morale < 0.0:
		morale = SquadBrain.base_morale(self)
	SquadBrain.morale_tick(self, 0.5)
	# a firefight come through: it learns from every one
	if world.time - fired_on_t < 5.0:
		_in_fight = true
	elif _in_fight and world.time - fired_on_t > 30.0 and not in_combat():
		_in_fight = false
		Veterancy.gain(self, Veterancy.XP_FIGHT)
	if stamp:
		stamp = world.detail("squad upkeep", stamp)
	if ambush_plan != null:
		ambush_plan.tick()
		if ambush_plan != null and ambush_plan.done:
			ambush_plan = null
	else:
		SquadBrain.ambush_tick(self)
	SquadBrain.think(self)
	if stamp:
		stamp = world.detail("squad decisions", stamp)
	Tactics.crew_tick(self)
	Tactics.straggler_tick(self)
	Tactics.overwatch_tick(self)
	Tactics.then_defend_tick(self)
	Tactics.clear_call_tick(self)
	Vantage.squad_tick(self)
	if stamp:
		stamp = world.detail("squad tactics", stamp)
	if drill == SquadDrill.ROUT:
		_surrender_logic()
		return
	if travel and order == SquadOrder.MOVE:
		_follow_tick()
	if stamp:
		stamp = world.detail("squad follow", stamp)
	_rescue_logic()
	_surrender_logic()
	_medic_logic()
	if stamp:
		stamp = world.detail("squad rescue", stamp)
	_engineer_logic()
	if stamp:
		stamp = world.detail("squad engineers", stamp)
	_assault_logic()
	if stamp:
		stamp = world.detail("squad assault", stamp)
	SquadBrain.share_ammo(self)
	if stamp:
		stamp = world.detail("squad ammo", stamp)


## Morale as it shows: 0 steady, 1 shaken, 2 breaking, 3 routed.
func morale_state() -> int:
	return SquadBrain.state(morale if morale >= 0.0 else 75.0, drill == SquadDrill.ROUT)


## How well a squad in that state shoots, and how much fire pins one of its
## men (every man asks every tick, so these are built once).
const ACC_BY_MORALE: Array[float] = [1.0, 0.85, 0.7, 0.45]
const PIN_BY_MORALE: Array[float] = [60.0, 52.0, 44.0, 30.0]


## How well a squad in that state shoots.
func acc_mult() -> float:
	return ACC_BY_MORALE[morale_state()] * Veterancy.acc_mult(vet)


## How much fire it takes to pin a man of it.
func pin_at() -> float:
	return PIN_BY_MORALE[morale_state()] + Veterancy.pin_bonus(vet)


func _pick(arr: Array) -> String:
	return arr[world.rng.randi() % arr.size()]


func _rescue_logic() -> void:
	for w in members:
		if w.life != Soldier.Life.DOWNED or not w.carried_by.is_empty():
			continue
		if w.rescue_claimed and not w.rescue_claimed.gone and w.rescue_claimed.life == Soldier.Life.ALIVE and w.rescue_claimed.task == SoldierTask.RESCUE and w.rescue_claimed.task_ent == w:
			if cover_fire_until < world.time + 1.0:
				var d2 := _nearest_threat(w.position, 55.0)
				if not d2.is_empty():
					cover_fire_until = world.time + 3.0
					cover_fire_pos = d2.pos
			continue
		w.rescue_claimed = null
		var cands := []
		for m in alive_members():
			# how much fire a man will run out through for a wounded friend is
			# his own: more if he cares and dares, less if he doesn't
			if m == w or m.is_bearer() or m.suppression > 78.0 + 10.0 * (m.drive + m.heart) + (15.0 if m.buddy_id == w.eid else 0.0) or not (m.task == "" or m.task == SoldierTask.ESCORT or m.task == SoldierTask.BUILD):
				continue
			if Defs.flat(m.position - w.position).length() > 55.0:
				continue
			cands.append(m)
		if cands.is_empty():
			continue
		var danger := _nearest_threat(w.position, 55.0)
		if not danger.is_empty():
			var newly := cover_fire_until < world.time
			cover_fire_until = world.time + 7.0
			cover_fire_pos = danger.pos
			if newly:
				cands[0].say(_pick(Barks.COVER_FIRE), true)
				for m in alive_members():
					m.next_cover_eval = world.time + 2.0
			if not smoked.has(w.eid) or world.time - float(smoked[w.eid]) > 30.0:
				var thrower: Soldier = null
				var td := 35.0
				for m in cands:
					var d: float = Defs.flat(m.position - w.position).length()
					if m.smokes > 0 and d < td:
						td = d
						thrower = m
				if thrower:
					smoked[w.eid] = world.time
					var to_enemy := Defs.flat(danger.pos - w.position)
					var sp: Vector3 = w.position + to_enemy.normalized() * minf(5.0, to_enemy.length() * 0.4)
					thrower.cmd_throw(sp, "smoke")
					cands.erase(thrower)
					if cands.is_empty():
						continue
			if newly:
				continue  # give the covering fire a moment before running out
		var rescuer: Soldier = null
		for m in cands:
			if m.udef.get("medic", false) and Defs.flat(m.position - w.position).length() < 45.0:
				rescuer = m
				break
		if rescuer == null:
			# under fire the one who goes is the nearest willing man: a few
			# metres further off, the one who cares is up first
			var bd := 1e9
			for m in cands:
				var d: float = Defs.flat(m.position - w.position).length()
				if not danger.is_empty():
					d -= 6.0 * (m.heart + 0.5 * m.drive)
				if m.buddy_id == w.eid:
					d -= 12.0  # his mate: he's up and running before anyone else
				if d < bd:
					bd = d
					rescuer = m
		rescuer.start_rescue(w)
		if not danger.is_empty():
			world.remember(team, Personality.M_RESCUE, rescuer, w.sname)
		cands.erase(rescuer)
		if not danger.is_empty() and not cands.is_empty():
			var esc: Soldier = null
			var ed := 1e9
			for m in cands:
				if m.task != "":
					continue
				var d: float = Defs.flat(m.position - rescuer.position).length()
				if d < ed:
					ed = d
					esc = m
			if esc:
				esc.start_escort(w, rescuer)


func _surrender_logic() -> void:
	var alive := alive_members()
	if alive.size() != 1 or members.size() < 2:
		return
	var s: Soldier = alive[0]
	# a steady man holds on longer alone; a nervous one sooner puts his hands up
	if s.task != "" or s.suppression < 45.0 + 20.0 * s.nerve_now() or s.is_bearer():
		return
	for o in world.soldiers_near(s.position, 25.0):
		if o != s and o.team == team and o.life == Soldier.Life.ALIVE:
			return
	var enemy_close := false
	for o in world.soldiers_near(s.position, 40.0):
		if o.team != team and o.team >= 0 and o.life == Soldier.Life.ALIVE:
			enemy_close = true
			break
	if not enemy_close:
		return
	if world.rng.randf() < 0.035 * clampf(1.0 - 0.6 * s.nerve_now() - 0.3 * s.disc, 0.25, 2.0):
		s.surrender()


func _medic_logic() -> void:
	if in_combat():
		return
	for medic in alive_members():
		if not medic.udef.get("medic", false) or medic.task != "":
			continue
		for m in alive_members():
			if m != medic and m.hp < m.max_hp * 0.7 and m.task == "":
				medic.start_heal(m)
				return


func _engineer_logic() -> void:
	if in_combat() and _nearest_threat(centroid(), 30.0).size() > 0:
		return
	for m in alive_members():
		if m.task != "" or m.is_moving():
			continue
		var is_eng: bool = m.udef.get("engineer", false)
		if not is_eng and order != SquadOrder.BUILD:
			continue
		var best: Entity = null
		var bd := 60.0 if is_eng else 18.0
		for st in world.structures_near(m.position, bd):
			if st.team != team or not st.needs_work() or st.skind == StructureKind.DEPOT:
				continue
			var d: float = Defs.flat(st.position - m.position).length()
			if d < bd:
				bd = d
				best = st
		if best == null and is_eng:
			for v in world.vehicles_near(m.position, 25.0):
				if v.team == team and v.needs_repair():
					best = v
					break
		if best:
			m.start_build(best)


# Sets the hot paths test against, built once rather than on every test.
const _ORDERS_ALERT := ["assault", "attack", "defend"]
