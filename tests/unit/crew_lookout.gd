extends UnitTest
## A crew looking round scores all that's in reach, then looks at it best first,
## a few at a time. However the list is gone through, it's the same things they
## look at, in the same order, and the same one they pick.


class Lookout extends Combat:
	var hidden := {}
	var looked: Array[int] = []

	func can_see_from(_eye: Vector3, e: Entity, _ex: Array) -> bool:
		looked.append(e.eid)
		return not hidden.has(e.eid)


func _man(w: World, rng: RandomNumberGenerator) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = 1 + w.soldiers.size()
	s.team = [0, 1, 1, 1, -1][rng.randi_range(0, 4)]
	s.life = Soldier.Life.ALIVE if rng.randf() < 0.8 else Soldier.Life.DOWNED
	s.rockets = rng.randi_range(0, 1)
	s.position = Vector3(rng.randf_range(-90, 90), rng.randf_range(0, 4), rng.randf_range(-90, 90))
	w.soldiers.append(s)
	return s


func _vehicle(w: World, kind: String, team: int, at: Vector3) -> Vehicle:
	var v := Vehicle.new()
	v.world = w
	v.eid = 900 + w.vehicles.size()
	v.team = team
	v.vkind = kind
	v.vdef = Defs.VEHICLES[kind]
	v.position = at
	w.vehicles.append(v)
	return v


## What the crew make of one thing in reach (-INF: nothing to shoot at).
func _worth(veh: Vehicle, e: Entity) -> float:
	var d: float = Defs.flat(e.position - veh.position).length()
	var sc := 0.0
	if e is Vehicle:
		if (e as Vehicle).is_air():
			if not (veh.vdef.get("aa", false) or veh.sam_left > 0):
				if not Defs.WEAPONS.get(String(veh.vdef.get("mg", "")), {}).get("ap", false):
					return -INF
				sc = 20.0 - d
			else:
				sc = 160.0 - d
		else:
			sc = (110.0 if veh.vdef.cannon else 40.0) - d
			if veh.prio == Vehicle.Prio.ARMOUR:
				sc += 80.0
			elif veh.prio == Vehicle.Prio.INFANTRY:
				sc -= 60.0
	else:
		if (e as Soldier).life != Soldier.Life.ALIVE:
			return -INF
		sc = 50.0 - d
		if (e as Soldier).rockets > 0:
			sc += 25.0
		if veh.prio == Vehicle.Prio.INFANTRY:
			sc += 70.0
		elif veh.prio == Vehicle.Prio.ARMOUR:
			sc -= 30.0
	return sc + (8.0 if e == veh.target else 0.0)


func test_the_crew_look_at_the_same_things_in_the_same_order() -> void:
	var w := World.new()
	var sight := Lookout.new(w)
	w.combat = sight
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	for i in 160:
		_man(w, rng)
	# (some stand just as far off as others: they score the same)
	for i in range(0, 120, 6):
		w.soldiers[i + 1].position = w.soldiers[i].position
		w.soldiers[i + 1].rockets = w.soldiers[i].rockets
	var veh := _vehicle(w, "tank", 0, Vector3.ZERO)
	_vehicle(w, "tank", 1, Vector3(40, 0, 10))
	_vehicle(w, "truck", 1, Vector3(-60, 0, 30))
	_vehicle(w, "truck", 0, Vector3(10, 0, 30))
	_vehicle(w, "gunship", 1, Vector3(-20, 30, -30))
	w._rebuild_uhash()
	var picked := 0
	for k in 120:
		w.time = k * 0.5
		veh.prio = [Vehicle.Prio.AUTO, Vehicle.Prio.ARMOUR, Vehicle.Prio.INFANTRY][k % 3]
		veh.position = Vector3(rng.randf_range(-30, 30), 0, rng.randf_range(-30, 30))
		sight.hidden.clear()
		for e: Entity in w.soldiers + w.vehicles:
			if rng.randf() < 0.85:
				sight.hidden[e.eid] = true
		# by the book: the best of those left each time, the earliest on a tie
		var left: Array[Entity] = []
		var worth: Array[float] = []
		for e: Entity in w.units_near(veh.position, maxf(72.0, float(veh.vdef.get("sight", 50.0)) + 20.0), veh.team):
			if _worth(veh, e) > -INF:
				left.append(e)
				worth.append(_worth(veh, e))
		var passed_over: Dictionary = veh.gunnery._scan_blocked.duplicate()
		var want: Array[int] = []
		var want_pick := 0
		while not left.is_empty() and want.size() < VehicleGunnery.SCAN_RAYS and want_pick == 0:
			var top := 0
			for i in left.size():
				if worth[i] > worth[top]:
					top = i
			var e := left[top]
			left.remove_at(top)
			worth.remove_at(top)
			if e != veh.target and float(passed_over.get(e.eid, -1.0)) > w.time:
				continue
			want.append(e.eid)
			if not sight.hidden.has(e.eid):
				want_pick = e.eid
		var scores := PackedFloat64Array()
		sight.looked.clear()
		var got := veh.gunnery._first_seen(veh.gunnery._candidates(scores), scores, Vector3.UP, [])
		eq(sight.looked, want, "what they look at, look round %d" % k)
		eq(got.eid if got != null else 0, want_pick, "what they pick, look round %d" % k)
		veh.target = got
		picked += int(got != null)
	check(picked > 40, "they pick something often enough (%d)" % picked)


func test_each_enemy_squad_close_by_is_told_of_the_vehicle() -> void:
	var w := World.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var squads: Array[Squad] = []
	for i in 12:
		var q := Squad.new()
		q.world = w
		q.team = i % 2
		squads.append(q)
	for i in 120:
		var s := _man(w, rng)
		if s.team >= 0:
			s.squad = squads[rng.randi_range(0, 5) * 2 + s.team]
	var veh := _vehicle(w, "tank", 0, Vector3(5, 0, 5))
	w._rebuild_uhash()
	var want: Array[bool] = []
	for q in squads:
		want.append(w.soldiers.any(func(s: Soldier) -> bool:
			return s.squad == q and s.team == 1 and s.life == Soldier.Life.ALIVE and Defs.flat(s.position - veh.position).length() <= 30.0))
	veh.gunnery._report_self()
	for i in squads.size():
		eq(squads[i].known.has(veh.eid), want[i], "squad %d" % i)
	check(want.count(true) > 1, "some squads are close by")
