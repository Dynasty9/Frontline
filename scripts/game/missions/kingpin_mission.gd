class_name KingpinMission
extends MissionScript
## A night raid on a house in the town: a checkpoint on the main street, a
## breach, a high-value target, and a run back to the vehicles.


func setup(d: MissionDirector) -> void:
	var f := d.feat
	var w := d.world
	var town: Vector3 = f.town
	# the main street: the road that runs furthest north and south through the town
	var main := PackedVector3Array()
	var span := 0.0
	for pl: Variant in w.roads[2]:
		var a: PackedVector3Array = pl
		var zmin := 1e9
		var zmax := -1e9
		var near_town := false
		for p in a:
			zmin = minf(zmin, p.z)
			zmax = maxf(zmax, p.z)
			if Defs.flat(p - town).length() < 60.0:
				near_town = true
		if near_town and zmax - zmin > span:
			span = zmax - zmin
			main = a
	main = _resample(main, 4.0)
	# the target house: a whole one in the north of the town, off the main street
	var want := town + Vector3(18, 0, -55)
	var hs := _houses(w, want, 60.0)
	var hv: Vector3 = hs[0].position if not hs.is_empty() else want
	var street := _nearest(Array(main), hv)
	var south := Vector3(0, 0, 1)
	var cp := _nearest(Array(main), hv + south * 75.0)
	var start := _nearest(Array(main), hv + south * 220.0)
	ctx = {"hv": hv, "cp": cp, "start": start, "street": street}
	d.focus = start + south * 12.0
	d.focus_yaw = Defs.yaw_of(-south)
	# the raid
	d.squad("rifle_squad", start + Vector3(8, 0, 0), start + Vector3(8, 0, -4))
	d.squad("rifle_squad", start + Vector3(-8, 0, 0), start + Vector3(-8, 0, -4))
	d.squad("mg_team", start + south * 6.0, start + south * 2.0)
	var vh := []
	for i in 2:
		var v := d.vehicle("hunter_hmg", _walk(d, start + south * (16.0 + i * 12.0)), Defs.yaw_of(-south), d.side, d.next_owner())
		v.order_stop()
		vh.append(v)
	ctx.vh = vh
	# the checkpoint: sandbags and a burnt-out car across the street, a cell and a PKM
	var sd := Vector3(1, 0, 0)
	for k in 3:
		d.mg._try("sandbags", TrenchNet.snap_pos(cp + sd * ((k - 1) * 4.4) + south * 2.0), 0.0, d.foe)
	d.mg._try("wreck", cp + sd * 8.0 - south * 3.0, 0.4, -1, {"variant": 1})
	d.enemy("fighter_cell", cp - south * 4.0).order_defend(cp, south)
	d.enemy("rpg_team", cp - south * 8.0 - sd * 9.0).order_defend(cp - south * 4.0 - sd * 9.0, south)
	# and a gun in a house looking down the street behind it
	var watch := _houses(w, (cp + hv) * 0.5, 30.0)
	var wp: Vector3 = watch[0].position if not watch.is_empty() else (cp + hv) * 0.5 + sd * 12.0
	d.enemy("pkm_team", wp).order_defend(wp, south)
	# the house: his bodyguard inside and next door, and the man himself
	var guard := d.enemy("fighter_cell", hv)
	guard.order_defend(hv, south)
	var hvt: Soldier = w.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe), "pos": _walk(d, hv), "yaw": 0.0,
		"squad": guard.sid, "name": "Commander Rashid Kassem"})
	guard.add(hvt)
	ctx.hvt = hvt
	# the drone comes on station two minutes in
	_support(d, ["greyhawk"], 260.0)
	w.rules.support_ready[d.side]["greyhawk"] = w.time + 120.0
	d.after(120.0, func() -> void: d.radio("Overlord: Greyhawk is on station over the town. Call it in if you need it."))

	d.add("checkpoint", "Clear the checkpoint", "clear", {"pos": cp, "r": 24.0})
	d.add("hvt", "Kill or capture Commander Kassem", "destroy", {"eids": [hvt.eid], "pos": hv})
	d.add("exfil", "Break contact: return to the insertion point", "extract", {"pos": start, "r": 30.0, "frac": 0.75})
	d.add("hunters", "Keep an extraction Hunter intact", "protect", {"eids": [vh[0].eid, vh[1].eid], "need": 1, "optional": true})
	d.start("hunters")
	d.radio("Overlord: Kassem is in the house at %s. Checkpoint on the main street first. Quiet as you can." % Defs.grid_ref(hv), hv)
	d.start("checkpoint", func() -> void:
		d.radio("Overlord: Checkpoint down. The house is seventy metres up the street, doors barred. Breach it.", hv)
		d.start("hvt", func() -> void: _out(d))
		_watch(d))


func _watch(d: MissionDirector) -> void:
	if not _active(d, "hvt"):
		return
	var h: Variant = ctx.hvt
	if is_instance_valid(h) and d.alive(h.eid):
		var o := d.obj("hvt")
		if h.visible_to_team(d.side) and Defs.flat(h.position - (o.pos as Vector3)).length() > 20.0:
			o.pos = h.position
			d.dirty = true
			if d.world.time - float(ctx.get("target_report", -30.0)) >= 20.0:
				ctx.target_report = d.world.time
				d.radio("Assault team: Kassem is moving! Last seen at %s. Cut him off before he reaches another block." % Defs.grid_ref(h.position), h.position)
		elif not h.visible_to_team(d.side) and not ctx.get("house_searched", false) and Defs.flat(h.position - (ctx.hv as Vector3)).length() > 20.0 and d.afoot_in(ctx.hv, 12.0) > 0:
			ctx.house_searched = true
			d.radio("Assault team: No sign of Kassem at the house. Search the surrounding streets; keep the Hunters covering the way out.", ctx.hv)
	d.after(2.0, func() -> void: _watch(d))


func _out(d: MissionDirector) -> void:
	d.radio("Overlord: Jackpot, Kassem is down. The whole town is waking up: back to the insertion point, now!", ctx.start)
	d.deadline = d.world.time + 150.0
	d.deadline_text = "The Rebels have cut the road out of town."
	d.dirty = true
	d.start("exfil", func() -> void: d.win("Kassem is off the board and the raid is out of the town."))
	d.after(60.0, func() -> void: d.radio("Overlord: Ninety seconds to get clear. Break contact and cover each other as you withdraw.", ctx.start))
	d.after(120.0, func() -> void: d.radio("Overlord: Thirty seconds. All surviving teams back to the insertion point, now!", ctx.start))
	# everyone in town comes running, and two technicals from the north
	var north := Vector3(0, 0, -1)
	var hv: Vector3 = ctx.hv
	for i in 2:
		var q := d.enemy("fighter_cell", hv + north * 90.0 + Vector3(i * 30.0 - 15.0, 0, 0))
		q.order_assault(ctx.cp + Vector3(i * 14.0 - 7.0, 0, 0), -north)
	d.after(25.0, func() -> void:
		for i in 2:
			var t := d.vehicle("technical", _walk(d, hv + north * 140.0 + Vector3(i * 14.0, 0, 0)), Defs.yaw_of(-north), d.foe, d.ai_owner(d.foe))
			t.order_assault(ctx.start - north * 30.0))


## (FL_DEBUG_MISSION) Every squad and vehicle on the field, and Kassem, each
## time the autopilot thinks: where they are, their orders, plans and drills.
func _trace(d: MissionDirector) -> void:
	var w := d.world
	var line := "KP t=%.0f" % w.time
	for sq: Variant in w.squads.values():
		var al: Array = sq.alive_members()
		if al.is_empty():
			continue
		var ph: String = String(sq.plan.phase) if sq.plan != null else "-"
		line += " | %s%d %s %d/%d @%s %s/%s dr=%s m=%d" % ["C" if sq.team == d.side else "R", sq.sid, sq.kind, al.size(), sq.members.size(), str(sq.centroid().round()), sq.order, ph, sq.drill, int(sq.morale)]
	for v in w.vehicles:
		if not v.gone and v.hp > 0.0:
			line += " | V%d %s t%d @%s hp=%d" % [v.eid, v.vkind, v.team, str(v.position.round()), int(v.hp)]
	var h: Variant = ctx.get("hvt")
	if h != null and is_instance_valid(h):
		line += " | HVT @%s life=%d seen=%s" % [str(h.position.round()), h.life, str(h.visible_to_team(d.side))]
	print(line)


func drive(d: MissionDirector) -> void:
	if OS.has_environment("FL_DEBUG_MISSION"):
		_trace(d)
	var stage := ""
	if _active(d, "checkpoint"):
		stage = "cp"
	elif _active(d, "hvt"):
		stage = "hvt"
	elif _active(d, "exfil"):
		stage = "exfil"
	if stage == "":
		return
	var start: Vector3 = ctx.start
	var south := Vector3(0, 0, 1)
	if stage == "exfil":
		# everyone back to the Hunters at a run, the crews of any wreck too
		# (they count): a run doesn't stop to trade shots
		var i := 0
		for sq: Variant in _my_squads(d):
			if _once("sq%d" % sq.sid, stage, 20.0):
				sq.order_move(start + Vector3((i % 3 - 1) * 8.0, 0, 0), -south, 2)
			i += 1
		# the Hunters hold the street just short of them, guns to the north,
		# covering the run back and waiting for the technicals
		for v: Variant in ctx.vh:
			if _live(v) and _once("vh%d" % v.eid, stage):
				v.order_assault(_walk(d, start - south * 40.0))
		_drone(d, stage, start)
		return
	var at := _target(d, stage)
	var force := []
	for sq: Variant in _my_squads(d):
		if sq.kind != "crew":  # a wreck's crew goes back to crew another
			force.append(sq)
	_assault(d, force, at, stage)
	_drone(d, stage, at)
	_hunters(d, stage, at, force)


## (autopilot) The whole force goes in as one, the way a player sends it
## (every squad selected, one assault order): a platoon attack, one squad
## fixing the enemy while the rest go round a flank (see AttackPlan). Ordered
## squad by squad, each plans an attack of its own, finds itself outnumbered
## and goes firm, and they sit there. The order stands while the attack goes
## on; it's given again once the attack is over and the job isn't done, or
## when the enemy has moved on. A long way off (after Kassem, who has run),
## they close at a run first and attack from there.
func _assault(d: MissionDirector, force: Array, at: Vector3, stage: String) -> void:
	if force.is_empty():
		return
	var was: Array = _staged.get("kp_force", ["", -1e9, Vector3.INF])
	var going := false
	var c := Vector3.ZERO
	for sq: Variant in force:
		c += sq.centroid()
		if sq.plan != null and not sq.plan.done:
			going = true
	c /= force.size()
	var moved := Defs.flat(at - (was[2] as Vector3)).length() > 25.0
	if was[0] == stage and (_now - float(was[1]) < 20.0 or (going and not moved)):
		return
	_staged["kp_force"] = [stage, _now, at]
	var order := {"t": "assault", "pos": at}
	var far := Defs.flat(at - c).length()
	if stage == "hvt" and far > 100.0 and Defs.flat(at - (ctx.hv as Vector3)).length() > 25.0:
		order = {"t": "move", "pos": _walk(d, at + Defs.flat(c - at).normalized() * 70.0), "mode": 2}
	_order(d, force, order)


## (autopilot) One order to every squad of the force at once, as a commander
## gives it with them all selected (World.execute_cmd); in co-op each
## commander gives it to his own share.
func _order(d: MissionDirector, force: Array, cmd: Dictionary) -> void:
	var by_owner := {}
	for sq: Variant in force:
		if not by_owner.has(sq.owner):
			by_owner[sq.owner] = []
		by_owner[sq.owner].append(sq.sid)
	for o: Variant in by_owner:
		var c := cmd.duplicate()
		c["squads"] = by_owner[o]
		d.world.execute_cmd(int(o), c)


## (autopilot) What the force goes for: the enemy we know is holding the
## checkpoint, then Kassem - in the house, or wherever he went: under fire his
## bodyguard pulls out and takes him with it. It follows him where he was
## seen; if nobody saw him go, it finds the house empty and casts about for
## him from there (a stand-in for players sweeping the streets around it).
func _target(d: MissionDirector, stage: String) -> Vector3:
	var known := _known(d)
	if stage == "cp":
		var c := Vector3.ZERO
		var n := 0
		for id: Variant in known:
			var p: Vector3 = known[id].pos
			if Defs.flat(p - ctx.cp).length() < 30.0:
				c += p
				n += 1
		return c / n if n > 0 else ctx.cp
	var hv: Vector3 = ctx.hv
	var h: Variant = ctx.hvt
	if not is_instance_valid(h) or not d.alive(h.eid):
		return hv
	var gone: bool = Defs.flat(h.position - hv).length() > 15.0
	if gone and d.afoot_in(hv, 12.0) > 0:
		ctx.empty = true
	if h.visible_to_team(d.side):
		return h.position
	if known.has(h.eid):
		return known[h.eid].pos
	# his bodyguard, seen on the move
	var c2 := Vector3.ZERO
	var n2 := 0
	for id: Variant in known:
		var e: Variant = known[id].e
		if is_instance_valid(e) and e.squad == h.squad and Defs.flat((known[id].pos as Vector3) - hv).length() > 15.0:
			c2 += known[id].pos
			n2 += 1
	if n2 > 0:
		return c2 / n2
	if gone and ctx.get("empty", false):
		return h.position
	return hv


## Enemies our side knows of (seen in the last half minute and still on
## their feet): eid -> {e, pos, t}, the latest report of each.
func _known(d: MissionDirector, secs := 30.0) -> Dictionary:
	var out := {}
	for sq: Variant in d.world.squads.values():
		if sq.team != d.side:
			continue
		for id: Variant in sq.known:
			var k: Dictionary = sq.known[id]
			var e: Variant = k.e
			if not is_instance_valid(e) or e.gone or not (e is Soldier) or e.life != Soldier.Life.ALIVE or _now - float(k.t) > secs:
				continue
			if not out.has(id) or float(k.t) > float(out[id].t):
				out[id] = k
	return out


## (autopilot) Has the attack stuck? A plan of ours gone firm against too
## many of them, or thrown back to its start line: that's when a player calls
## for fire, or brings the guns up. Returns where it's fixed on (or INF).
func _stuck(force: Array) -> Vector3:
	for sq: Variant in force:
		var p: Variant = sq.plan
		if p != null and not p.done and String(p.phase) in ["fix", "fallback"]:
			return p.fire_at
	return Vector3.INF


## (autopilot) The Greyhawk, once it's on station, where a player would want
## it: on an attack that has stuck, on Kassem if he's seen running, or on
## whatever is chasing the raid out of town. Never on his house while he's in
## it: fire from above that it can't answer breaks his bodyguard, and when it
## runs it takes him along, as far as the edge of the map. Never with our own
## men close to the spot either (they'd take cover from it themselves).
func _drone(d: MissionDirector, stage: String, at: Vector3) -> void:
	if ctx.get("drone", false) or not "greyhawk" in d.support or d.world.rules.support_left(d.side, "greyhawk") > 0.0:
		return
	var aim := Vector3.INF
	if stage == "exfil":
		# the enemy nearest the rally point: the technicals, or the cells on our heels
		var bd := 1e9
		for sq: Variant in d.world.squads.values():
			if sq.team != d.side:
				continue
			for id: Variant in sq.known:
				var k: Dictionary = sq.known[id]
				var e: Variant = k.e
				if not is_instance_valid(e) or e.gone or _now - float(k.t) > 8.0 or (e is Soldier and e.life != Soldier.Life.ALIVE) or (e is Vehicle and e.hp <= 0.0):
					continue
				var dd := Defs.flat((k.pos as Vector3) - at).length()
				if dd < bd and dd < 160.0:
					bd = dd
					aim = k.pos
	else:
		aim = _stuck(_my_squads(d))
		var h: Variant = ctx.hvt
		if stage == "hvt" and is_instance_valid(h) and d.alive(h.eid):
			var out: bool = Defs.flat(h.position - (ctx.hv as Vector3)).length() > 15.0
			if out and h.visible_to_team(d.side):
				aim = h.position
			elif not out and aim != Vector3.INF and Defs.flat(aim - (ctx.hv as Vector3)).length() < 30.0:
				aim = Vector3.INF
	if aim == Vector3.INF:
		return
	for s in d.world.soldiers_near(aim, 30.0):
		if s.team == d.side and s.life == Soldier.Life.ALIVE:
			return
	ctx.drone = d.world.rules.call_support(d.owners[0], d.side, "greyhawk", aim)


## (autopilot) The Hunters: a fire base out of the RPGs' reach (they sit just
## beyond the checkpoint) while the infantry takes it - brought up close if
## the attack sticks and nobody has seen an RPG for a while, and kept there -
## then up the street behind the assault on the house, their .50s in range of
## wherever it's going, and after Kassem himself if he's seen running. Never
## up to where an RPG gunner has been seen lately.
func _hunters(d: MissionDirector, stage: String, at: Vector3, force: Array) -> void:
	var start: Vector3 = ctx.start
	var cp: Vector3 = ctx.cp
	var back := Defs.flat(start - at).normalized()
	var fb := cp + Vector3(0, 0, 85.0)
	if stage == "cp" and (ctx.get("guns_up", false) or _stuck(force) != Vector3.INF) and not _rpgs(d, cp, 110.0):
		ctx.guns_up = true
		fb = at + back * 50.0
	elif stage == "hvt" and not _rpgs(d, at + back * 55.0, 90.0):
		fb = at + back * 55.0
	fb = _walk(d, fb)
	var h: Variant = ctx.hvt
	var chase: bool = stage == "hvt" and is_instance_valid(h) and d.alive(h.eid) and h.visible_to_team(d.side) \
		and Defs.flat(h.position - (ctx.hv as Vector3)).length() > 15.0 and not _rpgs(d, h.position, 90.0)
	for v: Variant in ctx.vh:
		if not _live(v):
			continue
		if chase:
			if _once("vh%d" % v.eid, "chase", 10.0):
				v.order_attack(h)
		elif _once("vh%d" % v.eid, "%s%s" % [stage, str((fb / 20.0).round())]):
			v.order_assault(fb)


## Is an RPG gunner with rockets left known to be about (seen in the last
## minute, still on his feet) within r of a point?
func _rpgs(d: MissionDirector, p: Vector3, r: float) -> bool:
	var known := _known(d, 60.0)
	for id: Variant in known:
		var e: Variant = known[id].e
		if e.rockets > 0 and Defs.flat((known[id].pos as Vector3) - p).length() < r:
			return true
	return false
