class_name SquadBrain
extends RefCounted
## A squad's battle drills, as a behaviour tree (see BT) walked twice a second,
## most urgent first:
##   - in the dugouts: sheltering from a barrage until it lifts or the enemy
##     comes on, then "stand to!" and everyone races back up to the fire step;
##   - routed: a squad whose nerve has gone runs for the rear and won't take
##     orders until it has rallied;
##   - take shelter: shelled in a trench line with a dugout at hand - all but
##     a sentry go down the stairs;
##   - react to indirect fire: rounds landing on it and it isn't dug in - out
##     of the impact area, fast, sideways or back from the enemy, never into it;
##   - break contact: losing its nerve (or, for the AI, cut up and outnumbered) -
##     smoke between, then back by bounds to a rally point, one team firing
##     while the other moves;
##   - react to contact on the move: fired on, or a new enemy in sight, while
##     it's moving - down, return fire, the leader calls it (direction and
##     range); once it has the upper hand it carries on, by bounds while the
##     enemy is still about.
## Underneath it all runs morale (cohesion): casualties, fire it can't answer,
## tanks it can't fight and losing its leader wear it down; quiet, a leader,
## friends close by and a hole in the ground build it back. A shaken squad
## shoots worse and is pinned sooner; a breaking one pulls out; a broken one runs.

const STEADY := 55.0
const SHAKEN := 33.0  # below this the squad is breaking: it pulls out of the fight
const ROUT := 12.0  # below this it runs
const RALLY := 45.0  # a routed squad has pulled itself together

static var _tree: BT.Branch = null


static func tree() -> BT.Branch:
	if _tree == null:
		_tree = _build()
	return _tree


static func think(q: Squad) -> void:
	tree().tick(q)


static func _build() -> BT.Branch:
	return BT.sel("squad", [
		# nuclear strike: a nuke coming down on us, or its fallout?
		BT.when("get clear of it", nuke_on_us, clear_nuke),
		# clearing out: getting clear?
		BT.when("get there, then hold", func(q: Squad) -> bool: return q.drill == SquadDrill.NUKE, nuke_tick),
		# in the dugouts: sheltering?
		BT.when("wait it out, then stand to", func(q: Squad) -> bool: return q.drill == SquadDrill.DUGOUT, dugout_tick),
		# routed: running?
		BT.when("run, or rally", func(q: Squad) -> bool: return q.drill == SquadDrill.ROUT, rout_tick),
		# rout: nerve gone?
		BT.when("run for it", should_rout, start_rout),
		# take shelter: shelled, a dugout at hand?
		BT.when("down the dugouts", can_shelter, shelter),
		# indirect fire: shells landing on us?
		BT.when("out of the impact area", shells_on_us, displace),
		# displacing: displacing?
		BT.when("get there, then hold", func(q: Squad) -> bool: return q.drill == SquadDrill.DISPLACE, displace_tick),
		# break contact: outmatched?
		BT.when("smoke, fall back by bounds", should_break, start_withdraw),
		# withdrawing: withdrawing?
		BT.when("back by bounds", func(q: Squad) -> bool: return q.drill == SquadDrill.WITHDRAW, withdraw_tick),
		# react to contact: contact on the move?
		BT.when("down, return fire, call it", contact_on_the_move, react_to_contact),
		# carry on: the upper hand?
		BT.when("move on", can_resume, resume),
		# clear the houses: houses on our ground?
		BT.when("stack, kick, clear", Tactics.can_clear, Tactics.start_clear),
	])


static func _pick(q: Squad, arr: Array) -> String:
	return arr[q.world.rng.randi() % arr.size()]


static func _speaker(q: Squad) -> Soldier:
	var ld := q.get_leader()
	if ld:
		return ld
	var a := q.alive_members()
	return a[0] if not a.is_empty() else null


static func _say(q: Squad, arr: Array) -> void:
	var s := _speaker(q)
	if s:
		s.say(_pick(q, arr), true)


## The same, in his own words for the moment (Personality).
static func _say_as(q: Squad, moment: int, arr: Array) -> void:
	var s := _speaker(q)
	if s:
		s.say(s.line(moment, arr), true)


static func avg_supp(alive: Array[Soldier]) -> float:
	if alive.is_empty():
		return 0.0
	var t := 0.0
	for m in alive:
		t += m.body.suppression
	return t / alive.size()


## Where the enemy is from the squad: towards what it knows of, else its front.
static func enemy_dir(q: Squad) -> Vector3:
	var c := q.centroid()
	var d := Vector3.ZERO
	for p: Variant in q.threat_points(c, 3):
		d += Defs.flat(p - c).normalized()
	if d.length() < 0.1:
		return q.facing
	return d.normalized()


static func _near_fob(q: Squad, r: float) -> bool:
	var f: Structure = q.world.rules.nearest_fob(q.team, q.centroid())
	return f != null and Defs.flat(f.position - q.centroid()).length() < r


static func _enemies_near(q: Squad, r: float) -> int:
	var c := q.centroid()
	if q._tp_stale:
		q._copy_contacts()
	var n := 0
	var now := q.world.time
	var seen := q._tp_t
	var where := q._tp_pos
	for i in seen.size():
		if now - seen[i] >= 12.0 or Defs.flat(where[i] - c).length() >= r:
			continue
		var e := q._tp_e[i] as Soldier
		if e != null and not e.gone and e.life == Soldier.Life.ALIVE:
			n += 1
	return n


# --- morale --------------------------------------------------------------------------

static func base_morale(q: Squad) -> float:
	return (78.0 if q.team == 0 else 72.0) + Veterancy.morale_bonus(q.vet)


static func state(morale: float, routed := false) -> int:
	if routed or morale < ROUT:
		return 3
	if morale < SHAKEN:
		return 2
	if morale < STEADY:
		return 1
	return 0


const STATE_NAMES := ["Steady", "Shaken", "Breaking", "Routed"]


static func _armour_threat(q: Squad, alive: Array[Soldier]) -> bool:
	var seen := false
	for v in _armour_near(q.world, q.centroid(), 70.0):
		if v.team != q.team and v.team >= 0 and not v.gone and v.visible_to_team(q.team):
			seen = true
			break
	if not seen:
		return false
	for m in alive:
		if m.rockets > 0 or m.utype in _AT_TYPES:
			return false  # something to fight it with
	return true


# Where the battle's armour stood when it was last asked about, and when that
# was: some ten squads ask in a tick, and none of it moves between them.
static var _armour: Array[Vehicle] = []
static var _armour_at := PackedVector2Array()
static var _armour_world := 0
static var _armour_tick := -1
static var _armour_t := 0.0
static var _armour_of := 0


## The tanks and carriers within r of p, in the order of World.vehicles.
static func _armour_near(w: World, p: Vector3, r: float) -> Array[Vehicle]:
	if _armour_tick != w.sim_ticks or _armour_t != w.time or _armour_of != w.vehicles.size() \
			or _armour_world != w.get_instance_id():
		_armour_tick = w.sim_ticks
		_armour_t = w.time
		_armour_of = w.vehicles.size()
		_armour_world = w.get_instance_id()
		_armour.clear()
		_armour_at.clear()
		for v in w.vehicles:
			if int(v.vdef.get("armor", 0)) >= 1:
				_armour.append(v)
				_armour_at.append(Vector2(v.position.x, v.position.z))
	var out: Array[Vehicle] = []
	var at := Vector2(p.x, p.z)
	var r2 := r * r
	var i := 0
	for there in _armour_at:
		if there.distance_squared_to(at) <= r2:
			out.append(_armour[i])
		i += 1
	return out


## Friends about it: its own team's squads (not routed, someone still
## standing) whose middle is within r, and tanks. Morale only asks whether
## there are none and how many up to three, so it stops looking at three.
static func _friends_near(q: Squad, r: float) -> int:
	var c := q.centroid()
	var n := q.body.friends_near(q.world.team_squads(q.team), c, r, q.world.time)
	if n >= 3:
		return n
	for v in _armour_near(q.world, c, r):
		if v.team == q.team and not v.gone:
			n += 1  # a tank alongside steadies anyone
	return n


## Twice a second: fire it can't answer, enemy armour, no leader and being
## alone wear it down; out of contact (or barely shot at) with a leader and
## friends about it comes back, up to what it started with. Dug in, or behind
## something solid, it takes the strain better.
static func morale_tick(q: Squad, dt: float) -> void:
	var alive := q.alive_members()
	if alive.is_empty():
		return
	var supp := 0.0
	for m: Soldier in alive:
		supp += m.body.suppression
	supp /= alive.size()
	var contact := q.in_combat()
	var drain := 0.0
	if supp > 30.0:
		drain += (supp - 30.0) / 70.0 * 1.4
	if _armour_threat(q, alive):
		drain += 0.9
	var ld: Variant = q.leader
	var led: bool = is_instance_valid(ld) and not ld.gone and ld.life == Soldier.Life.ALIVE
	if not led:
		drain += 0.2
	# How the men are placed and what they're made of only temper a drain or
	# a recovery: a steady squad with neither (most squads, most of the time)
	# is spared going over them again.
	var men: Array = []
	if drain > 0.0:
		men = _men_state(alive)
		if int(men[0]) * 2 >= alive.size():
			drain *= 0.5
		elif q.plan != null and q.plan.support_set:
			drain *= 0.7  # going in under covering fire: the guns on their side steady them
	# Friends about it matter in contact (alone, it frays) and to coming back
	# (below its usual morale). A squad out of contact and steady needs
	# neither, and most squads most of the time are that: the look round
	# for friends (all its side's squads) waits until it's wanted.
	var friends := -1
	if contact:
		friends = _friends_near(q, 45.0)
		if friends == 0:
			drain += 0.15
	# what the men are made of: steady men take the strain better, drilled
	# men pull themselves together sooner
	if drain > 0.0:
		if men.is_empty():
			men = _men_state(alive)
		drain *= clampf(1.0 - 0.3 * float(men[1]), 0.6, 1.5)
		drain *= Veterancy.drain_mult(q.vet)  # it's been here before
	var b := base_morale(q)
	var m2 := q.morale - drain * dt
	if m2 < b:
		if friends < 0:
			friends = _friends_near(q, 45.0)
		if men.is_empty():
			men = _men_state(alive)
		var rec := 0.0
		if not contact:
			rec = 1.4 + (0.8 if _near_fob(q, 45.0) else 0.0)
		elif supp < 15.0:
			rec = 0.35
		if led:
			rec *= 1.25
		rec += 0.2 * mini(friends, 3)
		rec *= clampf(1.0 + 0.25 * float(men[2]), 0.7, 1.4)
		m2 = minf(b, m2 + rec * dt)
	elif not contact:
		m2 = maxf(b, m2 - 0.15 * dt)  # the elation of a won fight wears off
	q.morale = clampf(m2, 0.0, 100.0)


## For morale_tick: how many of the men are dug in or behind something solid,
## and their mean nerve (Soldier.nerve_now) and discipline.
static func _men_state(alive: Array[Soldier]) -> Array:
	var dug := 0
	var nerve := 0.0
	var disc := 0.0
	for m: Soldier in alive:
		if m._gy < -0.6 or (m.at_cover and m.cover_mat >= Cover.HARD):
			dug += 1
		nerve += m.nerve - m.strain * 0.8
		disc += m.disc
	return [dug, nerve / alive.size(), disc / alive.size()]


## A man of the squad hit: wounded hurts, killed hurts more, the leader most.
static func casualty(q: Squad, s: Soldier) -> void:
	var hit := 0.0
	if s.life == Soldier.Life.DOWNED:
		hit = 7.0
	elif s.life == Soldier.Life.DEAD:
		hit = 4.0 if s.times_downed > 0 or s.downed_t > 0.0 else 10.0
	if q.leader == s or (q.leader == null and q.members.find(s) == 0):
		hit += 6.0
	q.morale = maxf(0.0, q.morale - hit)
	q.last_cas_t = q.world.time


# --- routed --------------------------------------------------------------------------

static func should_rout(q: Squad) -> bool:
	return q.morale < ROUT and q.has_alive_members() and (q.in_combat() or q.world.time - q.last_cas_t < 20.0)


static func start_rout(q: Squad) -> int:
	q.order_retreat()
	if q.order != SquadOrder.MOVE:  # nowhere to run to: back, away from them
		var c := q.centroid()
		q.order_move(q.world.nav.nearest_walkable(c - enemy_dir(q) * 90.0), -enemy_dir(q), 2)
	q.drill = SquadDrill.ROUT
	q.drill_t = q.world.time
	q.shown_order = "rout"
	_say_as(q, Personality.ROUT, ["Run! Get out of here!", "We can't hold! Go, go!", "Leave it! Run!", "Fall back! Fall back!", "Every man for himself!", "They're everywhere! Run!", "Get out! Get out!", "Back! Leave everything!", "We're done, run!", "Move! Don't look back!"])
	q.world.send_msg(q.team, "alert", "%s is routing!" % q.display_name(), q.centroid())
	q.world.stat("squad_rout")
	return BT.OK


static func rout_tick(q: Squad) -> int:
	# the fear wears off out of contact, or back among friends
	if q.morale > RALLY or (q.morale > 30.0 and not q.in_combat() and _near_fob(q, 40.0)):
		q.drill = ""
		var c := q.centroid()
		q.order_defend(q.world.nav.nearest_walkable(c), enemy_dir(q))
		_say(q, ["Alright... alright. On me, form up!", "Get a grip! Form on me!", "Enough running. We hold here.", "Stop! Stop running! On me!", "Okay. Breathe. Form on me.", "Get back here! We hold!", "Enough! Rally on me!", "Easy, easy... with me now."])
		q.world.send_msg(q.team, "info", "%s has rallied." % q.display_name(), c)
		q.world.stat("squad_rally")
	return BT.OK


# --- react to indirect fire ----------------------------------------------------------------

static func shells_on_us(q: Squad) -> bool:
	if q.drill in _DRILLS_FALLING_BACK or q.world.time < q.displace_cd:
		return false
	if q.press or (q.plan != null and String(q.plan.phase) == "assault"):
		return false  # going in: push through it
	var c := q.centroid()
	var keep := []
	var n := 0
	for im: Variant in q.impacts:
		if q.world.time - float(im[1]) < 20.0:
			keep.append(im)
			if Defs.flat(im[0] - c).length() < 32.0:
				n += 1
	q.impacts = keep
	if n < 2:
		return false
	# dug in: stay down in the hole and let it pass over
	var alive := q.alive_members()
	var dug := 0
	for m in alive:
		if m._gy < -0.6:
			dug += 1
	return not alive.is_empty() and dug * 2 < alive.size()


# --- clear out of a nuclear strike ----------------------------------------------------------
# The warning comes over every net at once: a missile, ten seconds, a
# grid. Nobody waits to be told twice, and no order outranks it - not an
# assault, not a dugout (no dugout is deep enough). And nobody walks back into
# the fallout while it's hot. Whatever they were doing waits until they're out.

const NUKE_MARGIN := 15.0  # how far past the edge they make for


static func nuke_on_us(q: Squad) -> bool:
	if q.drill == SquadDrill.NUKE or q.world.time < q.nuke_cd or q.world.rules == null or q.world.rules.nuke.zones.is_empty():
		return false
	if not q.has_alive_members():
		return false
	return not q.world.rules.nuke.zone_at(q.centroid()).is_empty()


static func clear_nuke(q: Squad) -> int:
	var c := q.centroid()
	var z: Array = q.world.rules.nuke.zone_at(c)
	if z.is_empty():
		return BT.FAIL
	if q.drill == SquadDrill.DUGOUT:
		stand_to(q, true)
	var gz: Vector3 = z[0]
	var r := float(z[1]) + NUKE_MARGIN
	# straight out, away from ground zero; from ground zero itself, back toward our own lines
	var away := Defs.flat(c - gz)
	if away.length() < 3.0:
		away = Vector3(0, 0, 1) if q.team == 0 else Vector3(0, 0, -1)
	away = away.normalized()
	var best := Vector3.INF
	for k: float in [0.0, 0.5, -0.5, 1.0, -1.0]:
		var dir: Vector3 = away.rotated(Vector3.UP, k)
		var p := q.world.nav.nearest_walkable(gz + dir * r)
		if Defs.in_map(p, 10.0) and Defs.flat(p - gz).length() > r - 8.0:
			best = p
			break
	if best == Vector3.INF:
		return BT.FAIL
	if q.drill == "":
		q.pre_order = [q.order, q.order_pos, q.facing, q.move_mode_ord]
	q.order_move(best, enemy_dir(q), 2)
	q.drill = SquadDrill.NUKE
	q.drill_t = q.world.time
	q.drill_pos = best
	q.shown_order = "displace"
	_say(q, ["Nuke! Nuke! Run, go, go!", "Get out of the strike zone, move!", "Missile inbound! Everybody out, now!", "Don't look at it, just run!"] if int(z[2]) == Nuke.WARN else ["Fallout! Get off this ground!", "This ground's hot, move out!", "We're in the fallout! Out, out!"])
	q.world.send_msg(q.team, "info", "%s is clearing the strike zone." % q.display_name(), best)
	q.world.stat("nuke_clear")
	return BT.OK


static func nuke_tick(q: Squad) -> int:
	var c := q.centroid()
	var still: bool = not q.world.rules.nuke.zone_at(c).is_empty()
	var moving := false
	for m: Soldier in q.alive_members():
		if m.is_moving():
			moving = true
			break
	if (still or moving) and q.world.time - q.drill_t < 45.0:
		return BT.FAIL
	# out: back to what they were doing, unless that's on the poisoned ground
	q.drill = ""
	q.nuke_cd = q.world.time + 20.0
	var pre: Array = q.pre_order
	var o := String(pre[0]) if not pre.is_empty() else ""
	var hot := pre.is_empty() or not q.world.rules.nuke.zone_at(pre[1], 10.0).is_empty()
	if o == "move" and not hot:
		q.order_move(pre[1], pre[2], int(pre[3]))
	elif o == "assault" and not hot:
		q.order_assault(pre[1], pre[2], false)
	elif o == "defend" and not hot:
		q.order_defend(pre[1], pre[2])
	else:
		q.order_defend(q.world.nav.nearest_walkable(c), enemy_dir(q))
	return BT.FAIL


# --- shelter in the dugouts ----------------------------------------------------------------

const STAND_TO := 90.0  # enemy infantry this close: everybody up, whatever is falling
const DUGOUT_REACH := 20.0


## A barrage on a squad holding a trench line with a dugout close by: the
## shells are what the dugout was dug for. Not while the enemy is already
## close (that is when the parapet must be manned), and not on the move.
static func can_shelter(q: Squad) -> bool:
	if q.drill != "" or q.world.time < q.dugout_cd or not q.order in _ORDERS_DIG_IN:
		return false
	if q.plan != null and String(q.plan.phase) == "assault":
		return false
	var c := q.centroid()
	var n := 0
	for im: Variant in q.impacts:
		if q.world.time - float(im[1]) < 20.0 and Defs.flat(im[0] - c).length() < 32.0:
			n += 1
	if n < 2 or _enemies_near(q, STAND_TO) > 0:
		return false
	var alive := q.alive_members()
	if alive.size() < 2:
		return false
	var moving := 0
	for m in alive:
		if m.is_moving():
			moving += 1
	if moving * 2 > alive.size():
		return false
	return TrenchSpots.dugout_for(q.world, c, DUGOUT_REACH) != null


## Down the dugouts, all but one: the man furthest forward stays at the
## parapet as sentry, and gun crews stay on their guns. `held`: its commander
## sent it below, so it stays there, barrage or no, until he says otherwise
## (or the sentry sees them coming).
static func shelter(q: Squad, st: Structure = null, held := false) -> int:
	var c := q.centroid()
	if st == null:
		st = TrenchSpots.dugout_for(q.world, c, DUGOUT_REACH)
	if st == null:
		return BT.FAIL
	var alive := q.alive_members()
	var ed := enemy_dir(q)
	var sentry: Soldier = null
	var front := -INF
	for m in alive:
		var f := Defs.flat(m.position - c).dot(ed)
		if m.task == "" and f > front:
			front = f
			sentry = m
	var room: int = TrenchNet.dugout_room(st)
	q.pre_order = [q.order, q.order_pos, q.facing, q.move_mode_ord]
	if held:
		q.pre_order = ["defend", TrenchNet.dugout_door(st), Basis(Vector3.UP, st.yaw) * Vector3(0, 0, st._enemy_side()), 0]
	q.dugout_spots.clear()
	var sent := 0
	for m in alive:
		if m == sentry or m.task != "" or sent >= room:
			continue
		q.dugout_spots[m.eid] = m.position
		m.order_dugout(st)
		sent += 1
	if sent == 0:
		return BT.FAIL
	q.drill = SquadDrill.DUGOUT
	q.dugout_st = st
	q.dugout_held = held
	q.drill_t = q.world.time
	q.drill_pos = TrenchNet.dugout_door(st)
	q.shown_order = "dugout"
	_say(q, ["Into the dugout! Sentry, stay up!", "Get below! Get below!", "Down the stairs, move! Watch the parapet!", "Shelter! Everybody down the dugout!", "Take cover below!", "Everybody down! One man on watch!", "Bunk down, they're shelling!", "Below! Below! Now!"])
	q.world.send_msg(q.team, "info", "%s is sheltering in a dugout." % q.display_name(), q.drill_pos)
	q.world.stat("dugout_shelter")
	return BT.OK


## Below until the barrage lifts, or the sentry sees them coming: then the
## race for the parapet.
static func dugout_tick(q: Squad) -> int:
	var t := q.world.time
	var coming := _enemies_near(q, STAND_TO) > 0
	var lifted := not q.dugout_held and t - q.drill_t > 8.0 and q.world.impacts_near(q.drill_pos, 35.0, 10.0) == 0
	var st: Variant = q.dugout_st
	var open: bool = is_instance_valid(st) and TrenchNet.has_dugout(st)
	var below := 0
	for m in q.members:
		if not is_instance_valid(m) or m.gone:
			continue
		if (m.life == Soldier.Life.HIDDEN and m.hidden_reason == "dugout") or m.task == SoldierTask.DUGOUT:
			below += 1
		elif open and m.life == Soldier.Life.ALIVE and m.task == "" and q.dugout_spots.has(m.eid) and TrenchNet.dugout_room(st) > 0:
			# threw himself flat as a shell came in: up and on down the stairs
			m.order_dugout(st)
			below += 1
	if not open or coming or lifted or (t - q.drill_t > 150.0 and not q.dugout_held) or (below == 0 and t - q.drill_t > 3.0):
		stand_to(q, coming)
	return BT.OK


static func stand_to(q: Squad, urgent: bool) -> void:
	for m in q.members:
		if is_instance_valid(m) and not m.gone and m.life == Soldier.Life.HIDDEN and m.hidden_reason == "dugout":
			m.leave_dugout()
	q.drill = ""
	q.shown_order = ""
	q.dugout_held = false
	q.dugout_cd = q.world.time + 25.0
	# what fell while they were below has passed over them: no running from it now
	q.impacts.clear()
	q.displace_cd = maxf(q.displace_cd, q.world.time + 20.0)
	var pre: Array = q.pre_order
	if not pre.is_empty() and String(pre[0]) == "defend":
		q.order_defend(pre[1], pre[2], true)
	else:
		for m in q.alive_members():
			if q.dugout_spots.has(m.eid):
				m.cmd_move(q.dugout_spots[m.eid], 2 if urgent else 0, q.facing)
	q.dugout_spots.clear()
	q.dugout_st = null
	if urgent:
		_say(q, ["Stand to! Stand to! Up on the fire step!", "They're coming! Up, up, man the parapet!", "Stand to! Here they come!", "Up! Man the line!", "Stand to! Fix your sights!", "Here they come! On the step!", "Everybody up! Weapons ready!"])
	else:
		_say(q, ["It's lifted. Stand to!", "Barrage has lifted! Everybody up!", "Up, up! Back on the step!", "Shelling's stopped! Up!", "Quiet! Back on the line!", "It's over! Stand to, they'll come now!", "Lifted! On your feet!"])
	q.world.stat("stand_to")


static func displace(q: Squad) -> int:
	var c := q.centroid()
	var ic := Vector3.ZERO
	for im: Variant in q.impacts:
		ic += im[0]
	ic /= maxf(1.0, q.impacts.size())
	var ed := enemy_dir(q)
	var best := Vector3.INF
	var bs := -1e9
	for i in 12:
		var a := TAU * i / 12.0
		var dir := Vector3(sin(a), 0, cos(a))
		var p := q.world.nav.nearest_walkable(c + dir * 55.0)
		if not Defs.in_map(p, 10.0):
			continue
		var s := Defs.flat(p - ic).length() - maxf(0.0, dir.dot(ed)) * 45.0
		s += float(q.world.terrain.cov[q.world.terrain.idx_of(p)]) * 4.0
		if s > bs:
			bs = s
			best = p
	if best == Vector3.INF:
		return BT.FAIL
	q.pre_order = [q.order, q.order_pos, q.facing, q.move_mode_ord]
	q.order_move(best, ed, 2)
	q.drill = SquadDrill.DISPLACE
	q.drill_t = q.world.time
	q.drill_pos = best
	q.displace_cd = q.world.time + 45.0
	q.shown_order = "displace"
	_say(q, ["Incoming! Out of the impact area, move!", "They've got us zeroed! Move, move!", "Arty! Get out of here, go!", "Shells! Move it, move it!", "They're walking it in! Move!", "Arty on us! Get clear!", "Out of here! Go, go!", "Shells! Run for it!", "Get out from under it!"])
	q.world.send_msg(q.team, "info", "%s is moving out of the shellfire." % q.display_name(), best)
	q.world.stat("displace")
	return BT.OK


static func displace_tick(q: Squad) -> int:
	var moving := false
	for m in q.alive_members():
		if m.is_moving():
			moving = true
			break
	if (moving and q.world.time - q.drill_t < 40.0) or q.world.time - q.drill_t < 12.0:
		return BT.FAIL  # (the wounded, the medics and the rest carry on meanwhile)
	# out of it: once it has lifted, back to what they were doing
	q.drill = ""
	var pre: Array = q.pre_order
	var o := String(pre[0]) if not pre.is_empty() else ""
	var hot := not pre.is_empty() and q.world.impacts_near(pre[1], 35.0, 15.0) > 0
	if o == "move" and not hot:
		q.order_move(pre[1], pre[2], int(pre[3]))
	elif o == "assault":
		q.order_assault(pre[1], pre[2], false)  # an attack goes on, shells or no shells
	elif o == "defend" and not hot:
		q.order_defend(pre[1], pre[2])
		_say(q, ["It's lifted. Back to the line!", "Back to your positions!", "It's over. Positions!", "Quiet. Back where you were!", "Done. Back to your holes!", "Shelling's stopped. Back to it!"])
	else:
		q.order_defend(q.drill_pos, enemy_dir(q))
	return BT.FAIL


# --- break contact ---------------------------------------------------------------------

static func should_break(q: Squad) -> bool:
	if q.drill in _DRILLS_ROUT or q.shown_order == "retreat" or not q.in_combat():
		return false
	var alive := q.alive_members()
	if alive.is_empty():
		return false
	if q.plan != null and q.morale >= 22.0:
		return false  # the attack has its own fall-back
	if q.order == SquadOrder.DEFEND and _near_fob(q, 40.0):
		return false  # holding our own base: there's no further back
	for m in alive:
		if m.mounted != null:
			return q.morale < ROUT + 6.0  # a crew stays on its gun till the very end
	if q.morale < SHAKEN:
		return true
	if q.press or q.owner >= 0 or q.members.size() < 4 or q.order == SquadOrder.DEFEND:
		return false  # a player's squad (or a team, or a line) that still has its nerve stays until told
	return alive.size() * 2 <= q.members.size() and _enemies_near(q, 110.0) >= alive.size() * 2


static func start_withdraw(q: Squad) -> int:
	var c := q.centroid()
	var ed := enemy_dir(q)
	var rally := c - ed * 75.0
	var f: Structure = q.world.rules.nearest_fob(q.team, c)
	if f and Defs.flat(f.position - c).length() < 220.0 and Defs.flat(f.position - c).normalized().dot(-ed) > 0.2:
		rally = f.position + ed * 12.0
	rally = q.world.nav.nearest_walkable(rally)
	q._regroup()
	q.order = SquadOrder.WITHDRAW
	q.order_pos = rally
	q.facing = ed
	q.shown_order = "retreat"
	q.drill = SquadDrill.WITHDRAW
	q.drill_t = q.world.time
	q.bound_team = 0
	q.bound_t = 0.0
	_smoke_screen(q, ed)
	var near: Dictionary = q._nearest_threat(c, 150.0)
	if not near.is_empty():
		q.cover_fire_pos = near.pos
		q.cover_fire_until = q.world.time + 6.0
	_say(q, ["Break contact! Smoke out, fall back by teams!", "Pull back! Bounding back, go!", "Too many of them! Fall back, covering fire!", "We're leaving! Smoke and go!", "Fall back! Covering fire!", "Get out! Back by bounds!", "Pull out, pull out! Smoke!", "Too hot! Break contact!"])
	q.world.send_msg(q.team, "info", "%s is breaking contact." % q.display_name(), c)
	q.world.stat("break_contact")
	return BT.OK


## A smoke grenade between the squad and the enemy, from whoever has one.
static func _smoke_screen(q: Squad, ed: Vector3) -> void:
	var c := q.centroid()
	var best: Soldier = null
	var bd := 1e9
	for m in q.alive_members():
		if m.smokes <= 0 or not m.can_take_orders() or m.task != "":
			continue
		var d := -Defs.flat(m.position - c).dot(ed)
		if d < bd:
			bd = d
			best = m
	if best:
		best.cmd_throw(best.position + ed * 14.0, "smoke")


static func withdraw_tick(q: Squad) -> int:
	var alive := q.alive_members()
	if alive.is_empty():
		return BT.OK
	var c := q.centroid()
	var ed := enemy_dir(q)
	q.facing = ed
	var there := Defs.flat(q.order_pos - c).length() < 8.0
	if there or (q.world.time - q.drill_t > 25.0 and not q.in_combat()) or q.world.time - q.drill_t > 120.0:
		q.drill = ""
		q.order_defend(q.order_pos if there else q.world.nav.nearest_walkable(c), ed)
		_say(q, ["We're clear! Count off, check your ammo!", "Hold here! Reload, watch your front!", "Alright, we're out. Get your breath.", "Made it. Sound off!", "Breathe. Check your mags.", "We're out. Anyone hit?", "Okay. Reload, watch the rear.", "Safe for now. Count off!"])
		q.world.stat("withdraw_done")
		return BT.OK
	# one team moves back while the other keeps their heads down
	var moving := false
	for m in alive:
		if not m.detached and m.goal_kind == MoveGoal.SLOT and m.is_moving():
			moving = true
			break
	if moving and q.world.time < q.bound_t:
		return BT.OK
	var near: Dictionary = q._nearest_threat(c, 150.0)
	if not near.is_empty():
		q.cover_fire_pos = near.pos
		q.cover_fire_until = q.world.time + 6.0
	SquadAssault.next_bound(q, 20.0)
	return BT.OK


# --- react to contact -------------------------------------------------------------------

static func contact_on_the_move(q: Squad) -> bool:
	if q.order != SquadOrder.MOVE or q.drill != "" or q.plan != null or q.shown_order != "" or q.move_mode_ord >= 2:
		return false
	var c := q.centroid()
	if Defs.flat(q.order_pos - c).length() < 15.0:
		return false
	var alive := q.alive_members()
	if alive.is_empty():
		return false
	for m in q.members:
		if m.riding != null:
			return false  # mounted: the driver's problem
	if avg_supp(alive) > 28.0:
		return true  # fired on
	if q.roe() != Soldier.Roe.FREE:
		return false  # under orders not to start a fight: they carry on past it
	for id: Variant in q.known:
		if q.known_at_order.has(id):
			continue
		var k: Dictionary = q.known[id]
		var e: Variant = k.e
		if q.world.time - float(k.t) > 2.0 or e.gone or (e is Soldier and e.life != Soldier.Life.ALIVE):
			continue
		if Defs.flat(k.pos - c).length() < 220.0:
			return true  # a new enemy in sight
	return false


static func react_to_contact(q: Squad) -> int:
	var c := q.centroid()
	var ed := enemy_dir(q)
	q.halt_then = q.then_defend
	if Tactics.near_ambush(q, q._nearest_threat(c, 40.0)):
		return BT.OK
	q.technique = ""
	q.halt_dest = q.order_pos
	q.halt_face = q.facing
	q.halt_mode = q.move_mode_ord
	q.travel = false
	q.order = SquadOrder.HOLD
	q.shown_order = "contact"
	q.drill = SquadDrill.CONTACT
	q.drill_t = q.world.time
	for m in q.members:
		if m.can_take_orders() and not m.detached and m.task == "":
			m.cmd_halt(ed)
	var near: Dictionary = q._nearest_threat(c, 250.0)
	var tp: Vector3 = near.pos if not near.is_empty() else c + ed * 100.0
	if not near.is_empty():
		q.cover_fire_pos = near.pos
		q.cover_fire_until = q.world.time + 8.0
	var s := _speaker(q)
	if s:
		var rng := maxi(25, int(round(Defs.flat(tp - s.position).length() / 25.0) * 25.0))
		var dirn := Defs.compass(s.position, tp)
		s.say(_pick(q, ["Contact! %s, %d metres!" % [dirn.capitalize(), rng], "Contact %s! %d metres, return fire!" % [dirn, rng],
			"Enemy %s, %d metres! Get down!" % [dirn, rng],
			"Contact %s! %d out!" % [dirn, rng], "Shots from the %s, %d metres!" % [dirn, rng], "%s! %d metres! Return fire!" % [dirn.capitalize(), rng],
			"Taking fire, %s, %d metres!" % [dirn, rng], "Enemy, %s side, about %d!" % [dirn, rng]]), true)
	q.world.stat("react_to_contact")
	return BT.OK


## Once the enemy's fire has slackened - or they've gone - the squad carries on.
static func can_resume(q: Squad) -> bool:
	if q.drill != SquadDrill.CONTACT or q.world.time - q.drill_t < 8.0:
		return false
	var alive := q.alive_members()
	if alive.is_empty() or avg_supp(alive) > 18.0:
		return false
	var now := q.world.time
	if now - q.drill_t > 25.0:
		return true
	if q._tp_stale:
		q._copy_contacts()
	var seen := q._tp_t
	for i in seen.size():
		if now - seen[i] >= 6.0:
			continue
		var e := q._tp_e[i]
		if not e.gone and not (e is Soldier and (e as Soldier).life != Soldier.Life.ALIVE):
			return false
	return true


static func resume(q: Squad) -> int:
	var dest := q.halt_dest
	q.drill = ""
	if not q._nearest_threat(q.centroid(), 160.0).is_empty():
		# still about: on by bounds, one team covering the other
		q.order_assault(dest, q.halt_face, false)
	else:
		q.order_move(dest, q.halt_face, q.halt_mode)
		q.then_defend = q.halt_then
	q.world.stat("contact_resume")
	return BT.OK


# --- fire discipline ---------------------------------------------------------------------

## How close they let them come before they open up.
const AMBUSH_R := 38.0


## A squad lying in wait holds its fire until the enemy is close (or several
## of them are in the open and coming on), then the leader springs it and
## everyone fires at once. Fired on first, or hit, it fires back at once.
static func ambush_tick(q: Squad) -> void:
	if not q.ambush:
		return
	var alive := q.alive_members()
	if alive.is_empty():
		q.ambush = false
		return
	var spring := avg_supp(alive) > 8.0 or q.world.time - q.last_cas_t < 3.0
	var close := 999.0
	var seen := 0
	for m in alive:
		if m.target != null and m._target_valid(m.target) and not (m.target is Structure):
			seen += 1
			close = minf(close, Defs.flat(m.target.position - m.position).length())
		if m.forced_target != null:
			spring = true
	if close < AMBUSH_R or (seen >= 3 and close < AMBUSH_R * 1.4):
		spring = true
	if not spring:
		return
	q.ambush = false
	if seen > 0:
		q.ambush_t = q.world.time + 4.0
		_say(q, ["FIRE!", "Now! Open fire!", "Hit them!", "Light them up!", "Open up!", "Fire, fire, fire!", "Take them!", "Get them!", "Now, now!"] if q.team == 0 else ["NOW! Fire!", "Kill them!", "Fire, fire!", "Shoot!", "Now! Now!", "Kill them all!", "Fire! Fire!"])
		q.world.stat("ambush")


# --- the everyday business ---------------------------------------------------------------

## Men short of ammunition get some from a mate beside them: a magazine, or a
## belt's worth for the gun.
static func share_ammo(q: Squad) -> void:
	if q.world.time < q.ammo_t:
		return
	q.ammo_t = q.world.time + 5.0
	var alive := q.alive_members()
	_feed_gun(q, alive)
	for m in alive:
		if m.wdef.is_empty() or int(m.wdef.ammo) >= 9000 or m.task != "" or m.suppression > 70.0:
			continue
		var full := int(m.wdef.ammo)
		if m.total_ammo() > full * 0.3:
			continue
		for d in alive:
			if d == m or d.wdef.is_empty() or int(d.wdef.ammo) >= 9000 or d.task != "":
				continue
			var dfull := int(d.wdef.ammo)
			if d.total_ammo() < dfull * 0.6 or d.reserve < int(dfull * 0.2) or Defs.flat(d.position - m.position).length() > 9.0:
				continue
			d.reserve -= int(dfull * 0.15)
			m.reserve += int(full * 0.15)
			m.out_said = false
			m.low_ammo_said = false
			m.say(_pick(q, ["Ammo! Throw me a mag!", "I'm low! Mags!", "Anyone got a mag?", "I'm out! Mag!", "Need a mag here!", "Ammo! Anybody!", "Last rounds, give me a mag!", "Pass me a mag!"]), false)
			d.say(_pick(q, ["Here, catch!", "Mag! Make it count!", "Take these.", "Here!", "Catch!", "Last one, don't waste it!", "Take it!", "Mag, coming over!"]), false)
			q.world.stat("ammo_shared")
			if m.mag <= 0:
				m._start_reload()
			break


## The assistant gunner keeps the section's gun fed: as the gunner's belts
## run down, the ones he carries go over to him (while he's beside the gun).
static func _feed_gun(q: Squad, alive: Array[Soldier]) -> void:
	for ag in alive:
		if ag.belts <= 0 or ag.task != "":
			continue
		for g in alive:
			if g == ag or not g.wdef.has("deploy") or g.reserve >= FEED_BELOW or g.position.distance_squared_to(ag.position) > 36.0:
				continue
			var n := mini(BELT_ROUNDS, ag.belts)
			ag.belts -= n
			g.reserve += n
			g.out_said = false
			g.low_ammo_said = false
			ag.remark(Personality.BELT, Barks.BELT, true)
			q.world.stat("belts_fed")
			if g.mag <= 0:
				g._start_reload()
			return


const FEED_BELOW := 300  # a gunner with fewer rounds than this left gets the next belts
const BELT_ROUNDS := 200  # what goes over at a time (two belts)

# Sets the hot paths test against, built once rather than on every test.
const _AT_TYPES := ["at_soldier", "rpg"]
const _DRILLS_FALLING_BACK := ["rout", "withdraw", "displace", "nuke"]
const _ORDERS_DIG_IN := ["defend", "hold", "move"]
const _DRILLS_ROUT := ["rout", "withdraw"]
