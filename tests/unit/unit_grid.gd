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
		var misses := []
		if w.grid:
			var pairs: Array = w.grid.near_misses(a3, b3, 3.0, 0)
			for k: int in range(0, pairs.size(), 2):
				misses.append([(pairs[k] as Soldier).eid, pairs[k + 1]])
		else:
			for man: Soldier in w.soldiers_by_line(a3, b3, 3.0):
				if man.team != 0 and man.life == Soldier.Life.ALIVE:
					var d := Defs.dist_point_segment(man.position + Vector3.UP, a3, b3)
					if d < 3.0:
						misses.append([man.eid, d])
		out.append(misses)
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


## Men killed off and gone for good in the middle of a tick leave their rows in
## SoldierBody's table to whoever comes next. Neither they nor the newcomers in
## their rows (who aren't in the grid till it's next built) may be found, and
## the rest are measured where they stand.
func test_a_newcomer_in_a_freed_mans_row_is_not_taken_for_him() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var answers := []
	for use_grid: bool in [false, true]:
		var w := _world()
		w.perception = ClassDB.instantiate("PerceptionSearch")
		if use_grid:
			w.grid = ClassDB.instantiate("UnitGrid")
		w._rebuild_uhash()
		var out: Array[Soldier] = []
		for i in range(4, w.soldiers.size(), 9):
			out.append(w.soldiers[i])
		var rows := {}
		for s in out:
			rows[s.body.slot()] = true
			w.despawn(s)
			if use_grid:  # (the cells still list them, by name)
				s.free()
		var newcomers: Array[Soldier] = []
		var in_their_rows := 0
		for i in out.size():
			var s := Soldier.new()
			s.team = i % 2
			s.position = Vector3(i, 0, -i)
			in_their_rows += int(rows.has(s.body.slot()))
			newcomers.append(s)
		if use_grid:
			check(in_their_rows > 30, "newcomers in freed men's rows (%d)" % in_their_rows)
		_step_all(w, 3.0, 1.0)
		answers.append(_asks(w))
		for s in newcomers:
			s.free()
		if not use_grid:
			for s in out:
				if not s.is_queued_for_deletion():
					s.free()
		w.free()
	for i: int in answers[0].size():
		eq(answers[1][i], answers[0][i], "ask %d" % i)


func test_near_misses_check_the_live_side_and_life_at_the_instant_of_the_shot() -> void:
	var w := World.new()
	w.grid = UnitGrid.new()
	w.perception = PerceptionSearch.new()
	w.terrain = TerrainMap.new(w)
	var man := Soldier.new()
	man.world = w
	man.team = 0
	man.eid = 1
	w.soldiers.append(man)
	w.add_child(man)
	w._rebuild_uhash()
	var at := Vector3.UP
	eq(w.grid.near_misses(at, at, 3.0, 0), [], "a friendly at the muzzle")
	man.team = 1
	eq(w.grid.near_misses(at, at, 3.0, 0), [man, 0.0], "changed sides after the grid was built")
	man.position.x = 3.0
	eq(w.grid.near_misses(at, at, 3.0, 0), [], "exactly at the radius")
	man.position.x = 2.0
	eq(w.grid.near_misses(at, at, 3.0, 0), [man, 2.0], "inside it")
	man.life = Soldier.Life.DOWNED
	eq(w.grid.near_misses(at, at, 3.0, 0), [], "downed since the last round")
	w.free()


func test_close_foot_searches_follow_the_live_men_in_cell_order() -> void:
	var w := _world()
	w.grid = UnitGrid.new()
	w.perception = PerceptionSearch.new()
	# Dense enough to have several neighbours, across four cells.
	for s: Soldier in w.soldiers:
		s.position *= 0.02
	w._rebuild_uhash()
	var native: RefCounted = w.grid
	for turn: int in 2:
		if turn == 1:
			_step_all(w, 0.25, 1.0)
			for i: int in range(0, w.soldiers.size(), 7):
				w.soldiers[i].team = 1 - w.soldiers[i].team
				w.soldiers[i].life = Soldier.Life.DEAD if i % 2 else Soldier.Life.ALIVE
		for s: Soldier in w.soldiers:
			if s.life != Soldier.Life.ALIVE:
				continue
			var first: Soldier = null
			for other: Soldier in w.soldiers_near(s.position, 1.9):
				if other.team >= 0 and other.team != s.team and other.life == Soldier.Life.ALIVE:
					first = other
					break
			eq(native.melee_candidate(s.position, s.team, 1.9), first, "first opponent in reach")
			var push := Vector3.ZERO
			for other: Soldier in w.soldiers_near(s.position, 0.85):
				if other == s or other.life in [Soldier.Life.HIDDEN, Soldier.Life.DEAD]:
					continue
				var d := Defs.flat(s.position - other.position)
				if d.length() < 0.01:
					push = Vector3.INF
					break
				push += d.normalized() * (0.85 - d.length())
			eq(native.separation(s.position, s.get_instance_id(), 0.85), push, "same push or a draw of the dice")
	w.free()


func test_overlapping_men_draw_the_same_dice_and_skip_a_flying_opponent() -> void:
	var w := World.new()
	w.grid = UnitGrid.new()
	w.perception = PerceptionSearch.new()
	w.terrain = TerrainMap.new(w)
	w.rng.seed = 13
	for i: int in 3:
		var s := Soldier.new()
		s.world = w
		s.team = mini(i, 1)
		s.eid = i + 1
		w.add_child(s)
		w.soldiers.append(s)
	var man := w.soldiers[0]
	man.wdef = {"range": 40.0}
	w.soldiers[1].flinging = true
	w._rebuild_uhash()
	var before := w.rng.state
	man._compute_sep_work()
	var push := man._sep
	var after := w.rng.state
	check(after != before, "the men had to choose which way to step")
	check(SoldierSpecialWeapons.try_melee(man), "an opponent in reach")
	eq(man.act_data.target, w.soldiers[2], "the man behind the one in flight")
	w.grid = null
	w._rebuild_uhash()
	w.rng.state = before
	man._compute_sep_work()
	eq(man._sep, push, "same push")
	eq(w.rng.state, after, "same draws")
	w.free()


func test_units_taken_off_in_the_tick_are_never_named() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var by_cells := _asks_after_despawns(false)
	var by_grid := _asks_after_despawns(true)
	for i in by_cells.size():
		eq(by_grid[i], by_cells[i], "ask %d" % i)


func test_rebuilding_after_an_empty_tick_preserves_cell_order() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var grid: RefCounted = ClassDB.instantiate("UnitGrid")
	var a := Node3D.new()
	var b := Node3D.new()
	var c := Node3D.new()
	b.position.x = -48.0
	for order: Array in [[a, b, c], [c, b, a]]:
		var xz := PackedFloat64Array([0, 0, -48, 0, 0, 0])
		check(grid.rebuild(12.0, order, xz, PackedInt32Array([0, 1, 0]), PackedByteArray([0, 0, 0])), "rebuild")
		eq(grid.near(0.0, 0.0, 60.0, -1), [b, order[0], order[2]])
		check(grid.rebuild(12.0, [], PackedFloat64Array(), PackedInt32Array(), PackedByteArray()), "empty tick")
		eq(grid.near(0.0, 0.0, 60.0, -1), [])
	a.free()
	b.free()
	c.free()
