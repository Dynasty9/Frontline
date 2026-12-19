extends UnitTest
## The quick search for what stands near a spot answers just what the world's
## own does, in the same order, and a gun finds the enemy building it always did.


func test_the_quick_search_finds_the_same_things_in_the_same_order() -> void:
	await _search_like_the_world(false)


func test_the_native_index_finds_the_same_things_in_the_same_order() -> void:
	if ClassDB.class_exists("StructureGrid"):
		await _search_like_the_world(true)


func test_a_world_with_structures_already_listed_is_searched_by_script() -> void:
	var w := World.new()
	w.has_view = false
	var wall := _put_up(w, "house_wall", -1, Vector3(5, 0, 0), 2.0)
	w.combat = Combat.new(w)
	check(w.combat.standing == null, "The native index can't tell what order those came in, so it isn't used")
	check(StructureSearch.near(w, Vector3.ZERO, 4.0) == [wall], "The wall is found all the same")
	w.despawn(wall)
	await get_tree().process_frame
	w._exit_tree()
	w.free()


func _search_like_the_world(natively: bool) -> void:
	var w := World.new()
	w.has_view = false
	if natively:
		w.combat = Combat.new(w)
		check(w.combat.standing != null, "A new battle's structures are listed natively")
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var all: Array[Structure] = []
	# small things mostly, some as big as a village; on cell borders, and crowded
	for i in 400:
		var at := Vector3(rng.randf_range(-70, 70), rng.randf_range(-3, 9), rng.randf_range(-70, 70))
		if i % 9 == 0:
			at = Vector3(rng.randi_range(-4, 4) * World.SCELL, 0, rng.randi_range(-4, 4) * World.SCELL)
		all.append(_put_up(w, "tree", -1, at, rng.randf_range(0.2, 4.0) if i % 11 else rng.randf_range(8.0, 45.0)))
	# some moved, as a blast throws a car, and some gone
	for i in range(0, 400, 17):
		w._shash_remove(all[i])
		all[i].position += Vector3(rng.randf_range(-20, 20), 0, rng.randf_range(-20, 20))
		w._shash_add(all[i])
	for i in range(5, 400, 23):
		w.despawn(all[i])
	all[6].gone = true  # (still listed: passed over)
	var found := 0
	for k in 1500:
		var p := Vector3(rng.randf_range(-85, 85), rng.randf_range(-2, 6), rng.randf_range(-85, 85))
		var r: float = [0.0, 3.4, 5.0, 8.0, 16.0, 55.0][k % 6]
		if k % 10 == 0:
			p = Vector3(rng.randi_range(-5, 5) * World.SCELL, 0, rng.randi_range(-5, 5) * World.SCELL)
		elif k % 10 == 1:
			# right at the edge of one thing's reach
			var st := all[rng.randi_range(0, 399)]
			p = st.position + Vector3(r + st.radius, 0, 0)
		var want := w.structures_near(p, r)
		var got := StructureSearch.near(w, p, r)
		found += want.size()
		check(Array(got) == want, "The same things in the same order within %.1f m of %s" % [r, p])
	check(found > 5000, "The spots asked about must have things near them")
	for st: Structure in all:
		if not st.gone:
			w.despawn(st)
	all[6].free()
	await get_tree().process_frame
	w._exit_tree()
	w.free()


func test_a_gun_looks_for_a_building_only_where_the_enemy_has_one() -> void:
	var w := World.new()
	w.has_view = false
	w.combat = SeeingCombat.new(w)
	var tank := Vehicle.new()
	tank.world = w
	tank.team = 0
	var gunnery := VehicleGunnery.new(tank)
	_put_up(w, "house_wall", -1, Vector3(5, 0, 0), 2.0)
	_put_up(w, "barracks", 0, Vector3(10, 0, 0), 4.0)
	var wire := _put_up(w, "wire", 1, Vector3(8, 0, 0), 2.0)
	wire.vis_mask = 1
	var far := _put_up(w, "barracks", 1, Vector3(60, 0, 0), 4.0)
	far.vis_mask = 1
	check(gunnery._structure_target(Vector3.ZERO) == null, "Its own, the town's, wire and one out of reach are no targets")
	var close_by := _put_up(w, "barracks", 1, Vector3(58, 0, 0), 4.0)
	check(gunnery._structure_target(Vector3.ZERO) == null, "Nobody has seen that one yet")
	close_by.vis_mask = 1
	check(gunnery._structure_target(Vector3.ZERO) == close_by, "An enemy building whose wall is in reach is shelled")
	close_by.team = 0
	check(gunnery._structure_target(Vector3.ZERO) == null, "Taken, it's left alone")
	tank.free()
	for st: Structure in w.structures.duplicate():
		w.despawn(st)
	await get_tree().process_frame
	w._exit_tree()
	w.free()


class SeeingCombat extends Combat:
	func sees_structure(_from: Vector3, _st: Entity) -> bool:
		return true


func _put_up(w: World, kind: String, side: int, at: Vector3, r: float) -> Structure:
	var st := Structure.new()
	st.world = w
	st.eid = w.entities.size() + 1
	while w.entities.has(st.eid):
		st.eid += 1
	st.skind = kind
	st.team = side
	st.position = at
	st.radius = r
	w._register(st)
	w.add_child(st)
	w._shash_add(st)
	return st
