class_name BridgeheadMission
extends MissionScript
## A Coalition platoon clears a village on the river, takes the bridge beyond it
## and holds it against the counterattack: house clearing, a deliberate attack,
## then a defence against infantry and armour coming over the bridge and the ford.


func setup(d: MissionDirector) -> void:
	var f := d.feat
	var br := _lane_bridge(f, 1.0)
	var c: Vector3 = br.c
	var east: Vector3 = br.a if br.a.x > br.b.x else br.b
	var west: Vector3 = br.b if br.a.x > br.b.x else br.a
	var nv := _nearest(f.villages, c, func(v: Variant) -> bool: return v.x > c.x + 30.0)
	var fv := _nearest(f.villages, c, func(v: Variant) -> bool: return v.x < c.x - 30.0)
	var e := Defs.flat(nv - c).normalized()  # from the bridge out through the village: our way in
	var n := Vector3(-e.z, 0, e.x)
	var start := nv + e * 125.0
	ctx = {"c": c, "east": east, "west": west, "nv": nv, "fv": fv, "e": e, "n": n}
	d.focus = start - e * 18.0
	d.focus_yaw = Defs.yaw_of(-e)
	# the platoon, at the end of the lane
	d.squad("rifle_squad", start + n * 12.0, start + n * 12.0 - e * 4.0)
	d.squad("rifle_squad", start - n * 12.0, start - n * 12.0 - e * 4.0)
	d.squad("mg_team", start + n * 3.0 + e * 6.0, start + n * 3.0 + e * 2.0)
	d.squad("at_team", start - n * 4.0 + e * 7.0, start - n * 4.0 + e * 3.0)
	var ifv := d.vehicle("marshall", _walk(d, start + e * 18.0), Defs.yaw_of(-e), d.side, d.next_owner())
	ifv.embark_new_squad()
	ctx.ifv = ifv
	# the Rebels in the village: a cell at each end, a PKM on the flank, a technical
	var houses := _houses(d.world, nv, 45.0)
	var h0: Vector3 = houses[0].position if houses.size() > 0 else nv
	d.enemy("fighter_cell", h0 + e * 4.0).order_defend(h0 + e * 4.0, e)
	d.enemy("pkm_team", nv - n * 16.0 + e * 6.0).order_defend(nv - n * 16.0 + e * 6.0, e)
	var tech := d.vehicle("technical", _walk(d, nv - e * 10.0), Defs.yaw_of(e), d.foe, d.ai_owner(d.foe))
	tech.order_stop()
	# the crossing's gun team, and an observation pair overlooking our approach
	d.enemy("pkm_team", east + e * 10.0).order_defend(east + e * 8.0, e)
	var observer_pos := _walk(d, east + e * 25.0 + n * 95.0)
	var observers := d.world.new_squad(d.foe, d.ai_owner(d.foe), "fighter_cell")
	var observer_ids := []
	# A small observation pair makes a detached rifle squad a viable choice.
	for i in 2:
		var man: Soldier = d.world.spawn("soldier", {"utype": "fighter", "team": d.foe, "owner": d.ai_owner(d.foe),
			"pos": _walk(d, observer_pos + n * (i * 3.0)), "squad": observers.sid,
			"name": "Mortar observer" if i == 0 else "Mortar radio operator"})
		observers.add(man)
		observer_ids.append(man.eid)
	observers.order_defend(observer_pos, e)
	_support(d, ["artillery"], 650.0)

	d.add("village", "Clear the village", "clear", {"pos": nv, "r": 42.0})
	d.add("bridge", "Seize the bridge", "clear", {"pos": c + e * 6.0, "r": 26.0})
	d.add("prepare", "Regroup: cover the bridge and the ford", "timer", {"secs": 20.0})
	d.add("hold", "Repel the bridge counterattack", "hold", {"pos": east + e * 6.0, "r": 40.0, "secs": 120.0, "grace": 30.0,
		"fail_text": "The Rebels have retaken the bridge."})
	d.add("relief", "Secure the bridgehead for Lancer", "guard", {"pos": east + e * 6.0, "r": 40.0, "mark": false,
		"fail_text": "The Rebels have retaken the bridge."})
	d.add("marshall", "Keep the Marshall in the fight", "protect", {"eids": [ifv.eid], "optional": true})
	d.add("spotters", "Silence the mortar observers", "destroy", {"pos": observer_pos, "eids": observer_ids, "optional": true})
	d.radio("Overlord: Clear the village at %s, then seize the bridge. Keep your AT team alive: enemy armour is across the river. Two artillery missions on call." % Defs.grid_ref(nv), nv)
	d.start("marshall")
	d.start("village", func() -> void:
		d.radio("Overlord: Village clear. Gun team covers the bridge. Fix it with the Marshall and move your infantry up the flanks.", c)
		d.after(4.0, func() -> void:
			d.radio("Scout: Mortar observers on our flank at %s. Clear their position before taking the bridge, or keep the platoon together and endure their fire." % Defs.grid_ref(observer_pos), observer_pos)
			d.start("spotters", func() -> void: d.radio("Overlord: Observer team neutralised. Their mortar fire is cut off.", observer_pos)))
		d.start("bridge", func() -> void:
			d.radio("Overlord: Bridge secured. Twenty seconds to reorganise. Face across the river, AT behind cover, one squad watching the ford.", east)
			var ford := _nearest(d.feat.fords, c)
			if ford != Vector3.INF and Defs.flat(ford - c).length() < 260.0:
				d.after(7.0, func() -> void: d.radio("Scout: Ford at %s. That's their route around the bridge; keep eyes on it." % Defs.grid_ref(ford), ford))
			d.start("prepare", func() -> void: _hold(d))))


func _hold(d: MissionDirector) -> void:
	var c: Vector3 = ctx.c
	var e: Vector3 = ctx.e
	var n: Vector3 = ctx.n
	var west: Vector3 = ctx.west
	var east: Vector3 = ctx.east
	var fv: Vector3 = ctx.fv
	d.radio("Overlord: Bridge is ours. Enemy column forming up in the village across the river. Dig in on this bank. Lancer is on the way.", c)
	d.start("hold", func() -> void:
		d.start("relief")
		d.radio("Overlord: Keep infantry at the crossing and clear any remaining enemy off this bank. Lancer is taking over.", east)
		_relief(d))
	ctx.relief = []
	d.after(80.0, func() -> void:
		for i in 2:
			var tk := d.vehicle("tank", _walk(d, east + e * (150.0 + i * 16.0) + n * (i * 6.0 - 3.0)), Defs.yaw_of(-e), d.side, d.ai_owner(d.side))
			tk.order_assault(east + e * (14.0 + i * 8.0))
			ctx.relief.append(tk)
		d.radio("Lancer 6: On the village road. Engines behind you are friendly. Keep that lane open.", ctx.nv))
	# the counterattack: infantry over the bridge at once, then a BTR, then a
	# cell wading the ford to come in on the flank, and mortars
	var fo := fv if fv != Vector3.INF else west - e * 120.0
	var q := d.enemy("fighter_cell", fo)
	q.order_assault(east + e * 10.0, e)
	var rq := d.enemy("rpg_team", fo - e * 8.0 + n * 6.0)
	rq.order_assault(east + e * 6.0, e)
	d.after(28.0, func() -> void: d.radio("Overlord: Armour forming up beyond the bridge. Move the AT team into a covered firing position.", west))
	d.after(40.0, func() -> void:
		var btr := d.vehicle("btr", _walk(d, fo - e * 20.0), Defs.yaw_of(e), d.foe, d.ai_owner(d.foe))
		btr.embark_new_squad()
		btr.order_assault(east + e * 20.0)
		d.radio("Overlord: BTR heading for the bridge. Get your AT up.", west))
	var ford := _nearest(d.feat.fords, c)
	if ford != Vector3.INF and Defs.flat(ford - c).length() < 260.0:
		d.after(60.0, func() -> void:
			var fq := d.enemy("fighter_cell", ford - e * 40.0)
			fq.order_assault(east + e * 12.0, e)
			d.radio("Overlord: Movement at the ford, %s. They're coming round your flank." % Defs.grid_ref(ford), ford))
	d.after(70.0, func() -> void:
		if not _done(d, "spotters"):
			d.radio("Overlord: Mortars preparing to fire. Spread out, or silence their observers on our flank.", east))
	d.after(80.0, func() -> void: _mortars(d))
	# and help for us: a squad and an AT team from the second platoon, at the run
	d.after(20.0, func() -> void:
		var start: Vector3 = ctx.nv + e * 120.0
		var r1 := d.squad("rifle_squad", start + n * 6.0)
		r1.order_move(east + e * 14.0 + n * 8.0, -e, 2)
		var r2 := d.squad("at_team", start - n * 6.0)
		r2.order_move(east + e * 12.0 - n * 8.0, -e, 2)
		d.radio("2nd Platoon: Sending you a squad and an AT team up the lane. Hold on.", start))


func _mortars(d: MissionDirector) -> void:
	if _done(d, "spotters"):
		return
	for id: Variant in d.obj("spotters").eids:
		if d.alive(int(id)):
			_enemy_support(d, "mortars", ctx.east + ctx.e * 10.0)
			d.world.stat("mission_mortar_salvo")
			d.after(60.0, func() -> void: _mortars(d))
			return


func _relief(d: MissionDirector) -> void:
	var can_arrive := false
	for tank: Variant in ctx.relief:
		if not _live(tank):
			continue
		var arrived: bool = Defs.flat(tank.position - ctx.east).length() < 45.0
		if not arrived and tank.track_broken:
			continue
		can_arrive = true
		if arrived and d.foes_in(ctx.east, 40.0) == 0 and d.afoot_in(ctx.east, 40.0) > 0:
			d.radio("Lancer 6: On your position. Bridgehead secure. We'll take it from here.", ctx.east)
			d.after(6.0, func() -> void: d.win("The platoon held the bridgehead and Lancer's tanks have reached it."))
			return
	if not can_arrive:
		d.fail("Lancer's relief tanks were destroyed or immobilised before reaching the bridgehead.")
		return
	d.after(2.0, func() -> void: _relief(d))


func drive(d: MissionDirector) -> void:
	var stage := ""
	var at := Vector3.ZERO
	if _active(d, "village"):
		stage = "village"
		at = ctx.nv
	elif _active(d, "bridge"):
		stage = "bridge"
		at = ctx.c + ctx.e * 6.0
	elif _active(d, "prepare") or _active(d, "hold") or _active(d, "relief"):
		stage = "hold"
		at = ctx.east + ctx.e * 10.0
	if stage == "":
		return
	if stage == "village":
		_call(d, "artillery", ctx.nv - ctx.e * 6.0)
	elif stage == "hold" and _active(d, "spotters"):
		_call(d, "artillery", d.obj("spotters").pos)
	var i := 0
	for sq: Variant in _my_squads(d):
		if _once("sq%d" % sq.sid, stage):
			var p: Vector3 = at + ctx.n * (i % 3 - 1) * 12.0
			if stage == "hold":
				sq.order_defend(p, -ctx.e)
			else:
				sq.order_assault(p, -ctx.e)
		i += 1
	var ifv: Variant = ctx.get("ifv")
	if _live(ifv) and _once("ifv", stage):
		ifv.order_assault(at + ctx.e * (14.0 if stage == "hold" else 0.0))
