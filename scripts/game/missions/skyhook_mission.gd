class_name SkyhookMission
extends MissionScript
## Sling loading: a Mohawk hooks a Wiesel-type Nyx, carries it over the river and
## sets it down at a cut-off outpost before an armoured column gets there.


func setup(d: MissionDirector) -> void:
	var f := d.feat
	var br := _lane_bridge(f, -1.0)
	var c: Vector3 = br.c
	var nv := _nearest(f.villages, c, func(v: Variant) -> bool: return v.x > c.x + 30.0)
	var fv := _nearest(f.villages, c, func(v: Variant) -> bool: return v.x < c.x - 30.0)
	if fv == Vector3.INF:
		fv = c + Vector3(-130, 0, 0)
	var e := Defs.flat(nv - c).normalized()
	var north := Vector3(0, 0, -1)
	var west := Vector3(-1, 0, 0)
	var op := fv
	var pad := _walk(d, nv + e * 70.0)
	ctx = {"op": op, "pad": pad, "c": c, "e": e}
	d.focus = pad + Vector3(-30, 0, 0)
	d.focus_yaw = Defs.yaw_of(west)
	# the lift: the Mohawk on its pad, the Nyx beside it, a reserve squad
	d.mg._spawn("helipad", pad, 0.0, d.side, {"built": true})
	var mh := d.vehicle("mohawk", pad, Defs.yaw_of(west), d.side, d.next_owner())
	var nyx := d.vehicle("nyx_at", _walk(d, pad + Vector3(0, 0, 20)), Defs.yaw_of(west), d.side, d.next_owner())
	nyx.order_stop()
	d.squad("rifle_squad", pad + Vector3(14, 0, -10), pad + Vector3(10, 0, -12))
	ctx.mh = mh
	ctx.nyx = nyx
	# Outpost Kilo: sandbags across its north side, a squad and a gun in it
	for k in 5:
		d.mg._try("sandbags", TrenchNet.snap_pos(op + north * 16.0 + west * ((k - 2) * 4.6)), 0.0, d.side)
	var nest := d.mg._try("hmg_nest", TrenchNet.snap_pos(op + north * 19.0 + west * 13.0), 0.0, d.side, {"built": true})
	if nest:
		d.mg._crew(nest, d.next_owner())
	var g1 := d.squad("rifle_squad", op + north * 10.0)
	g1.order_defend(op + north * 12.0, north)
	var g2 := d.squad("mg_team", op + north * 12.0 - west * 10.0)
	g2.order_defend(op + north * 14.0 - west * 10.0, north)
	# the column, forming up to the north
	var c0 := op + north * 240.0
	ctx.c0 = c0
	var col := []
	ctx.col = col
	_support(d, ["artillery"], 320.0)

	d.add("deliver", "Sling the Nyx to Outpost Kilo", "deliver", {"eids": [nyx.eid], "pos": op, "r": 34.0,
		"fail_text": "The Nyx has been lost."})
	d.add("kilo", "Don't let Kilo fall", "guard", {"pos": op, "r": 40.0, "grace": 25.0, "mark": false, "fail_text": "Outpost Kilo has been overrun."})
	d.add("column", "Break the vanguard and both BTRs", "destroy", {"eids": [], "need": 3, "pos": op + north * 60.0})
	d.add("incoming", "Enemy vanguard moves in", "timer", {"secs": 80.0})
	d.add("mohawk", "Keep the Mohawk flying", "protect", {"eids": [mh.eid], "optional": true})
	d.radio("Kilo: Overlord, Kilo. Armour forming on the road north of us and we've got nothing that can touch it. Requesting anti-armour, over.", op)
	d.after(6.0, func() -> void: d.radio("Overlord: Kilo, help is on the way by air. Mohawk, hook that Nyx and get it over the river.", pad))
	d.start("deliver", func() -> void:
		d.radio("Kilo: Nyx is down. Take a firing position facing north and keep it back while the missiles reload. Mohawk, clear the firing line.", op)
		_finish(d))
	d.start("kilo")
	d.start("mohawk")
	# the column moves at 1:20 whatever happens, its armour a minute behind
	d.start("incoming", func() -> void: _column(d, 1))
	d.after(115.0, func() -> void: d.radio("Kilo: Heavy engines north. Two BTRs behind the vanguard. Infantry, spot their armour for the Nyx and keep their riflemen off the launcher.", op + north * 100.0))
	d.after(140.0, func() -> void: _column(d, 2))
	d.after(220.0, func() -> void:
		if _active(d, "column") and _done(d, "deliver"):
			d.radio("Kilo: Enemy vehicles still moving. Nyx, shift around the houses for a clear shot. Infantry, keep eyes on the road.", op))


func _column(d: MissionDirector, wave: int) -> void:
	var c0: Vector3 = ctx.c0
	var op: Vector3 = ctx.op
	var north := Vector3(0, 0, -1)
	var o := d.obj("column")
	if wave == 1:
		var t := d.vehicle("technical", _walk(d, c0), Defs.yaw_of(-north), d.foe, d.ai_owner(d.foe))
		t.order_assault(op + north * 20.0)
		o.eids.append(t.eid)
		var q := d.enemy("fighter_cell", c0 + Vector3(0, 0, -16))
		q.order_assault(op + north * 14.0, -north)
		d.radio("Kilo: Contact north! A technical and infantry coming down the road. Armour behind them.", c0)
		d.start("column", func() -> void:
			d.radio("Kilo: Column broken. Keep the Nyx at the outpost; we'll need it when they come back." if _done(d, "deliver") else "Kilo: Column broken. Finish bringing the Nyx over; we still need its anti-armour cover.", op)
			_finish(d))
	else:
		var btr := d.vehicle("btr", _walk(d, c0 + Vector3(-8, 0, -10)), Defs.yaw_of(-north), d.foe, d.ai_owner(d.foe))
		btr.order_assault(op + north * 24.0)
		var tk := d.vehicle("btr", _walk(d, c0 + Vector3(10, 0, -24)), Defs.yaw_of(-north), d.foe, d.ai_owner(d.foe))
		tk.order_assault(op + north * 30.0)
		o.eids.append(btr.eid)
		o.eids.append(tk.eid)
		d.radio("Kilo: Two BTRs on the road! Nyx, engage!" if _done(d, "deliver") else "Kilo: Two BTRs on the road! We need that Nyx now!", c0)
	d.dirty = true


func _finish(d: MissionDirector) -> void:
	if _done(d, "deliver") and _done(d, "column"):
		d.win("The Nyx is delivered, the enemy column is broken, and Kilo holds.")


func drive(d: MissionDirector) -> void:
	var mh: Variant = ctx.mh
	var nyx: Variant = ctx.nyx
	var op: Vector3 = ctx.op
	if OS.has_environment("FL_DEBUG_MISSION") and _live(mh):
		print("SKYHOOK t=%.0f mohawk=%s phase=%d cargo=%s nyx=%s" % [d.world.time, str(mh.position.round()), mh.lift_phase, str(mh.sling_cargo != null), str(nyx.position.round()) if _live(nyx) else "dead"])
	if _active(d, "deliver") and _live(mh) and _live(nyx):
		if nyx.slung_by == null and mh.sling_cargo == null and mh.sling_target == null:
			mh.order_sling(nyx)
		elif mh.sling_cargo == nyx and _once("mh", "carry", 0.0):
			mh.order_move(op + Vector3(8, 0, 6))
		return
	# the Nyx takes up a firing position just inside the outpost, looking up
	# the road (its missiles outrange anything the column has)
	if _done(d, "deliver") and _live(nyx) and _once("nyx", "fight", 0.0):
		nyx.order_move(op + Vector3(0, 0, -6))
	# the one fire mission is saved for the armour (and kept clear of Kilo),
	# and the Nyx is told to go for the nearest of the column (as a player
	# would right-click it): it finds itself a firing position
	if _active(d, "column"):
		var near_v: Variant = null
		var nd := 1e9
		for id: Variant in d.obj("column").eids:
			if not d.alive(int(id)):
				continue
			var v: Variant = d.world.entities.get(int(id))
			var dv := Defs.flat(v.position - op).length()
			if v.weight() < 1:
				continue  # technicals are for the guns; the missiles are for armour
			if dv > 80.0 and dv < 180.0:
				_call(d, "artillery", v.position)
			if dv < nd:
				nd = dv
				near_v = v
		# shoot and scoot: missiles from long range, and back off before the
		# armour's guns can reach it while it reloads
		if near_v != null and _live(nyx):
			if nd < 75.0 and _once("nyx_back", "back%d" % int(_now / 12.0), 0.0):
				nyx.order_move(op + Vector3(0, 0, 22))
			elif nd >= 75.0 and nd < 140.0 and _once("nyx_atk%d" % near_v.eid, "atk", 20.0):
				nyx.order_attack(near_v)
	for sq: Variant in _my_squads(d):
		if _once("sq%d" % sq.sid, "kilo"):
			sq.order_defend(op + Vector3(0, 0, -10), Vector3(0, 0, -1))
	if _live(mh) and _done(d, "deliver") and _once("mh", "home", 0.0):
		mh.order_move(ctx.pad)
