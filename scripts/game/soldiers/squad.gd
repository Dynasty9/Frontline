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
# A flat copy of `known`, in the same order: each contact's man, where he was
# last seen and when. Everything the squad asks of its contacts goes over this
# (a dictionary a contact is slow to read). report() adds a new contact at the
# end and updates one seen again in place; _forget_stale_contacts() closes the
# gaps the forgotten ones leave. So `known` changes only through those two, or
# whatever changes it calls contacts_changed().
var _tp_idx := {}  # eid -> index, or a later one (see report)
var _tp_e: Array[Entity] = []
var _tp_id := PackedInt64Array()  # their eids (the keys of `known`)
var _tp_pos := PackedVector3Array()
var _tp_t := PackedFloat64Array()
var _newest_t := -INF  # when the freshest of them was reported
var _tp_stale := true
# No contact was reported before _tp_floor (-INF: not known), and none had gone
# when the world's count of departed contacts stood at _tp_gone_n: while both
# still hold, _forget_stale_contacts() has nothing to forget.
var _tp_floor := -INF
var _tp_gone_n := -1
var _combat_cache_t := -1.0
var _combat_cache := false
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
## Its part in its men's fight-rate choice (see SoldierBody).
var body := SquadBody.new()
var cover_fire_until := 0.0:
	set(v):
		cover_fire_until = v
		body.cover_fire_until = v
var cover_fire_pos := Vector3.ZERO:
	set(v):
		cover_fire_pos = v
		body.set_cover_fire_pos(v)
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
var leader: Variant = null:  # untyped: the man may be freed
	set(v):
		leader = v
		body.set_leader(v.body if is_instance_valid(v) else null)
var travel := false  # long move: the leader leads, the rest keep their place in the group
var travel_mode := 0
var final_slots := {}  # eid -> where each man ends up
var plan: Variant = null  # AttackPlan this squad is part of (untyped: shared between squads)
var breach_by: Soldier = null  # the man clearing a house for the squad (see SoldierBrain)
# battle drills and morale (see SquadBrain)
var morale := -1.0:  # 0-100 (set from the side's base on the first tick)
	set(v):
		morale = v
		_pin_at = -1.0
		body.pin_at = -1.0
var _keep_up: Structure = null  # (go_up) the tower its men stay up as the order's given
var vantage_t := 0.0  # (AI) when it next looks for a tower to put a man up (Vantage.squad_tick)
var vet := 0:  # its rank: 0 green .. Veterancy.TOP (Veterancy)
	set(v):
		vet = v
		_pin_at = -1.0
		body.pin_at = -1.0
var vet_xp := 0.0  # (host) the experience it has earned
var _in_fight := false  # (host) in a firefight since it was last quiet (Veterancy.XP_FIGHT when it comes out)
var drill := "":  # under way: "contact", "displace", "dugout", "withdraw", "rout", "nuke" (or "")
	set(v):
		drill = v
		body.routed = v == SquadDrill.ROUT
		_pin_at = -1.0
		body.pin_at = -1.0
var nuke_cd := 0.0  # not back out of a nuclear strike zone before this (SquadBrain.nuke_tick)
var drill_t := 0.0
var drill_pos := Vector3.ZERO
var halt_dest := Vector3.ZERO  # where a move was going when contact stopped it
var halt_face := Vector3.FORWARD
var halt_mode := 0
var move_mode_ord := 0  # the pace of the last move order
## Told to press an attack home (a mission's assault troops): shells falling
## round them and a thinned squad don't turn them back, only their nerve going.
var press := false
var known_at_order := {}  # enemies already known when the move began
var impacts: Array = []  # [pos, time]: shells and bombs landing near us
var last_cas_t := -99.0
var displace_cd := 0.0
var pre_order: Array = []  # what it was doing before it displaced: [order, pos, facing, mode]
var dugout_cd := 0.0
var dugout_spots := {}  # eid -> where each man was before he went down the dugout
var dugout_st: Variant = null  # the trench section whose dugout it is sheltering in (Structure)
var dugout_held := false  # sent below by its commander: it stays there until told otherwise
var ammo_t := 0.0
var bt_path := ""
var bt_cd := {}
var ambush := false  # defending and not yet seen: holding fire till they're close
var ambush_t := 0.0  # the first volley (until then)
var fired_on_t := -99.0  # the last round at any of its men (frees "return fire": Soldier.may_fire)
var _rank := {}  # eid -> his place in the marching formation (see SquadMarch.march_offset)
var _shape := "wedge"  # the marching formation: "wedge", "tight" or "column"
var _shape_vote := ""  # the shape the ground called for last time (it changes on a second call)
var _leap := {}  # eid -> [cover point, until]: veering to cover on the march (see SquadMarch.soft_leap)
var leap_next := {}  # eid -> not before (each man's own interval)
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
var ambush_plan: Variant = null  # AmbushPlan it's carrying out (untyped: may be dropped)
var halt_then: Array = []


const CALLSIGNS := [["Alpha", "Bravo", "Charlie", "Delta", "Echo", "Foxtrot", "Golf", "Hotel"],
	["Lion", "Hawk", "Wolf", "Viper", "Scorpion", "Falcon", "Jackal", "Cobra"]]


static func callsign_of(team_i: int, sq_id: int) -> String:
	var names: Array = CALLSIGNS[1 if team_i == 1 else 0]
	return "%s %d" % [names[sq_id % names.size()], sq_id / names.size() + 1]


func _init() -> void:
	body.set_owner(self)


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
	body.middle_t = -1.0
	s.squad = self
	s.sid = sid
	if world.battle:
		world.battle.squad_grew(self)
	if order_pos == Vector3.ZERO:
		order_pos = s.position


func remove(s: Soldier) -> void:
	members.erase(s)
	body.middle_t = -1.0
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


## The middle of its men (but the dead and the hidden), worked out once a tick:
## on its body, which knows where each of them stands.
func centroid() -> Vector3:
	return body.middle(world.time, order_pos)


# --- knowledge ------------------------------------------------------------------------

func report(e: Entity) -> void:
	if e != null and not e.gone:
		_report_at(e, e.position, world.time)


## Tells each of these squads of an enemy, as a shot does that gives its firer
## away to every squad about.
static func report_to(squads: Array[Squad], e: Entity) -> void:
	if e == null or e.gone or squads.is_empty():
		return
	var at := e.position
	var now := squads[0].world.time
	for sq in squads:
		sq._report_at(e, at, now)


func _report_at(e: Entity, at: Vector3, now: float) -> void:
	if _combat_cache_t != now or not _combat_cache:
		_set_combat(now, true)
	var id := e.eid
	if _tp_stale:
		_note_new(e, at, now)
		return
	# (where he is in the flat copy: a sweep closes its gaps by moving the
	# later contacts up without noting each one's new place (_forget_now),
	# so he is never further down than noted: look back from there)
	var noted: int = _tp_idx.get(id, -1)
	if noted < 0:
		_note_new(e, at, now)
		_newest_t = now
		_tp_floor = minf(_tp_floor, now)
		_tp_idx[id] = _tp_t.size()
		_tp_e.append(e)
		_tp_id.append(id)
		_tp_pos.append(at)
		_tp_t.append(now)
		return
	var index := mini(noted, _tp_id.size() - 1)
	while _tp_id[index] != id:
		index -= 1
	if index != noted:
		_tp_idx[id] = index
	# Most reports are of a man it knows of already: only where and when are
	# news, and they go into the entry he has.
	var k: Dictionary = known[id]
	k.pos = at
	k.t = now
	_newest_t = now
	_tp_pos[index] = at
	_tp_t[index] = now
	if not is_same(_tp_e[index], e):
		k.e = e
		_tp_e[index] = e


## A contact's entry in `known`, made afresh.
func _note_new(e: Entity, at: Vector3, now: float) -> void:
	if not known.has(e.eid):
		_briefing_t = -1.0
		_buildings_t = -1.0
		e.reported = true  # (so World.despawn counts it when it goes)
	known[e.eid] = {"e": e, "pos": at, "t": now}


func report_pos(p: Vector3) -> void:
	# The first shot wakes the squad immediately. Sustained fire updates the
	# shared briefing on its normal cadence instead of restarting every man.
	if _briefing.is_empty():
		_briefing_t = -1.0
	_set_combat(-1.0, _combat_cache)
	heard.append([p, world.time])
	if heard.size() > 8:
		heard.pop_front()


func in_combat() -> bool:
	if _combat_cache_t == world.time or _combat_cache_t == COMBAT_HOLDS:
		return _combat_cache
	# (any contact reported in the last 8 s: the freshest one tells)
	if _tp_stale:
		_copy_contacts()
	if world.time - _newest_t < 8.0:
		_set_combat(world.time, true)
		return true
	if not heard.is_empty() and world.time - float(heard.back()[1]) < 6.0:
		_set_combat(world.time, true)
		return true
	# Out of contact it stays out, however long it waits, until word of an
	# enemy or a shot heard comes in (_report_at, report_pos) or its contacts
	# change (contacts_changed), and each of those clears this: so the answer
	# holds (COMBAT_HOLDS) and nobody, its men's native upkeep included, asks
	# again each tick.
	_set_combat(COMBAT_HOLDS, false)
	return false


## In _combat_cache_t: the answer stands until something clears it.
const COMBAT_HOLDS := INF


## The in_combat cache, here and on the squad's body (for its men's fight
## rate, worked out natively).
func _set_combat(t: float, c: bool) -> void:
	_combat_cache_t = t
	_combat_cache = c
	body.combat_t = t
	body.combat = c


## On a war footing: part of a planned attack, assaulting or defending, or
## enemies about lately. Men at a halt take a knee and watch their sectors
## instead of standing about.
func tactical() -> bool:
	return plan != null or order in _ORDERS_ALERT or world.time - alert_t < 60.0


## A man this near the squad's middle goes by its briefing (sector_threats).
const BRIEFING_REACH := 25.0


## The threats of the squad's briefing, if it has some and is still going by them.
func briefed() -> Array:
	return _NO_THREATS if _briefing_t < 0.0 or world.time - _briefing_t >= 0.25 else _briefing


const _NO_THREATS: Array = []


## Nearby men watch the same avenues of approach. A separated man assesses
## his own position; individual sight and weapon checks remain independent.
func sector_threats(origin: Vector3) -> Array:
	var center := centroid()
	if origin.distance_squared_to(center) > BRIEFING_REACH * BRIEFING_REACH:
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
	if _tp_stale:
		_copy_contacts()
	# (most of them are out in the open, where the cell they stand on has no
	# floor in it)
	var floors := world._house_hash
	if floors.is_empty():
		return _building_contacts
	var houses: RefCounted = world.combat.standing if world.combat != null else null
	if houses != null and world.grid != null and _tp_t.size() >= 16:
		# (dozens to hundreds of them in a big fight, few in a house: the native
		# grid goes over the lot in one call, and only those on a floor are
		# looked at here. A handful cost less to look over in script)
		var on: Array = world.grid.housed(houses, _tp_e, _tp_t, world.time, 25.0, World.SCELL)
		for i in range(0, on.size(), 2):
			var man := _tp_e[int(on[i])] as Soldier
			if man == null or man.gone or man.life != Soldier.Life.ALIVE:
				continue
			var floor_on: Variant = on[i + 1]
			var house: Structure = floor_on if floor_on is Structure else null
			if house == null or house.gone:
				# (on the very edge of a floor, or where two overlap)
				house = SoldierBrain.house_at(world, man.position)
			if house:
				_building_contacts.append([man, house])
		return _building_contacts
	var now := world.time
	var seen := _tp_t
	for i in seen.size():
		if now - seen[i] > 25.0:
			continue
		var e := _tp_e[i]
		if not is_instance_valid(e):
			continue
		var p := e.position
		if not floors.has(Vector2i(floori(p.x / World.SCELL), floori(p.z / World.SCELL))):
			continue
		var s := e as Soldier
		if s == null or s.gone or s.life != Soldier.Life.ALIVE:
			continue
		var house := SoldierBrain.house_at(world, p)
		if house:
			_building_contacts.append([e, house])
	return _building_contacts


## The first man it knows of (word of him in the last 30 s) who is still
## fighting and is in the house h now. A man at its door asks every tick, and
## in a big fight his squad knows of dozens: so how far each is from this one
## house comes first, and only a man on its floor has his own house looked up
## (two floors can overlap, and then he is in just one of them).
func contact_in(h: Structure) -> Soldier:
	if _tp_stale:
		_copy_contacts()
	var hx := h.position.x
	var hz := h.position.z
	# (no corner of its floor is farther out: half its diagonal, and a hair)
	var reach := Vector2(h.size.x, h.size.z).length() * 0.5 + 0.1
	reach *= reach
	for i in _tp_e.size():
		var e := _tp_e[i]
		if not is_instance_valid(e):
			continue
		var p := e.position
		var dx := p.x - hx
		var dz := p.z - hz
		if dx * dx + dz * dz > reach:
			continue
		var s := e as Soldier
		if s != null and not s.gone and s.life == Soldier.Life.ALIVE and world.time - _tp_t[i] < 30.0 \
				and SoldierBrain.house_at(world, p) == h:
			return e
	return null


func threat_points(origin: Vector3, n: int) -> Array:
	var arr := []
	if n <= 0:
		return arr
	if _tp_stale:
		_copy_contacts()
	if not _tp_t.is_empty():
		# A sector needs three marks. Only ask for the rest if too many of
		# the nearest have fallen. Keep our place so nobody is counted twice.
		var short := n <= SquadBody.SHORTLIST
		var ids := SquadBody.nearest_contacts(_tp_pos, _tp_t, origin, world.time, 15.0, 120.0, short)
		_add_sightings(arr, origin, n, ids, 0)
		if short and arr.size() < n and ids.size() == SquadBody.SHORTLIST and _tp_t.size() > ids.size():
			var all_ids := SquadBody.nearest_contacts(_tp_pos, _tp_t, origin, world.time, 15.0, 120.0, false)
			_add_sightings(arr, origin, n, all_ids, ids.size())
	if heard.is_empty():
		return arr
	for h: Variant in heard:
		if world.time - float(h[1]) < 8.0:
			var diff: Vector3 = h[0] - origin
			_insert_threat(arr, n, diff.x * diff.x + diff.z * diff.z + 400.0, h[0])
	var out := []
	for i in mini(n, arr.size()):
		if arr[i][0] > 120.0 * 120.0:
			break
		out.append(arr[i][1] + Vector3(0, 1.5, 0))
	return out


## Sightings are already in range and in order. Only keep distances when
## we have to weigh unseen shots against them as well.
func _add_sightings(out: Array, origin: Vector3, n: int, ids: PackedInt32Array, start: int) -> void:
	for k in range(start, ids.size()):
		var i := ids[k]
		var e := _tp_e[i]
		if e.gone:
			continue
		var s := e as Soldier
		if s != null and s.life != Soldier.Life.ALIVE:
			continue
		var p := _tp_pos[i]
		if heard.is_empty():
			out.append(p + Vector3(0, 1.5, 0))
		else:
			var dx := p.x - origin.x
			var dz := p.z - origin.z
			out.append([dx * dx + dz * dz, p])
		if out.size() == n:
			break


## `known` was changed other than through report() or _forget_stale_contacts().
func contacts_changed() -> void:
	_tp_stale = true
	_set_combat(-1.0, _combat_cache)


## For the side's map summary (Rules.team_summary): every contact this squad
## has had word of within max_age seconds, kept where its report is fresher
## than any found before (an equal one keeps the first). Keyed by the
## contact's eid, as `known` is.
func freshest_contacts(now: float, max_age: float, age_of: Dictionary, pos_of: Dictionary, who: Dictionary) -> void:
	if _tp_stale:
		_copy_contacts()
	var seen := _tp_t
	var ids := _tp_id
	for i in seen.size():
		var age := now - seen[i]
		if age > max_age:
			continue
		var id := ids[i]
		var had: Variant = age_of.get(id)
		if had != null and float(had) <= age:
			continue
		age_of[id] = age
		pos_of[id] = _tp_pos[i]
		who[id] = _tp_e[i]


func _copy_contacts() -> void:
	var n := known.size()
	_tp_idx.clear()
	_tp_e.resize(n)
	_tp_id.resize(n)
	_tp_pos.resize(n)
	_tp_t.resize(n)
	_newest_t = -INF
	var i := 0
	for id: Variant in known:
		var k: Dictionary = known[id]
		_tp_idx[id] = i
		_tp_e[i] = k.e
		_tp_id[i] = id
		_tp_pos[i] = k.pos
		_tp_t[i] = k.t
		_newest_t = maxf(_newest_t, _tp_t[i])
		i += 1
	_tp_stale = false
	_tp_floor = -INF
	_tp_gone_n = -1  # (copied in from elsewhere, any of them may have gone already)


func _insert_threat(out: Array, n: int, distance: float, point: Vector3) -> void:
	if distance > 120.0 * 120.0 or (out.size() >= n and distance >= float(out.back()[0])):
		return
	var at := out.size()
	while at > 0 and float(out[at - 1][0]) > distance:
		at -= 1
	out.insert(at, [distance, point])
	if out.size() > n:
		out.pop_back()


## The nearest to p (within r) of the contacts reported in the last max_age
## seconds and still fighting, by where each was last seen: its entry in
## `known`, or {}.
func last_known_near(p: Vector3, r: float, max_age: float) -> Dictionary:
	if _tp_stale:
		_copy_contacts()
	var now := world.time
	var seen := _tp_t
	var where := _tp_pos
	var best := -1
	var bd := r
	for i in seen.size():
		if now - seen[i] > max_age:
			continue
		# (how far off first: it's a few sums, his own state a look at the man)
		var off := where[i] - p
		off.y = 0.0
		var d := off.length()
		if d >= bd:
			continue
		var e := _tp_e[i]
		var s := e as Soldier
		if e.gone or (s != null and s.life != Soldier.Life.ALIVE):
			continue
		bd = d
		best = i
	return {} if best < 0 else known[_tp_id[best]]


func _nearest_threat(p: Vector3, r: float) -> Dictionary:
	return last_known_near(p, r, 10.0)


## Everyone reported in the last max_age seconds, in the order `known` holds
## them.
func contacts_within(max_age: float) -> Array[Entity]:
	if _tp_stale:
		_copy_contacts()
	var out: Array[Entity] = []
	var now := world.time
	var seen := _tp_t
	for i in seen.size():
		if now - seen[i] <= max_age:
			out.append(_tp_e[i])
	return out


# --- orders --------------------------------------------------------------------------------

## Slots around `center`, each man snapped to the best cover within a few metres.
func formation(center: Vector3, face: Vector3, n: int, wide := false) -> Array:
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	var out := []
	for sl: Variant in world.terrain.slots(center, face, n, wide):
		# a fighting position stays exactly where it is (it's beside a wall
		# by design); anything else is nudged onto open ground
		var fp: bool = sl.size() > 2 and not (sl[2] as Dictionary).is_empty()
		var p: Vector3 = sl[0] if fp else world.nav.nearest_walkable(sl[0])
		if not fp and world.terrain.trench[world.terrain.idx_of(p)] > 0:
			p = TrenchSpots.onto_fire_step(world, p, face)
		out.append(p)
	if stamp:
		world.detail("squad formation", stamp)
	return out


## A squad told to hold a trench line mans it (see TrenchSpots.trench_spots).
func trench_spots(pos: Vector3, face: Vector3, n: int) -> Array:
	return TrenchSpots.trench_spots(world, pos, face, n)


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
	for m: Variant in mems:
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


## The start every order to go somewhere shares: the whole squad back under
## its leader, the order and its spot set, facing `face` (or, given none, the
## way from where the squad stands to `pos`), and any build job dropped.
func _take_order(o: String, pos: Vector3, face: Vector3) -> void:
	_regroup()
	order = o
	order_pos = pos
	facing = face if face.length() > 0.1 else Defs.flat(pos - centroid()).normalized()
	if facing.length() < 0.1:
		facing = Vector3.FORWARD
	build_target = null


## tactical: it may choose to bound (see Tactics) rather than travel.
func order_move(pos: Vector3, face: Vector3, mode := 0, tactical_v := true) -> void:
	_take_order(SquadOrder.MOVE, pos, face)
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
	var spots := TrenchSpots.trench_spots_at(world, pos, facing, mems.size())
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
		# marching formation (see SquadMarch.follow_tick)
		ld.cmd_move(final_slots[ld.eid], mode, facing)
		_rank_march(ld, mems)
		SquadMarch.follow_tick(self)
	else:
		for i in mems.size():
			mems[i].cmd_move(slots[i], mode, facing)
	var sayer: Soldier = ld if ld else mems[0]
	sayer.say(_pick(Barks.MOVE) if owner >= 0 else _pick(Barks.MOVE_TO) % Defs.grid_ref(pos), true)


## Setting off on the march behind the leader `ld`: the shape the ground
## calls for, and each of the others (`mems`) given the place in it nearest
## him, so nobody runs across the group to reach his (he keeps that rank,
## whatever shape the ground calls for later).
func _rank_march(ld: Soldier, mems: Array) -> void:
	_rank.clear()
	_leap.clear()
	var head := SquadMarch.travel_heading(self, ld)
	var side := head.cross(Vector3.UP)
	var followers := mems.duplicate()
	followers.erase(ld)
	_shape = SquadMarch.ground_shape(self, ld.position, head)
	_shape_vote = _shape
	var places := []
	for k in followers.size():
		var o := SquadMarch.march_offset(_shape, k)
		places.append(ld.position + side * o.x - head * o.y)
	var free := range(places.size())
	for m: Variant in followers:
		var bi := 0
		var bd := INF
		for j in free.size():
			var dq: float = Defs.flat(places[free[j]] - m.position).length_squared()
			if dq < bd:
				bd = dq
				bi = j
		_rank[m.eid] = free[bi]
		free.remove_at(bi)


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
			SoldierEngineer.start_build(m, t)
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
			SoldierEngineer.start_demolish(m, st)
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
	if not is_instance_valid(st):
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
	_take_order(SquadOrder.DEFEND, pos, face)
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
	_take_order(SquadOrder.ASSAULT, pos, face)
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
	SquadAssault.next_bound(self)
	var lead := alive_members()
	if not lead.is_empty():
		lead[0].say(_pick(Barks.ADVANCE), true)


func has_mortar() -> bool:
	for m in alive_members():
		if int(m.udef.get("mortar", 0)) > 0:
			return true
	return false


## `fm`: how to lay it ("sheaf", "to" the far end of a line, "rounds"; see
## FireMission.queue). Star shells go up two, one after the other.
func order_fire_mission(p: Vector3, kind_v: String, fm: Dictionary = {}) -> void:
	if not has_mortar():
		return
	fire_queue.clear()
	fire_queue.append_array(FireMission.queue(world.combat.next_mission(), "mortar", p, kind_v, fm))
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
			if Defs.flat(m.position - s.position).length() < 14.0 and SoldierTemperament.on_buddy_killed(m, s, spoken != null) and spoken == null:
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

## Every half second: keep its roll and what it knows up to date, then
## decide, then carry out its standing drills (the stamps time each part
## for the frame breakdown).
func tick(dt: float) -> void:
	think_t -= dt
	if think_t > 0.0:
		return
	think_t = 0.5
	var stamp := Time.get_ticks_usec() if world.measure_details else 0
	_drop_departed()
	if not _anyone_left():
		_strike_off()
		return
	_forget_stale_contacts()
	get_leader()
	if morale < 0.0:
		morale = SquadBrain.base_morale(self)
	SquadBrain.morale_tick(self, 0.5)
	_note_fights()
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
		SquadCare.surrender_tick(self)
		return
	if travel and order == SquadOrder.MOVE:
		SquadMarch.follow_tick(self)
	if stamp:
		stamp = world.detail("squad follow", stamp)
	SquadCare.rescue_tick(self)
	SquadCare.surrender_tick(self)
	SquadCare.medic_tick(self)
	if stamp:
		stamp = world.detail("squad rescue", stamp)
	_engineer_logic()
	if stamp:
		stamp = world.detail("squad engineers", stamp)
	SquadAssault.assault_tick(self)
	if stamp:
		stamp = world.detail("squad assault", stamp)
	SquadBrain.share_ammo(self)
	if stamp:
		stamp = world.detail("squad ammo", stamp)


## Men freed, despawned or moved to another squad come off its roll.
func _drop_departed() -> void:
	var gone := false
	for m in members:
		if not is_instance_valid(m) or m.gone or m.squad != self:
			gone = true
			break
	if not gone:
		return
	var keep: Array[Soldier] = []
	for m in members:
		if is_instance_valid(m) and not m.gone and m.squad == self:
			keep.append(m)
	members = keep


## Anyone still alive, down or hidden away (in a vehicle, a dugout, a tent).
func _anyone_left() -> bool:
	for m in members:
		if m.life == Soldier.Life.ALIVE or m.life == Soldier.Life.DOWNED or m.life == Soldier.Life.HIDDEN:
			return true
	return false


## Wiped out: struck off. It lets go of its dead (their bodies are cleared
## away in time, and freed) and of any plan it was part of, so whatever still
## holds the squad - an attack the squads beside it carry on with, ordering
## every squad in it when it ends - finds nobody here.
func _strike_off() -> void:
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


## Contacts not seen for 20 s are forgotten; anything known or heard lately
## keeps it alert. A squad in a big fight knows of scores of men, and most
## half seconds none of them is that old or has left the field, so it goes
## through the list only when one may be: a contact is reported again only
## later than before, and a new one now, so none can be older than the oldest
## it had when it last looked; and none has gone while the world's count of
## departed contacts stands where it did then.
func _forget_stale_contacts() -> void:
	if _tp_stale:
		_copy_contacts()
	var now := world.time
	if now - _tp_floor > 20.0 or _tp_gone_n != world.contacts_gone:
		_forget_now(now)
	if not known.is_empty() or (not heard.is_empty() and world.time - float(heard.back()[1]) < 10.0):
		alert_t = world.time


## Strikes off every contact older than 20 s or gone, and notes the oldest
## kept and the count of departed contacts it looked at. A sweep strikes off
## a man or two out of scores, so the arrays close each gap themselves and
## the contacts after it are found again when next reported (report). It asks
## whether a contact has gone only when one may have: when the world's count
## of departed contacts has moved since the last look.
func _forget_now(now: float) -> void:
	var look_gone := _tp_gone_n != world.contacts_gone
	_tp_gone_n = world.contacts_gone
	var oldest := INF
	var newest := -INF
	var struck := false
	var n := _tp_t.size()
	var i := 0
	while i < n:
		var seen := _tp_t[i]
		if now - seen > 20.0 or (look_gone and _tp_e[i].gone):
			var id := _tp_id[i]
			known.erase(id)
			_tp_idx.erase(id)
			# (closing the gap, so the copy keeps `known`'s order)
			_tp_e.remove_at(i)
			_tp_id.remove_at(i)
			_tp_pos.remove_at(i)
			_tp_t.remove_at(i)
			n -= 1
			struck = true
			continue
		if seen < oldest:
			oldest = seen
		if seen > newest:
			newest = seen
		i += 1
	if struck:
		_newest_t = newest
		_set_combat(-1.0, _combat_cache)
	_tp_floor = oldest


## A firefight come through: it learns from every one (Veterancy).
func _note_fights() -> void:
	if world.time - fired_on_t < 5.0:
		_in_fight = true
	elif _in_fight and world.time - fired_on_t > 30.0 and not in_combat():
		_in_fight = false
		Veterancy.gain(self, Veterancy.XP_FIGHT)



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


## How much fire it takes to pin a man of it. Every man asks every tick and
## it changes only with the squad's morale, rank or drill, so it is kept from
## one change of those to the next (-1: worked out afresh when next asked).
func pin_at() -> float:
	if _pin_at < 0.0:
		_pin_at = PIN_BY_MORALE[morale_state()] + Veterancy.pin_bonus(vet)
		body.pin_at = _pin_at
	return _pin_at


var _pin_at := -1.0


func _pick(arr: Array) -> String:
	return arr[world.rng.randi() % arr.size()]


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
		for st: Variant in world.structures_near(m.position, bd):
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
			SoldierEngineer.start_build(m, best)


# Sets the hot paths test against, built once rather than on every test.
const _ORDERS_ALERT := ["assault", "attack", "defend"]
