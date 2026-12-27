extends UnitTest
class Observer extends Soldier:
	var candidates := []
	var eyes := 0
	var excludes := 0
	func scan_candidates() -> Array: return candidates
	func scan_eye() -> Vector3:
		eyes += 1
		return Vector3(2, 1, 3)
	func get_exclude() -> Array:
		excludes += 1
		return []

class Sight extends Combat:
	var checks := 0
	func _init(w: World) -> void:
		super(w)
		_sight = null  # (a look round asks can_see_from, below, of each thing)

	func can_see_from(eye: Vector3, e: Entity, ex: Array) -> bool:
		assert(eye == Vector3(2, 1, 3) and ex.is_empty())
		checks += 1
		return e.eid % 2 == 0

func reference(w: World, a: Vector3, b: Vector3) -> bool:
	for p: Projectile in w.projectiles:
		if p.ptype == "smoke" and p.smoke_r > 0.8 and Defs.seg_sphere(a, b, p.position + Vector3(0, 1.4, 0), p.smoke_r):
			return true
	for sm in w.fires.smokes:
		if Defs.seg_sphere(a, b, sm[0], sm[1]):
			return true
	return false

func test_visibility_working_sets_preserve_smoke_lifecycle_and_scan() -> void:
	var w := World.new()
	w.has_view = false
	w.combat = Combat.new(w)
	w.fires = Fires.new(w)
	for i in 200:
		var p: Projectile = w.spawn("projectile", {"ptype": "smoke" if i % 20 == 0 else "frag", "pos": Vector3(i - 100, 0, i % 7)})
		p.smoke_r = 3.0 if i % 40 == 0 else 0.5
	assert(w.smoke_projectiles.size() == 10)
	w.rng.seed = 736
	for i in 1000:
		var a2 := Vector3(w.rng.randf_range(-110, 110), 1.4, w.rng.randf_range(-10, 20))
		var b2 := Vector3(w.rng.randf_range(-110, 110), 1.4, w.rng.randf_range(-10, 20))
		assert(w.combat.smoke_blocks(a2, b2) == reference(w, a2, b2))
	var changed: Projectile = w.projectiles[1]
	changed.apply_props({"ptype": "smoke"})
	changed.ptype = "smoke"
	assert(w.smoke_projectiles.size() == 11, "Property refreshes must not duplicate smoke")
	changed.smoke_r = 4.0
	changed.position = Vector3(0, 0, 100)
	var a := Vector3(-10, 1.4, 100)
	var b := Vector3(10, 1.4, 100)
	assert(w.combat.smoke_blocks(a, b), "Live radius and position changes must be visible immediately")
	changed.ptype = "frag"
	assert(w.smoke_projectiles.size() == 10 and not w.combat.smoke_blocks(a, b))
	changed.ptype = "smoke"
	w.despawn(changed)
	assert(w.smoke_projectiles.size() == 10 and not w.combat.smoke_blocks(a, b))
	w.fires.smokes.append([Vector3(0, 1.4, 100), 4.0])
	w.combat.smoke_changed()  # (as the world does after each fire tick)
	assert(w.combat.smoke_blocks(a, b), "Burning terrain must still screen sight")
	await get_tree().process_frame
	changed.free()
	w._graveyard.clear()
	var observer := Observer.new()
	observer.world = w
	w.add_child(observer)
	var sight := Sight.new(w)
	w.combat = sight
	for i in range(1, 11):
		var target := Soldier.new()
		target.eid = i
		w.add_child(target)
		observer.candidates.append([float(i * i), target])
	observer._scan_work()
	assert(sight.checks == 7 and observer.eyes == 1 and observer.excludes == 1)
	assert(observer.vis_targets.map(func(e): return e.eid) == [2, 4, 6])
	assert(observer.target.eid == 2, "Nearest visible candidate keeps the same priority")
	observer.target = observer.candidates[5][1]
	observer._scan_work()
	assert(observer.target.eid == 6, "The current target keeps its existing preference")
	w.free()


func test_eyes_on_one_spot_keep_their_order_and_day_and_night_ranges() -> void:
	var w := World.new()
	w.terrain = TerrainMap.new(w)
	var rules := Rules.new(w)
	w.rules = rules
	w.flares = Flares.new(w)
	w.time = 100.0
	w.dark = true
	var r := Rules.VC
	var first := Vector4(0, 2, 0, r)  # (half as far in the dark)
	var second := Vector4(0, 4, 0, r)
	# in the first eye's reach in the dark, past it, the same having just fired, and past both
	var men: Array[Entity] = []
	for x: float in [r * 0.4, r * 0.75, r * 0.75, r * 1.1]:
		var s := Soldier.new()
		s.world = w
		s.team = 1
		s.position = Vector3(x, 0, 0)
		men.append(s)
	(men[2] as Soldier).last_shot_t = w.time
	rules._look_at(men)
	var seen := func(eyes: Array, nights: Array) -> Array:
		return Array(rules._seen_by(0, PackedVector4Array(eyes), PackedFloat64Array(nights)))
	eq(seen.call([first], [0.5]), [1, 0, 2, 0], "the first eye alone: half its reach, but for a man who fired")
	eq(seen.call([second], [1.0]), [1, 1, 1, 0], "the second alone: all its reach")
	eq(seen.call([first, second], [0.5, 1.0]), [1, 1, 2, 0], "both: the first is asked first")
	eq(seen.call([second, first], [1.0, 0.5]), [1, 1, 1, 0], "and so is the second, put first")
	eq(seen.call([first], []), [1, 1, 1, 0], "by day: all its reach")
	for m in men:
		m.free()
	w.free()


func test_fog_horizon_reads_new_ground_after_terrain_changes() -> void:
	var w := World.new()
	w.terrain = TerrainMap.new(w)
	var fog := FogView.new()
	fog.world = w
	var k := FogView.N / FogView.span()
	var o := MapDims.HALF + FogView.MARGIN
	fog._observers.append(Vector4(0, 2, 0, 56))
	fog._update_terrain_mask(k, o)
	var centre := floori(o * k)
	var index := centre * FogView.N + centre + 1
	assert(fog._pixel_heights[index] == 0.0)
	var key: Vector4i = fog._visibility_cache.keys()[0]
	var flat: PackedInt32Array = fog._visibility_cache[key]
	w.terrain.dh.fill(10.0)
	w.terrain.version += 1
	fog._update_terrain_mask(k, o)
	assert(fog._pixel_heights[index] == 10.0)
	assert(fog._visibility_cache[key].size() < flat.size())
	fog.free()
	w.free()


func test_fog_shading_fades_out_through_the_commanders_eyes() -> void:
	var w := World.new()
	assert(not FogView.in_person(w))
	var p := Pilot.new()
	w.pilot = p
	assert(not FogView.in_person(w))
	var cv := CommanderView.new()
	p.cview = cv
	assert(not FogView.in_person(w))
	var s := Soldier.new()
	cv.s = s
	assert(FogView.in_person(w))
	cv.s = null
	assert(not FogView.in_person(w))
	# eased, not snapped: gone after PERSON_FADE, back after as long again
	var k := 0.0
	k = FogView.person_after(k, true, FogView.PERSON_FADE * 0.5)
	assert(is_equal_approx(k, 0.5))
	k = FogView.person_after(k, true, FogView.PERSON_FADE)
	assert(k == 1.0)
	k = FogView.person_after(k, false, FogView.PERSON_FADE)
	assert(k == 0.0)
	s.free()
	cv.free()
	p.free()
	w.free()


class Reports extends Rules:
	var observations: Array[PackedByteArray] = [PackedByteArray(), PackedByteArray()]

	func _seen_by(t: int, _eyes: PackedVector4Array, _nights: PackedFloat64Array, from := 0, to := 1 << 30) -> PackedByteArray:
		return observations[t].slice(from, to)


func test_soldier_masks_and_intel_follow_the_individual_reports() -> void:
	var w := World.new()
	w.has_view = false
	w.flares = Flares.new(w)
	var rules := Reports.new(w)
	var reference_rules := Rules.new(w)
	for i in 36:
		var s := Soldier.new()
		s.world = w
		s.team = i % 3 - 1
		s.eid = i + 1
		s.life = [Soldier.Life.ALIVE, Soldier.Life.HIDDEN, Soldier.Life.DOWNED, Soldier.Life.DEAD][i / 9]
		w.add_child(s)
		w.soldiers.append(s)
		for t in 2:
			rules.observations[t].append(0 if s.team == t else (i / 3) % 3)
	for turn in 2:
		w.time += 1.0
		var expected := []
		for i in w.soldiers.size():
			var s := w.soldiers[i]
			s.position.x += 1.0
			var before := s.vis_mask
			s.net_dirty = false
			reference_rules._vis_ent(s, rules.observations[0][i], rules.observations[1][i])
			expected.append([s.vis_mask, s.net_dirty])
			s.vis_mask = before
			s.net_dirty = false
		var stats := w.stats.duplicate()
		w.stats.clear()
		rules._visibility()
		eq(w.stats, stats, "the same sightings in the dark")
		w.stats.clear()
		eq(rules.sighted, reference_rules.sighted, "same intel after turn %d" % turn)
		for i in w.soldiers.size():
			var s := w.soldiers[i]
			eq([s.vis_mask, s.net_dirty], expected[i], "same mask and replication for %d" % i)
	w.free()
