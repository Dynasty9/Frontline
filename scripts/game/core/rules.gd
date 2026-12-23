class_name Rules
extends RefCounted
## Game rules on the server: supply network + trucks, towns, unit cap,
## placement, FOB capture, prisoners and intel, fog of war and victory.

const VC := 16.0

var world: World
var depots: Array = [null, null]
var town_list: Array = []  # the supply dumps of the town and the villages (see MapGen._towns)
var _income: Array = [[], []]  # per side: [time, amount] of every load delivered, the last two minutes
var upgrades: Array = [{}, {}]
var fob_names_used: Array = [0, 0]
var fob_order := 0
var _t_vis := 0.0
var _t_sec := 0.0
var _resurvey_t := [0.0, 0.0]
var hq_priority := [0, 0]  # per side: towns behind the enemy (see hq_load)


var nuke: Nuke


func _init(w: World) -> void:
	world = w
	nuke = Nuke.new(w)


var support_ready := [{}, {}]  # per side: kind -> world time it is available again (none in the opening)


func support_left(team: int, kind: String) -> float:
	return float((support_ready[team] as Dictionary).get(kind, Defs.support_from(kind))) - world.time
var _support_q: Array = []  # [time, kind, team, pos, spread, back, called by] or, for a battery's round, [time, kind, team, aim, [range PE, deflection PE], back, called by, bias, splash]
var _battery_last: Dictionary = {}  # "team:kind" -> [where, when, aiming error] of that battery's last mission (FireMission.mission_bias)


## `fm`: for a battery (FireMission.BATTERIES), how to lay it: "sheaf" and,
## for a line, "to" where the line ends.
func call_support(peer: int, team: int, kind: String, pos: Vector3, dir := Vector3.ZERO, fm: Dictionary = {}) -> bool:
	if not Defs.SUPPORT.has(kind) or int(Defs.SUPPORT[kind].team) != team:
		return false
	var d: Dictionary = Defs.SUPPORT[kind]
	var need := tier_needed(team, kind)
	if need != "":
		notify(peer, team, "The %s needs %s researched first." % [String(d.name).to_lower(), need])
		return false
	var left := support_left(team, kind)
	if left > 0.0:
		notify(peer, team, "%s not ready yet (%ds)." % [d.name, int(left)])
		return false
	if not spend(team, pos, int(d.cost)):
		notify(peer, team, "Not enough supply for the %s (%d)." % [String(d.name).to_lower(), int(d.cost)])
		return false
	support_ready[team][kind] = world.time + float(d.cooldown)
	world.battle.spent(peer, team, int(d.cost))
	world.battle.support_called(peer, team, kind)
	if dir.length() < 0.1:
		dir = Vector3(0, 0, -1) if team == 0 else Vector3(0, 0, 1)
	_launch(kind, team, pos, Defs.flat(dir).normalized(), peer, fm)
	return true


## An observer setting off any support anywhere, for show (no side, no cost).
func demo_support(kind: String, pos: Vector3, dir: Vector3, fm: Dictionary = {}) -> void:
	if not Defs.SUPPORT.has(kind):
		return
	if dir.length() < 0.1:
		dir = Vector3(1, 0, 0)
	_launch(kind, -1, pos, Defs.flat(dir).normalized(), 0, fm)


## by: who called it (whose the kills are).
func _launch(kind: String, team: int, pos: Vector3, dir: Vector3, by := 0, fm: Dictionary = {}) -> void:
	pos.y = 0.0
	world.fx_event([Fx.SUPPORT, pos, float(Defs.SUPPORT[kind].get("r", 14.0))])
	world.stat("support_" + kind)
	var gr := Defs.grid_ref(pos)
	var foe := 1 - team if team >= 0 else -1
	var sd: Dictionary = Defs.SUPPORT[kind]
	var mk := String(sd.get("model", ""))
	var air_name := String(sd.name).get_slice(" ", 0) + " " + String(sd.name).get_slice(" ", 1)
	var warn: bool = not sd.get("quiet", false)
	match String(sd.get("fly", kind)):
		"recon":
			# a reconnaissance pass: in along the line and out the other side,
			# its camera (or the spotter's binoculars) sweeping a strip either side
			var leg := float(sd.get("leg", 420.0))
			var st0 := pos - dir * leg
			st0.y = maxf(world.terrain.landform.height(pos), world.terrain.landform.height(st0)) + float(sd.get("alt", 60.0))
			world.spawn("projectile", {"ptype": ProjectileKind.JET, "team": team, "pos": st0, "vel": dir * float(sd.get("speed", 90.0)), "target": pos, "fuse": 0.0, "thrower": 0, "mk": mk,
				"sight": float(sd.sight), "stay": leg})
			_sup_msg(team, foe, "%s inbound on %s. Watch the map." % [air_name, gr], "Enemy recon plane overhead. They've seen us." if warn else "", pos)
			return
		"watch":
			# an unarmed drone circling high over the spot, its camera on it
			world.spawn("projectile", {"ptype": ProjectileKind.AC130, "team": team, "pos": pos + Vector3(Projectile.AC_R, Projectile.AC_ALT, 0), "vel": Vector3.ZERO, "target": pos, "fuse": world.rng.randf() * TAU,
				"thrower": 0, "mk": mk, "guns": "none", "sight": float(sd.sight), "stay": float(sd.stay)})
			_sup_msg(team, foe, "%s on station over %s. Eyes on for %d seconds." % [air_name, gr, int(sd.stay)], "Enemy drone overhead!" if warn else "", pos)
			return
		"nuke":
			# a missile from far behind the lines, on everybody's radar (Nuke)
			nuke.launch(team, pos, dir, by)
			if team >= 0:
				world.send_msg(team, "alert", "%s launched on %s. Impact in %d seconds: get our men clear!" % [sd.name, gr, int(Nuke.FLIGHT)], pos)
			if foe >= 0:
				world.send_msg(foe, "alert", "NUCLEAR MISSILE LAUNCH! Impact at %s in %d seconds. Clear the area!" % [gr, int(Nuke.FLIGHT)], pos)
			if team < 0:
				world.send_msg(-1, "alert", "Nuclear missile inbound on %s." % gr, pos)
			return
		"drop":
			# a transport and its stick of paratroopers (Paradrop)
			Paradrop.launch(world, kind, team, pos, dir, by)
			_sup_msg(team, foe, "%s inbound, drop on %s. %s standing in the door." % [air_name, gr, String(Defs.SQUADS[String(sd.drop)].name)], "Enemy transport inbound!" if warn else "", pos)
			return
		"jet":
			var start := pos - dir * 330.0
			start.y = maxf(world.terrain.landform.height(pos), world.terrain.landform.height(start)) + Projectile.JET_ALT
			world.spawn("projectile", {"ptype": ProjectileKind.JET, "team": team, "pos": start, "vel": dir * 95.0, "target": pos, "fuse": float(sd.get("bombs", 4)), "thrower": 0, "by": by, "mk": mk})
			_sup_msg(team, foe, "%s inbound on %s." % [air_name, gr], "Enemy jet inbound!" if warn else "", pos)
			return
		"a10":
			var st := pos + dir * Projectile.A10_START
			st.y = maxf(world.terrain.landform.height(pos), world.terrain.landform.height(st)) + Projectile.A10_ALT
			world.spawn("projectile", {"ptype": ProjectileKind.A10, "team": team, "pos": st, "vel": dir * Projectile.A10_SPEED, "target": pos, "fuse": 0.0, "thrower": 0, "by": by, "mk": mk})
			_sup_msg(team, foe, "%s inbound, gun run on %s. Danger close!" % [air_name, gr], "Enemy jet, low! Get down!", pos)
			return
		"orbit":
			world.spawn("projectile", {"ptype": ProjectileKind.AC130, "team": team, "pos": pos + Vector3(Projectile.AC_R, Projectile.AC_ALT, 0), "vel": Vector3.ZERO, "target": pos, "fuse": world.rng.randf() * TAU,
				"thrower": 0, "by": by, "mk": mk, "guns": String(sd.get("guns", "ac130"))})
			_sup_msg(team, foe, "%s on station over %s. Thirty seconds of fire." % [air_name, gr], "Enemy aircraft overhead!", pos)
			return
	if sd.get("illum", false):
		# star shells from the battery behind the lines, a few seconds apart
		var back4 := (Vector3(0, 0, -1) if team == 1 else Vector3(0, 0, 1)) if team >= 0 else -dir
		for i in int(sd.get("rounds", 2)):
			_support_q.append([world.time + 2.0 + i * 5.0, "mortar_illum", team, pos, float(sd.r) * 0.6, back4 * 160.0, by])
		_sup_msg(team, foe, "Illumination going up over %s." % gr, "", pos)
		return
	if FireMission.BATTERIES.has(kind):
		_battery_mission(kind, team, foe, pos, dir, by, fm)


## A fire mission from one of the batteries behind our lines: each gun fires
## its rounds in volleys, laid in the sheaf asked for, all the rounds of a
## volley arriving together; the battery's aiming error is fresh on new
## ground and mostly gone on ground it has just fired on. The radio calls the
## shot and, five seconds out, the splash.
func _battery_mission(kind: String, team: int, foe: int, pos: Vector3, dir: Vector3, by: int, fm: Dictionary) -> void:
	var b: Dictionary = FireMission.BATTERIES[kind]
	var r := float(Defs.SUPPORT[kind].get("r", 14.0))
	# the guns are behind our own lines (an observer's show: behind the camera's run-in)
	var back := (Vector3(0, 0, 1) if team == 0 else Vector3(0, 0, -1)) if team >= 0 else -dir
	var gr := Defs.grid_ref(pos)
	var sheaf := String(fm.get("sheaf", b.sheaf))
	if kind == "barrage" and sheaf == FireMission.POINT:
		sheaf = FireMission.AREA  # (rockets can't be converged)
	var to: Vector3 = fm.get("to", pos) if fm.get("to", pos) is Vector3 else pos
	if sheaf == FireMission.LINE and Defs.flat(to - pos).length() < 2.0:
		to = pos + Vector3(-back.z, 0, back.x) * r  # (a line asked for with no length: across the line of fire)
	var guns := int(b.guns)
	var per := int(b.rounds)
	var n := guns * per
	var aims := FireMission.sheaf_points(sheaf, pos, to, n, r * 0.75, r * 2.8)
	var along := -back
	var key := "%d:%s" % [team, kind]
	var bias := FireMission.mission_bias(world.rng, _battery_last.get(key, []), pos, world.time, float(b.bias), along)
	_battery_last[key] = [pos, world.time, bias]
	var pe := Vector2(float(b.rpe), float(b.dpe))
	var first := world.time + 2.0
	var tof := float(b.tof)
	for i in n:
		# volley by volley: every gun's round of a volley lands within a second of the rest
		var t := first + float(i / guns) * float(b.volley) + float(i % guns) * float(b.get("ripple", 0.18)) + world.rng.randf() * 0.25
		_support_q.append([t, String(b.shell), team, aims[i], pe, back * 380.0, by, bias, tof, i == 0 and team >= 0])
	var sh := {FireMission.POINT: "converged", FireMission.LINE: "linear", FireMission.AREA: "open"}.get(sheaf, "open") as String
	_sup_msg(team, foe, String(b.shot) % [gr, n, sh, int(tof)],
		"Incoming %s!" % {"artillery": "artillery", "mortars": "mortars", "smoke": "mortars", "barrage": "rockets"}.get(kind, "artillery"), pos)


func _sup_msg(team: int, foe: int, mine: String, theirs: String, pos: Vector3) -> void:
	if team >= 0:
		world.send_msg(team, "info", mine, pos)
	else:
		world.send_msg(-1, "info", mine, pos)
	if foe >= 0 and theirs != "":
		world.send_msg(foe, "alert", theirs, pos)


func _support_tick() -> void:
	for i in range(_support_q.size() - 1, -1, -1):
		var q: Array = _support_q[i]
		if world.time < float(q[0]):
			continue
		_support_q.remove_at(i)
		var pt: String = q[1]
		var team: int = q[2]
		var pos: Vector3 = q[3]
		var back: Vector3 = q[5]
		var side := back.normalized().cross(Vector3.UP)
		var origin := pos + back + side * world.rng.randf_range(-40, 40)
		origin.y = 3.0
		var tgt: Vector3
		var t_total: float
		var splash := false
		if q.size() > 7:
			# a battery's round: its aim point, the battery's aiming error and the
			# gun's own dispersion, flown for the battery's time of flight
			tgt = FireMission.fall(world.rng, pos, -back, q[4] as Vector2, q[7] as Vector3)
			t_total = float(q[8]) + world.rng.randf_range(-0.2, 0.2)
			splash = bool(q[9])
		else:
			var rad: float = q[4]
			var a := world.rng.randf() * TAU
			var r := sqrt(world.rng.randf()) * rad
			tgt = pos + Vector3(cos(a) * r, 0.0, sin(a) * r)
			var speed: float = float({"grad": 140.0, "arty": 110.0}.get(pt, 60.0))
			t_total = (4.5 if pt != "arty" else 6.0) + Defs.flat(tgt - origin).length() / float(speed)
		if pt == "mortar_illum":
			tgt = world.flares.burst_point(tgt)  # (fuzed to burst high over the spot)
		world.spawn("projectile", {"ptype": pt, "team": team, "pos": origin, "origin": origin, "target": tgt, "T": t_total, "thrower": 0, "by": int(q[6]), "aim": pos, "splash": splash})
		if pt in ["mortar", "mortar_smoke", "mortar_illum", "arty"] and world.rng.randf() < 0.5:
			world.fx_event([Fx.FAR_SOUND, "mortar" if pt != "arty" else "cannon", -14.0, pos])


func tick(dt: float) -> void:
	if not _support_q.is_empty():
		_support_tick()
	nuke.tick(dt)
	_t_vis -= dt
	if _t_vis <= 0.0:
		_t_vis = 0.4
		var stamp := Time.get_ticks_usec() if world.measure_details else 0
		_visibility()
		if stamp:
			world.detail("rules visibility", stamp)
	_t_sec -= dt
	if _t_sec <= 0.0:
		_t_sec = 1.0
		_reserves()
		_hq_priority()
		_prisoners()
		_check_victory()
		var stamp := Time.get_ticks_usec() if world.measure_details else 0
		_danger_maps()
		if stamp:
			world.detail("rules danger", stamp)
	if world.mission == null:
		var stamp := Time.get_ticks_usec() if world.measure_details else 0
		_trucks(dt)  # (a mission's supply is what it's given)
		if stamp:
			world.detail("rules supply", stamp)


func random_name(team: int) -> String:
	var names: Array = Defs.NAMES[clampi(team, 0, 1)]
	return names[world.rng.randi() % names.size()]


func next_fob_name(team: int) -> String:
	var names: Array = Defs.FOB_NAMES[team]
	var n: String = names[fob_names_used[team] % names.size()]
	fob_names_used[team] += 1
	return n


## "" if the side may build `item` now, else the name of the step of the
## doctrine tree that unlocks it (Defs.UPGRADES).
func tier_needed(team: int, item: String) -> String:
	if team < 0 or team > 1:
		return ""
	return Defs.locked_by(team, item, upgrades[team].keys())


## May the side start researching `key` now: its own side's, not had yet,
## and everything it needs before it done.
func can_research(team: int, key: String) -> bool:
	if not Defs.UPGRADES.has(key) or has_upgrade(team, key) or not team in Defs.UPGRADES[key].teams:
		return false
	for r: Variant in Defs.requires_of(key):
		if not has_upgrade(team, String(r)):
			return false
	return true


func has_upgrade(team: int, key: String) -> bool:
	return team >= 0 and team <= 1 and upgrades[team].has(key)


func apply_upgrade(team: int, key: String) -> void:
	upgrades[team][key] = true
	for s in world.soldiers:
		if s.team != team:
			continue
		if key == "armor":
			s.base_hp *= 1.2
			s.max_hp *= 1.2
			s.hp *= 1.2
		elif key == "grenades" and not s.is_bearer():
			s.frags += 1
	var u: Dictionary = Defs.UPGRADES[key]
	var got := ""
	if u.has("unlocks"):
		var names := []
		for it: Variant in u.unlocks:
			names.append(Defs.item_name(String(it)))
		got = " Now available: %s." % ", ".join(names)
	world.send_msg(team, "info", "Research complete: %s.%s" % [u.name, got])


## Warnings go only to the human who caused them (AI commanders get none).
func notify(peer: int, _team: int, text: String) -> void:
	if peer > 0:
		world.send_msg_to(peer, "warn", text)


# --- economy ------------------------------------------------------------------------

func fobs(team: int, include_wrecked := true) -> Array:
	var out := []
	for st in world.fob_structures:
		if st.skind == StructureKind.FOB and st.team == team and st.built and (include_wrecked or not st.wrecked):
			out.append(st)
	return out


func nearest_fob(team: int, pos: Vector3) -> Structure:
	var best: Structure = null
	var bd := 1e9
	for f: Variant in fobs(team):
		var d: float = Defs.flat(f.position - pos).length() + (60.0 if f.wrecked else 0.0)
		if d < bd:
			bd = d
			best = f
	return best


func supply_total(team: int) -> int:
	var n := 0
	for f: Variant in fobs(team):
		n += int(f.supply)
	return n


## The towns and villages: all of them, or those a side holds.
func towns(team := -2) -> Array:
	if team == -2:
		return town_list
	var out := []
	for tn: Variant in town_list:
		if tn.team == team:
			out.append(tn)
	return out


## A load of supply reaching a FOB, for the side's income.
func note_income(team: int, amount: int) -> void:
	if team >= 0 and team <= 1:
		(_income[team] as Array).append([world.time, amount])


## Supply a minute reaching a side's FOBs, over the last two minutes.
func income(team: int) -> int:
	var l: Array = _income[team]
	while not l.is_empty() and world.time - float(l[0][0]) > 120.0:
		l.pop_front()
	var n := 0
	for it: Variant in l:
		n += int(it[1])
	return int(n * 60.0 / clampf(world.time, 30.0, 120.0))


## Pays for something built at pos: out of the nearest FOB that can cover it,
## or - the supply network moving stock about - out of several, nearest first.
func spend(team: int, pos: Vector3, amount: int) -> bool:
	var arr := []
	var total := 0
	for f: Variant in fobs(team, false):
		arr.append([Defs.flat(f.position - pos).length(), f])
		total += int(f.supply)
	if total < amount:
		return false
	arr.sort_custom(func(a: Variant, b: Variant) -> bool: return a[0] < b[0])
	for it: Variant in arr:
		if it[1].supply >= amount:
			it[1].supply -= amount
			it[1].net_dirty = true
			return true
	var left := amount
	for it: Variant in arr:
		var take := mini(left, int(it[1].supply))
		if take <= 0:
			continue
		it[1].supply -= take
		it[1].net_dirty = true
		left -= take
		if left <= 0:
			break
	return true


func refund(team: int, pos: Vector3, amount: int) -> void:
	var f := nearest_fob(team, pos)
	if f:
		f.supply += amount
		f.net_dirty = true


func cap(team: int) -> int:
	return Defs.BASE_CAP + Defs.CAP_PER_FOB * fobs(team, false).size()


func used(team: int) -> int:
	return used_by_side()[team] if team == 0 or team == 1 else 0


## What each side has in the field, counted against its cap, in one pass.
func used_by_side() -> PackedInt32Array:
	var n := PackedInt32Array([0, 0])
	for s in world.soldiers:
		var team := s.team
		if team < 0 or team > 1:
			continue
		var life := s.life
		if life != Soldier.Life.ALIVE and life != Soldier.Life.DOWNED and not (life == Soldier.Life.HIDDEN and s.hidden_reason in ["tent", "tunnel_wait", "tunnel_travel"]):
			continue
		if not s.is_bearer():
			n[team] += 1
	for v in world.vehicles:
		if v.team == 0 or v.team == 1:
			n[v.team] += int(v.vdef.cap)
	return n


func has_cap(team: int, n: int) -> bool:
	return used(team) + n <= cap(team)


# --- placement ----------------------------------------------------------------------

func try_place(peer: int, team: int, kind: String, pos: Vector3, yaw: float, sqs: Array, assign := true, size := Vector3.ZERO) -> Structure:
	if not Defs.BUILDINGS.has(kind):
		return null
	var def: Dictionary = Defs.BUILDINGS[kind]
	if not team in def.teams:
		return null
	var bay := 0
	if kind in ["mg_nest", "hmg_nest"]:
		var spot := TrenchSpots.trench_mount_spot(world, pos, yaw)
		if not spot.is_empty():
			pos = spot.pos
			yaw = float(spot.yaw)
			bay = 1
	var err := world.placement_error(team, kind, pos, yaw)
	if err != "":
		notify(peer, team, err)
		return null
	if not spend(team, pos, int(def.cost)):
		notify(peer, team, "Not enough supply at a nearby FOB for %s (%d)." % [def.name, def.cost])
		return null
	world.battle.spent(peer, team, int(def.cost))
	var props := {"skind": kind, "team": team, "owner": peer, "pos": pos, "yaw": yaw, "built": false, "progress": 0.0}
	if kind == "field_bridge":
		# a Bailey launched across (the Coalition's) or a pontoon bridge
		# floated across (the Rebels'), from bank to bank
		var sp := BuildSites.field_bridge_span(world, pos, yaw)
		var v := BridgeModels.BAILEY if team == 0 else BridgeModels.PONTOON
		pos = sp[0]
		# (launched from the bank our side holds: its near end, -z, toward our FOBs)
		var out := Defs.dir_of(yaw) * (float(sp[1]) * 0.5)
		var near := INF
		var far := INF
		for f: Variant in fobs(team, false):
			near = minf(near, Defs.flat(f.position - (pos + out)).length())
			far = minf(far, Defs.flat(f.position - (pos - out)).length())
		if far < near:
			yaw = wrapf(yaw + PI, -PI, PI)
			props["yaw"] = yaw
		props["skind"] = "bridge"
		props["variant"] = v
		props["size"] = Vector3(BridgeModels.HALF_WIDTH[v] * 2.0, 0.0, float(sp[1]))
	if kind == "stone_ford":
		# (laid on the ford nearest the click, square across the stream)
		var sf := BuildSites.stone_ford_at(world, pos)
		pos = sf[0]
		yaw = sf[1]
		props["yaw"] = yaw
		props["size"] = Vector3(float(Defs.BUILDINGS.stone_ford.size.x), 0.6, float(sf[2]))
	pos.y = world.terrain.landform.height(pos) if world.terrain != null else 0.0
	props["pos"] = pos
	if size != Vector3.ZERO:
		props["size"] = size
	if kind == "fob":
		props["sname"] = next_fob_name(team)
	if bay == 1:
		props["variant"] = 1
	var st: Structure = world.spawn("structure", props)
	if not assign:
		return st
	var builders := sqs
	if builders.is_empty():
		var bd := 1e9
		for sq: Variant in world.squads.values():
			if not world.can_command_unit(peer, sq.team, sq.owner) or sq.order == SquadOrder.BUILD:
				continue
			var eng := false
			for m: Variant in sq.members:
				if m.udef.get("engineer", false):
					eng = true
			if not eng:
				continue
			var d: float = Defs.flat(sq.centroid() - pos).length()
			if d < bd:
				bd = d
				builders = [sq]
	world.take_command(peer, builders, [])
	for sq: Variant in builders:
		sq.order_work(st)
	return st


## Best spot for a mortar to shell: clusters of spotted enemies (ideally dug
## in) and enemy emplacements, never too close to our own troops.
func mortar_target(team: int, from: Vector3, rmin: float, rmax: float) -> Vector3:
	var best := Vector3.INF
	var bs := 6.0
	for s in world.soldiers:
		if s.team == team or s.team < 0 or s.life != Soldier.Life.ALIVE or not s.visible_to_team(team):
			continue
		var d: float = Defs.flat(s.position - from).length()
		if d < rmin or d > rmax:
			continue
		var n := 0
		var danger := false
		for o in world.soldiers_near(s.position, 12.0):
			if o.life != Soldier.Life.ALIVE:
				continue
			if o.team == team:
				if Defs.flat(o.position - s.position).length() < 8.0:
					danger = true
					break
				continue
			if Defs.flat(o.position - s.position).length() < 6.0:
				n += 1
		if danger:
			continue
		var sc := n * 6.0 + (8.0 if s.mounted else 0.0) + (4.0 if s.at_cover else 0.0) - d * 0.02
		if sc > bs:
			bs = sc
			best = s.position
	for st in world.owned_structures:
		if st.team == team or st.team < 0 or not st.built or not st.skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.MORTAR_PIT, StructureKind.AT_POST, StructureKind.BUNKER, StructureKind.WATCHTOWER]:
			continue
		if ((st.seen_mask >> team) & 1) == 0:
			continue
		var d2: float = Defs.flat(st.position - from).length()
		if d2 < rmin or d2 > rmax:
			continue
		var sc2 := 16.0 - d2 * 0.02
		if sc2 > bs:
			bs = sc2
			best = st.position
	return best


# --- buildings / network ------------------------------------------------------------

func on_built(st: Structure) -> void:
	world.battle.built(st)
	match st.skind:
		StructureKind.FOB:
			fob_order += 1
			world.stat("fob_built")
			st.completed_order = fob_order
			rebuild_network(st.team)
			world.send_msg(st.team, "info", "FOB %s completed! Unit cap +%d and a supply road is being laid." % [st.sname, Defs.CAP_PER_FOB], st.position)
		StructureKind.MEDIC_TENT:
			st.bearer_t = 0.0
			world.send_msg(st.team, "info", "Medic tent ready. Stretcher bearers are standing by.")
		_ when st.skind in Structure.LINE_WORKS:
			pass
		_:
			world.send_msg(st.team, "info", "%s completed." % st.display_name())


func on_fob_changed(team: int) -> void:
	rebuild_network(team)


func register_start_fob(f: Structure) -> void:
	fob_order += 1
	f.completed_order = fob_order


func rebuild_network(team: int) -> void:
	var depot: Structure = depots[team]
	if depot == null:
		return
	var list := fobs(team)
	list.sort_custom(func(a: Variant, b: Variant) -> bool: return a.completed_order < b.completed_order)
	var nodes := [depot]
	var polys := []
	for f: Variant in list:
		var best: Structure = depot
		var bd := 1e9
		for n: Variant in nodes:
			var d: float = Defs.flat(n.position - f.position).length()
			if d < bd:
				bd = d
				best = n
		f.supply_parent = best
		var start := best.position + Defs.flat(f.position - best.position).normalized() * (best.radius * 0.6)
		var path := world.nav.find_path(start, f.position, true)
		var poly := PackedVector3Array()
		poly.append(world.nav.nearest_walkable(start, true))
		poly.append_array(path)
		f.road = poly
		_bulldoze(poly)
		polys.append(poly)
		nodes.append(f)
	for tn: Variant in town_list:
		if tn.team == team:
			_town_road(tn, polys)
	world.set_roads(team, polys)


## The road a town's lorry takes to its holder's nearest working FOB.
func _town_road(tn: Structure, polys: Array) -> void:
	var best: Structure = null
	var bd := 1e9
	for f: Variant in fobs(tn.team, false):
		var d: float = Defs.flat(f.position - tn.position).length()
		if d < bd:
			bd = d
			best = f
	tn.supply_parent = best
	tn.road = PackedVector3Array()
	if best == null:
		tn.supply_status = "No FOB"
		return
	var start := world.nav.nearest_walkable(tn.exit_pos(), true)
	var path := world.nav.find_path(start, best.position, true)
	if path.is_empty():
		tn.supply_status = "No road"
		return
	var poly := PackedVector3Array()
	poly.append(start)
	poly.append_array(path)
	tn.road = poly
	_bulldoze(poly)
	polys.append(poly)
	if tn.supply_status in ["No FOB", "No road"]:
		tn.supply_status = "OK"


## Clears a lorry's road of the scenery in its way. A long road has a hundred
## stretches and more, and in town each has a hundred walls round it, nearly
## all of them clear of it: so the hash is read here, each piece asked first
## what rules it out soonest, rather than every stretch's neighbours being
## listed (World.structures_near) and then looked through.
##
## Every road a side has is laid again whenever its network changes (a town
## taken, a FOB built or lost), and most of each runs by the same turning
## points as before. A stretch cleared once stays clear: scenery doesn't walk
## onto it, it can only be put there (rubble from a house that came down, a
## wall thrown by a blast), and whatever is put anywhere is listed in the
## index again. So a stretch is looked over again only if something has been
## listed since in a cell it looked in (World._shash_filed_at); looking over
## them all was half of the frame in which a town changed hands.
func _bulldoze(poly: PackedVector3Array) -> void:
	var cell := World.SCELL
	var hash_cells := world._shash
	var filed_at := world._shash_filed_at
	var hit: Array[Structure] = []
	var standing: RefCounted = world.combat.standing if world.combat != null else null
	if _cleared.size() > 8192:
		_cleared.clear()
	for i in range(poly.size() - 1):
		var a := Defs.flat(poly[i])
		var b := Defs.flat(poly[i + 1])
		var mid := (a + b) * 0.5
		var r := poly[i].distance_to(poly[i + 1]) * 0.5 + 4.0
		var x0 := floori((mid.x - r) / cell)
		var x1 := floori((mid.x + r) / cell)
		var z0 := floori((mid.z - r) / cell)
		var z1 := floori((mid.z + r) / cell)
		var stretch := AABB(poly[i], poly[i + 1])  # (the two ends, as the key)
		var known: Variant = _cleared.get(stretch)
		if known != null:
			var since: int = known
			var clear := true
			for x in range(x0, x1 + 1):
				for z in range(z0, z1 + 1):
					if int(filed_at.get(Vector2i(x, z), 0)) > since:
						clear = false
			if clear:
				continue
		_cleared[stretch] = world._shash_filed
		hit.clear()
		if standing != null:
			# The native copy of the index names only what reaches the
			# stretch's round, in the order the cells below would come to it
			# (each once): a town's streets hold a hundred walls a cell, and
			# reading each one's place here was most of the clearing.
			for st: Structure in standing.near(mid.x, mid.z, r, cell):
				if st.team >= 0 or not st.smashable or st.gone:
					continue
				var at := Vector3(st.position.x, 0.0, st.position.z)
				if at.distance_to(mid) <= r + st.radius and Defs.dist_point_segment(at, a, b) < 2.6 + st.foot.length() * 0.5:
					hit.append(st)
			for st: Structure in hit:
				world.despawn(st)
			continue
		for x in range(x0, x1 + 1):
			for z in range(z0, z1 + 1):
				var here: Variant = hash_cells.get(Vector2i(x, z))
				if here == null:
					continue
				for st: Structure in here:
					if st.team >= 0 or not st.smashable or st.gone:
						continue
					var at := Vector3(st.position.x, 0.0, st.position.z)
					if at.distance_to(mid) <= r + st.radius and Defs.dist_point_segment(at, a, b) < 2.6 + st.foot.length() * 0.5:
						hit.append(st)
		for st in hit:
			world.despawn(st)  # (one found in two cells goes once)


## Stretches of road cleared (_bulldoze), by their two ends: World._shash_filed
## as each was looked over.
var _cleared := {}


func route_to(f: Structure) -> PackedVector3Array:
	var chain := []
	var cur: Structure = f
	var guard := 0
	while cur and cur.skind == StructureKind.FOB and guard < 24:
		chain.push_front(cur)
		cur = cur.supply_parent
		guard += 1
	var out := PackedVector3Array()
	if cur == null or cur.skind != StructureKind.DEPOT:
		return out
	for c: Variant in chain:
		var leg: PackedVector3Array = c.road
		# Each FOB's road runs from just outside the one before it, and that
		# one's own road ends at its near side: put end to end, the two were
		# joined by a straight line through the FOB, and a lorry for a FOB
		# further up the chain drove through the one on the way (and back),
		# or stuck in its walls. It goes round by the way a vehicle can.
		if not out.is_empty() and not leg.is_empty() and not world.nav.can_step(out[out.size() - 1], leg[0], true):
			out.append_array(world.nav.find_path(out[out.size() - 1], leg[0], true))
		out.append_array(leg)
	return out


func _poly_len(poly: PackedVector3Array) -> float:
	var n := 0.0
	for i in range(poly.size() - 1):
		n += poly[i].distance_to(poly[i + 1])
	return n


## HQ's lorries: one to each FOB on a fixed schedule (Defs.HQ_TRUCK_EVERY), not
## as fast as it can turn round - a start FOB that happens to sit next to HQ
## used to be fed three times as fast as one a hundred metres off, and that
## seed's battle was decided by the map. A long road still costs: a lorry that
## isn't back in time holds up the next.
func _trucks(dt: float) -> void:
	for tn: Variant in town_list:
		_town_truck(tn, dt)
	for t in 2:
		_resurvey_t[t] = float(_resurvey_t[t]) - dt
	for st in world.fob_structures:
		if st.skind != StructureKind.FOB or not st.built or st.team < 0:
			continue
		if st.truck and st.truck.gone:
			st.truck = null
		st.truck_t -= dt
		if st.truck or st.truck_t > 0.0:
			continue
		var route := route_to(st)
		if (route.size() < 2 or st.road.size() < 2) and float(_resurvey_t[st.team]) <= 0.0 and String(world.settings.get("scenario", "")) == "":
			# a road that couldn't be laid (the ground still being surveyed when
			# the battle began, or a way since cleared) is tried again. Not in a
			# test scenario: it's a set piece, and lorries driving into it from
			# the first seconds would change the fight it was built to show
			_resurvey_t[st.team] = 20.0
			rebuild_network(st.team)
			world.stat("road_resurveyed")
			route = route_to(st)
		if route.size() < 2:
			st.truck_t = 8.0
			if OS.has_environment("FL_DEBUG_ECON"):
				print("ECON t=%.0f team=%d no road to %s" % [world.time, st.team, st.sname])
			continue
		var v: Vehicle = world.spawn("vehicle", {"vkind": "truck", "team": st.team, "owner": -1 - st.team, "pos": route[0], "yaw": Defs.yaw_of(route[1] - route[0])})
		v.route = route
		v.route_i = 1
		v.dest_fob = st
		v.cargo = hq_load(st.team)
		st.truck = v
		st.truck_t = Defs.HQ_TRUCK_EVERY
		st.supply_status = "Truck en route"
		if OS.has_environment("FL_DEBUG_ECON"):
			print("ECON t=%.0f team=%d truck to %s route=%.0fm load=%d" % [world.time, st.team, st.sname, _poly_len(route), v.cargo])


## A town's own lorry takes what's in its dump to the holder's nearest FOB
## once there's a load worth the drive (or the dump is full), and comes back
## for the next.
func _town_truck(tn: Structure, dt: float) -> void:
	if tn.team < 0:
		return
	if tn.truck and tn.truck.gone:
		tn.truck = null
	if tn.truck:
		return
	tn.truck_t -= dt
	if tn.truck_t > 0.0:
		return
	var k := clampi(tn.variant, 0, 1)
	var f := tn.supply_parent
	if f == null or f.gone or f.team != tn.team or tn.road.size() < 2:
		tn.truck_t = 8.0
		return
	if tn.supply < float(Defs.TOWN_LOAD[k]) and tn.supply < float(Defs.TOWN_STOCK[k]) - 1.0:
		tn.truck_t = 3.0
		return
	var load_v := mini(int(tn.supply), int(Defs.TOWN_LOAD[k]) * 2)
	tn.supply -= load_v
	tn.net_dirty = true
	var route := tn.road
	var v: Vehicle = world.spawn("vehicle", {"vkind": "truck", "team": tn.team, "owner": -1 - tn.team, "pos": route[0], "yaw": Defs.yaw_of(route[1] - route[0])})
	v.route = route
	v.route_i = 1
	v.dest_fob = f
	v.src_town = tn
	v.cargo = load_v
	tn.truck = v
	tn.supply_status = "Truck en route"
	world.stat("town_truck_sent")


func truck_arrived(v: Vehicle) -> void:
	var f := v.dest_fob
	var load_v: int = v.cargo if v.cargo > 0 else Defs.SUPPLY_PER_TRUCK[v.team]
	load_v = int(round(load_v * ai_supply(v.team)))
	v.cargo = 0
	if f and not f.gone and f.team == v.team:
		f.supply += load_v
		world.stat("town_truck_delivered" if v.src_town else "truck_delivered")
		world.battle.delivered(v.team, load_v)
		f.net_dirty = true
		if v.src_town:
			if not v.src_town.gone and v.src_town.truck == v:
				v.src_town.supply_status = "OK"
		else:
			f.supply_status = "OK"
		note_income(v.team, load_v)
		if OS.has_environment("FL_DEBUG_ECON"):
			print("ECON t=%.0f team=%d delivered %d to %s%s" % [world.time, v.team, load_v, f.sname, (" from " + v.src_town.sname) if v.src_town else ""])
		world.fx_event([Fx.DELIVER, f.position + Vector3(0, 4, 0), load_v, v.team])


func truck_home(v: Vehicle) -> void:
	if v.src_town:
		var tn := v.src_town
		if not tn.gone and tn.truck == v:
			tn.truck = null
			tn.truck_t = 4.0
		world.despawn(v)
		return
	var f := v.dest_fob
	if f and not f.gone:
		f.truck = null
		f.truck_t = maxf(f.truck_t, 4.0)
	world.despawn(v)


func truck_lost(v: Vehicle) -> void:
	if v.src_town:
		var tn := v.src_town
		if not tn.gone and tn.truck == v:
			tn.truck = null
			tn.truck_t = 20.0
			tn.supply_status = "Truck destroyed"
		world.stat("truck_lost")
		var lost := (" with %d supply aboard!" % v.cargo) if v.cargo > 0 else "."
		world.send_msg(v.team, "alert", "The supply truck from %s was destroyed at %s%s" % [tn.sname, Defs.grid_ref(v.position), lost], v.position)
		return
	var f := v.dest_fob
	if f and not f.gone:
		f.truck = null
		f.truck_t = maxf(f.truck_t, 28.0)
		f.supply_status = "Truck destroyed"
		world.stat("truck_lost")
		world.send_msg(v.team, "alert", "Supply truck to FOB %s destroyed at %s! The road is being ambushed." % [f.sname, Defs.grid_ref(v.position)], v.position)


func truck_blocked(v: Vehicle) -> void:
	if v.src_town:
		var tn := v.src_town
		if not tn.gone and tn.truck == v and tn.supply_status != "Road blocked":
			tn.supply_status = "Road blocked"
			world.send_msg(v.team, "alert", "The road from %s is blocked at %s!" % [tn.sname, Defs.grid_ref(v.position)], v.position)
		return
	var f := v.dest_fob
	if f and not f.gone and f.supply_status != "Road blocked":
		f.supply_status = "Road blocked"
		world.send_msg(v.team, "alert", "Supply road to FOB %s is blocked at %s!" % [f.sname, Defs.grid_ref(v.position)], v.position)


func capture_fob(f: Structure, new_team: int) -> void:
	var old := f.team
	world.stat("fob_captured")
	var burnt := _fire_the_dump(f)
	world.battle.fob_captured(f, new_team)
	f.team = new_team
	f.owner_peer = -1 - new_team
	f.supply_parent = null
	f.road = PackedVector3Array()
	f.truck = null
	f.truck_t = 6.0
	f.supply_status = "OK"
	f.queue.clear()
	f.net_dirty = true
	world.push_props(f, {"team": new_team, "owner": f.owner_peer})
	var burn_note := (" The garrison burnt %d supply as it fell back; %d is ours." % [burnt, int(f.supply)]) if burnt > 0 else ""
	world.send_msg(new_team, "info", "We captured %s!%s" % [f.display_name(), burn_note], f.position)
	world.send_msg(old, "alert", "We lost %s!%s" % [f.display_name(), (" The garrison burnt %d supply before it fell." % burnt) if burnt > 0 else ""], f.position)
	rebuild_network(old)
	rebuild_network(new_team)
	_check_victory()


## A wrecked FOB shelled flat (Structure._razed): gone, as if it had been
## taken, but nobody gets its dump. (f has already been despawned.)
func fob_razed(f: Structure, old: int) -> void:
	world.battle.fob_razed(f, old)
	world.send_msg(old, "alert", "FOB %s has been razed to the ground! Everything in its dump is lost." % f.sname, f.position)
	world.send_msg(1 - old, "info", "The enemy's FOB %s has been razed." % f.sname, f.position)
	rebuild_network(old)
	_check_victory()


## A side's HQ overrun (Structure._hq_tick): the battle is over.
func capture_hq(hq: Structure, taker: int) -> void:
	world.stat("hq_captured")
	world.battle.hq_captured(hq, taker)
	world.send_msg(taker, "info", "We've taken the enemy HQ!", hq.position)
	world.send_msg(hq.team, "alert", "Our HQ has fallen!", hq.position)
	if world.mission == null:
		world.declare_winner(taker)


## A town or village changes hands: its flag comes down, whatever is in the
## dump goes with it, and its lorry now drives for the new holder.
func capture_town(tn: Structure, new_team: int) -> void:
	var old := tn.team
	world.stat("town_captured")
	if old >= 0:
		_fire_the_dump(tn)
	world.battle.town_captured(tn, new_team)
	tn.team = new_team
	tn.owner_peer = -1 - new_team
	tn.supply_parent = null
	tn.road = PackedVector3Array()
	tn.truck = null
	tn.truck_t = 6.0
	tn.supply_status = "OK"
	tn.net_dirty = true
	world.push_props(tn, {"team": new_team, "owner": tn.owner_peer})
	if old >= 0:
		rebuild_network(old)
	rebuild_network(new_team)
	var what := "town" if tn.variant == 1 else "village"
	var txt := "We hold %s." % tn.sname
	if int(tn.supply) > 0:
		txt += " %d supply in its dump is ours." % int(tn.supply)
	if tn.supply_parent:
		txt += " Its trucks will run to FOB %s." % tn.supply_parent.sname
	else:
		txt += " There's no FOB to truck its supply to."
	world.send_msg(new_team, "info", txt, tn.zone_c)
	if old >= 0:
		world.send_msg(old, "alert", "We lost %s! The enemy holds the %s." % [tn.sname, what], tn.zone_c)
	else:
		world.send_msg(1 - new_team, "info", "The enemy has taken the %s of %s." % [what, tn.sname], tn.zone_c)


## A dump about to fall: its holders burn what they can't carry off, so the
## winner of a fight takes half of it, not all - taking ground pays, but a
## side that loses a base doesn't also hand over everything it had saved.
func _fire_the_dump(st: Structure) -> int:
	var burnt := int(st.supply * (1.0 - Defs.CAPTURE_KEEP))
	if burnt > 0:
		st.supply -= burnt
		st.net_dirty = true
		world.stat("dump_burnt")
	return burnt


## How much of a lorry's load reaches a side its AI commander runs alone: a
## little less for a recruit, a little more for a veteran (Defs.AI_LEVELS;
## the menu says so). A side with a player on it gets its loads as they are,
## whoever fights beside him.
func ai_supply(team: int) -> float:
	var ai := false
	for c: Variant in world.commanders:
		if c.team == team:
			ai = true
	if not ai:
		return 1.0
	for id: Variant in Net.players:
		if int(Net.players[id].get("team", -1)) == team:
			return 1.0
	return float(Defs.AI_LEVELS[Defs.ai_level_of(world.settings, team)].supply)


## A load from HQ: bigger for a side that holds fewer towns and villages
## than the enemy, as HQ sends its stocks where the front is giving way.
## The side ahead loses nothing; the side behind can buy its way back in.
func hq_load(team: int) -> int:
	return int(round(float(Defs.SUPPLY_PER_TRUCK[team]) * (1.0 + Defs.HQ_PRIORITY * float(hq_priority[team]))))


## How many towns or villages a side is behind by (0 to Defs.HQ_PRIORITY_MAX),
## which sets its HQ loads; told to the side whenever it changes.
func _hq_priority() -> void:
	if world.mission != null or town_list.is_empty():
		return
	for t in 2:
		var behind := clampi(towns(1 - t).size() - towns(t).size(), 0, Defs.HQ_PRIORITY_MAX)
		var was := int(hq_priority[t])
		if behind == was:
			continue
		hq_priority[t] = behind
		if behind > was:
			world.stat("hq_priority_up")
		var pc := int(round(Defs.HQ_PRIORITY * behind * 100.0))
		if behind > 0:
			world.send_msg(t, "info", "The enemy holds more of the country: HQ is sending us bigger loads (+%d%% supply a lorry)." % pc)
		else:
			world.send_msg(t, "info", "We hold our share of the country again: HQ's loads are back to normal.")


func _check_victory() -> void:
	if world.winner >= 0 or world.time < 10.0 or world.mission != null:
		return
	for t in 2:
		if fobs(t).is_empty():
			world.declare_winner(1 - t)
			return


# --- squads --------------------------------------------------------------------------

func spawn_squad(key: String, team: int, owner: int, pos: Vector3, dest := Vector3.INF) -> Squad:
	var def: Dictionary = Defs.SQUADS[key]
	var sq := world.new_squad(team, owner, key)
	var face := Vector3.FORWARD if team == 0 else Vector3.BACK
	if dest != Vector3.INF and Defs.flat(dest - pos).length() > 1.0:
		face = Defs.flat(dest - pos).normalized()
	var i := 0
	for ut: Variant in def.members:
		var off := Vector3((i % 3 - 1) * 1.4, 0, (i / 3) * 1.4)
		var p := world.nav.nearest_walkable(pos + off)
		var s: Soldier = world.spawn("soldier", {"utype": ut, "team": team, "owner": owner, "pos": p, "yaw": Defs.yaw_of(face), "squad": sq.sid, "name": random_name(team)})
		sq.add(s)
		i += 1
	sq.order_pos = pos
	sq.facing = face
	if dest != Vector3.INF:
		sq.order_move(dest, face, 0)
	return sq


func rejoin_squad(s: Soldier) -> void:
	var owner := s.owner_peer
	if owner > 0 and not Net.players.has(owner):
		owner = world.players.acting_owner(owner, s.team)
		s.owner_peer = owner
		world.push_props(s, {"owner": owner})
	var best: Squad = null
	var bd := 90.0
	for sq: Variant in world.squads.values():
		if sq.owner != owner or sq.team != s.team or sq.members.size() >= 6:
			continue
		var d: float = Defs.flat(sq.centroid() - s.position).length()
		if d < bd:
			bd = d
			best = sq
	if best == null:
		best = world.new_squad(s.team, owner, "rifle_squad" if s.team == 0 else "fighter_cell")
		best.order_pos = s.position
	best.add(s)
	s.hold_pos = best.order_pos if Defs.flat(best.order_pos - s.position).length() < 40.0 else s.position
	s.at_cover = false
	s.next_cover_eval = 0.0
	if Defs.flat(s.hold_pos - s.position).length() > 3.0:
		s.go_to(s.hold_pos, "slot", 0)


func find_casualty(team: int, pos: Vector3, r: float) -> Soldier:
	var best: Soldier = null
	var bd := r
	for s in world.soldiers:
		if s.team != team or s.is_bearer() or s.stretcher_claimed or not s.carried_by.is_empty() or s.dragged_by:
			continue
		var d: float = Defs.flat(s.position - pos).length()
		if s.life == Soldier.Life.DOWNED and world.time - s.downed_t > 6.0 and s.rescue_claimed == null:
			d -= 30.0
		elif s.life == Soldier.Life.DEAD and world.time - s.dead_t < 240.0:
			pass
		else:
			continue
		if d < bd:
			bd = d
			best = s
	return best


func fpv_target(team: int, pos: Vector3, r: float) -> Entity:
	var best: Entity = null
	var bs := -1e9
	for v in world.vehicles:
		if v.team == team or v.team < 0 or not (v.visible_to_team(team) or Defs.flat(v.position - pos).length() < 150.0):
			continue
		var d: float = Defs.flat(v.position - pos).length()
		if d > r:
			continue
		var sc := 120.0 - d * 0.2 + (40.0 if v.vdef.armor >= 2 else 0.0)
		if sc > bs:
			bs = sc
			best = v
	for s in world.soldiers:
		if s.team == team or s.team < 0 or s.life != Soldier.Life.ALIVE or s.is_bearer() or not (s.visible_to_team(team) or Defs.flat(s.position - pos).length() < 150.0):
			continue
		var d: float = Defs.flat(s.position - pos).length()
		if d > r or d < 25.0:
			continue
		var n := 0
		for o in world.soldiers_near(s.position, 5.0):
			if o.team == s.team and o.life == Soldier.Life.ALIVE:
				n += 1
		var sc2 := n * 12.0 - d * 0.15 + (25.0 if s.mounted else 0.0)
		if n < 2 and not s.mounted:
			continue
		if sc2 > bs:
			bs = sc2
			best = s
	return best


# --- tunnels -------------------------------------------------------------------------

func tunnel_exit(st: Structure, ex: Structure, peer: int) -> void:
	if st.skind != StructureKind.TUNNEL or ex.skind != StructureKind.TUNNEL or not ex.built or ex.team != st.team:
		return
	var dist := Defs.flat(ex.position - st.position).length()
	var tt := 1.0 if st == ex else 3.0 + dist / (28.0 if has_upgrade(st.team, "deep_tunnels") else 14.0)
	var moved := 0
	for s: Variant in st.inside.duplicate():
		if s.gone or not world.can_command_unit(peer, s.team, s.owner_peer):
			continue
		s.hidden_reason = "tunnel_travel"
		s.hidden_t = tt + world.rng.randf() * 1.5
		s.task_pos = ex.position + Vector3(world.rng.randf_range(-3, 3), 0, world.rng.randf_range(-3, 3))
		if s.squad:
			world.take_command(peer, [s.squad], [])
			s.squad.order_pos = ex.position
		moved += 1
	if moved > 0:
		world.send_msg(st.team, "info", "%d soldiers moving through the tunnels to %s." % [moved, Defs.grid_ref(ex.position)])


# --- prisoners & intel -----------------------------------------------------------------

var _reserve_t := [0.0, 0.0]


## HQ reserves: a side that is down to its last few soldiers, or outnumbered
## Defs.RESERVE_ODDS to one, gets a free squad from HQ now and then, so one
## lost clash doesn't end the battle on the spot.
func _reserves() -> void:
	if String(world.settings.get("scenario", "")) != "" or world.mission != null or world.time < 120.0:
		return
	for t in 2:
		if world.time < float(_reserve_t[t]) or depots[t] == null or depots[t].gone:
			continue
		var alive := [0, 0]
		for sl in world.soldiers:
			if sl.team >= 0 and sl.team <= 1 and sl.life == Soldier.Life.ALIVE and not sl.is_bearer():
				alive[sl.team] += 1
		if alive[t] >= 6 and alive[t] * Defs.RESERVE_ODDS >= alive[1 - t]:
			continue
		_reserve_t[t] = world.time + 75.0
		# to the side's first commander still in the battle (or the AI)
		var owner := -1 - t
		for id: Variant in Net.players:
			if int(Net.players[id].team) == t:
				owner = int(id)
				break
		var hq: Structure = depots[t]
		var fwd := Vector3.FORWARD if t == 0 else Vector3.BACK
		spawn_squad("rifle_squad" if t == 0 else "fighter_cell", t, owner, hq.position + fwd * 14.0, hq.position + fwd * 22.0)
		world.send_msg(t, "info", "Reserves have arrived at HQ.", hq.position)


func _prisoners() -> void:
	for s in world.soldiers:
		if s.gone:
			continue
		match s.life:
			Soldier.Life.SURRENDER:
				if not _captor_ok(s):
					_seek_captor(s)
			Soldier.Life.CAPTIVE:
				if not _captor_ok(s):
					s.captor = null
					s.life = Soldier.Life.SURRENDER
					s.stop_moving()
				else:
					_due_intel(s, 10.0, "march")
			Soldier.Life.HIDDEN:
				if s.hidden_reason == "interrogation" or s.hidden_reason == "held":
					_due_intel(s, 7.0, s.hidden_reason)


## A man who gave up with nobody holding him: freed if a friend is at his
## side, else the nearest enemy who can take him walks him off.
func _seek_captor(s: Soldier) -> void:
	s.captor = null
	if _friend_near(s, 6.0):
		_free(s)
		return
	var c := _find_captor(s)
	if c == null:
		return
	if world.mission != null and Defs.flat(_prison_dest(c.team, s.position).position - s.position).length() > 200.0:
		# in a mission the nearest FOB is likely the far end of the map:
		# nobody leaves the fight to walk him there; he sits it out
		return
	s.captor = c
	SoldierCaptivity.start_captor(c, s)


## A prisoner with something left to tell gives one piece every `gap` seconds.
func _due_intel(s: Soldier, gap: float, how: String) -> void:
	if s.intel_left > 0 and world.time > s.intel_t:
		s.intel_left -= 1
		s.intel_t = world.time + gap
		_give_intel(s, how)


func _captor_ok(s: Soldier) -> bool:
	var c := s.captor
	return c != null and not c.gone and c.life == Soldier.Life.ALIVE and c.task == SoldierTask.CAPTOR and c.task_ent == s


func _friend_near(s: Soldier, r: float) -> bool:
	for o in world.soldiers_near(s.position, r):
		if o != s and o.team == s.team and o.life == Soldier.Life.ALIVE and not o.is_bearer():
			return true
	return false


func _find_captor(s: Soldier) -> Soldier:
	var best: Soldier = null
	var bd := 35.0
	for o in world.soldiers_near(s.position, 35.0):
		if o.team == s.team or o.team < 0 or o.life != Soldier.Life.ALIVE or o.task != "" or o.is_bearer() or o.wdef.is_empty():
			continue
		var d: float = Defs.flat(o.position - s.position).length()
		if d < bd:
			bd = d
			best = o
	return best


func _free(s: Soldier) -> void:
	s.life = Soldier.Life.ALIVE
	s.act = Soldier.Act.IDLE
	s.wdef = Defs.WEAPONS.get(s.udef.weapon, {})
	if not s.wdef.is_empty():
		s.mag = int(s.wdef.mag)
		s.reserve = int(s.wdef.mag)
	s.say("Thanks! Get me out of here!", true)
	world.stat("prisoner_freed")
	world.send_msg(s.team, "info", "%s has been freed!" % s.sname, s.position)
	rejoin_squad(s)


func _prison_dest(team: int, pos: Vector3) -> Structure:
	var best: Structure = null
	var bd := 1e9
	for st in world.owned_structures:
		if st.team != team or not st.built:
			continue
		var ok: bool = st.skind == StructureKind.FOB or (team == Defs.REBELS and st.skind == StructureKind.TUNNEL)
		if not ok:
			continue
		var d: float = Defs.flat(st.position - pos).length() - (40.0 if st.skind == StructureKind.TUNNEL else 0.0)
		if d < bd:
			bd = d
			best = st
	if best == null:
		best = depots[team]
	return best


func take_prisoner(p: Soldier, c: Soldier) -> void:
	world.battle.prisoner(p, c)
	p.life = Soldier.Life.CAPTIVE
	world.stat("prisoner_taken")
	p.captor = c
	var dest := _prison_dest(c.team, p.position)
	p.prison_dest = dest
	p.go_to(dest.position, "prison", 0)
	if c.team == Defs.ARMY:
		p.intel_left = 3
		p.intel_t = world.time + 6.0
	world.send_msg(c.team, "info", "%s took a prisoner. Escorting him to %s." % [c.sname, dest.display_name()], p.position)


func prisoner_arrived(p: Soldier) -> void:
	var c := p.captor
	p.captor = null
	if c and not c.gone and c.task == SoldierTask.CAPTOR:
		c._return_to_hold()
	var dest := p.prison_dest
	if dest and dest.skind == StructureKind.TUNNEL:
		p.intel_left = 4
		p.intel_t = world.time + 4.0
		p.hide_in("interrogation", 34.0, dest)
		world.send_msg(dest.team, "intel", "Prisoner %s has been taken into the tunnels for interrogation." % p.sname)
	else:
		p.hide_in("held", 8.0 + p.intel_left * 10.0, dest)
	world.send_msg(p.team, "alert", "%s has been taken prisoner by the enemy." % p.sname)


func prisoner_done(p: Soldier) -> void:
	world.despawn(p)


func _give_intel(p: Soldier, mode: String) -> void:
	var about := p.team
	var to_team := 1 - p.team
	var facts := []
	var fl := fobs(about)
	for f: Variant in fl:
		var n := 0
		for s in world.soldiers_near(f.position, 25.0):
			if s.team == about and s.life == Soldier.Life.ALIVE:
				n += 1
		facts.append(["fob%d" % f.eid, "%s at %s has %d supply and %d men guarding it." % [f.display_name(), Defs.grid_ref(f.position), int(f.supply), n], f.position])
	for st in world.owned_structures:
		if st.team != about or not st.built:
			continue
		var f := nearest_fob(about, st.position)
		var where := ("%s of %s" % [Defs.compass(f.position, st.position), f.display_name()]) if f and Defs.flat(f.position - st.position).length() < 80.0 else ("at " + Defs.grid_ref(st.position))
		match st.skind:
			StructureKind.MG_NEST:
				facts.append(["mg%d" % st.eid, "There's an MG nest %s." % where, st.position])
			StructureKind.HMG_NEST:
				facts.append(["hm%d" % st.eid, "There's a .50 cal %s. Don't go near it." % where, st.position])
			StructureKind.MORTAR_PIT:
				facts.append(["mp%d" % st.eid, "Our mortars are dug in %s." % where, st.position])
			StructureKind.BUNKER:
				facts.append(["bk%d" % st.eid, "There's a bunker %s." % where, st.position])
			StructureKind.AT_POST:
				facts.append(["at%d" % st.eid, "An anti-tank post covers the approach %s." % where, st.position])
			StructureKind.TRENCH:
				facts.append(["tr%d" % st.eid, "The trenches are %s." % where, st.position])
			StructureKind.WATCHTOWER:
				facts.append(["wt%d" % st.eid, "We have a watchtower %s." % where, st.position])
			StructureKind.MINES:
				facts.append(["mn%d" % st.eid, "There are mines at %s. Watch your step." % Defs.grid_ref(st.position), st.position])
			StructureKind.TUNNEL:
				facts.append(["tn%d" % st.eid, "One of the tunnel entrances is at %s." % Defs.grid_ref(st.position), st.position])
			StructureKind.BARRACKS, StructureKind.FACTORY:
				if not st.queue.is_empty():
					facts.append(["pq%d_%s" % [st.eid, st.queue[0].item], "They're making %s at the %s %s." % [Defs.item_name(String(st.queue[0].item)), st.display_name().to_lower(), where], st.position])
			StructureKind.MEDIC_TENT:
				facts.append(["mt%d" % st.eid, "Our medic tent is %s." % where, st.position])
	for f: Variant in fl:
		if f.truck and not f.truck.gone:
			facts.append(["tr%d" % f.truck.eid, "A supply truck is driving to %s right now. It's at %s." % [f.display_name(), Defs.grid_ref(f.truck.position)], f.truck.position])
	for tn: Variant in towns(about):
		facts.append(["tn%d" % tn.eid, "We hold %s. There's %d supply in the dump there." % [tn.sname, int(tn.supply)], tn.zone_c])
		if tn.truck and not tn.truck.gone:
			facts.append(["tt%d" % tn.truck.eid, "A truck is bringing supply from %s. It's at %s." % [tn.sname, Defs.grid_ref(tn.truck.position)], tn.truck.position])
	var men := 0
	var veh := 0
	for s in world.soldiers:
		if s.team == about and s.life == Soldier.Life.ALIVE and not s.is_bearer():
			men += 1
	for v in world.vehicles:
		if v.team == about and v.vkind != "truck":
			veh += 1
	facts.append(["army", "We've only got about %d men and %d vehicles left." % [men, veh], null])
	for c: Variant in world.commanders:
		if c.team == about and c.attack_target and not c.attack_target.gone:
			facts.append(["plan%d" % c.attack_target.eid, "They're planning to hit %s." % c.attack_target.display_name(), c.attack_target.position])
	var given: Array = p.get_meta("given", [])
	var pool := []
	for fct: Variant in facts:
		if not fct[0] in given:
			pool.append(fct)
	if pool.is_empty():
		pool = facts
	var pick: Array = pool[world.rng.randi() % pool.size()]
	world.stat("intel")
	given.append(pick[0])
	p.set_meta("given", given)
	var openers := ["Okay, okay! ", "Please... ", "I'll talk! ", "Fine. ", "Don't hurt me! ", ""]
	var tag := "Interrogation" if mode == "interrogation" else "Prisoner"
	world.send_msg(to_team, "intel", "[%s] %s: \"%s%s\"" % [tag, p.sname, openers[world.rng.randi() % openers.size()], pick[1]], pick[2])


# --- danger maps (tactical pathing) -------------------------------------------------------

## For each side, how hard every 16 m cluster is covered by enemies it can see.
## Careful moves (and every retreat) route around the hot clusters.
func _danger_maps() -> void:
	var nav: Nav = world.nav
	if nav == null or nav.hnav_i == null:
		return
	var costs := HNav.native_costs()
	for t in 2:
		# A soldier, vehicle or building has a fixed, integral reach and
		# weight. Keep the order of addition when passing them all at once.
		var threats := PackedVector4Array()
		for s in world.soldiers:
			if s.team == t or s.team < 0 or s.life != Soldier.Life.ALIVE or not s.visible_to_team(t):
				continue
			var w := 2.0 if s.utype in Soldier.MG_TYPES else 1.0
			var at := s.position
			threats.append(Vector4(at.x, at.z, 42.0, w))
		for v in world.vehicles:
			if v.team == t or v.team < 0 or v.is_auto() or not v.visible_to_team(t):
				continue
			var at := v.position
			threats.append(Vector4(at.x, at.z, 60.0, 3.0 if v.vdef.get("cannon", false) else 2.0))
		for st in world.owned_structures:
			if st.team == t or st.team < 0 or not st.built or not ((st.seen_mask >> t) & 1):
				continue
			if st.skind in [StructureKind.MG_NEST, StructureKind.HMG_NEST, StructureKind.BUNKER, StructureKind.AT_POST]:
				var at := st.position
				threats.append(Vector4(at.x, at.z, 55.0, 3.0))
		var dm := PackedFloat32Array()
		var hot := PackedInt32Array()
		if costs:
			var field: Array = costs.threat_map(threats, HNav.NC, HNav.C, MapDims.HALF)
			dm = field[0]
			hot = field[1]
		else:
			dm.resize(HNav.NC * HNav.NC)
			for p in threats:
				_threat(dm, hot, Vector3(p.x, 0, p.y), p.z, p.w)
		# a nuclear strike coming down, or the ground it has poisoned: as bad as it gets
		for z: Array in nuke.zones:
			_threat(dm, hot, z[0], float(z[1]) + 15.0, 8.0)
		# (the rest of the map is nought, which needs no cap; the graphs
		# look only at the clusters hot now or last time)
		for i in hot:
			dm[i] = minf(dm[i], 4.0)
		nav.hnav_i.set_danger(t, dm, hot)
		nav.hnav_v.set_danger(t, dm, hot)
		nav.hnav_t.set_danger(t, dm, hot)


## Adds a threat's weight to the clusters within r of p (more nearer it), and
## puts each cluster it is the first to reach on `hot`.
func _threat(dm: PackedFloat32Array, hot: PackedInt32Array, p: Vector3, r: float, w: float) -> void:
	var cs := float(HNav.C)
	var hh := MapDims.HALF
	var x0 := clampi(floori((p.x + hh - r) / cs), 0, HNav.NC - 1)
	var x1 := clampi(floori((p.x + hh + r) / cs), 0, HNav.NC - 1)
	var z0 := clampi(floori((p.z + hh - r) / cs), 0, HNav.NC - 1)
	var z1 := clampi(floori((p.z + hh + r) / cs), 0, HNav.NC - 1)
	# (the cells' centres and the distance in the vector's own precision, as
	# a Vector3 with its height left out would give them: the map comes out
	# bit for bit the same)
	var at := Vector2(p.x, p.z)
	var nc := HNav.NC
	for cz in range(z0, z1 + 1):
		var row := cz * nc
		var z := cz * cs - hh + cs * 0.5
		for cx in range(x0, x1 + 1):
			var d := (Vector2(cx * cs - hh + cs * 0.5, z) - at).length()
			if d < r:
				var ci := row + cx
				if dm[ci] == 0.0:
					hot.append(ci)
				dm[ci] += w * (1.0 - 0.5 * d / r)


# --- fog of war ------------------------------------------------------------------------

var marks := [[], []]  # per side: what its recon flights photographed a moment ago, Vector4(x, z, r, until)
var sighted := [{}, {}]  # per side: eid -> [entity, where, when] for every enemy it has seen (the intel picture)


## A patch of ground a recon flight has just photographed: it goes on showing
## for a few seconds after the aircraft has gone by.
func add_mark(team: int, p: Vector3, r: float, linger: float) -> void:
	if team >= 0 and team <= 1:
		(marks[team] as Array).append(Vector4(p.x, p.z, r, world.time + linger))
		world.stat("recon_photo")


## What the native search is told of a unit (SideSight's marks).
const VIS_LIT := 1  # lit, or it has just fired: seen in the dark as far as by day
const VIS_FLIES := 2  # no net hides it
const VIS_OWN := 4  # side 0's own (side 1's: twice that)


## Who sees whom. Every unit is put to every eye of the other side at once,
## in one native call a side (SideSight.seen), as there are some hundred
## thousand pairs in a big battle; then each unit takes what it was given.
func _visibility() -> void:
	var own := [[], []]  # each side's buildings (the map's own - houses, trees, walls - see nothing)
	var units: Array[Entity] = []
	units.append_array(world.soldiers)
	units.append_array(world.vehicles)
	units.append_array(world.drones)
	for st in world.owned_structures:
		if st.team == 0 or st.team == 1:
			own[st.team].append(st)
		if st.team >= 0:
			units.append(st)
	_look_at(units)
	var seen: Array[PackedByteArray] = []
	for t in 2:
		var mk: Array = marks[t]
		for i in range(mk.size() - 1, -1, -1):
			if (mk[i] as Vector4).w < world.time:
				mk.remove_at(i)
		_dims.clear()
		var obs := Vision.observers(world, t, mk, own[t], _dims if world.dark else (null as Variant))
		seen.append(_seen_by(t, obs, PackedFloat64Array(_dims)))
	var by_0 := seen[0]
	var by_1 := seen[1]
	# Soldiers are first in units. Each belongs to at most one enemy's
	# intel picture in a two-sided battle. Keep unusual teams on _vis_ent.
	var count := world.soldiers.size()
	for i in count:
		var s := world.soldiers[i]
		var side := s.team
		if side != 0 and side != 1:
			_vis_ent(s, by_0[i], by_1[i])
			continue
		var other := 1 - side
		var seen_by := by_1[i] if side == 0 else by_0[i]
		var mask := 1 << side
		if seen_by == 2 and (s.vis_mask & (1 << other)) == 0:
			_picked_out(s)
		if seen_by != 0 and s.life != Soldier.Life.HIDDEN:
			mask = 3
		if mask != s.vis_mask:
			s.vis_mask = mask
			s.net_dirty = true
		if mask == 3 and s.life == Soldier.Life.ALIVE:
			_note_sighting(s, other)
	for i in range(count, units.size()):
		_vis_ent(units[i], by_0[i], by_1[i])
	if OS.has_environment("FL_DEBUG_VISION"):
		_debug_vision()


var _dbg_vis_t := 0.0


## FL_DEBUG_VISION: every two seconds, what each side has eyes on.
func _debug_vision() -> void:
	if world.time < _dbg_vis_t:
		return
	_dbg_vis_t = world.time + 2.0
	var line := "VISION t=%.0f" % world.time
	for t in 2:
		var air := 0
		for p in world.projectiles:
			if p.team == t and p.ptype in [ProjectileKind.JET, ProjectileKind.A10, ProjectileKind.AC130]:
				air += 1
		var sees := 0
		for e: Variant in world.soldiers + world.vehicles:
			if e.team >= 0 and e.team != t and ((e.vis_mask >> t) & 1) == 1 and (not (e is Soldier) or e.life == Soldier.Life.ALIVE):
				sees += 1
		var towers := 0
		for st in world.owned_structures:
			if st.team == t and st.skind == StructureKind.WATCHTOWER and st.manned:
				towers += 1
		line += "  | %s: eyes=%d aircraft=%d photos=%d manned_towers=%d sees=%d intel=%d" % [Defs.TEAM_NAMES[t], Vision.eyes(world, t, marks[t]).size(), air, (marks[t] as Array).size(), towers, sees, (sighted[t] as Dictionary).size()]
	print(line)


var _dims: Array = []  # (each eye's night share, filled by Vision.observers)


## At night: whether this can be seen as far as by day - it's in a flare's
## light, or it has just fired (a muzzle flash shows a long way in the dark).
func seen_in_dark(e: Entity) -> bool:
	if e is Structure:
		return true  # (a building doesn't creep about: its bulk shows against the sky)
	if e is Soldier and world.time - (e as Soldier).last_shot_t < Defs.NIGHT_FLASH:
		return true
	if e is Vehicle and ((e as Vehicle).is_air() or world.time - (e as Vehicle).last_fire_t < Defs.NIGHT_FLASH):
		return true  # (and an aircraft is heard long before it's seen, and its sensors, not eyes, are what count)
	return world.flares.lit(e.position)


# what SideSight is asked of, unit by unit (see _look_at)
var _vis_at := PackedVector3Array()
var _vis_mid := PackedVector3Array()
var _vis_hide := PackedFloat64Array()
var _vis_marks := PackedByteArray()


## Notes where each unit is and what there is to see of it, for _seen_by.
func _look_at(units: Array[Entity]) -> void:
	var n := units.size()
	_vis_at.resize(n)
	_vis_mid.resize(n)
	_vis_hide.resize(n)
	_vis_marks.resize(n)
	var dark: bool = world.dark
	for i in n:
		var e := units[i]
		var hide := 1.0
		var mark := VIS_OWN << e.team if e.team == 0 or e.team == 1 else 0
		if e is Soldier:
			if (e as Soldier).udef.get("ghillie", false):
				hide = (e as Soldier).hide_k()  # (a sniper's pair in their ghillies: it takes a close look)
		elif e is Vehicle and (e as Vehicle).is_air():
			mark |= VIS_FLIES
		if dark and seen_in_dark(e):
			mark |= VIS_LIT
		_vis_at[i] = e.position
		_vis_mid[i] = e.center_point()
		_vis_hide[i] = hide
		_vis_marks[i] = mark


## What side `t` sees of the units noted (_look_at) with these eyes: 0 not
## seen, 1 seen, 2 seen only for being lit in the dark. Under a camouflage net
## it takes a closer look (half the range) to make a unit out.
func _seen_by(t: int, eyes: PackedVector4Array, nights: PackedFloat64Array) -> PackedByteArray:
	var g := world.terrain
	var hills := PackedFloat32Array() if g.landform.heights.is_empty() else g.dh  # (as TerrainMap.ray_ground)
	return SideSight.seen(t, eyes, nights, _vis_at, _vis_mid, _vis_hide, _vis_marks, VC, g.netted,
			hills, g.trench, g.landform.peak + 0.6, world, g.high_ground())


func _picked_out(e: Entity) -> void:
	world.stat("seen_by_flare" if world.flares.lit(e.position) else "seen_firing")  # (picked out of the dark)


## A unit takes what each side sees of it (_seen_by).
func _vis_ent(e: Entity, by_0: int, by_1: int) -> void:
	var m := 1 if e.team == 0 or by_0 > 0 else 0
	if e.team == 1 or by_1 > 0:
		m |= 2
	if by_0 == 2 and e.vis_mask & 1 == 0:
		_picked_out(e)
	if by_1 == 2 and e.vis_mask & 2 == 0:
		_picked_out(e)
	var est := e as Structure
	var es := e as Soldier
	var ev := e as Vehicle
	if est and est.skind == StructureKind.MINES:
		m = 1 << e.team
	elif es and es.life == Soldier.Life.HIDDEN and e.team >= 0:
		m = 1 << e.team
	elif ev and world.time < ev.radar_t:
		m |= ev.radar_mask  # (an aircraft on the other side's radar: AirDefence)
	if m != e.vis_mask:
		e.vis_mask = m
		e.net_dirty = true
	if e.team >= 0 and (ev or (es and es.life == Soldier.Life.ALIVE)):
		# what each side has seen, and where: the intel picture it keeps
		for t in 2:
			if t != e.team and ((m >> t) & 1) == 1:
				_note_sighting(e, t)
	if est:
		var sm: int = e.seen_mask | m
		if sm != e.seen_mask:
			e.seen_mask = sm
			e.net_dirty = true


func _note_sighting(e: Entity, t: int) -> void:
	var sg: Variant = sighted[t].get(e.eid)
	if sg == null:
		sighted[t][e.eid] = [e, e.position, world.time]
	else:
		sg[1] = e.position
		sg[2] = world.time


# --- HUD summary -------------------------------------------------------------------------

## Each side's summary for its players' maps, or {} for a side whose summary
## nobody gets (`everyone`: both, whoever is looking).
func team_summary(everyone := false) -> Array:
	var out := []
	var read := 3 if everyone else sides_read()
	var in_field := used_by_side() if read != 0 else PackedInt32Array()
	for t in 2:
		if (read >> t) & 1 == 0:
			_sightings(t, {}, false)
			out.append({})
			continue
		var fl := []
		var sup := 0
		for f: Variant in fobs(t):
			var status: String = "Wrecked" if f.wrecked else f.supply_status
			fl.append([f.eid, f.sname, int(f.supply), status])
			sup += int(f.supply)
		# every squad's current orders, for the map graphics: sid -> [order, where, facing, order number]
		var sq := {}
		for s: Variant in world.squads.values():
			if s.team != t or not s.has_alive_members():
				continue
			var pl: Variant = null
			if s.plan != null:
				var role := "assault"
				for e: Variant in s.plan.support:
					if e.sq == s and int(e.team) < 0:
						role = "support"
				pl = s.plan.info() + [role]
			var shown: String = s.shown_order if s.shown_order != "" else ("defend" if not s.then_defend.is_empty() and s.order == SquadOrder.MOVE else ("bound" if s.technique == "bound" else s.order))
			sq[s.sid] = [shown, s.order_pos, s.facing, s.order_n, pl, int(s.morale) if s.morale >= 0.0 else -1, s.drill, s.vet, roundi(Veterancy.progress(s.vet_xp) * 100.0)]
		# intelligence: every enemy the team knows about, freshest report each
		var telling: Array[Squad] = []
		for s: Squad in world.squads.values():
			if s.team == t and not s.known.is_empty():
				telling.append(s)
		var intel := reported(telling, world.time)
		# and everything the side's eyes have seen - its towers, drones and
		# recon flights as much as its men - where it was last seen
		_sightings(t, intel, true)
		var il := intel.values()
		if il.size() > 80:
			il.sort_custom(func(a: Array, b: Array) -> bool: return a[2] < b[2])
			il = il.slice(0, 80)
		# the towns held: [eid, name, in the dump, status, supply a minute, the FOB its trucks run to]
		var tl := []
		for tn: Variant in town_list:
			if tn.team == t:
				var to: String = tn.supply_parent.sname if tn.supply_parent and not tn.supply_parent.gone else ""
				tl.append([tn.eid, tn.sname, int(tn.supply), tn.supply_status, int(round(tn.town_rate())), to])
		out.append({"supply": sup, "units": in_field[t], "cap": cap(t), "fobs": fl, "up": upgrades[t].keys(), "sup": (support_ready[t] as Dictionary).duplicate(), "sq": sq, "intel": il,
			"marks": (marks[t] as Array).duplicate(), "towns": tl, "inc": income(t),
			"dg": world.delegation.summary(t) if world.delegation else [], "nk": nuke.summary()})
	return out


## The sides whose summary somebody gets, a bit each: those the players are on,
## both for an observer or a recording, and both on a host with a window of its
## own (its map can show either). In a solo battle, simulated in a process of
## its own, that leaves out the AI's side, whose summary was never sent.
func sides_read() -> int:
	if world.has_view or world.recording:
		return 3
	var read := 1 << world.local_team if world.local_team >= 0 else 0
	for p: int in world.ready_peers:
		var view := world.replication.view_of(p)
		if view < 0:
			return 3
		read |= 1 << view
	return read


## What side `t`'s eyes have seen: whoever has fallen, gone or not been seen for
## 90 s is forgotten (whether or not anyone is shown the rest: the battle asks
## `sighted` too), and when it's `shown` the others are added to `intel`, where
## no squad has a fresher report.
func _sightings(t: int, intel: Dictionary, shown: bool) -> void:
	var sg: Dictionary = sighted[t]
	for id: Variant in sg.keys():
		var it: Array = sg[id]
		var age: float = world.time - float(it[2])
		if age > 90.0 or not is_instance_valid(it[0]):
			sg.erase(id)
			continue
		var e: Entity = it[0]
		var man := e as Soldier
		if e.gone or (man != null and man.life != Soldier.Life.ALIVE):
			sg.erase(id)
			continue
		if not shown or age < 2.0 or (intel.has(id) and float(intel[id][2]) <= age):
			continue  # in sight right now (drawn as itself), or a squad has a fresher report
		var v := e as Vehicle
		intel[id] = [it[1], String(MapSymbols.vehicle_symbol(v.vkind)[0]) if v != null else "inf", age]


## Every enemy these squads of one side have had word of in the last 90 s, as
## the map shows them: eid -> [where, what kind, how long ago], the freshest
## report of each. (The squads know most of the same enemies: the freshest
## reports are found first, natively, from the squads' flat copies of what they
## know, and only those few are looked at. A man's or a vehicle's reports all
## name the same one, so whether he still counts is the same for each.)
static func reported(squads: Array[Squad], now: float) -> Dictionary:
	var ids: Array[PackedInt64Array] = []
	var times: Array[PackedFloat64Array] = []
	for s in squads:
		if s._tp_stale:
			s._copy_contacts()
		ids.append(s._tp_id)
		times.append(s._tp_t)
	var intel := {}
	var fresh := SideIntel.freshest(ids, times, now, 90.0)
	for q in range(0, fresh.size(), 2):
		var by := squads[fresh[q]]
		var i := fresh[q + 1]
		if not is_instance_valid(by._tp_e[i]):
			continue
		var e := by._tp_e[i]
		var man := e as Soldier
		if e.gone or (man != null and man.life != Soldier.Life.ALIVE):
			continue
		var kind := "inf"
		if man == null:
			var v := e as Vehicle
			if v != null:
				kind = String(MapSymbols.vehicle_symbol(v.vkind)[0])
			elif e is Structure:
				kind = "post"
		intel[by._tp_id[i]] = [by._tp_pos[i], kind, now - by._tp_t[i]]
	return intel
