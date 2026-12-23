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


func _town(s: int) -> Site:
	var w := Site.new()
	w.has_view = false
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
	for s in 4:
		var now := _town(s)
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
		check(now.cleared.size() > 30, "The roads had scenery in the way")
		eq(now.cleared, before.cleared, "what was cleared, in order (town %d)" % s)
		check(now.cleared.size() < 600, "Most of the town still stands")
		now.free()
		before.free()
