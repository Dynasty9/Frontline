extends UnitTest
## A lorry's road clears the scenery in its way (Rules._bulldoze). It's laid
## again in the middle of a battle, whenever a FOB is finished or a town taken,
## so it looks through the hash for itself: it must take the same pieces, in
## the same order, as asking for every stretch's neighbours did.


class Site extends World:
	var cleared := PackedInt32Array()

	func despawn(e: Entity) -> void:
		if e.gone:
			return
		e.gone = true
		cleared.append(e.eid)
		_shash_remove(e as Structure)


## What _bulldoze did before it read the hash itself.
static func _old_way(world: World, poly: PackedVector3Array) -> void:
	for i in range(poly.size() - 1):
		var a := poly[i]
		var b := poly[i + 1]
		for st: Structure in world.structures_near((a + b) * 0.5, a.distance_to(b) * 0.5 + 4.0):
			if st.team >= 0 or not st.smashable or st.gone:
				continue
			if Defs.dist_point_segment(Defs.flat(st.position), Defs.flat(a), Defs.flat(b)) < 2.6 + st.foot.length() * 0.5:
				world.despawn(st)


## (native: listed in the native copy of the index too, as a battle's host
## lists them, so that's what the road asks)
func _town(s: int, native := false) -> Site:
	var w := Site.new()
	w.has_view = false
	if native:
		w.combat = Combat.new(w)
	var rng := RandomNumberGenerator.new()
	rng.seed = s
	for i in 900:
		var st := Structure.new()
		st.world = w
		st.eid = i + 1
		st.skind = StructureKind.HOUSE_WALL if i % 3 else StructureKind.CAR
		st.position = Vector3(rng.randf_range(-90, 90), rng.randf_range(0, 12), rng.randf_range(-90, 90))
		st.foot = Vector2(rng.randf_range(0.2, 9.0), rng.randf_range(0.2, 2.0))
		st.radius = st.foot.length() + 0.5
		st.team = rng.randi_range(0, 1) if rng.randf() < 0.2 else -1
		st.smashable = rng.randf() < 0.8
		w.add_child(st)
		w._shash_add(st)
	return w


func test_a_road_clears_the_same_scenery_in_the_same_order() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for s in 6:
		var now := _town(s, s >= 3)
		var before := _town(s)
		var rules := Rules.new(now)
		for road in 3:
			var poly := PackedVector3Array()
			var p := Vector3(rng.randf_range(-80, 80), 0, rng.randf_range(-80, 80))
			for k in 14:
				poly.append(p)
				p += Vector3(rng.randf_range(-14, 14), rng.randf_range(-1, 1), rng.randf_range(-14, 14))
			poly.append(p)
			poly.append(p)  # (a stretch of no length)
			rules._bulldoze(poly)
			_old_way(before, poly)
		check(now.cleared.size() > 20, "The roads had scenery in the way")
		eq(now.cleared, before.cleared, "what was cleared, in order (town %d)" % s)
		check(now.cleared.size() < 600, "Most of the town still stands")
		if s >= 3 and ClassDB.class_exists("StructureGrid"):
			check(now.combat.standing != null, "The road asked the native index (town %d)" % s)
		now.free()
		before.free()


## A piece of scenery put down after the town was laid out (rubble, a wreck,
## a wall thrown by a blast), listed in the hash as the world lists it.
static func _put(w: Site, eid: int, at: Vector3, rng: RandomNumberGenerator) -> void:
	var st := Structure.new()
	st.world = w
	st.eid = eid
	st.skind = StructureKind.RUBBLE
	st.position = at
	st.foot = Vector2(rng.randf_range(0.3, 3.0), rng.randf_range(0.3, 1.5))
	st.radius = st.foot.length() + 0.5
	st.team = -1
	st.smashable = true
	w.add_child(st)
	w._shash_add(st)


func test_a_road_laid_again_clears_what_came_since_and_only_that() -> void:
	# The network is laid again and again through a battle, mostly by the same
	# turning points: stretches cleared before are passed over unless
	# something has been put down since in a cell they looked in, and what is
	# cleared, and in what order, must be just what looking at every stretch
	# every time would clear.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for s in 6:
		var now := _town(100 + s, s >= 3)
		var before := _town(100 + s)
		var rules := Rules.new(now)
		var poly := PackedVector3Array()
		var p := Vector3(rng.randf_range(-60, 60), 0, rng.randf_range(-60, 60))
		for k in 16:
			poly.append(p)
			p += Vector3(rng.randf_range(-12, 12), rng.randf_range(-1, 1), rng.randf_range(-12, 12))
		rules._bulldoze(poly)
		_old_way(before, poly)
		var eid := 5000
		for turn in 6:
			# rubble falls, some of it on the road and some off it
			for n in 5:
				var on_road := poly[rng.randi_range(0, poly.size() - 1)]
				var at := on_road + Vector3(rng.randf_range(-6, 6), 0, rng.randf_range(-6, 6)) if n % 2 == 0 else Vector3(rng.randf_range(-90, 90), 0, rng.randf_range(-90, 90))
				var seed_of := rng.randi()
				var r1 := RandomNumberGenerator.new()
				r1.seed = seed_of
				var r2 := RandomNumberGenerator.new()
				r2.seed = seed_of
				_put(now, eid, at, r1)
				_put(before, eid, at, r2)
				eid += 1
			# the road is laid again: mostly the same, a turning point or two moved
			var again := poly.duplicate()
			if turn % 2 == 1:
				var k := rng.randi_range(1, again.size() - 2)
				again[k] += Vector3(rng.randf_range(-5, 5), 0, rng.randf_range(-5, 5))
			# (now and then a few stretches at a time, as the battle does it)
			var from := 0
			while from < again.size() - 1:
				from = rules._bulldoze(again, from, 1 << 30 if turn % 3 == 0 else 4)
			_old_way(before, again)
			eq(now.cleared, before.cleared, "what was cleared, in order (town %d, round %d)" % [s, turn])
		var fallen := 0
		for e: int in now.cleared:
			if e >= 5000:
				fallen += 1
		check(fallen > 0, "Rubble that fell on the road was cleared (town %d)" % s)
		check(not rules._cleared.is_empty(), "The stretches cleared are remembered")
		now.free()
		before.free()
