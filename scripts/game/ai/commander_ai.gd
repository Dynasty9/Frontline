class_name CommanderAI
extends RefCounted
## Computer opponent. It plays through the same command interface as a human
## player: placing buildings that engineers must build, training squads,
## expanding with new FOBs, defending and attacking FOBs, ambushing trucks.

var world: World
var team := 0
var peer := -1
var rng := RandomNumberGenerator.new()
var think_t := 4.0
var attack_target: Structure = null
var roles := {}  # sid -> {"role": String, "t": float}
var last_wave_t := 0.0
var ambush_t := 160.0
var defense_t := 0.0
var next_vehicle := ""
var _back_t := 0.0
## How good a commander this is (Defs.AI_LEVELS): its level's key, where it
## stands between recruit (0) and veteran (2), and what that makes of it.
var level := "regular"
var skill := 1.0
var think_every := 2.0  # s between looks at the battle
var wave_add := 0  # squads more (or fewer) than a regular gathers for an attack
var wave_gap := 25.0  # s at least between attacks
var lull := 200.0  # s with no attack before it goes with what it has
var flanks := true  # attacks fix and flank (AttackPlan), or go straight in
var ambushes := true
var ambush_mult := 1.0  # the wait between ambushes
var fire_min := 4.0  # how big a target (Commander._support's count) is worth a fire mission
var fire_gap := 0.0  # s at least between fire missions
var reinforces := true  # answers an attack's call for help
var retreat_at := 0.34  # the share of a squad left alive when it's pulled out (0: never)
var defend_gap := 20.0  # s between answers to a threat to a FOB
var defenders_n := 2  # squads sent to answer it
var scouts := true  # recon flights
var recon_gap := 150.0
var town_gap := 6.0  # s between looks at which towns to take or hold
var outpost_gap := 15.0  # s between sending squads forward to the ground between
var expand_mult := 1.0  # the wait before the next FOB, against a regular's
var _fire_t := 0.0
var _adapt_t := 300.0
## What it does with its engineers: building the bases, and the bridges.
var economy: CommanderEconomy
var bridges: CommanderBridges
## Its recon flights, paradrops and helicopters.
var air: CommanderAir
## Its star shells at night.
var illumination: CommanderIllumination
## How it answers the pings of human commanders on its side.
var pings: CommanderPings


func _init(w: World, t: int) -> void:
	world = w
	team = t
	peer = -1 - t
	rng.seed = int(w.settings.get("seed", 1)) + 101 * (t + 1)
	think_t = 3.0 + t
	level = Defs.ai_level_of(w.settings, t)
	_apply_skill(float(Defs.AI_LEVELS[level].skill))
	economy = CommanderEconomy.new(self)
	bridges = CommanderBridges.new(self)
	air = CommanderAir.new(self)
	illumination = CommanderIllumination.new(self)
	pings = CommanderPings.new(self)


## Shapes the commander from its skill (0 recruit, 1 regular, 2 veteran),
## through how it thinks rather than what it's given. A recruit looks at the
## battle less often, answers threats late and with less, attacks piecemeal
## and head-on, never lies in ambush, calls fire only on a big fat target,
## doesn't scout, is slow to send men for the towns and the ground between
## and to push out new FOBs, and leaves squads in the fight till they're
## gone. A veteran looks often, gathers bigger attacks and waits for them,
## fires on smaller groups, scouts more and pulls squads out while they can
## still be rebuilt.
## Regular (1) is the commander as it always was.
func _apply_skill(s: float) -> void:
	skill = clampf(s, 0.0, 2.0)
	think_every = _lv(3.5, 2.0, 1.25)
	wave_add = roundi(_lv(-1.0, 0.0, 1.0))
	wave_gap = _lv(70.0, 25.0, 20.0)
	lull = _lv(320.0, 200.0, 160.0)
	flanks = skill >= 0.5
	ambushes = skill >= 0.5
	ambush_mult = _lv(2.0, 1.0, 0.75)
	fire_min = _lv(9.0, 4.0, 3.0)
	fire_gap = _lv(90.0, 0.0, 0.0)
	reinforces = skill >= 0.5
	retreat_at = 0.0 if skill < 0.5 else _lv(0.2, 0.34, 0.5)
	defend_gap = _lv(45.0, 20.0, 12.0)
	defenders_n = roundi(_lv(1.0, 2.0, 3.0))
	scouts = skill >= 0.5
	recon_gap = _lv(240.0, 150.0, 100.0)
	town_gap = _lv(15.0, 6.0, 6.0)
	outpost_gap = _lv(40.0, 15.0, 15.0)
	expand_mult = _lv(1.6, 1.0, 1.0)


## A figure between a recruit's (a), a regular's (b) and a veteran's (c).
func _lv(a: float, b: float, c: float) -> float:
	return lerpf(a, b, skill) if skill <= 1.0 else lerpf(b, c, skill - 1.0)


## Adaptive: every minute, from five minutes in, it weighs its side against
## the other - men, vehicles, FOBs and towns - and eases off when it's well
## ahead (the players are losing badly) or presses harder when it's well
## behind (they're cruising), a little at a time, so a battle stays a fight.
func _adapt() -> void:
	if level != "adaptive" or world.time < _adapt_t:
		return
	_adapt_t = world.time + 60.0
	var r := _strength(team) / maxf(1.0, _strength(1 - team))
	var s := skill
	if r > 1.5:
		s -= 0.2
	elif r < 0.7:
		s += 0.2
	else:
		s = move_toward(s, 1.0, 0.05)
	s = clampf(s, 0.25, 1.9)
	if absf(s - skill) > 0.001:
		_apply_skill(s)
		world.stat("ai_adapt_down" if r > 1.5 else ("ai_adapt_up" if r < 0.7 else "ai_adapt_settle"))


## A rough count of a side's strength, for Adaptive: what it has in the field
## and the ground it holds.
func _strength(side: int) -> float:
	var n := 0.0
	for s in world.soldiers:
		if s.team == side and s.life == Soldier.Life.ALIVE:
			n += 1.0
	for v in world.vehicles:
		if v.team == side and not v.gone:
			n += 3.0
	n += 15.0 * world.rules.fobs(side).size() + 10.0 * world.rules.towns(side).size()
	return n


func tick(dt: float) -> void:
	think_t -= dt
	if think_t > 0.0:
		return
	think_t = think_every
	if world.winner >= 0:
		return
	_adapt()
	world.stat("ai_think_t%d" % team)
	var sqs := _my_squads()
	_support()
	_nuke()
	illumination.illuminate(sqs)
	air.recon()
	air.paradrop()
	bridges.tick(sqs)
	var aim := _pick_target()
	if aim:
		bridges.cross_river(sqs, aim.zone_c if aim.skind == StructureKind.TOWN else aim.position)
	economy.tick(sqs)
	_production(sqs)
	_military(sqs)
	pings.release_squads()


## Calls in the side's off-map support on the densest group of spotted
## enemies, never danger-close to our own troops.
func _support() -> void:
	if world.time < _fire_t:
		return
	var kind := _support_kind()
	if kind == "":
		return
	var best := Vector3.INF
	var bs := 0.0
	for e in world.soldiers:
		if e.team == team or e.team < 0 or e.life != Soldier.Life.ALIVE or not e.visible_to_team(team):
			continue
		var n := 0.0
		var close := false
		for o in world.soldiers_near(e.position, 24.0):
			if o.team == team and o.life == Soldier.Life.ALIVE:
				close = true
				break
			if o.team >= 0 and o.team != team and o.life == Soldier.Life.ALIVE and Defs.flat(o.position - e.position).length() < 14.0:
				n += 1.0
		if close:
			continue
		for v in world.vehicles_near(e.position, 14.0):
			if v.team != team and v.team >= 0:
				n += 2.5
		for st: Variant in world.structures_near(e.position, 12.0):
			if st.team >= 0 and st.team != team and st.skind in [StructureKind.HMG_NEST, StructureKind.MG_NEST, StructureKind.MORTAR_PIT, StructureKind.AT_POST, StructureKind.BUNKER]:
				n += 1.5
		if n > bs:
			bs = n
			best = e.position
	if bs >= fire_min:
		_fire_t = world.time + fire_gap
		var hq: Structure = world.rules.depots[team]
		var dir := Defs.flat(best - hq.position).normalized() if hq and not hq.gone else Vector3.ZERO
		_cmd({"t": "support", "kind": kind, "pos": best, "dir": dir})


var _nuke_t := 0.0
const NUKE_MIN := 12.0  # how big a target (counted as _support counts) is worth a nuclear strike
## Sniper teams: the kinds, how far short of the objective their hide is (m:
## inside their reach, outside the defenders' sight), and how many the AI keeps.
const SNIPER_KINDS := ["sniper_team", "r_sniper_team"]
const SNIPER_STANDOFF := 105.0
const SNIPERS_MAX := 2


## A tactical nuclear strike, once the doctrine tree has it and there's supply
## to burn: only on a real concentration of the enemy - a dozen men, armour
## and strongpoints counting for more - with none of our own men or vehicles
## within reach of the blast, and nowhere near our own bases.
func _nuke() -> void:
	if world.time < _nuke_t:
		return
	_nuke_t = world.time + 10.0
	var kind := ""
	for k: String in Defs.supports_for(team):
		if String(Defs.SUPPORT[k].get("fly", "")) == "nuke":
			kind = k
	if kind == "" or world.rules.tier_needed(team, kind) != "" or world.rules.support_left(team, kind) > 0.0:
		return
	if world.rules.supply_total(team) < int(Defs.SUPPORT[kind].cost) + 150:
		return
	var keep := Nuke.BLAST_R + 45.0
	var best := Vector3.INF
	var bs := NUKE_MIN - 0.5
	for e in world.soldiers:
		if e.team == team or e.team < 0 or e.life != Soldier.Life.ALIVE or not e.visible_to_team(team):
			continue
		var n := 0.0
		for o in world.soldiers_near(e.position, 40.0):
			if o.team >= 0 and o.team != team and o.life == Soldier.Life.ALIVE:
				n += 1.0
		for v in world.vehicles_near(e.position, 40.0):
			if v.team >= 0 and v.team != team and not v.gone:
				n += 3.0
		for st: Structure in world.structures_near(e.position, 40.0):
			if st.team >= 0 and st.team != team and st.skind in [StructureKind.HMG_NEST, StructureKind.MG_NEST, StructureKind.MORTAR_PIT, StructureKind.AT_POST, StructureKind.BUNKER, StructureKind.FOB]:
				n += 2.0
		if n <= bs or not _clear_of_ours(e.position, keep):
			continue
		bs = n
		best = e.position
	if best == Vector3.INF:
		return
	world.stat("ai_nuke")
	_cmd({"t": "support", "kind": kind, "pos": best, "dir": Vector3.ZERO})


## None of ours - men, vehicles, bases - within `r` of p.
func _clear_of_ours(p: Vector3, r: float) -> bool:
	for o in world.soldiers_near(p, r):
		if o.team == team and o.life != Soldier.Life.DEAD:
			return false
	for v in world.vehicles_near(p, r):
		if v.team == team and not v.gone:
			return false
	for st: Structure in world.structures_near(p, r + 40.0):
		if st.team == team and not st.gone and st.skind in [StructureKind.FOB, StructureKind.DEPOT]:
			return false
	return true


## Shuffles with this commander's own generator: Array.shuffle() draws on the
## global one, which no seed reaches, and a seed must replay the same battle.
func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp: Variant = a[i]
		a[i] = a[j]
		a[j] = tmp


## Any off-map fire support that is ready and affordable ("" if none).
func _support_kind() -> String:
	# (star shells are for seeing him, not hitting him: CommanderIllumination. They're left
	# out before the shuffle, so the draws, and a seed's battle, are as they were.)
	# (nor are paratroopers fire: CommanderAir.paradrop)
	# (nor is a nuclear strike any old fire mission: _nuke)
	var opts := Defs.supports_for(team).filter(func(k: String) -> bool: return not Defs.SUPPORT[k].get("illum", false) and not Defs.SUPPORT[k].has("drop") and String(Defs.SUPPORT[k].get("fly", "")) != "nuke")
	_shuffle(opts)
	for k: Variant in opts:
		if Defs.SUPPORT[k].get("recon", false) or Defs.SUPPORT[k].get("illum", false):
			continue  # (recon flights are for finding the enemy: see CommanderAir.recon; star shells for seeing him: CommanderIllumination)
		if world.rules.support_left(team, k) <= 0.0 and world.rules.supply_total(team) >= int(Defs.SUPPORT[k].cost) + 40:
			return k
	return ""


func _idle_count() -> int:
	var n := 0
	for sid: Variant in roles:
		if String(roles[sid].get("role", "")) in ["idle", "attack"]:
			n += 1
	return n


var _helped := {}  # plan -> when we last answered its call for help


## A planned attack that has gone firm against a stronger enemy calls for
## help, and the company answers: fire onto the position (if our own men are
## clear of it), and the nearest uncommitted squads go and join the attack.
func _reinforce(fighters: Array) -> void:
	if not reinforces:
		return
	var t := world.time
	var plans := []
	for sq: Variant in fighters:
		if sq.plan != null and not sq.plan.done and sq.plan.phase == "fix" and not sq.plan in plans:
			plans.append(sq.plan)
	for p: Variant in plans:
		var key: int = p.get_instance_id()
		if t < float(_helped.get(key, -1e9)) + 40.0:
			continue
		_helped[key] = t
		var tgt: Vector3 = p.fire_at
		var clear := true
		for o in world.soldiers_near(tgt, 22.0):
			if o.team == team and o.life == Soldier.Life.ALIVE:
				clear = false
				break
		if clear:
			var kind := _support_kind()
			if kind != "":
				_cmd({"t": "support", "kind": kind, "pos": tgt, "dir": p.axis})
		var sent := []
		for sq: Variant in _by_distance(fighters, p.objective):
			if sent.size() >= 2 or Defs.flat(sq.centroid() - p.objective).length() > 220.0:
				break
			if sq.plan != null or not roles.get(sq.sid, {}).get("role", "idle") in ["idle", "attack"]:
				continue
			roles[sq.sid] = {"role": "attack", "t": t}
			p.join(sq)
			sent.append(sq.sid)
		if not sent.is_empty():
			_radio({"t": "assault", "squads": sent, "pos": p.objective})
	if _helped.size() > 32:
		_helped.clear()


var _radio_t := 0.0


var _outpost_t := 0.0


## Spare squads go forward to hold the villages, the town and the woods
## between our front and theirs, lying in wait - so the fighting is over the
## ground in between, not a march on the enemy's base.
func _outposts(fighters: Array) -> void:
	var t := world.time
	if t < _outpost_t or world.key_points.is_empty():
		return
	_outpost_t = t + outpost_gap
	var front := _front_fob()
	if front == null:
		return
	var ed := _enemy_dir()
	var held := []
	var idle := 0
	for sq: Variant in fighters:
		var r: Dictionary = roles.get(sq.sid, {})
		var role := String(r.get("role", "idle"))
		if role == "outpost":
			# relieved when it's been there a while, or it's been knocked about
			if t - float(r.t) > 300.0 or sq.alive_members().size() * 2 < sq.members.size() or sq.drill in [SquadDrill.ROUT, SquadDrill.WITHDRAW]:
				roles[sq.sid] = {"role": "idle", "t": t}
			else:
				held.append(r.pos)
		elif role == "town":
			held.append(r.pos)
		elif role == "idle" and sq.plan == null:
			idle += 1
	var wave := (3 if t < 600.0 else 4) + wave_add
	var want := clampi(idle - wave, 0, 1 + world.rules.fobs(team).size() / 2)
	if held.is_empty() and idle >= 2 and t > 90.0:
		want = maxi(want, 1)
	if held.size() >= want:
		return
	var best: Dictionary = {}
	var bs := -1e9
	for kp: Variant in world.key_points:
		var p: Vector3 = kp.pos
		var ahead := Defs.flat(p - front.position).dot(ed)
		if ahead < 25.0 or ahead > 190.0:
			continue
		var taken := false
		for h: Variant in held:
			if Defs.flat(h - p).length() < 40.0:
				taken = true
		for f: Variant in world.rules.fobs(1 - team):
			if Defs.flat(f.position - p).length() < 90.0:
				taken = true  # right under their base
		if taken:
			continue
		var side := absf(Defs.flat(p - front.position).dot(ed.cross(Vector3.UP)))
		var s := -ahead * 0.5 - side * 0.3 + float({"town": 40.0, "village": 30.0, "woods": 10.0}.get(kp.kind, 0.0))
		if s > bs:
			bs = s
			best = kp
	if best.is_empty():
		return
	for sq: Variant in _by_distance(fighters, best.pos):
		var role2 := String(roles.get(sq.sid, {}).get("role", "idle"))
		if role2 != "idle" or sq.plan != null or sq.drill != "" or sq.alive_members().size() < 2:
			continue
		roles[sq.sid] = {"role": "outpost", "t": t, "pos": best.pos}
		_cmd({"t": "defend", "squads": [sq.sid], "pos": world.nav.nearest_walkable(best.pos), "face": ed})
		world.stat("ai_outpost_%s" % best.kind)
		break


var _town_t := 0.0


## Towns and villages are supply: squads go out to take the ones within reach
## of our lines that nobody holds (or the enemy does) - the near villages
## first - stay a while to hold them, and go back to throw the enemy out of
## one of ours he's moving into.
func _towns(fighters: Array) -> void:
	var t := world.time
	var all: Array = world.rules.towns()
	if t < _town_t or all.is_empty():
		return
	_town_t = t + town_gap
	var enemy := 1 - team
	var on := {}  # town eid -> squads sent to it
	var busy := 0
	for sq: Variant in fighters:
		var r: Dictionary = roles.get(sq.sid, {})
		if String(r.get("role", "")) != "town":
			continue
		var tn := world.entity(int(r.town)) as Structure
		var done: bool = tn == null or sq.alive_members().size() * 2 < sq.members.size() or sq.drill in [SquadDrill.ROUT, SquadDrill.WITHDRAW]
		if not done and tn.team == team:
			if not r.has("held"):
				r["held"] = t
			# held a good while and quiet: back to the company
			done = tn.cap_team < 0 and t - float(r.held) > 180.0
		elif not done:
			done = t - float(r.t) > 300.0  # it isn't getting in: give it up for now
		if done:
			roles[sq.sid] = {"role": "idle", "t": t}
			continue
		if not on.has(tn.eid):
			on[tn.eid] = []
		on[tn.eid].append(sq)
		busy += 1
	var best: Structure = null
	var bs := -1e9
	for tn: Variant in all:
		var ours: bool = tn.team == team
		var threatened: bool = ours and tn.cap_team == enemy and tn.cap_prog > 0.0
		if ours and not threatened:
			continue
		if (on.get(tn.eid, []) as Array).size() >= (2 if tn.team == enemy else 1):
			continue
		var d := _dist_from(team, tn.zone_c)
		var de := _dist_from(enemy, tn.zone_c)
		if de < 90.0 or (d > 340.0 and not ours):
			continue  # right under their base, or a long way past our own
		var s := -d + (150.0 if threatened else 0.0) + (60.0 if tn.variant == 1 else 0.0) - (40.0 if tn.team == enemy else 0.0)
		if d > de + 60.0:
			s -= 150.0  # nearer theirs than ours
		if s > bs:
			bs = s
			best = tn
	if best == null or (busy >= 1 + fighters.size() / 3 and best.team != team):
		return
	for sq: Variant in _by_distance(fighters, best.zone_c):
		var role := String(roles.get(sq.sid, {}).get("role", "idle"))
		if not role in ["idle", "outpost"] or sq.plan != null or sq.drill != "" or sq.alive_members().size() < 2:
			continue
		roles[sq.sid] = {"role": "town", "t": t, "town": best.eid, "pos": best.zone_c}
		var face := Defs.flat(best.zone_c - sq.centroid()).normalized()
		_cmd({"t": "assault" if best.team == enemy else "defend", "squads": [sq.sid], "pos": world.nav.nearest_walkable(best.zone_c), "face": face if face.length() > 0.5 else _enemy_dir()})
		world.stat("ai_town_" + ("defend" if best.team == team else ("retake" if best.team == enemy else "take")))
		break


## How far p is from a side's nearest FOB or its HQ.
func _dist_from(side: int, p: Vector3) -> float:
	var best := 1e9
	for f: Variant in world.rules.fobs(side):
		best = minf(best, Defs.flat(f.position - p).length())
	var hq: Structure = world.rules.depots[side]
	if hq and not hq.gone:
		best = minf(best, Defs.flat(hq.position - p).length())
	return best


func _cmd(d: Dictionary) -> void:
	world.execute_cmd(peer, d)
	_radio(d)


## The order as it goes out over the command net to the squad leaders.
func _radio(d: Dictionary) -> void:
	var t: String = d.get("t", "")
	var verb: String = {"move": "move to", "assault": "assault", "defend": "dig in at", "retreat": "fall back", "support": "", "attack": "engage"}.get(t, "")
	if verb == "" or world.time < _radio_t:
		return
	var names := []
	for id: Variant in d.get("squads", []):
		names.append(Squad.callsign_of(team, int(id)))
	if not d.get("vehicles", []).is_empty():
		names.append("armour" if team == 0 else "the trucks")
	if names.is_empty():
		return
	_radio_t = world.time + 5.0
	var hq := "Six" if team == 0 else "Command"
	var where := (" " + Defs.grid_ref(d.pos)) if d.has("pos") and t != "retreat" else ""
	world.send_msg(team, "radio", "%s: %s, %s%s." % [hq, ", ".join(names), verb, where])


func _my_squads() -> Array:
	var out := []
	for sq: Variant in world.squads.values():
		if sq.owner == peer and sq.team == team:
			out.append(sq)
	return out


func _my_structs(kind := "", built_only := false) -> Array:
	var out := []
	for st in world.owned_structures:
		if st.team != team:
			continue
		if kind != "" and st.skind != kind:
			continue
		if built_only and not st.built:
			continue
		out.append(st)
	return out


func _is_engineer_squad(sq: Squad) -> bool:
	for m in sq.members:
		if m.udef.get("engineer", false) and m.life == Soldier.Life.ALIVE:
			return true
	return false


func _enemy_dir() -> Vector3:
	return Vector3.FORWARD if team == 0 else Vector3.BACK


func _front_fob() -> Structure:
	var best: Structure = null
	var bz := -1e9
	for f: Variant in world.rules.fobs(team):
		var z: float = -f.position.z if team == 0 else f.position.z
		if z > bz:
			bz = z
			best = f
	return best


func _enemy_near(p: Vector3, r: float) -> bool:
	for s in world.soldiers_near(p, r):
		if s.team != team and s.team >= 0 and s.life == Soldier.Life.ALIVE:
			return true
	return false


# --- production --------------------------------------------------------------------

## What to build at the Factory next: something unlocked, weighted by what
## the fight needs - anti-armour when there is armour about, more armour as
## the game goes on, a support or logistics vehicle now and then.
func _pick_vehicle(enemy_armor: int) -> String:
	var r := world.rules
	var opts: Array = Defs.BUILDINGS.factory.produces[team]
	var picks := []
	var total := 0.0
	for k: Variant in opts:
		if r.tier_needed(team, k) != "":
			continue
		var d: Dictionary = Defs.VEHICLES[k]
		var w := 1.0
		match String(d.get("base", "")):
			"tank":
				w = 2.2 + enemy_armor * 0.6
			"afv":
				w = 2.4
			"car":
				w = 1.6 + (1.2 if int(d.get("atgm", [0])[0]) > 0 and enemy_armor > 0 else 0.0)
			"spaa":
				w = 0.3 + (3.0 if _enemy_air() else 0.0)
				if d.has("radar"):
					w = _sam_truck_weight()
			"arty":
				w = 0.8
			"util":
				w = 0.5 if d.has("service") else 0.8
		w = _defence_weight(d, w, enemy_armor)
		w *= 1.0 + 0.25 * (int(d.get("tier", 1)) - 1)
		picks.append([k, w])
		total += w
	if picks.is_empty():
		return String(opts[0])
	var x := rng.randf() * total
	for p: Variant in picks:
		x -= float(p[1])
		if x <= 0.0:
			return String(p[0])
	return String(picks.back()[0])


## Missile defence in the choice of a vehicle. A gun truck is worth nothing
## until their guns, rockets or mortars have been falling on us, and a good
## deal once they are and we have none (a second, late on, for a second
## position). And where the enemy's tanks carry active protection, a missile
## carrier's single shots are mostly thrown away: a tank's gun, which nothing
## shoots down, is the better answer, and a tank of our own with a system on
## it the best one when they have rockets of their own to throw.
func _defence_weight(d: Dictionary, w: float, enemy_armor: int) -> float:
	if d.has("cram"):
		var md: MissileDefence = world.defence
		if md == null or md.shelled[team] < 6 or not md.under_fire(team, 300.0):
			return 0.0
		var have := 0
		for v in world.vehicles:
			if v.team == team and not v.gone and v.vdef.has("cram"):
				have += 1
		return 3.5 if have == 0 else (0.6 if have == 1 and world.time > 900.0 else 0.0)
	if _enemy_aps > 0:
		if String(d.get("base", "")) == "tank":
			w += 0.8 * _enemy_aps
		elif int(d.get("atgm", [0])[0]) > 0 and enemy_armor > 0 and _enemy_aps * 2 >= enemy_armor:
			w = maxf(0.6, w - 1.0)
	if d.has("aps") and enemy_armor > 0:
		w += 0.5
	return w


var _enemy_aps := 0  # their vehicles in sight that carry an active protection system


## An unlocked helipad item of a kind: "supply", "attack_heli", "lift_heli", "uav".
func _air_pick(kind: String) -> String:
	var opts := []
	for k: Variant in Defs.BUILDINGS.helipad.produces[team]:
		var d: Dictionary = Defs.VEHICLES[k]
		if world.rules.tier_needed(team, k) != "":
			continue
		var is_kind: bool = d.get("supply", false) if kind == "supply" else (String(d.base) == kind and not d.get("supply", false))
		if is_kind:
			opts.append(k)
	return String(opts[rng.randi() % opts.size()]) if not opts.is_empty() else ""


## How much a missile battery is wanted: nothing until the enemy is using the
## air in earnest (an attack helicopter or two, or sorties overhead), then one
## for every three or so aircraft he's shown, and never more than two.
func _sam_truck_weight() -> float:
	var threat := AirDefence.of(world).air_threat(team)
	var have := 0
	for v in world.vehicles:
		if v.team == team and not v.gone and v.vdef.has("radar"):
			have += 1
	if threat < 1.5 or have >= mini(2, 1 + int(threat / 3.5)):
		return 0.0
	return 1.2 + minf(threat, 6.0) * 0.6


## A MANPADS team is wanted: the enemy flies, and there's fewer than one team
## for every two aircraft of his we've seen (three at most).
func _aa_team_wanted(counts: Dictionary) -> bool:
	var threat := AirDefence.of(world).air_threat(team)
	if threat < 1.0:
		return false
	var key := "aa_team" if team == Defs.ARMY else "igla_team"
	var have := int(counts.get(key, 0))
	for b: Variant in _my_structs("barracks", true):
		for q: Variant in b.queue:
			if String(q.item) == key:
				have += 1  # (one in training counts: the next look mustn't order it again)
	return have < mini(3, int(ceil(threat * 0.5)))


func _enemy_air() -> bool:
	for v in world.vehicles:
		if v.team != team and v.team >= 0 and v.is_heli() and v.visible_to_team(team):
			return true
	return false


func _production(sqs: Array) -> void:
	var r := world.rules
	var sup: int = r.supply_total(team)  # (spending draws on every FOB: see Rules.spend)
	# the dock's first boats come before anything else (they're cheap, and the
	# defences and the next FOB would otherwise eat every round of supply)
	sup -= NavalAI.produce(self, sup, 0)
	var eng_n := 0
	var counts := {}
	for sq: Variant in sqs:
		counts[sq.kind] = int(counts.get(sq.kind, 0)) + 1
		if _is_engineer_squad(sq):
			eng_n += 1
	var enemy_armor := 0
	_enemy_aps = 0
	for v in world.vehicles:
		if v.team != team and v.team >= 0 and not v.is_auto() and v.visible_to_team(team):
			enemy_armor += 1
			if v.vdef.has("aps"):
				_enemy_aps += 1
	# save up for a vehicle once we have a factory and few vehicles
	var my_veh := 0
	for v in world.vehicles:
		if v.team == team and v.owner_peer == peer and not v.is_auto():
			my_veh += 1
	var factories := _my_structs("factory", true)
	var saving := 0
	# unit cap held back for the vehicle being saved for: otherwise the
	# barracks fill every free slot with infantry and it never rolls out
	var room := 0
	if not factories.is_empty() and my_veh < 1 + int(world.time / 420.0) and factories[0].queue.is_empty():
		if next_vehicle == "":
			next_vehicle = _pick_vehicle(enemy_armor)
		saving = int(Defs.VEHICLES[next_vehicle].cost)
		room = int(Defs.VEHICLES[next_vehicle].cap)
		if sup >= saving + economy.fob_reserve() and r.has_cap(team, room):
			_cmd({"t": "train", "building": factories[0].eid, "item": next_vehicle})
			sup -= saving
			saving = 0
			room = 0
			next_vehicle = ""
	# a FOB further forward comes before more men, once one's due - and so
	# does the factory (on a big map the barracks would otherwise spend every
	# last round of supply on infantry, and no armour would ever roll out)
	saving += economy.fob_reserve()
	if factories.is_empty() and _my_structs("factory").is_empty() and world.time > 200.0:
		saving += int(Defs.BUILDINGS.factory.cost)
	elif NavalAI.dock_wanted(self, 9999) and world.time > 600.0:
		saving += int(Defs.BUILDINGS.dock.cost) / 2
	var boat_save := NavalAI.saving(self)
	if sqs.size() < 3:
		saving = 0
		room = 0
	for b: Variant in _my_structs("barracks", true):
		if b.queue.size() >= 2 or not r.has_cap(team, 6 + room):
			continue
		var key := _pick_squad(counts, eng_n, enemy_armor)
		var def: Dictionary = Defs.SQUADS[key]
		if sup >= int(def.cost) + 30 + saving + boat_save:
			_cmd({"t": "train", "building": b.eid, "item": key})
			if key == "aa_team" or key == "igla_team":
				world.stat("ai_aa_team")
			sup -= int(def.cost)
			counts[key] = int(counts.get(key, 0)) + 1
	for hp: Variant in _my_structs("helipad", true):
		if not hp.queue.is_empty():
			continue
		var n := {"supply": 0, "attack_heli": 0, "lift": 0, "uav": 0}
		for v in world.vehicles:
			if v.team != team or v.gone:
				continue
			if v.vdef.get("supply", false):
				n.supply += 1
			elif v.base() == "attack_heli":
				n.attack_heli += 1
			elif v.base() == "lift_heli":
				n.lift += 1
			elif v.base() == "uav":
				n.uav += 1
		var want := ""
		if n.supply < 1:
			want = _air_pick("supply")
		elif n.attack_heli < 1 + int(world.time / 900.0):
			want = _air_pick("attack_heli")
		elif n.uav < 1 and world.time > 360.0:
			want = _air_pick("uav")
		elif n.lift < 1 and world.time > 500.0:
			want = _air_pick("lift_heli")
		if want != "" and sup >= int(Defs.VEHICLES[want].cost) + 80 + saving:
			_cmd({"t": "train", "building": hp.eid, "item": want})
			sup -= int(Defs.VEHICLES[want].cost)
	# the doctrine tree: the infantry's kit and the land branch as they come
	# due; the air and the sea only once there is a Helipad or a Dock to use them
	var has_pad := not _my_structs("helipad", true).is_empty()
	var has_dock := not _my_structs("dock", true).is_empty()
	for rs: Variant in _my_structs("research", true):
		if not rs.queue.is_empty():
			continue
		for k: Variant in Defs.UPGRADES:
			var u: Dictionary = Defs.UPGRADES[k]
			if not r.can_research(team, k):
				continue
			var br := String(u.get("branch", "inf"))
			if (br == "air" and not has_pad) or (br == "sea" and not has_dock):
				continue
			if u.has("tier") and world.time < 300.0 * float(u.tier) + (60.0 if br != "land" else 0.0):
				continue
			if sup > int(u.cost) + 200:
				_cmd({"t": "research", "building": rs.eid, "item": k})
				break


func _pick_squad(counts: Dictionary, eng_n: int, enemy_armor: int) -> String:
	if (eng_n >= 1 or world.time > 120.0) and _aa_team_wanted(counts):
		return "aa_team" if team == Defs.ARMY else "igla_team"
	if team == Defs.ARMY:
		if eng_n < 1 or (eng_n < 2 and world.time > 400.0):
			return "engineer_team"
		var roll := rng.randf()
		if enemy_armor > 0 and int(counts.get("at_team", 0)) < enemy_armor + 1 + _enemy_aps and roll < 0.5:
			return "at_team"
		if roll < 0.5:
			return "rifle_squad"
		if roll < 0.62 and int(counts.get("mortar_team", 0)) < 2:
			return "mortar_team"
		if roll < 0.7:
			return "mg_team"
		if roll < 0.78 and int(counts.get("mg_section", 0)) < 2:
			return "mg_section"
		if roll < 0.84 and int(counts.get("sniper_team", 0)) < SNIPERS_MAX:
			return "sniper_team"
		return "at_team" if roll < 0.92 else "rifle_squad"
	if eng_n < 1 or (eng_n < 2 and world.time > 400.0):
		return "digger_team"
	var roll2 := rng.randf()
	if enemy_armor > 0 and int(counts.get("rpg_team", 0)) < enemy_armor + 1 + _enemy_aps and roll2 < 0.45:
		return "rpg_team"
	if roll2 < 0.4:
		return "fighter_cell"
	if roll2 < 0.48 and int(counts.get("r_mortar_team", 0)) < 2:
		return "r_mortar_team"
	if roll2 < 0.58:
		return "pkm_team"
	if roll2 < 0.66 and int(counts.get("r_mg_section", 0)) < 2:
		return "r_mg_section"
	if roll2 < 0.72 and int(counts.get("r_sniper_team", 0)) < SNIPERS_MAX:
		return "r_sniper_team"
	if roll2 < 0.86:
		return "fpv_team"
	return "rpg_team"


# --- military ----------------------------------------------------------------------

func _military(sqs: Array) -> void:
	var r := world.rules
	var fobs: Array = r.fobs(team)
	if fobs.is_empty():
		return
	var t := world.time
	for sid: Variant in roles.keys():
		if not world.squads.has(sid):
			roles.erase(sid)
	var fighters := []
	for sq: Variant in sqs:
		if _is_engineer_squad(sq) and sq.kind in ["engineer_team", "digger_team"]:
			continue
		if not sq.has_alive_members() or sq.kind in ["crew", "r_crew"]:
			continue  # (a crew that bailed out is on its way back to the vehicle park)
		fighters.append(sq)
	# retreat battered squads
	for sq: Variant in fighters:
		var alive: int = sq.alive_members().size()
		var total: int = maxi(1, sq.members.size())
		if alive * 1.0 / total < retreat_at and roles.get(sq.sid, {}).get("role", "") != "retreat":
			roles[sq.sid] = {"role": "retreat", "t": t}
			_cmd({"t": "retreat", "squads": [sq.sid]})
	# defence: answer threats near our FOBs, and at HQ (overrun, it loses the battle)
	var guard: Array = fobs.duplicate()
	var own_hq: Structure = r.depots[team]
	if own_hq and not own_hq.gone:
		guard.append(own_hq)
	for f: Variant in guard:
		var threat := 0
		for s in world.soldiers_near(f.position, 45.0):
			if s.team != team and s.team >= 0 and s.life == Soldier.Life.ALIVE and s.visible_to_team(team):
				threat += 1
		if threat >= 2 and t > defense_t:
			defense_t = t + defend_gap
			var sent := 0
			for sq: Variant in _by_distance(fighters, f.position):
				if sent >= defenders_n or Defs.flat(sq.centroid() - f.position).length() > 120.0:
					break
				roles[sq.sid] = {"role": "defend", "t": t}
				_cmd({"t": "defend", "squads": [sq.sid], "pos": f.position + _enemy_dir() * 8.0, "face": _enemy_dir()})
				sent += 1
	# garrison: one squad per FOB
	var defenders := {}
	for sq: Variant in fighters:
		var role: Dictionary = roles.get(sq.sid, {})
		if role.get("role", "") == "garrison" and role.has("fob"):
			defenders[role.fob] = sq
	for f: Variant in fobs:
		if defenders.has(f.eid):
			continue
		for sq: Variant in _by_distance(fighters, f.position):
			if roles.has(sq.sid) and roles[sq.sid].role != "idle":
				continue
			roles[sq.sid] = {"role": "garrison", "t": t, "fob": f.eid}
			var bunker: Structure = null
			for st: Variant in world.structures_near(f.position, 30.0):
				if st.team == team and st.skind == StructureKind.BUNKER and st.built:
					bunker = st
			if bunker:
				_cmd({"t": "enter", "squads": [sq.sid], "target": bunker.eid})
			else:
				var spot: Vector3 = f.position + _enemy_dir() * 9.0 + Vector3(rng.randf_range(-6, 6), 0, 0)
				_cmd({"t": "defend", "squads": [sq.sid], "pos": spot, "face": _enemy_dir()})
			break
	_overwatch(fighters)
	_reinforce(fighters)
	_towns(fighters)
	_outposts(fighters)
	# pick a target
	if attack_target == null or attack_target.gone or attack_target.team == team:
		attack_target = _pick_target()
	var attackers := []
	for sq: Variant in fighters:
		var role2: String = roles.get(sq.sid, {}).get("role", "idle")
		if role2 == "attack":
			# an attack under way is left to run: re-sending the wave order used to
			# restart every plan from scratch every 25 s, before it could go in
			if sq.plan != null and not sq.plan.done:
				continue
			if sq.order == SquadOrder.ASSAULT and t - float(roles[sq.sid].t) < 90.0:
				continue
			attackers.append(sq)
		elif role2 == "idle":
			attackers.append(sq)
		elif role2 in ["defend", "retreat"] and t - float(roles[sq.sid].t) > 45.0:
			roles[sq.sid] = {"role": "idle", "t": t}
	var vehs := []
	var back := []
	var drones := []
	var boats := []
	var lifters := []
	var fbase := _front_fob()
	for v in world.vehicles:
		if v.team != team or v.owner_peer != peer or v.is_auto() or v.gone:
			continue
		var vb: String = v.base()
		if vb == "boat":
			boats.append(v)  # (the navy has its own orders: see NavalAI)
		elif vb == "uav":
			drones.append(v)
		elif vb == "arty" or v.vdef.has("service") or v.vdef.has("cram") or v.vdef.has("radar"):
			# (a gun truck guards the base the guns and the trucks stand at: its dome covers them all;
			# a missile battery stands back with the guns: its reach covers the front from there)
			back.append(v)
		elif vb == "lift_heli" and v.passengers.is_empty():
			if int(v.vdef.get("sling", -1)) >= 0:
				lifters.append(v)
			continue  # an empty troop helicopter waits at the pad (or ferries vehicles on its sling)
		else:
			vehs.append(v)
	NavalAI.tick(self, boats)
	air.sling_loads(lifters, fbase)
	# guns and support vehicles keep station behind the front
	if fbase and t > _back_t:
		_back_t = t + 30.0
		var ed := _enemy_dir()
		for i in back.size():
			var bv: Vehicle = back[i]
			var spot: Vector3 = fbase.position - ed * (24.0 if bv.base() == "arty" or bv.vdef.has("radar") else 10.0) + ed.cross(Vector3.UP) * (i - back.size() * 0.5) * 9.0
			if bv.vdef.has("cram") and bv.cram_left <= 0:
				# its drums are empty: it pulls in beside the ammunition truck
				for ov: Vehicle in back:
					if String(ov.vdef.get("service", "")) == "ammo":
						spot = ov.position + ed.cross(Vector3.UP) * 7.0
						world.stat("ai_cram_rearm")
						break
			if Defs.flat(bv.position - spot).length() > 14.0 and bv.path_i >= bv.path.size():
				_cmd({"t": "move", "vehicles": [bv.eid], "pos": spot})
	# drones circle over whatever we're attacking, or ahead of the front
	for dv: Variant in drones:
		var over: Vector3 = attack_target.position if attack_target else (fbase.position + _enemy_dir() * 45.0 if fbase else dv.position)
		if Defs.flat(dv.uav_dest - over).length() > 25.0:
			_cmd({"t": "move", "vehicles": [dv.eid], "pos": over})
	var wave := (3 if t < 600.0 else 4) + wave_add
	if attack_target and (attackers.size() >= wave or (attackers.size() >= 2 and t - last_wave_t > lull)):
		if t - last_wave_t > wave_gap:
			last_wave_t = t
			var ids := []
			for sq: Variant in attackers:
				if _try_tunnel(sq, attack_target.position):
					continue
				roles[sq.sid] = {"role": "attack", "t": t}
				ids.append(sq.sid)
			var dir := Defs.flat(attack_target.position - _centroid(attackers)).normalized()
			# (an HQ is a building in a yard: they go for the yard in front of it)
			var dest: Vector3 = attack_target.position - dir * (11.0 if attack_target.skind == StructureKind.DEPOT else 4.0)
			_cmd({"t": "assault", "squads": ids, "pos": dest, "face": dir, "plain": not flanks})
			world.stat("ai_wave_t%d" % team)
			var roped := air.air_assault(vehs, attack_target.position, dir)
			var vids := []
			# (helicopters stay out of air defence we know is covering the objective)
			var denied := AirDefence.of(world).covered(team, attack_target.position)
			for v: Variant in vehs:
				if denied and v.is_heli():
					world.stat("ai_heli_held_back")
					continue
				if not v.eid in roped:
					vids.append(v.eid)
			if not vids.is_empty():
				_cmd({"t": "assault", "vehicles": vids, "pos": attack_target.position - dir * 25.0, "face": dir})
	elif not vehs.is_empty() and t - last_wave_t > 60.0:
		var f2 := _front_fob()
		if f2:
			var vids2 := []
			for v: Variant in vehs:
				if v.path_i >= v.path.size() and Defs.flat(v.position - f2.position).length() > 30.0:
					vids2.append(v.eid)
			if not vids2.is_empty():
				_cmd({"t": "move", "vehicles": vids2, "pos": f2.position + _enemy_dir() * 15.0})
	# lay an ambush on a road they use (their supply trucks, their squads)
	var lying := 0
	for sid: Variant in roles.keys():
		if roles[sid].role != "ambush":
			continue
		var asq: Squad = world.squads.get(sid)
		if asq == null or asq.ambush_plan == null or asq.ambush_plan.done:
			if asq == null or asq.drill != SquadDrill.WITHDRAW:
				roles[sid] = {"role": "idle", "t": t}
				# (the next one a while after this one's over)
				ambush_t = maxf(ambush_t, t + ambush_mult * (rng.randf_range(90.0, 150.0) if team == Defs.REBELS else rng.randf_range(160.0, 240.0)))
		else:
			lying += 1
	if ambushes and t > ambush_t and lying == 0:
		ambush_t = t + 40.0
		var site := _ambush_site()
		if not site.is_empty():
			var free := []
			for sq: Variant in attackers:
				if roles.get(sq.sid, {}).get("role", "idle") == "idle" and sq.plan == null and sq.drill == "" and sq.alive_members().size() >= 3:
					free.append(sq)
			if free.size() >= 2 or (free.size() == 1 and fighters.size() >= 4):
				# the squad with a gun or rockets, nearest the site
				var best: Squad = null
				var bs := -1e9
				for sq in free:
					var s := -Defs.flat(sq.centroid() - site[0]).length() * 0.05
					for m in sq.alive_members():
						if m.utype in Soldier.MG_TYPES:
							s += 6.0
						elif m.rockets > 0:
							s += 3.0
					if s > bs:
						bs = s
						best = sq
				if best:
					roles[best.sid] = {"role": "ambush", "t": t}
					AmbushPlan.make(world, best, site[0], site[1], site[2])
					world.stat("ai_ambush")
	_tunnel_progress()


## Sniper teams don't go in with the waves: each takes up a hide in overwatch,
## SNIPER_STANDOFF short of what the side is attacking (or out in front of the
## front FOB while nothing is), on the best-concealed and highest ground near
## there, facing the enemy - and moves on when the fight does.
func _overwatch(fighters: Array) -> void:
	var t := world.time
	var front := _front_fob()
	if front == null:
		return
	var ed := _enemy_dir()
	var aim: Vector3 = attack_target.position if attack_target and not attack_target.gone else front.position + ed * 70.0
	var n := 0
	for sq: Squad in fighters:
		if not sq.kind in SNIPER_KINDS:
			continue
		var role: Dictionary = roles.get(sq.sid, {})
		var rk := String(role.get("role", "idle"))
		if rk != "idle" and rk != "overwatch" and rk != "attack":
			continue  # (answering a threat, falling back: the waves' rules)
		if rk == "overwatch" and t - float(role.t) < 60.0 and Defs.flat((role.aim as Vector3) - aim).length() < 30.0:
			n += 1
			continue
		var from := Defs.flat(aim - front.position)
		var dir := from.normalized() if from.length() > 1.0 else ed
		var base: Vector3 = aim - dir * minf(SNIPER_STANDOFF, maxf(20.0, from.length() - 10.0))
		var spot := _hide_near(base + dir.cross(Vector3.UP) * (n - 0.5) * 24.0, dir)
		roles[sq.sid] = {"role": "overwatch", "t": t, "aim": aim}
		_cmd({"t": "defend", "squads": [sq.sid], "pos": spot, "face": dir})
		world.stat("ai_sniper_overwatch")
		n += 1


## The best hide within a few dozen metres of `p` for men watching `dir`:
## concealed (in a wood, long grass, a hedge), with cover, and high.
func _hide_near(p: Vector3, dir: Vector3) -> Vector3:
	var best := world.nav.nearest_walkable(p)
	var bs := -1e9
	var across := dir.cross(Vector3.UP)
	for i in 9:
		for j in 3:
			var q: Vector3 = p + across * (i - 4) * 6.0 - dir * j * 8.0
			if not Defs.in_map(q, 10.0) or not world.nav.walkable(q):
				continue
			var s := (1.0 - world.terrain.concealment(q)) * 4.0 + float(world.terrain.cov[world.terrain.idx_of(q)]) * 0.6 \
				+ world.ground_y(q) * 0.15 - j * 0.3
			if s > bs:
				bs = s
				best = q
	return best


## Rebels: if a squad is near one tunnel entrance and another entrance is much
## closer to where it is going, send it through the network.
func _try_tunnel(sq: Squad, dest: Vector3) -> bool:
	if team != Defs.REBELS:
		return false
	var tunnels := _my_structs("tunnel", true)
	if tunnels.size() < 2:
		return false
	var c := sq.centroid()
	var entry: Structure = null
	var ed := 40.0
	var exit: Structure = null
	var xd := 1e9
	for tn: Variant in tunnels:
		var d1: float = Defs.flat(tn.position - c).length()
		if d1 < ed:
			ed = d1
			entry = tn
		var d2: float = Defs.flat(tn.position - dest).length()
		if d2 < xd:
			xd = d2
			exit = tn
	if entry == null or exit == null or entry == exit:
		return false
	if Defs.flat(dest - c).length() - xd < 40.0:
		return false
	roles[sq.sid] = {"role": "tunnel", "t": world.time, "from": entry.eid, "to": exit.eid, "sent": false}
	_cmd({"t": "enter", "squads": [sq.sid], "target": entry.eid})
	return true


func _tunnel_progress() -> void:
	for sid: Variant in roles.keys():
		var r: Dictionary = roles[sid]
		if r.role != "tunnel":
			continue
		var sq: Squad = world.squads.get(sid)
		if sq == null:
			continue
		var alive := 0
		var inside := 0
		var travelling := 0
		for m in sq.members:
			if m.gone or m.life == Soldier.Life.DEAD or m.life == Soldier.Life.DOWNED:
				continue
			alive += 1
			if m.life == Soldier.Life.HIDDEN:
				if m.hidden_reason == "tunnel_wait":
					inside += 1
				elif m.hidden_reason == "tunnel_travel":
					travelling += 1
		if not r.sent and alive > 0 and inside == alive:
			_cmd({"t": "tunnel_exit", "building": r.from, "exit": r.to})
			r.sent = true
			world.stat("ai_tunnel_trip")
		elif r.sent and inside == 0 and travelling == 0:
			roles[sid] = {"role": "idle", "t": world.time}
		elif world.time - float(r.t) > 60.0:
			if inside > 0:
				_cmd({"t": "tunnel_exit", "building": r.from, "exit": r.from})
			roles[sid] = {"role": "idle", "t": world.time}


func _centroid(sqs: Array) -> Vector3:
	var c := Vector3.ZERO
	for sq: Variant in sqs:
		c += sq.centroid()
	return c / maxf(1, sqs.size())


func _by_distance(sqs: Array, p: Vector3) -> Array:
	var arr := sqs.duplicate()
	arr.sort_custom(func(a: Variant, b: Variant) -> bool: return Defs.flat(a.centroid() - p).length() < Defs.flat(b.centroid() - p).length())
	return arr


func _pick_target() -> Structure:
	var front := _front_fob()
	var from: Vector3 = front.position if front else Vector3.ZERO
	var best: Structure = null
	var bd := 1e9
	for st in world.owned_structures:
		if st.skind != StructureKind.FOB or st.team == team or st.team < 0 or not st.built:
			continue
		var known: bool = ((st.seen_mask >> team) & 1) == 1 or st.completed_order <= 2
		if not known:
			continue
		var d: float = Defs.flat(st.position - from).length()
		if d < bd:
			bd = d
			best = st
	# their HQ: taking it wins the battle outright, but it sits at the back of
	# their ground with their reserves arriving at it, so it's the target only
	# when it's about as near as any base of theirs
	var hq: Structure = world.rules.depots[1 - team]
	if hq and not hq.gone and world.mission == null:
		var dh: float = Defs.flat(hq.position - from).length() * 1.15
		if dh < bd:
			bd = dh
			best = hq
	# a town of theirs is a softer target than a base, and worth as much to us
	for tn: Variant in world.rules.towns(1 - team):
		var d2: float = Defs.flat(tn.zone_c - from).length() * 0.8
		if d2 < bd:
			bd = d2
			best = tn
	return best


## Where to lay an ambush: a straight stretch of a road the enemy uses (his
## supply track, or the map's roads), between the fronts, with cover or
## concealment to lie in on one side, well clear of his bases and ours.
## [killing zone centre, along the road, towards the ambush line] or [].
func _ambush_site() -> Array:
	var enemy := 1 - team
	var front := _front_fob()
	if front == null:
		return []
	var ed := _enemy_dir()
	var best := []
	var bs := -1e9
	var polys: Array = (world.roads[enemy] as Array) + (world.roads[2] as Array)
	var supply_n := (world.roads[enemy] as Array).size()
	for pi in polys.size():
		var pl: PackedVector3Array = polys[pi]
		if pl.size() < 3:
			continue
		var walked := 0.0
		for i in range(1, pl.size() - 1):
			walked += Defs.flat(pl[i] - pl[i - 1]).length()
			if walked < 8.0:
				continue  # a candidate every 8 m or so
			walked = 0.0
			var p: Vector3 = pl[i]
			var ahead := Defs.flat(p - front.position).dot(ed)
			if ahead < 30.0 or ahead > 230.0:
				continue
			var a := _along_road(pl, i, -1, 18.0)
			var b := _along_road(pl, i, 1, 18.0)
			var along := Defs.flat(b - a)
			if along.length() < 30.0:
				continue
			along = along.normalized()
			# straight enough to see down: no sharp bend through the killing zone
			if Defs.flat(p - a).normalized().dot(Defs.flat(b - p).normalized()) < 0.9:
				continue
			var clear := true
			for f: Variant in world.rules.fobs(enemy) + world.rules.fobs(team):
				if Defs.flat(f.position - p).length() < 70.0:
					clear = false
					break
			for d: Variant in world.rules.depots:
				if d and Defs.flat(d.position - p).length() < 120.0:
					clear = false
			if not clear:
				continue
			var n := along.cross(Vector3.UP)
			for sgn: float in [-1.0, 1.0]:
				var side: Vector3 = n * sgn
				var lp: Vector3 = p + side * AmbushPlan.STANDOFF
				if not world.nav.walkable(lp):
					continue
				# concealment and cover along the line; our side of the road preferred
				var s := 0.0
				for k: float in [-12.0, 0.0, 12.0]:
					var q: Vector3 = lp + along * k
					s += (1.0 - world.terrain.concealment(q)) * 3.0 + float(world.terrain.cov[world.terrain.idx_of(q)]) * 0.6
				s += 2.0 if side.dot(-ed) > 0.0 else 0.0
				s += 3.0 if pi < supply_n else 0.0  # their trucks are sure to come down it
				s -= ahead * 0.01 + rng.randf() * 0.8
				if s > bs:
					bs = s
					best = [p, along, side]
	return best


## The point `dist` metres along the polyline from point i (dir -1 back, 1 on).
static func _along_road(pl: PackedVector3Array, i: int, dir: int, dist: float) -> Vector3:
	var d := 0.0
	var j := i
	while j + dir >= 0 and j + dir < pl.size():
		d += Defs.flat(pl[j + dir] - pl[j]).length()
		j += dir
		if d >= dist:
			break
	return pl[j]
