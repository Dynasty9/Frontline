class_name TrenchAssault
extends RefCounted
## Trench Assault: the drop-in mode. One side attacks and the other defends a
## line of five dug-in positions (TrenchMap), one at a time. Everything is in
## place when the player arrives - the trenches, the guns and their crews, the
## squads standing to in them - and the battle fights itself: the player drops
## into it on foot, in his side's nearest trench, as often as he likes.
##
## Only the position being fought over can be taken. The attackers take it by
## having more men on it than the defenders for long enough; then it's theirs
## for good, the defenders fall back to the next and the front moves on. The
## attackers have a stock of men to do it with (tickets: one for each man
## lost, some back for each position taken). Out of them, the attack has
## failed; with the last position, it has won.
##
## Both sides are kept up to strength by men coming up the trenches behind.
## Supply comes in all the time, and more for kills and for ground: it pays for
## special units (SHOP) and for the fire support on call. The enemy has a
## purse of its own and spends it the same way.
##
## A squad the player gives an order to is his until the front next moves;
## the rest go on with the fight by themselves. Run by MissionDirector like
## any mission, so friends can play it together on one side.

const ATTACK := 0  # the side that attacks (the Coalition)
const DEFEND := 1  # and the one that's dug in (the Rebels)

## Men the attackers can lose, and as many more for each position taken, by the
## side being played: the players' own side does better than it would alone, so
## an enemy attack has fewer to spend.
const TICKETS := [150, 75]
const TICKETS_POINT := [45, 22]
const TAKE_S := 16.0  # s to take a position with nobody left on it
const TAKE_CONTESTED := 0.55  # how fast it goes while some of them still are
const BLEED_S := 14.0  # an attack that sits still loses a man's worth this often

const INCOME := 2.6  # supply a second
const START_SUPPLY := 150.0
const KILL_PAY := 4.0
const POINT_PAY := 120.0
const HOLD_PAY := 60.0  # to the defenders, for every minute and a half a position holds
const HOLD_PAY_S := 90.0

const DEPLOY_WAIT := 8.0  # s after being hit before the player can drop in again
const WAVE := [20.0, 38.0]  # s between reinforcements, by side
const FIELD := [48, 22]  # men in the fight a side is kept up to, by side (more with more players)
const EDGE := 1.15  # the defenders' men take this much longer to come up when it's the attackers who are being played
const COOP := 5  # and how many more for each player past the first

## What supply buys, by side: a squad or a vehicle, brought up behind the
## front, or `fires` laid on the position being fought over. `cd`: seconds
## before the same can be bought again; `code`: what the HUD's tile says.
const SHOP := [
	[
		{"id": "mg", "name": "MG Team", "code": "MG", "cost": 70, "cd": 20.0, "squad": "mg_team"},
		{"id": "at", "name": "AT Team", "code": "AT", "cost": 80, "cd": 20.0, "squad": "at_team"},
		{"id": "sniper", "name": "Sniper Team", "code": "SNP", "cost": 90, "cd": 40.0, "squad": "sniper_team"},
		{"id": "mortar", "name": "Mortar Team", "code": "MTR", "cost": 110, "cd": 40.0, "squad": "mortar_team"},
		{"id": "smoke", "name": "Smoke Screen", "code": "SMK", "cost": 40, "cd": 30.0, "fires": "smoke"},
		{"id": "car", "name": "Humvee", "code": "HMV", "cost": 130, "cd": 45.0, "vehicle": "humvee"},
		{"id": "carrier", "name": "IFV and Section", "code": "IFV", "cost": 260, "cd": 80.0, "vehicle": "ifv"},
		{"id": "tank", "name": "Battle Tank", "code": "MBT", "cost": 420, "cd": 120.0, "vehicle": "tank"},
	],
	[
		{"id": "mg", "name": "PKM Team", "code": "PKM", "cost": 65, "cd": 20.0, "squad": "pkm_team"},
		{"id": "at", "name": "RPG Team", "code": "RPG", "cost": 70, "cd": 20.0, "squad": "rpg_team"},
		{"id": "sniper", "name": "Sniper Pair", "code": "SNP", "cost": 85, "cd": 40.0, "squad": "r_sniper_team"},
		{"id": "mortar", "name": "Mortar Team", "code": "MTR", "cost": 100, "cd": 40.0, "squad": "r_mortar_team"},
		{"id": "drones", "name": "FPV Drone Team", "code": "FPV", "cost": 130, "cd": 45.0, "squad": "fpv_team"},
		{"id": "car", "name": "Technical", "code": "TEC", "cost": 120, "cd": 45.0, "vehicle": "technical"},
		{"id": "carrier", "name": "BTR and Cell", "code": "BTR", "cost": 240, "cd": 80.0, "vehicle": "btr"},
		{"id": "tank", "name": "Old Tank", "code": "TNK", "cost": 380, "cd": 120.0, "vehicle": "old_tank"},
	],
]
## Fire support on call, by side (paid from the same supply).
const SUPPORT := [["artillery", "gryphon", "greyhawk"], ["mortars", "barrage", "neophron"]]
## The enemy's own fires: [what, its price to him], cheapest first.
const AI_FIRES := [[["artillery", 260.0]], [["mortars", 120.0], ["barrage", 190.0]]]
const LINE := ["rifle_squad", "fighter_cell"]  # the men who make up each side
const GUNNER := ["mg_gunner", "pkm"]
## Who stays back from the assault and by how much (m), giving it fire.
const STANDOFF := {"mg_team": 34.0, "pkm_team": 34.0, "at_team": 28.0, "rpg_team": 28.0, "sniper_team": 58.0, "r_sniper_team": 58.0,
	"mortar_team": 84.0, "r_mortar_team": 84.0, "fpv_team": 70.0, "igla_team": 60.0, "aa_team": 60.0}
## Armour that turns up by itself when a position comes under attack:
## [the position's number, side, what].
const ARMOUR := [[1, 0, "humvee"], [2, 0, "ifv"], [3, 1, "btr"], [3, 0, "tank"], [4, 1, "old_tank"], [4, 0, "ifv"]]
const STORM_EVERY := 70.0  # s between one rush and the next
const STORM_SMOKE := 13.0  # s from the call for smoke to it being thick enough to go
const LABELS := ["A", "B", "C", "D", "E"]
const DRIVE_LANES := 4  # the units are driven in this many turns, each its own (_drive_units)

var rng := RandomNumberGenerator.new()
var active := 0  # the position being fought over
var prog := 0.0  # how far it's taken (0..1)
var state := "hold"  # "hold", "take", "even" or "lose" (going back to the defenders)
var tickets := 0
var attackers := 0  # men on the position, as last counted
var defenders := 0
var players := 1
var fobs: Array[Structure] = []  # each side's base, by team: where its supply is
var _purse := [0.0, 0.0]  # the supply of a side nobody plays
var _units: Array = []  # {"sq" or "v", "team", "at": the position it belongs to, "slot", "t", "issued"}
var _hands := {}  # sid (or -eid of a vehicle) -> true: ordered by a player since the front last moved
var _guns: Array = []  # {"st", "at", "man"}
var _ready_at := [{}, {}]  # by side: shop id -> world time it can be bought again
var _wave_t := [6.0, 10.0]
var _living := [{}, {}]  # by side: eid -> true, every man seen alive
var _front_t := 0.0  # when the front last moved
var _hold_t := 0.0
var _bleed := 0.0
var _count_t := 0.0
var _sec_t := 0.0
var _drive_t := 0.0
var _drive_lane := 0  # which quarter of the units is looked at next (_drive_units)
var _fires_t := 45.0
var _slot := [0, 0]
var _storm_t := 1e9  # when the attackers next go over the top together
var _broken_t := -1.0  # when the attackers ran out of men
var _said_low := false
var _scarred := false  # the ground's old shelling drawn, where the host draws one


static func is_key(key: String) -> bool:
	return key in ["trench_assault", "trench_defend"]


# --- setting it up ----------------------------------------------------------------------

func setup(d: MissionDirector) -> void:
	var w := d.world
	rng.seed = w.rng.randi()
	tickets = TICKETS[d.side]
	players = maxi(1, d.owners.filter(func(o: int) -> bool: return o > 0).size())
	w.pilot.wait_s = DEPLOY_WAIT
	fobs = [null, null]
	for st: Structure in w.structures:
		if st.skind == StructureKind.FOB and st.team in [0, 1]:
			fobs[st.team] = st
			st.supply = START_SUPPLY if st.team == d.side else 0.0
			st.net_dirty = true
	_purse[d.foe] = START_SUPPLY
	for kind: String in SUPPORT[d.side]:
		d.support.append(kind)
		w.rules.support_ready[d.side][kind] = 0.0
	# the guns, each with its own gunner
	for st: Structure in w.structures:
		if st.team == DEFEND and st.skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.AT_POST, StructureKind.MORTAR_PIT]:
			_guns.append({"st": st, "at": _nearest_point(st.position), "man": null})
	for g: Dictionary in _guns:
		_crew(d, g)
	# the garrisons: every position held from the start, the first in strength
	for i: int in TrenchMap.POINTS.size():
		_garrison(d, i, 3 if i == 0 else 2)
	# and the assault, waiting in its trench
	var posts: Array = TrenchMap.JUMP_OFF.posts
	for k: int in 5:
		var p: Vector3 = posts[k % posts.size()] if k < posts.size() else (TrenchMap.JUMP_OFF.rear as Array)[0]
		_squad(d, ATTACK, LINE[ATTACK] if k != 3 else "mg_team", p, 0)
	for i: int in TrenchMap.POINTS.size():
		var pt: Dictionary = TrenchMap.POINTS[i]
		d.add("point_%d" % i, ("Take %s" if d.side == ATTACK else "Hold %s") % _the(i), "do", {"pos": pt.at, "r": pt.r, "label": LABELS[i]})
	d.start("point_0")
	_prepare(d, 9.0)
	d.focus = _behind(d.side)
	d.focus_yaw = Defs.yaw_of(_ahead(d.side))
	if d.side == ATTACK:
		_say(d, "Assault group, Overlord. Five positions, one at a time. The windbreak is first. Go on my mark, and keep below ground where you can.", TrenchMap.POINTS[0].at)
		d.after(7.0, func() -> void: _say(d, "Drop in wherever you're needed. Supply is moving: spend it on guns, armour and artillery."))
	else:
		_say(d, "All posts, Watchman. They're coming out of their trench. Five positions, and they can only take one at a time. Make every one cost them.", TrenchMap.POINTS[0].at)
		d.after(7.0, func() -> void: _say(d, "Drop in wherever the line is thin. Supply is coming up: spend it on guns, drones and mortars."))


## "the windbreak", for a sentence.
func _the(i: int) -> String:
	return "the " + String((TrenchMap.POINTS[i] as Dictionary).name).to_lower()


func _say(d: MissionDirector, text: String, ping: Variant = null) -> void:
	d.radio("%s: %s" % ["Overlord" if d.side == ATTACK else "Watchman", text], ping)


## The way a side faces.
static func _ahead(team: int) -> Vector3:
	return TrenchMap.NORTH if team == ATTACK else TrenchMap.SOUTH


static func _nearest_point(p: Vector3) -> int:
	var best := 0
	for i: int in TrenchMap.POINTS.size():
		if absf((TrenchMap.POINTS[i] as Dictionary).at.z - p.z) < absf((TrenchMap.POINTS[best] as Dictionary).at.z - p.z):
			best = i
	return best


## The trench a side fights the active position from: the last one the
## attackers took (or their own), the position's own rear for the defenders.
func _posts(team: int) -> Array:
	if team == DEFEND:
		return (TrenchMap.POINTS[active] as Dictionary).rear
	return (TrenchMap.JUMP_OFF if active == 0 else TrenchMap.POINTS[active - 1]).posts


func _behind(team: int) -> Vector3:
	return (_posts(team) as Array)[0]


## Where a side's reinforcements come from: well behind the trench it's
## fighting from, out of the enemy's sight.
func _muster(team: int) -> Vector3:
	if team == ATTACK:
		return Vector3(rng.randf_range(-26.0, 26.0), 0, minf(_behind(ATTACK).z + 44.0, 214.0))
	var next := mini(active + 1, TrenchMap.POINTS.size() - 1)
	var at: Vector3 = (TrenchMap.POINTS[next] as Dictionary).at
	return Vector3(rng.randf_range(-24.0, 24.0), 0, at.z - 12.0 if next > active else at.z - 34.0)


func _owner(d: MissionDirector, team: int) -> int:
	return d.next_owner() if team == d.side else d.ai_owner(team)


func _squad(d: MissionDirector, team: int, kind: String, pos: Vector3, at: int, owner := 0) -> Squad:
	var sq := d.world.rules.spawn_squad(kind, team, owner if owner != 0 else _owner(d, team), d.world.nav.nearest_walkable(pos))
	_units.append({"sq": sq, "team": team, "at": at, "slot": _slot[team], "t": -99.0, "issued": false})
	_slot[team] += 1
	sq.press = team == ATTACK
	for s: Soldier in sq.members:
		(_living[team] as Dictionary)[s.eid] = true
	return sq


func _garrison(d: MissionDirector, i: int, n: int) -> void:
	var pt: Dictionary = TrenchMap.POINTS[i]
	var kinds := [LINE[DEFEND], "rpg_team", LINE[DEFEND], "pkm_team"]
	for k: int in n:
		var p: Vector3 = (pt.posts as Array)[k]
		var sq := _squad(d, DEFEND, String(kinds[k]), p, i)
		sq.order_defend(p, TrenchMap.SOUTH, true)
		var u: Dictionary = _units[_units.size() - 1]
		u.slot = k
		u.issued = true
		u.t = d.world.time


## A gun's own gunner, put on it unless he's there already.
func _crew(d: MissionDirector, g: Dictionary) -> void:
	if not is_instance_valid(g.st):
		return  # (shelled flat)
	var st: Structure = g.st
	if st.gone or st.wrecked or st.team != DEFEND:
		return
	var man: Variant = g.man
	if is_instance_valid(man) and man is Soldier and not (man as Soldier).gone and (man as Soldier).life == Soldier.Life.ALIVE:
		return
	var kind: String = {StructureKind.MORTAR_PIT: "r_mortar", StructureKind.AT_POST: "rpg"}.get(st.skind, GUNNER[DEFEND])
	var s: Soldier = d.world.spawn("soldier", {"utype": kind, "team": DEFEND, "owner": d.ai_owner(DEFEND), "pos": st.mount_pos() * Vector3(1, 0, 1), "yaw": st.yaw})
	s.start_man(st)
	g.man = s
	(_living[DEFEND] as Dictionary)[s.eid] = true


# --- running it -------------------------------------------------------------------------

func tick(d: MissionDirector, dt: float) -> void:
	var w := d.world
	if not _scarred:
		_scarred = true
		TrenchMap.scar(w)  # (a client's own: Missions.shell)
	_count_t -= dt
	if _count_t <= 0.0:
		_count_t = 0.5
		_contest(d, 0.5)
		if d.over != 0:
			return
	_sec_t -= dt
	if _sec_t <= 0.0:
		_sec_t = 1.0
		_losses(d)
		_income(d)
		if d.over != 0:
			return
		_reinforce(d)
		if w.time >= _storm_t:
			_storm(d)
		if OS.has_environment("FL_DEBUG_TRENCH") and int(w.time) % 20 == 0:
			print("TRENCH t=%d point=%s %s %.0f%% on it %d/%d fighting %d/%d men %d/%d tickets=%d purse=%d/%d" % [int(w.time), LABELS[active], state, prog * 100.0,
				attackers, defenders, _fighting(ATTACK), _fighting(DEFEND), _men(ATTACK), _men(DEFEND), tickets, w.rules.supply_total(d.side), int(_purse[d.foe])])
	# Every unit is looked at every two seconds as before, but a quarter of
	# them each half second: when a position falls every squad is sent on at
	# once, and twenty orders in one tick (each laying out the men's spots and
	# routes) made a stall of 10 to 15 ms.
	_drive_t -= dt
	if _drive_t <= 0.0:
		_drive_t = 2.0 / DRIVE_LANES
		_drive_units(d, _drive_lane)
		if _drive_lane == 0:
			_spend(d, d.foe)
		_drive_lane = (_drive_lane + 1) % DRIVE_LANES
	_fires_t -= dt
	if _fires_t <= 0.0:
		_fires_t = rng.randf_range(35.0, 70.0)
		_ai_fires(d, d.foe)
	if w.time - _hold_t > HOLD_PAY_S:
		_hold_t = w.time
		_pay(d, DEFEND, HOLD_PAY)


## A side with nobody to play it (a test, or everyone has left) spends its
## supply as the enemy does.
func drive(d: MissionDirector) -> void:
	_spend(d, d.side)
	if rng.randf() < 0.07:
		_ai_fires(d, d.side)


## Men of both sides on their feet at the active position, and who's winning it.
func _contest(d: MissionDirector, dt: float) -> void:
	var pt: Dictionary = TrenchMap.POINTS[active]
	var n := [0, 0]
	for s in d.world.soldiers:
		if s.team in [0, 1] and s.life == Soldier.Life.ALIVE and s.riding == null and Defs.flat(s.position - (pt.at as Vector3)).length() <= float(pt.r):
			n[s.team] += 1
	attackers = n[ATTACK]
	defenders = n[DEFEND]
	var was := state
	var before := prog
	if attackers > defenders:
		state = "take"
		var speed := (TAKE_CONTESTED if defenders > 0 else 1.0) * (1.0 if attackers >= 3 else 0.6)
		prog += dt / TAKE_S * speed
	elif attackers == defenders and attackers > 0:
		state = "even"
	elif prog > 0.0:
		state = "lose"
		prog = maxf(0.0, prog - dt / TAKE_S * (1.0 if attackers == 0 else 0.5))
	else:
		state = "hold"
	if state != was or not is_equal_approx(before, prog):
		d.dirty = true
	if was == "hold" and state == "take":
		if d.side == ATTACK:
			_say(d, "You're in %s. Clear it out." % _the(active), pt.at)
		else:
			_say(d, "They're into %s! Throw them out!" % _the(active), pt.at)
	var o := d.obj("point_%d" % active)
	if not o.is_empty():
		o["ptext"] = "%d%%" % int(prog * 100.0) if prog > 0.0 else ("contested" if attackers > 0 else "")
	if prog >= 1.0:
		_taken(d)


func _taken(d: MissionDirector) -> void:
	var w := d.world
	var lost := active
	w.stat("trench_point")
	_pay(d, ATTACK, POINT_PAY)
	var o := d.obj("point_%d" % lost)
	o.state = MissionDirector.DONE if d.side == ATTACK else MissionDirector.FAILED
	o["ptext"] = ""
	if lost + 1 >= TrenchMap.POINTS.size():
		var min_s := "%d:%02d" % [int(w.time - d.start_t) / 60, int(w.time - d.start_t) % 60]
		if d.side == ATTACK:
			d.win("The command post is taken and the line is broken, in %s." % min_s)
		else:
			d.fail("The command post has fallen. You held the line for %s." % min_s)
		return
	tickets += int(TICKETS_POINT[d.side])
	active += 1
	prog = 0.0
	state = "hold"
	_front_t = w.time
	_hold_t = w.time
	_hands.clear()
	d.dirty = true
	# what stands there is the attackers' now, but not its crews
	var pt: Dictionary = TrenchMap.POINTS[lost]
	for st: Structure in w.structures_near(pt.at, 52.0):
		if st.team == DEFEND and st.skind != StructureKind.TRENCH and st.skind != StructureKind.WIRE and st.skind != StructureKind.MINES and _nearest_point(st.position) == lost:
			st.team = ATTACK
			w.push_props(st, {"team": ATTACK})
	for u: Dictionary in _units:
		u.issued = false
		if u.team == DEFEND:
			u.at = maxi(int(u.at), active)
		else:
			u.at = active
	d.start("point_%d" % active)
	var next: Vector3 = (TrenchMap.POINTS[active] as Dictionary).at
	if d.side == ATTACK:
		_say(d, "%s is ours. They're falling back to %s. Don't let them settle." % [_cap(_the(lost)), _the(active)], next)
	else:
		_say(d, "We've lost %s. Fall back to %s and hold it." % [_the(lost), _the(active)], next)
	_prepare(d, 26.0)
	# the next position gets the reserve, and what armour either side was keeping
	_wave_t[DEFEND] = minf(_wave_t[DEFEND], 5.0)
	_wave_t[ATTACK] = minf(_wave_t[ATTACK], 8.0)
	for a: Array in ARMOUR:
		if int(a[0]) == active:
			var team := int(a[1])
			var kind := String(a[2])
			d.after(rng.randf_range(10.0, 25.0), func() -> void: _vehicle(d, team, kind))


## The guns before the assault: shells on the position about to be attacked,
## and as they lift the men go over (_storm).
func _prepare(d: MissionDirector, secs: float) -> void:
	var at: Vector3 = (TrenchMap.POINTS[active] as Dictionary).at
	var i := active
	var fire := func(kind: String, p: Vector3) -> void:
		if active == i:
			d.world.rules._launch(kind, ATTACK, p, TrenchMap.EAST, d.ai_owner(ATTACK))
	for x: float in [-24.0, 22.0]:
		d.after(secs + rng.randf_range(0.0, 3.0), fire.bind("artillery", at + Vector3(x, 0, 0)))
	_storm_t = d.world.time + secs + 16.0


## Over the top: smoke across the ground in front of the position, and once
## it's up every squad near enough goes for it together at a run, by the
## trenches where there's one going their way. Fire and movement alone would
## leave them pinned in front of a dug-in enemy; it's the rush that takes a
## trench, and it's paid for in men.
func _storm(d: MissionDirector) -> void:
	var w := d.world
	_storm_t = w.time + STORM_EVERY
	var pt: Dictionary = TrenchMap.POINTS[active]
	var i := active
	var near := 0
	for u: Dictionary in _units:
		if u.team == ATTACK and _can_storm(u):
			near += (u.sq as Squad).alive_members().size()
	if near < 10:
		_storm_t = w.time + 8.0  # (too few yet: once more have come up)
		return
	for x: float in [-34.0, -8.0, 18.0]:
		w.rules._launch("smoke", ATTACK, (pt.at as Vector3) + Vector3(x, 0, 24.0), TrenchMap.EAST, d.ai_owner(ATTACK))
	d.after(STORM_SMOKE, func() -> void:
		if active != i:
			return
		if d.side == ATTACK:
			_say(d, "Smoke's up. Over the top, go, go, go!", pt.at)
		else:
			_say(d, "Smoke in front of us! Here they come!", pt.at)
		w.stat("trench_storm")
		for u: Dictionary in _units:
			if u.team == ATTACK and _can_storm(u):
				u.issued = true
				u.t = w.time
				var posts: Array = pt.posts
				(u.sq as Squad).order_move(posts[int(u.slot) % posts.size()], TrenchMap.NORTH, 2, false))


## Whether this is a squad for the rush: one of the line, nobody's in
## particular, not running, and near enough to get there in one go.
func _can_storm(u: Dictionary) -> bool:
	if not u.has("sq") or not is_instance_valid(u.sq):
		return false
	var sq: Squad = u.sq
	if STANDOFF.has(sq.kind) or _hands.has(sq.sid) or sq.drill == SquadDrill.ROUT or sq.alive_members().is_empty():
		return false
	var at: Vector3 = (TrenchMap.POINTS[active] as Dictionary).at
	return Defs.flat(sq.centroid() - at).length() < 105.0 and (sq.alive_members()[0] as Soldier).riding == null


static func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


## The dead of both sides: a ticket for each of the attackers', pay to the
## other side for each.
func _losses(d: MissionDirector) -> void:
	var w := d.world
	for s in w.soldiers:
		if s.team in [0, 1] and s.life in [Soldier.Life.ALIVE, Soldier.Life.HIDDEN]:
			(_living[s.team] as Dictionary)[s.eid] = true
	for team: int in 2:
		var alive: Dictionary = _living[team]
		for eid: int in alive.keys():
			var e: Variant = w.entities.get(eid)
			if is_instance_valid(e) and not e.gone and not (e.life in [Soldier.Life.DEAD, Soldier.Life.SURRENDER, Soldier.Life.CAPTIVE]):
				continue
			alive.erase(eid)
			_pay(d, 1 - team, KILL_PAY)
			if team == ATTACK:
				_ticket(1)
	_bleed += 1.0
	if _bleed >= BLEED_S:
		_bleed = 0.0
		if state != "take" and w.time - _front_t > 60.0:
			_ticket(1)
	if tickets <= 25 and not _said_low:
		_said_low = true
		if d.side == ATTACK:
			_say(d, "We're running out of men. Take this one or it's over.")
		else:
			_say(d, "They're nearly spent. Hold on a little longer.")
	if tickets <= 0:
		if _broken_t < 0.0:
			_broken_t = w.time
			if d.side == ATTACK:
				_say(d, "No more reinforcements. Whoever is left, this is the last push.")
			else:
				_say(d, "Nobody is coming up behind them. Finish it.")
		var left := (_living[ATTACK] as Dictionary).size()
		if state != "take" and (left <= 4 or w.time - _broken_t > 75.0):
			var took := "%d of %d positions" % [active, TrenchMap.POINTS.size()]
			if d.side == ATTACK:
				d.fail("The attack is spent. You took %s." % took)
			else:
				d.win("The attack is broken. They took %s." % took)


func _ticket(n: int) -> void:
	tickets = maxi(0, tickets - n)


func _pay(d: MissionDirector, team: int, amount: float) -> void:
	if team == d.side:
		var f := fobs[team]
		if is_instance_valid(f) and not f.gone:
			f.supply += amount
			f.net_dirty = true
	else:
		_purse[team] += amount


func _income(d: MissionDirector) -> void:
	_pay(d, d.side, INCOME)
	_pay(d, d.foe, INCOME)


func _men(team: int) -> int:
	return (_living[team] as Dictionary).size()


## Men of a side in the fight for the active position (not those still waiting
## in the ones behind it, nor the guns' crews).
func _fighting(team: int) -> int:
	var n := 0
	for u: Dictionary in _units:
		if u.team == team and int(u.at) == active and u.get("sq") != null and is_instance_valid(u.sq):
			n += (u.sq as Squad).alive_members().size()
	return n


func _reinforce(d: MissionDirector) -> void:
	for team: int in 2:
		_wave_t[team] -= 1.0
		if _wave_t[team] > 0.0:
			continue
		var want: int = FIELD[team] + COOP * (players - 1) * (1 if team == d.side else 2)
		if _fighting(team) + 4 > want or (team == ATTACK and tickets <= 0):
			_wave_t[team] = 4.0
			continue
		_wave_t[team] = WAVE[team] * (EDGE if team == DEFEND and d.side == ATTACK else 1.0)
		for k: int in 2:
			var kind := String(LINE[team])
			if k == 1 and rng.randf() < 0.45:
				kind = ["engineer_team", "pkm_team"][team]
			_squad(d, team, kind, _muster(team), active)
	# the guns of the position in the fight are manned again as men come up
	if int(d.world.time) % 20 == 0:
		for g: Dictionary in _guns:
			if int(g.at) == active and defenders > attackers:
				_crew(d, g)


## Orders for everyone nobody is commanding: the attackers on to the active
## position, the defenders to their places in it. Only the units of `lane`
## (one quarter, by their slot), so their orders don't all fall in one tick.
func _drive_units(d: MissionDirector, lane: int) -> void:
	var w := d.world
	for i: int in range(_units.size() - 1, -1, -1):
		var u: Dictionary = _units[i]
		if int(u.slot) % DRIVE_LANES != lane:
			continue  # (its turn is another of the four)
		if u.has("v"):
			var v: Vehicle = u.v if is_instance_valid(u.v) else null
			if v == null or v.gone or v.hp <= 0.0:
				_units.remove_at(i)
			elif not _hands.has(-v.eid) and not v.piloted:
				_drive_vehicle(w, u, v)
			continue
		var sq: Squad = u.sq if is_instance_valid(u.sq) else null
		if sq == null or sq.alive_members().is_empty():
			_units.remove_at(i)
			continue
		if _hands.has(sq.sid) or sq.drill == SquadDrill.ROUT or (sq.alive_members()[0] as Soldier).riding != null:
			continue
		if u.team == ATTACK:
			_drive_attack(w, u, sq)
		else:
			_drive_defence(w, u, sq)


func _drive_attack(w: World, u: Dictionary, sq: Squad) -> void:
	var busy := sq.drill != "" or w.time - sq.contact_t < 10.0
	if u.issued and (busy or w.time - float(u.t) < 32.0):
		return
	var pt: Dictionary = TrenchMap.POINTS[active]
	var posts: Array = pt.posts
	var back := float(STANDOFF.get(sq.kind, 0.0))
	var target: Vector3 = posts[int(u.slot) % posts.size()]
	if back > 0.0:
		target += TrenchMap.SOUTH * back
	var dist := Defs.flat(target - sq.centroid()).length()
	if back > 0.0 and u.issued and dist < 14.0:
		return
	u.issued = true
	u.t = w.time
	if back > 0.0:
		sq.order_defend(target, TrenchMap.NORTH)
	elif dist > 105.0:
		# up the communication trench to the start line first
		sq.order_move(_behind(ATTACK) + Vector3(((int(u.slot) % 5) - 2) * 9.0, 0, 0), TrenchMap.NORTH)
	else:
		sq.order_assault(target, TrenchMap.NORTH, false)


func _drive_defence(w: World, u: Dictionary, sq: Squad) -> void:
	var pt: Dictionary = TrenchMap.POINTS[int(u.at)]
	var posts: Array = pt.posts
	var target: Vector3 = posts[int(u.slot) % posts.size()]
	var back := float(STANDOFF.get(sq.kind, 0.0))
	if back > 40.0:
		target = (pt.rear as Array)[int(u.slot) % (pt.rear as Array).size()]
	var dist := Defs.flat(target - sq.centroid()).length()
	if u.issued:
		# (one that has been driven off its ground goes back for it)
		if w.time - float(u.t) < 25.0 or dist < 16.0 or sq.drill != "" or w.time - sq.contact_t < 8.0:
			return
	u.issued = true
	u.t = w.time
	if int(u.at) == active and prog > 0.25 and back == 0.0:
		sq.order_assault(target, TrenchMap.SOUTH, false)
	else:
		sq.order_defend(target, TrenchMap.SOUTH)


## Armour keeps to its track and stands off the position, firing it in.
func _drive_vehicle(w: World, u: Dictionary, v: Vehicle) -> void:
	if u.issued and w.time - float(u.t) < 30.0:
		return
	var at: Vector3 = (TrenchMap.POINTS[active] as Dictionary).at
	var side := -1.0 if int(u.slot) % 2 == 0 else 1.0
	var off := Vector3(side * 74.0, 0, 34.0 if u.team == ATTACK else -16.0)
	var target := at + off
	if v.passengers.size() > 0 and Defs.flat(v.position - target).length() < 30.0:
		v.dismount()
	if u.issued and Defs.flat(v.position - target).length() < 14.0:
		return
	u.issued = true
	u.t = w.time
	v.order_assault(w.nav.nearest_walkable(target, true))


# --- what supply buys -----------------------------------------------------------------------

func _item(team: int, id: String) -> Dictionary:
	for it: Dictionary in SHOP[team]:
		if String(it.id) == id:
			return it
	return {}


func _wait(d: MissionDirector, team: int, it: Dictionary) -> float:
	return maxf(0.0, float((_ready_at[team] as Dictionary).get(String(it.id), 0.0)) - d.world.time)


## Buys one for a side: `owner` who it's for (0: whoever's turn it is).
func buy(d: MissionDirector, team: int, id: String, owner := 0) -> bool:
	var it := _item(team, id)
	if it.is_empty() or _wait(d, team, it) > 0.0:
		return false
	var cost := int(it.cost)
	if team == d.side:
		if not d.world.rules.spend(team, _behind(team), cost):
			return false
	else:
		if _purse[team] < cost:
			return false
		_purse[team] -= cost
	(_ready_at[team] as Dictionary)[id] = d.world.time + float(it.cd)
	d.world.stat("trench_buy")
	if it.has("squad"):
		_squad(d, team, String(it.squad), _muster(team), active, owner)
	elif it.has("vehicle"):
		_vehicle(d, team, String(it.vehicle), owner)
	else:
		# between the attackers' trench and the one they're after
		var at: Vector3 = (TrenchMap.POINTS[active] as Dictionary).at
		for x: float in [-20.0, 16.0]:
			d.world.rules._launch(String(it.fires), team, at + Vector3(x, 0, 32.0), TrenchMap.EAST, owner if owner != 0 else d.ai_owner(team))
	d.dirty = true
	return true


func _vehicle(d: MissionDirector, team: int, kind: String, owner := 0) -> Vehicle:
	var side := -1.0 if _slot[team] % 2 == 0 else 1.0
	var p := Vector3(side * 85.0, 0, 236.0) if team == ATTACK else Vector3(side * 46.0, 0, -226.0)
	var by := owner if owner != 0 else _owner(d, team)
	var v := d.vehicle(kind, d.world.nav.nearest_walkable(p, true), Defs.yaw_of(_ahead(team)), team, by)
	_units.append({"v": v, "team": team, "at": active, "slot": _slot[team], "t": -99.0, "issued": false})
	_slot[team] += 1
	if String(v.vdef.get("carry", "")) != "":
		v.embark_new_squad()
		if not v.passengers.is_empty():
			var sq: Squad = (v.passengers[0] as Soldier).squad
			_units.append({"sq": sq, "team": team, "at": active, "slot": _slot[team], "t": -99.0, "issued": false})
			_slot[team] += 1
	return v


## A side nobody plays spends its supply: the dearest thing it can afford half
## the time, so it saves up for armour now and then.
func _spend(d: MissionDirector, team: int) -> void:
	var have: float = float(d.world.rules.supply_total(team)) if team == d.side else float(_purse[team])
	if have < 160.0 or rng.randf() > 0.3:
		return
	var can := (SHOP[team] as Array).filter(func(it: Dictionary) -> bool: return float(it.cost) <= have and _wait(d, team, it) <= 0.0)
	if can.is_empty():
		return
	var pick: Dictionary = can[can.size() - 1] if rng.randf() < 0.4 else can[rng.randi() % can.size()]
	buy(d, team, String(pick.id))


func _ai_fires(d: MissionDirector, team: int) -> void:
	var w := d.world
	var have: float = float(w.rules.supply_total(team)) if team == d.side else float(_purse[team])
	for f: Array in AI_FIRES[team]:
		if have < float(f[1]):
			continue
		# on the enemy where they're thickest, if not among its own men
		var at := _thickest(w, 1 - team)
		if at == Vector3.INF:
			return
		if team == d.side:
			w.rules.spend(team, _behind(team), int(f[1]))
		else:
			_purse[team] -= float(f[1])
			_say(d, "Incoming! Get below ground!", at)
		w.rules._launch(String(f[0]), team, at, _ahead(team), d.ai_owner(team))
		return


func _thickest(w: World, team: int) -> Vector3:
	var best := Vector3.INF
	var most := 3
	for u: Dictionary in _units:
		if u.team != team or u.get("sq") == null or not is_instance_valid(u.sq) or int(u.at) != active:
			continue
		var c: Vector3 = (u.sq as Squad).centroid()
		var n := 0
		var own := 0
		for s in w.soldiers:
			if s.life == Soldier.Life.ALIVE and Defs.flat(s.position - c).length() < 18.0:
				if s.team == team:
					n += 1
				else:
					own += 1
		if own == 0 and n > most:
			most = n
			best = Defs.flat(c)
	return best


# --- the player --------------------------------------------------------------------------

## A player's word: "deploy" (into the trench, on foot), or "buy" an item.
func command(d: MissionDirector, peer: int, cmd: Dictionary) -> void:
	if d.over != 0 or d.world.team_of_peer(peer) != d.side:
		return
	if cmd.has("buy"):
		var id := String(cmd.buy)
		var it := _item(d.side, id)
		if it.is_empty():
			return
		if buy(d, d.side, id, peer):
			d.world.send_msg_to(peer, "info", "%s: %s." % [String(it.name), "on the way" if it.has("fires") else "coming up behind you"])
		elif _wait(d, d.side, it) > 0.0:
			d.world.send_msg_to(peer, "alert", "%s: ready in %d s." % [String(it.name), ceili(_wait(d, d.side, it))])
		else:
			d.world.send_msg_to(peer, "alert", "Not enough supply for that (%d)." % int(it.cost))
	if cmd.get("deploy", false):
		deploy(d, peer)


## Any other order: the units it names are the player's until the front moves.
func ordered(cmd: Dictionary) -> void:
	for sid: Variant in cmd.get("squads", []) as Array:
		_hands[int(sid)] = true
	for eid: Variant in cmd.get("vehicles", []) as Array:
		_hands[-int(eid)] = true


## Puts a player on foot in his side's trench, as near the fight as there's
## room: the post with the most of his own about it and no enemy at hand.
func deploy(d: MissionDirector, peer: int) -> bool:
	var w := d.world
	var best := _behind(d.side)
	var top := -1e9
	for p: Vector3 in _posts(d.side):
		var score := 0.0
		for s in w.soldiers:
			if s.life != Soldier.Life.ALIVE:
				continue
			var dist := Defs.flat(s.position - p).length()
			if s.team == d.side and dist < 16.0:
				score += 1.0
			elif s.team == d.foe and dist < 22.0:
				score -= 6.0
		if score > top:
			top = score
			best = p
	var spots := TrenchSpots.trench_spots(w, best, _ahead(d.side), 3)
	if not spots.is_empty():
		best = spots[rng.randi() % spots.size()]
	return w.pilot.deploy(peer, best, Defs.yaw_of(_ahead(d.side)))


# --- what the HUD gets -----------------------------------------------------------------------

func info(d: MissionDirector) -> Dictionary:
	var shop := []
	for it: Dictionary in SHOP[d.side]:
		shop.append([String(it.id), String(it.name), String(it.code), int(it.cost), float((_ready_at[d.side] as Dictionary).get(String(it.id), 0.0)), float(it.cd)])
	var wait := {}
	for peer: int in d.owners:
		if peer > 0:
			wait[peer] = d.world.time + d.world.pilot.cooldown(peer)
	return {"names": TrenchMap.POINTS.map(func(p: Dictionary) -> String: return String(p.name)), "active": active, "prog": prog, "state": state,
		"side": d.side, "att": attackers, "def": defenders, "tickets": tickets, "inc": INCOME, "shop": shop, "wait": wait}
