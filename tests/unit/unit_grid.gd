extends UnitTest
## With the native library the world's "who is near here" lookups (units_near,
## soldiers_near, enemy_squads_near, soldiers_by_line, soldiers_near_line) ask the UnitGrid it
## builds once a tick, which measures the units in reach from where they are
## now, instead of going through its own cells. They must give just what the
## cells give, in the same order: before anyone moves, after men (and
## vehicles) have moved in the tick, however far, and after units have been
## taken off the field in the tick.


func _world() -> World:
	var w := World.new()
	w.has_view = false
	w.time = 30.0
	w.terrain = TerrainMap.new(w)
	w.rng.seed = 881
	for i in 400:
		var s := Soldier.new()
		s.world = w
		s.eid = i + 1
		s.team = i % 3 - 1
		# (whole metres now and then, so some stand right on a cell's edge)
		var at := Vector3(w.rng.randf_range(-130, 130), 0, w.rng.randf_range(-130, 130))
		if i % 5 == 0:
			at = (at / World.HCELL).round() * World.HCELL
		s.position = at
		s.life = [Soldier.Life.ALIVE, Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD, Soldier.Life.HIDDEN][i % 5]
		if i % 4 != 0:
			var sq := Squad.new()
			sq.sid = i / 8
			s.squad = sq
		w.soldiers.append(s)
		w.entities[s.eid] = s
		w.add_child(s)
	for i in 20:
		var v := Vehicle.new()
		v.world = w
		v.eid = 1000 + i
		v.team = i % 3 - 1
		v.vkind = "tank"
		v.vdef = Defs.VEHICLES[v.vkind]
		v.position = Vector3(w.rng.randf_range(-130, 130), 0, w.rng.randf_range(-130, 130))
		v.gone = i % 7 == 0
		w.vehicles.append(v)
		w.entities[v.eid] = v
		w.add_child(v)
	return w


func _ids(arr: Array) -> Array:
	return arr.map(func(e: Variant) -> int: return e.eid)


## Every lookup at a spread of places, as eids.
func _asks(w: World) -> Array:
	var out := []
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	for i in 60:
		var p := Vector3(rng.randf_range(-150, 150), 0, rng.randf_range(-150, 150))
		var r: float = [6.0, 12.0, 30.0, 75.0][i % 4]
		out.append(_ids(w.units_near(p, r)))
		out.append(_ids(w.units_near(p, r, i % 2)))
		out.append(_ids(w.soldiers_near(p, r)))
		out.append(w.enemy_squads_near(p, r, i % 2).map(func(q: Squad) -> int: return q.sid))
		var b := p + Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(-120, 120))
		if i % 9 == 0:
			b = Vector3(p.x, 0, b.z)  # (straight along z)
		out.append(_ids(w.soldiers_by_line(p, b, [0.5, 2.0, 7.0][i % 3])))
		# a round's flight, as Combat._suppress asks along it and measures
		# the men it brings (the grid hands it only those who might be near)
		var a3 := p + Vector3(0, rng.randf_range(0.3, 2.0), 0)
		var b3 := b + Vector3(0, rng.randf_range(-1.0, 3.0), 0)
		var near_flight := func(s: Soldier) -> bool: return Defs.dist_point_segment(s.position + Vector3(0, 1.0, 0), a3, b3) < 3.0
		out.append(_ids(w.soldiers_near_line(a3, b3, 3.0).filter(near_flight)))
	return out


func test_the_grid_gives_what_the_cells_give() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return  # (no native library here: the cells are all there is)
	var w := _world()
	w.perception = ClassDB.instantiate("PerceptionSearch")
	w._rebuild_uhash()
	var by_cells := _asks(w)
	w.grid = ClassDB.instantiate("UnitGrid")
	w._rebuild_uhash()
	var by_grid := _asks(w)
	eq(by_grid.size(), by_cells.size(), "as many answers")
	var found := 0
	for i in by_cells.size():
		eq(by_grid[i], by_cells[i], "ask %d" % i)
		found += by_cells[i].size()
	check(found > 500, "the asks found plenty (%d)" % found)
	w.free()


## Every man takes a step of up to `step` metres, the same steps each time.
func _step_all(w: World, step: float, way: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for s: Soldier in w.soldiers:
		s.position += way * Vector3(rng.randf_range(-step, step), 0, rng.randf_range(-step, step))
	for v: Vehicle in w.vehicles:
		v.position += way * Vector3(rng.randf_range(-4.0 * step, 4.0 * step), 0, rng.randf_range(-4.0 * step, 4.0 * step))


func test_men_who_moved_in_the_tick_are_measured_where_they_are_now() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	# (two worlds alike: stepping back would not land every man exactly where
	# he stood, and one on a cell's edge would change cells)
	var wc := _world()
	wc.perception = ClassDB.instantiate("PerceptionSearch")
	wc._rebuild_uhash()
	_step_all(wc, 6.0, 1.0)
	var by_cells := _asks(wc)
	wc.free()
	var w := _world()
	w.perception = ClassDB.instantiate("PerceptionSearch")
	w.grid = ClassDB.instantiate("UnitGrid")
	w._rebuild_uhash()
	_step_all(w, 6.0, 1.0)
	var by_grid := _asks(w)
	for i in by_cells.size():
		eq(by_grid[i], by_cells[i], "ask %d" % i)
	check(by_grid != _asks_from_start(w), "the steps changed some answers")
	w.free()


## The answers had nobody moved (the grid rebuilt where they stand).
func _asks_from_start(w: World) -> Array:
	_step_all(w, 6.0, -1.0)
	var out := _asks(w)
	_step_all(w, 6.0, 1.0)
	return out


## The same world, cells or grid, with every ninth unit despawned after the
## tick's grid was built.
func _asks_after_despawns(use_grid: bool) -> Array:
	var w := _world()
	w.perception = ClassDB.instantiate("PerceptionSearch")
	if use_grid:
		w.grid = ClassDB.instantiate("UnitGrid")
	w._rebuild_uhash()
	var units: Array[Entity] = []
	units.append_array(w.soldiers)
	units.append_array(w.vehicles)
	var n := 0
	for i in units.size():
		if i % 9 == 4 and not units[i].gone:
			w.despawn(units[i])
			n += 1
	check(n > 30, "units despawned (%d)" % n)
	var out := _asks(w)
	for e: Entity in units:
		if e.is_inside_tree():
			e.free()
	w.free()
	return out


func test_units_taken_off_in_the_tick_are_never_named() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var by_cells := _asks_after_despawns(false)
	var by_grid := _asks_after_despawns(true)
	for i in by_cells.size():
		eq(by_grid[i], by_cells[i], "ask %d" % i)


## Men fall, change squads and lose theirs after the tick's grid is built: a
## shot is heard by the squads as they stand at that moment (the grid reads
## each man's life and squad from his row in SoldierBody's table).
func _shuffle_squads(w: World) -> void:
	for i in w.soldiers.size():
		var s := w.soldiers[i]
		match i % 7:
			1: s.life = Soldier.Life.DOWNED
			2: s.life = Soldier.Life.ALIVE
			3: s.squad = w.soldiers[(i * 5 + 1) % w.soldiers.size()].squad
			4: s.squad = null


func test_the_squads_in_earshot_are_those_of_this_moment() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var wc := _world()
	wc.perception = ClassDB.instantiate("PerceptionSearch")
	wc._rebuild_uhash()
	var before := _asks(wc)
	_shuffle_squads(wc)
	var by_cells := _asks(wc)
	wc.free()
	var w := _world()
	w.perception = ClassDB.instantiate("PerceptionSearch")
	w.grid = ClassDB.instantiate("UnitGrid")
	w._rebuild_uhash()
	_shuffle_squads(w)
	var by_grid := _asks(w)
	for i in by_cells.size():
		eq(by_grid[i], by_cells[i], "ask %d" % i)
	check(before != by_cells, "the changes told in some answers")
	w.free()


## The grid takes each unit over from its last build where it can. Men come,
## go, hide and change places in the list from one build to the next, a few
## at a time and many at once, and every build must still give what a world's
## own cells give.
func test_a_changing_list_is_followed_from_build_to_build() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var w := _world()
	w.perception = ClassDB.instantiate("PerceptionSearch")
	var kept: RefCounted = ClassDB.instantiate("UnitGrid")
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var away: Array[Soldier] = []
	for round_no in 12:
		for k in [0, 1, 3, 40][round_no % 4]:
			var i := rng.randi_range(0, w.soldiers.size() - 1)
			match rng.randi_range(0, 3):
				0: away.append(w.soldiers.pop_at(i))
				1: w.soldiers[i].life = Soldier.Life.HIDDEN
				2: w.soldiers[i].life = Soldier.Life.ALIVE
				3: w.soldiers.append(w.soldiers.pop_at(i))
		if round_no % 3 == 2:
			w.soldiers.append_array(away)
			away.clear()
		w._rows.clear()  # (the list changed behind the world's back: its rows are looked up afresh)
		w.grid = null
		w._rebuild_uhash()
		var by_cells := _asks(w)
		w.grid = kept
		w._rebuild_uhash()
		eq(_asks(w), by_cells, "build %d" % round_no)
	w.free()
