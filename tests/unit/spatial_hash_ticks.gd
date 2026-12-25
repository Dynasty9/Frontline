extends UnitTest
## The native "who is near here" grid keeps its list of units from one tick to
## the next and changes only what changed, and reads a man's squad and life
## off his row in SoldierBody's table. Over many ticks of a side that shrinks,
## grows, changes squads and goes to ground it must still answer just what the
## world's own cells do. The sight search must find the right contacts however
## far apart they stand.


func _soldier(w: World, eid: int, squads: Array[Squad], rng: RandomNumberGenerator) -> Soldier:
	var s := Soldier.new()
	s.world = w
	s.eid = eid
	s.body.eid = eid
	s.team = eid % 2
	s.squad = squads[rng.randi_range(0, squads.size() - 1)]
	s.position = Vector3(rng.randf_range(-120, 120), 0, rng.randf_range(-120, 120))
	w.entities[eid] = s
	w.add_child(s)
	return s


func _ids(arr: Array) -> Array:
	return arr.map(func(e: Variant) -> int: return e.eid)


## What the lookups say, by the native grid or (grid taken away) by the cells.
func _asks(w: World, squads: Array[Squad], at: Array[Vector3]) -> Array:
	var out := []
	for k in at.size():
		var r: float = [8.0, 30.0, 75.0][k % 3]
		out.append(_ids(w.soldiers_near(at[k], r)))
		out.append(w.enemy_squads_near(at[k], r, k % 2).map(func(q: Squad) -> int: return squads.find(q)))
	return out


func test_the_grid_keeps_up_with_men_who_come_go_and_change_squad() -> void:
	if not ClassDB.class_exists("UnitGrid"):
		return
	var w := World.new()
	w.has_view = false
	w.time = 30.0
	w.terrain = TerrainMap.new(w)
	w.perception = ClassDB.instantiate("PerceptionSearch")
	var grid: RefCounted = ClassDB.instantiate("UnitGrid")
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var squads: Array[Squad] = []
	for i in 20:
		squads.append(Squad.new())
	var next := 1
	for i in 200:
		w.soldiers.append(_soldier(w, next, squads, rng))
		next += 1
	var found := 0
	for tick in 40:
		for k in 6:
			var s: Soldier = w.soldiers[rng.randi_range(0, w.soldiers.size() - 1)]
			match rng.randi_range(0, 4):
				0: s.life = Soldier.Life.HIDDEN if s.life == Soldier.Life.ALIVE else Soldier.Life.ALIVE
				1: s.life = Soldier.Life.DEAD
				2: s.squad = squads[rng.randi_range(0, squads.size() - 1)]
				3: s.squad = null
				4:
					# (gone for good, and a new man in his place at the end of the list)
					w.soldiers.erase(s)
					w.entities.erase(s.eid)
					grid.forget(s)
					s.free()
					w.soldiers.append(_soldier(w, next, squads, rng))
					next += 1
		for s in w.soldiers:
			s.position += Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1))
		w._rows.clear()  # (as the world works them out again once the men change)
		w.grid = grid
		w._rebuild_uhash()
		# (and some of it changes after the grid is built, before it's asked)
		w.soldiers[tick].squad = squads[tick % squads.size()]
		var hit: Soldier = w.soldiers[tick + 50]
		if hit.life != Soldier.Life.HIDDEN:  # (a hidden man isn't in the grid: he'd be in the cells, built after)
			hit.life = Soldier.Life.DOWNED
		var at: Array[Vector3] = []
		for k in 24:
			at.append(Vector3(rng.randf_range(-130, 130), 0, rng.randf_range(-130, 130)))
		var by_grid := _asks(w, squads, at)
		w.grid = null
		w._rebuild_uhash()
		var by_cells := _asks(w, squads, at)
		eq(by_grid, by_cells, "tick %d" % tick)
		for a: Array in by_cells:
			found += a.size()
	check(found > 2000, "the asks found plenty (%d)" % found)
	w.free()


func test_the_sight_search_finds_contacts_however_far_apart() -> void:
	if not ClassDB.class_exists("PerceptionSearch"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = 6
	# (a tight fight, a map's width, and one contact so far off that the cells
	# have to grow; then none at all)
	for spread: float in [60.0, 1500.0, 400000.0, 0.0]:
		var search: RefCounted = ClassDB.instantiate("PerceptionSearch")
		for tick in 3:
			var meta := PackedInt32Array()
			var values := PackedFloat64Array()
			for i in (300 if spread > 0.0 else 0):
				meta.append_array([i + 1, rng.randi_range(-1, 1), 1 if i % 9 == 0 else 0])
				# (most of them in the middle, on whole metres: some just as near as others)
				var wide := spread if i % 10 == 0 else minf(spread, 200.0)
				values.append_array([roundf(rng.randf_range(-wide, wide)), roundf(rng.randf_range(-wide, wide)), [1.0, 0.7, 0.5, 0.0][i % 4]])
			check(search.rebuild(meta, values), "the contacts are taken")
			var found := 0
			for k in 60:
				var x := roundf(rng.randf_range(-250, 250))
				var z := roundf(rng.randf_range(-250, 250))
				if k % 10 == 0 and not values.is_empty():
					var j := rng.randi_range(0, values.size() / 3 - 1) * 3
					x = values[j] + 3.0
					z = values[j + 1]
				var sight: float = [40.0, 90.0, 160.0][k % 3]
				var want := []
				for j in range(0, meta.size(), 3):
					if meta[j + 1] < 0 or meta[j + 1] == k % 2 or values[j + 2] <= 0.0:
						continue
					var d2 := (values[j] - x) * (values[j] - x) + (values[j + 1] - z) * (values[j + 1] - z)
					var reach := (maxf(sight, 85.0) if meta[j + 2] != 0 else sight) * values[j + 2]
					if d2 <= reach * reach:
						want.append([d2, meta[j]])
				want.sort()
				var ids := PackedInt32Array(want.slice(0, 7).map(func(c: Array) -> int: return c[1]))
				eq(search.nearest(x, z, k % 2, sight), ids, "spread %s, from %s, %s" % [spread, x, z])
				found += ids.size()
			check(found > 10 or spread == 0.0, "spread %s: found %d" % [spread, found])
