class_name AmbushMission
extends MissionScript
## The other side of it: a near ambush from the woods above a lane on a convoy
## that drives through the kill zone, then breaking contact before the QRF.


func setup(d: MissionDirector) -> void:
	var f := d.feat
	var w := d.world
	# the village up the lane on the Rebels' side of the map, east of the road
	var ev := _nearest(f.villages, Vector3(160, 0, -200), func(v: Variant) -> bool: return v.x > 60.0 and v.z < 0.0)
	if ev == Vector3.INF:
		ev = _nearest(f.villages, Vector3(160, 0, -200))
	var lane := _road_near(w, ev)
	var pts := _resample(lane, 4.0)
	# run it from the village out to the main road (the lane starts at the main
	# road and ends just past the village)
	if Defs.flat(pts[0] - ev).length() > Defs.flat(pts[pts.size() - 1] - ev).length():
		pts.reverse()
	var i0 := 0
	for i in pts.size():
		if Defs.flat(pts[i] - ev).length() < Defs.flat(pts[i0] - ev).length():
			i0 = i
	var route := PackedVector3Array()
	for i in range(i0, pts.size()):
		route.append(pts[i])
	# on along the main road towards the Coalition's end
	var junction := route[route.size() - 1]
	var main := _resample(_road_near(w, junction, lane), 4.0)
	var j0 := 0
	for i in main.size():
		if Defs.flat(main[i] - junction).length() < Defs.flat(main[j0] - junction).length():
			j0 = i
	var lane_n := route.size()
	var dirz := 1 if main.size() > 1 and main[main.size() - 1].z > main[0].z else -1
	var k := j0
	var run := 0
	while k >= 0 and k < main.size() and run < 100:
		route.append(main[k])
		k += dirz
		run += 1
	# the kill zone: well down the lane, out of sight of the village
	var ki := clampi(int(lane_n * 0.72), 1, route.size() - 2)
	var kz := route[ki]
	var t := Defs.flat(route[mini(ki + 3, route.size() - 1)] - route[maxi(ki - 3, 0)]).normalized()
	var n := Vector3(-t.z, 0, t.x)
	if n.z > 0.0:
		n = -n  # the ambush sits on the Rebels' side of the lane
	var ap := _walk(d, kz + n * 36.0)
	var rp := _walk(d, ap + n * 150.0 - t * 30.0)
	var start := _walk(d, ap + n * 120.0)
	ctx = {"route": route, "kz": kz, "t": t, "n": n, "ap": ap, "rp": rp, "convoy": []}
	d.focus = start - n * 30.0
	d.focus_yaw = Defs.yaw_of(-n)
	# the woods above the lane, and a ditch line of scrub along it
	d.mg._woods(ap + n * 4.0, 14)
	d.mg._woods(ap - t * 26.0 + n * 6.0, 8)
	# the IED, dug into the lane the night before: it opens the ambush
	d.mg._spawn("mines", TrenchNet.snap_pos(kz + t * 6.0), Defs.yaw_of(t), d.side, {"built": true})
	# the ambush party
	d.squad("fighter_cell", start + t * 12.0, start + t * 12.0 - n * 4.0)
	d.squad("rpg_team", start - t * 12.0, start - t * 12.0 - n * 4.0)
	d.squad("rpg_team", start + t * 2.0, start + t * 2.0 - n * 4.0)
	d.squad("pkm_team", start - t * 4.0 + n * 6.0, start - t * 4.0 + n * 2.0)
	ctx.wp = [1, 1, 1, 1]
	_support(d, ["mortars"], 260.0)

	d.add("position", "Get into the woods above the lane", "reach", {"pos": ap, "r": 26.0, "need": 6})
	d.add("depart", "The convoy leaves the village", "timer", {"secs": 100.0})
	d.add("qrf", "Reaction force moves in", "timer", {"secs": 45.0})
	d.add("convoy", "Destroy the convoy", "destroy", {"eids": [], "need": 3, "pos": kz, "track": true})
	d.add("wipeout", "Destroy all four convoy vehicles", "destroy", {"eids": [], "need": 4, "optional": true})
	d.add("exfil", "Break contact: back to the rally point", "extract", {"pos": rp, "r": 30.0, "frac": 0.6})
	d.radio("Cell leader: The convoy leaves the village at %s when the light goes. Into the woods above the lane, and nobody fires before the RPGs." % Defs.grid_ref(route[0]), ap)
	d.start("position", func() -> void: d.radio("Cell leader: In position. Wait for it... let the lead car into the bend."))
	d.start("depart", func() -> void: _go(d))


func _go(d: MissionDirector) -> void:
	# the convoy pulls out of the village, nose to tail
	var route: PackedVector3Array = ctx.route
	var kinds := ["hunter_hmg", "hemtt", "humvee", "marshall"]
	var fwd := Defs.flat(route[mini(4, route.size() - 1)] - route[0]).normalized()
	for i in kinds.size():
		var v := d.vehicle(kinds[i], _walk(d, route[0] - fwd * (i * 16.0)), Defs.yaw_of(fwd), d.foe, d.ai_owner(d.foe))
		v.embark_new_squad()
		ctx.convoy.append(v)
		d.obj("convoy").eids.append(v.eid)
	d.obj("wipeout").eids = d.obj("convoy").eids.duplicate()
	d.radio("Lookout: They're moving! Four vehicles, a Hunter in front.", ctx.route[0])
	d.start("convoy", func() -> void:
		d.radio("Cell leader: That's enough, they'll have called it in. Back to the rally point, move!", ctx.rp)
		d.deadline = d.world.time + 150.0
		d.deadline_text = "The reaction force has cut you off."
		d.dirty = true
		d.start("exfil", func() -> void: d.win("The convoy is burning and the cell has melted away into the dusk.")))
	d.start("wipeout", func() -> void: d.radio("Lookout: All four vehicles are out. Nothing else to prove here; get clear!", ctx.rp))
	_convoy_tick(d)


func _contact(d: MissionDirector) -> void:
	if int(d.obj("qrf").state) != MissionDirector.HIDDEN:
		return
	for v: Variant in ctx.convoy:
		if not _live(v) or v.hp < v.max_hp:
			d.radio("Lookout: They've called for help. Their reaction force moves in forty-five seconds. Hit the convoy hard, then break contact!", ctx.kz)
			d.start("qrf", func() -> void: _qrf(d))
			return


func _qrf(d: MissionDirector) -> void:
	# The village end of the convoy route is drivable. Extending the lane
	# backwards from the bend can put the Hunter in a house beyond the road.
	var qrf := d.vehicle("hunter_hmg", _walk(d, ctx.route[0]), Defs.yaw_of(ctx.t), d.foe, d.ai_owner(d.foe))
	qrf.embark_new_squad()
	qrf.order_assault(ctx.ap)
	var hx: float = clampf(ctx.kz.x, -MapDims.HALF + 20.0, MapDims.HALF - 20.0)
	var heli := d.vehicle("pawnee", Vector3(hx, 0, MapDims.HALF - 30.0), 0.0, d.foe, d.ai_owner(d.foe))
	heli.order_move(ctx.ap)
	d.radio("Lookout: Helicopter coming up from the south, and a Hunter on the main road. QRF!", ctx.kz)


## Drives the convoy down its route a few points at a time, through the kill
## zone whatever happens (that's the drill: drive out of an ambush); one that
## reaches the end of the route has got away.
func _convoy_tick(d: MissionDirector) -> void:
	_now = d.world.time
	_contact(d)
	var route: PackedVector3Array = ctx.route
	var escaped := 0
	for i: Variant in ctx.convoy.size():
		var v: Variant = ctx.convoy[i]
		if not _live(v):
			continue
		var wi: int = ctx.wp[i]
		if wi >= route.size() - 1 and Defs.flat(v.position - route[route.size() - 1]).length() < 14.0:
			escaped += 1
			continue
		# keep the interval: don't run up the back of the one in front
		if i > 0 and _live(ctx.convoy[i - 1]) and Defs.flat(ctx.convoy[i - 1].position - v.position).length() < 12.0 and wi > 2:
			continue
		var target := mini(wi + 6, route.size() - 1)
		if Defs.flat(v.position - route[wi]).length() < 10.0 or v.path.is_empty() or _once("cv%d" % i, "wp%d" % wi, 0.0):
			while wi < route.size() - 1 and Defs.flat(v.position - route[wi]).length() < 12.0:
				wi += 1
			ctx.wp[i] = wi
			target = mini(wi + 6, route.size() - 1)
			v.order_move(route[target])
	if escaped >= 2:
		d.fail("The convoy got through.")
		return
	d.after(1.5, func() -> void: _convoy_tick(d))


func drive(d: MissionDirector) -> void:
	# Use the cell's available mortars against a spotted convoy pinned on the road.
	if _active(d, "convoy"):
		for v: Variant in ctx.convoy:
			if _live(v) and ((v.vis_mask >> d.side) & 1) != 0 and absf(v.speed) < 2.0 and Defs.flat(v.position - ctx.ap).length() > 35.0:
				_call(d, "mortars", v.position)
				break
	var ap: Vector3 = ctx.ap
	var n: Vector3 = ctx.n
	var t: Vector3 = ctx.t
	var stage := "ambush"
	if _active(d, "exfil"):
		stage = "exfil"
	var i := 0
	for sq: Variant in _my_squads(d):
		if _once("sq%d" % sq.sid, stage):
			if stage == "exfil":
				sq.order_move(ctx.rp + t * (i % 3 - 1) * 8.0, n, 2)
			else:
				sq.order_defend(ap + t * (i % 4 - 1.5) * 9.0, -n)
		i += 1
