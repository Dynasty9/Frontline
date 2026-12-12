class_name BeachheadMission
extends MissionScript
## Boats: RHIBs run a landing party onto the beach under a patrol ship's guns;
## enemy speedboats come out to meet them; the AA trucks die and the air comes in.


func setup(d: MissionDirector) -> void:
	var f := d.feat
	var w := d.world
	var wm: WaterMap = w.water
	var h: Vector3 = f.harbour
	if h == Vector3.INF:
		h = Vector3(wm.coast_x(0.0) - 6.0, 0, 0)
	var zb := h.z + 145.0
	var beach := Vector3(wm.coast_x(zb) - 12.0, 0, zb)
	var z0 := h.z + 290.0
	var sea0 := Vector3(minf(wm.coast_x(z0) + 95.0, MapDims.HALF - 20.0), 0, z0)
	ctx = {"h": h, "beach": beach, "sea0": sea0}
	d.focus = sea0 + Vector3(-50, 0, -40)
	d.focus_yaw = Defs.yaw_of(Defs.flat(h - sea0).normalized())
	# the landing party, already in the boats, and the patrol ship
	var boats := []
	var loads := [["rifle_squad"], ["rifle_squad"], ["mg_team", "at_team"]]
	for i in loads.size():
		var p := w.nav.nearest_boat(sea0 + Vector3(-i * 14.0, 0, i * 18.0))
		# Share landing parties, not alternating boats and men: with two
		# commanders that gave both rifle squads to one and empty boats to the other.
		var owner := d.next_owner()
		var rh := d.vehicle("rhib", p, Defs.yaw_of(Defs.flat(beach - p)), d.side, owner)
		for kind: Variant in loads[i]:
			var sq := w.rules.spawn_squad(kind, d.side, owner, w.nav.nearest_walkable(_walk(d, beach)))
			for m in sq.members:
				rh.board(m)
		boats.append(rh)
	var ship := d.vehicle("patrol_ship", w.nav.nearest_boat(sea0 + Vector3(14, 0, -30)), Defs.yaw_of(Defs.flat(h - sea0)), d.side, d.next_owner())
	ctx.boats = boats
	ctx.ship = ship
	# the defence: a cell dug in behind the beach, the harbour held, two AA trucks
	# inland of it and two boats in it
	var inland := Vector3(-1, 0, 0)
	# the beach is watched from a sandbagged post up the shore towards the harbour
	var post := h + inland * 24.0 + Vector3(0, 0, 52.0)
	d.enemy("pkm_team", post).order_defend(post, Vector3(0.6, 0, 0.8).normalized())
	for k in 3:
		mgen_sandbags(d, post + Vector3(2, 0, (k - 1) * 4.4) + Vector3(0, 0, 2))
	d.enemy("fighter_cell", h + inland * 14.0 + Vector3(0, 0, 10)).order_defend(h + inland * 12.0, -inland)
	var aa := []
	for p: Variant in [h + inland * 26.0 + Vector3(0, 0, 30), h + inland * 30.0 + Vector3(0, 0, -24)]:
		var v := d.vehicle("aa_tech", _walk(d, p), Defs.yaw_of(-inland), d.foe, d.ai_owner(d.foe))
		v.order_stop()
		aa.append(v.eid)
	var mb := d.vehicle("motorboat", w.nav.nearest_boat(h + Vector3(36, 0, -26)), PI * 0.5, d.foe, d.ai_owner(d.foe))
	var sb := d.vehicle("speedboat_hmg", w.nav.nearest_boat(h + Vector3(54, 0, 24)), PI * 0.5, d.foe, d.ai_owner(d.foe))
	# the boats come out once they've seen the landing (by then the RHIBs should
	# be on the sand; the patrol ship is there to meet them)
	d.after(22.0, func() -> void:
		if _live(mb):
			mb.order_assault(sea0 + Vector3(-20, 0, -90))
		if _live(sb):
			sb.order_assault(sea0 + Vector3(-10, 0, -70))
		d.radio("Neptune: Two enemy boats coming out of the harbour. Engaging.", h + Vector3(40, 0, 0)))
	ctx.aa = aa
	_support(d, ["artillery"], 320.0)
	# Reserves wait inland from the start. A player who scouts ahead can find
	# them; the counterattack must not materialise beside the supporting helicopter.
	ctx.counter_squads = []
	for spec: Variant in [["fighter_cell", 150.0, -15.0], ["rpg_team", 160.0, -20.0], ["fighter_cell", 155.0, 8.0]]:
		var p := _walk(d, h + inland * float(spec[1]) + Vector3(0, 0, float(spec[2])))
		var reserve := d.enemy(String(spec[0]), p)
		reserve.order_defend(p, -inland)
		ctx.counter_squads.append(reserve)
	ctx.counter_vehicles = []
	for i in 2:
		var t := d.vehicle("technical", _walk(d, h + inland * 190.0 + Vector3(0, 0, i * 12.0 - 6.0)), Defs.yaw_of(-inland), d.foe, d.ai_owner(d.foe))
		t.order_stop()
		ctx.counter_vehicles.append(t)

	d.add("land", "Land on the beach", "reach", {"pos": beach, "r": 30.0, "need": 4, "afoot": true})
	d.add("aa", "Destroy the two AA guns", "destroy", {"eids": aa, "pos": (h + inland * 28.0)})
	d.add("harbour", "Clear the harbour", "clear", {"pos": h + inland * 8.0, "r": 42.0, "afoot": true})
	d.add("hold", "Repel the harbour counterattack", "hold", {"pos": h + inland * 8.0, "r": 50.0, "secs": 90.0, "afoot": true,
		"grace": 30.0, "clear_end": true, "fail_text": "The Rebels have retaken the harbour."})
	d.add("boats", "Sink the enemy boats", "destroy", {"eids": [mb.eid, sb.eid], "optional": true, "track": true, "pos": h + Vector3(40, 0, 0)})
	d.add("neptune", "Keep Neptune afloat", "protect", {"eids": [ship.eid], "optional": true})
	d.radio("Overlord: Two AA guns cover the harbour and our helicopters can't get in. Land on the beach at %s, find the guns and kill them." % Defs.grid_ref(beach), beach)
	d.start("boats", func() -> void: d.radio("Neptune: Enemy boats are on the bottom. Coast is clear."))
	d.start("neptune")
	d.start("land", func() -> void:
		d.radio("Overlord: Feet dry. The AA guns are just inland of the harbour, %s. Bring the patrol ship in close: once they're spotted its guns can reach them from the water." % Defs.grid_ref(h + inland * 28.0), h + inland * 28.0)
		d.start("aa", func() -> void: _air(d)))


func _air(d: MissionDirector) -> void:
	var h: Vector3 = ctx.h
	var beach: Vector3 = ctx.beach
	d.radio("Overlord: AA is down! Blackfoot and a Ghost Hawk with reinforcements inbound from the sea. A-10 on call.", h)
	_support(d, ["a10"], 300.0)
	d.dirty = true
	# an attack helicopter over the harbour, and a squad flown in to the beach
	var hx := MapDims.HALF - 12.0
	var gs := d.vehicle("blackfoot", Vector3(hx, 0, h.z + 60.0), PI * 0.5, d.side, d.ai_owner(d.side))
	gs.order_move(h + Vector3(-30, 0, 0))
	var gh := d.vehicle("ghosthawk", Vector3(hx, 0, beach.z + 30.0), PI * 0.5, d.side, d.next_owner())
	var sq := d.squad("rifle_squad", _walk(d, beach))
	for m in sq.members:
		gh.board(m)
	gh.order_move(beach + Vector3(-30, 0, -10))
	d.start("harbour", func() -> void:
		_hold(d))


func _hold(d: MissionDirector) -> void:
	var h: Vector3 = ctx.h
	d.radio("Overlord: Harbour secure. Turn inland and cover the town road. Put the AT team in cover and save the A-10 for the counterattack.", h + Vector3(-90, 0, 0))
	d.start("hold", func() -> void: d.win("The harbour and its approaches are secure for the battalion's landing."))
	# the Rebels in the town send what they have down the road to the harbour
	var road := Vector3(-1, 0, 0)
	var src := _walk(d, h + road * 190.0)
	d.after(20.0, func() -> void:
		var advancing := false
		for i: Variant in ctx.counter_vehicles.size():
			var t: Variant = ctx.counter_vehicles[i]
			if _live(t):
				t.order_assault(h + road * 10.0 + Vector3(0, 0, i * 10.0 - 5.0))
				advancing = true
		for i in 2:
			var reserve: Squad = ctx.counter_squads[i]
			if not reserve.alive_members().is_empty():
				reserve.order_assault(h + road * (8.0 + i * 12.0), -road)
				advancing = true
		if advancing:
			d.radio("Overlord: Enemy reserves advancing down the town road. Hold your firing positions.", src)
		else:
			d.radio("Overlord: Town-road reserves neutralised. Keep watch on the southern approach.", src))
	d.after(35.0, func() -> void:
		var flank := _walk(d, h + road * 155.0 + Vector3(0, 0, 8))
		var reserve: Squad = ctx.counter_squads[2]
		if not reserve.alive_members().is_empty():
			reserve.order_assault(h + road * 14.0 + Vector3(0, 0, 20), -road)
			d.radio("Overlord: Infantry approaching the southern flank. Keep the quay covered.", flank))
	d.after(75.0, func() -> void: d.radio("Overlord: Keep infantry on the quay. Drive back anyone still inside the harbour; the battalion needs this approach secure.", h))


func mgen_sandbags(d: MissionDirector, p: Vector3) -> void:
	d.mg._try("sandbags", TrenchNet.snap_pos(p), PI * 0.5, d.foe)


func drive(d: MissionDirector) -> void:
	var beach: Vector3 = ctx.beach
	var h: Vector3 = ctx.h
	# each boat to its own stretch of the beach (one that can't put its men
	# ashore where it stopped tries a little further along)
	for i: Variant in ctx.boats.size():
		var rh: Variant = ctx.boats[i]
		if _live(rh) and not rh.passengers.is_empty() and _once("rhib%d" % rh.eid, "land", 20.0):
			var tries := int(_staged.get("rhib_try%d" % i, 0))
			_staged["rhib_try%d" % i] = tries + 1
			rh.order_move(beach + Vector3(-6, 0, (i - 1) * 14.0 + tries * 9.0))
	# the patrol ship closes the harbour, where its guns reach the AA trucks:
	# well in, between the two (lying further out and up the coast, it never
	# got a shot at the southern one)
	var ship: Variant = ctx.ship
	if _live(ship) and _once("ship", "cover", 0.0):
		ship.order_assault(d.world.nav.nearest_boat(Vector3(d.world.water.coast_x(h.z - 6.0) + 16.0, 0, h.z - 6.0)))
	# and once an AA truck is spotted it goes in after it, as the briefing
	# says ("once they're spotted its guns can reach them from the water"),
	# rather than hope it has a shot from wherever it's lying
	if _live(ship):
		for id: Variant in ctx.aa:
			var aa: Variant = d.world.entities.get(int(id))
			if d.alive(int(id)) and aa is Vehicle and aa.visible_to_team(d.side) and _once("ship_aa", "aa%d" % int(id), 30.0):
				ship.order_attack(aa)
				break
	var stage := ""
	var at := Vector3.ZERO
	if _active(d, "aa") or _active(d, "land"):
		stage = "aa"
		var aa_pos := Vector3.ZERO
		var n := 0
		for id: Variant in ctx.aa:
			if d.alive(int(id)):
				aa_pos += d.world.entities[int(id)].position
				n += 1
		at = aa_pos / n if n > 0 else h
		stage += str(n)
	elif _active(d, "harbour") or _active(d, "hold"):
		stage = "harbour"
		at = h + Vector3(-8, 0, 0)
	if stage == "":
		return
	if stage.begins_with("aa") and _done(d, "land"):
		_call(d, "artillery", at)
	var i := 0
	for sq: Variant in _my_squads(d):
		if _once("sq%d" % sq.sid, stage):
			sq.order_assault(at + Vector3(0, 0, (i % 3 - 1) * 12.0), Vector3(-1, 0, 0))
		i += 1
