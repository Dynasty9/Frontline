extends UnitTest


func test_the_perception_index_finds_what_a_full_scan_finds() -> void:
	var w := World.new()
	w.has_view = false
	w.time = 30.0
	w.terrain = TerrainMap.new(w)
	w.rng.seed = 4719
	for i in 350:
		var s := Soldier.new()
		s.world = w
		s.eid = i + 1
		s.team = i % 3 - 1
		s.position = Vector3(w.rng.randf_range(-110, 110), 0, w.rng.randf_range(-110, 110))
		s.life = [Soldier.Life.ALIVE, Soldier.Life.DOWNED, Soldier.Life.DEAD, Soldier.Life.HIDDEN][i % 4]
		s.posture = Soldier.Post.PRONE if i % 5 == 0 else Soldier.Post.STAND
		s.last_shot_t = 29.0 if i % 7 == 0 else 0.0
		w.soldiers.append(s)
		w.entities[s.eid] = s
		w.add_child(s)
		var idx := w.terrain.idx_of(s.position)
		w.terrain.netted[idx] = 1 if i % 9 == 0 else 0
		w.terrain.trench[idx] = 1 if i % 11 == 0 else 0
	for i in 24:
		var vehicle := Vehicle.new()
		vehicle.world = w
		vehicle.eid = 1000 + i
		vehicle.team = i % 3 - 1
		vehicle.vkind = "gunship" if i % 4 == 0 else "tank"
		vehicle.vdef = Defs.VEHICLES[vehicle.vkind]
		vehicle.position = Vector3(w.rng.randf_range(-110, 110), 20.0 if i % 4 == 0 else 0.0, w.rng.randf_range(-110, 110))
		w.vehicles.append(vehicle)
		w.entities[vehicle.eid] = vehicle
		w.add_child(vehicle)
		w.terrain.netted[w.terrain.idx_of(vehicle.position)] = i % 2
	var native_search: RefCounted
	if ClassDB.class_exists("PerceptionSearch"):
		native_search = ClassDB.instantiate("PerceptionSearch")
		w.perception = native_search
	w._rebuild_uhash()
	w.perception = null
	if native_search:
		w._rebuild_uhash()
	for s: Soldier in w.soldiers:
		if s.team < 0:
			continue
		var expected := []
		for e: Entity in w.soldiers + w.vehicles:
			if e.team < 0 or e.team == s.team:
				continue
			var r := maxf(s.sight_range(), 85.0)
			if e is Soldier:
				if e.life not in [Soldier.Life.ALIVE, Soldier.Life.DOWNED] or (e.life == Soldier.Life.DOWNED and w.time - e.last_shot_t > 2.0):
					continue
				r = s.sight_range() * w.terrain.concealment(e.position)
				if w.time - e.last_shot_t > 8.0 and not e.is_moving() and (e.at_cover or e.posture == Soldier.Post.PRONE):
					r *= 0.7
			elif not e.is_air() and w.terrain.netted[w.terrain.idx_of(e.position)] > 0:
				r *= 0.5
			var distance := Defs.flat(s.position - e.position).length_squared()
			if distance <= r * r:
				expected.append([distance, e])
		expected.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1].eid < b[1].eid))
		if expected.size() > 7:
			expected.resize(7)
		var actual := s.scan_candidates()
		var actual_ids := actual.map(func(item): return item[1].eid)
		var expected_ids := expected.map(func(item): return item[1].eid)
		if actual_ids != expected_ids:
			push_error("Perception differs from exhaustive search for %d" % s.eid)
		if native_search:
			w.perception = native_search
			var native_ids := s.scan_candidates().map(func(item): return item[1].eid)
			w.perception = null
			if native_ids != expected_ids:
					push_error("Native perception differs from exhaustive search for %d" % s.eid)
	# World owns the test soldiers; it never entered the scene tree.
	w.free()


func test_seven_nearest_break_ties_by_id_even_across_cell_edges() -> void:
	var search := PerceptionSearch.new()
	var meta := PackedInt32Array()
	var values := PackedFloat64Array()
	for i: int in range(12, 0, -1):
		meta.append_array(PackedInt32Array([i, 1, 0]))
		values.append_array(PackedFloat64Array([24.0 if i % 2 else -24.0, 0.0, 1.0]))
	search.rebuild(meta, values)
	eq(search.nearest(0, 0, 0, 24), PackedInt32Array([1, 2, 3, 4, 5, 6, 7]), "at the edge of sight")
	eq(search.nearest(0, 0, 1, 24), PackedInt32Array(), "all friendly")


func test_shared_cells_follow_movement_and_team_changes() -> void:
	var w := World.new()
	var s := Soldier.new()
	s.team = 1
	w.add_child(s)
	w.soldiers.append(s)
	w._rebuild_uhash()
	var origin := Vector2i.ZERO
	var nearby := w.scan_neighbours(origin, 0)
	assert(nearby.size() == 1 and w.perception_cells[nearby[0]] == origin)
	assert(w.scan_neighbours(origin, 1).is_empty())
	s.position.x = -World.HCELL
	w._rebuild_uhash()
	nearby = w.scan_neighbours(origin, 0)
	assert(nearby.size() == 1 and w.perception_cells[nearby[0]] == Vector2i.LEFT)
	s.team = 0
	w._rebuild_uhash()
	assert(w.scan_neighbours(origin, 0).is_empty())
	assert(w.scan_neighbours(origin, 1) == nearby)
	w.soldiers.clear()
	w._rebuild_uhash()
	assert(w.scan_neighbours(origin, 1).is_empty())
	w.free()


func test_seventh_contact_breaks_distance_ties_by_id_after_rebuild() -> void:
	if not ClassDB.class_exists("PerceptionSearch"):
		return
	var search: RefCounted = ClassDB.instantiate("PerceptionSearch")
	var meta := PackedInt32Array()
	var values := PackedFloat64Array()
	# Visit the larger ids first across two cells. The last, closer contact
	# must displace the seventh result even after the list has filled.
	for id in range(10, 0, -1):
		meta.append_array(PackedInt32Array([id, 1, 0]))
		values.append_array(PackedFloat64Array([-24 if id > 5 else 24, 0, 1]))
	meta.append_array(PackedInt32Array([11, 1, 0]))
	values.append_array(PackedFloat64Array([1, 0, 1]))
	for _pass_index in 2:
		check(search.rebuild(meta, values), "build contacts")
		eq(search.nearest(0.0, 0.0, 0, 56.0), PackedInt32Array([11, 1, 2, 3, 4, 5, 6]))
		check(search.rebuild(PackedInt32Array(), PackedFloat64Array()), "clear contacts")
		eq(search.nearest(0.0, 0.0, 0, 56.0), PackedInt32Array())
