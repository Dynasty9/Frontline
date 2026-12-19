extends UnitTest
## Combat's rays ask the physics through one reused query and one reused answer
## (Godot 4.8's intersect_ray_into): ray, line_blocked, ray_stop, clear_line and
## can_see_from must answer exactly as a fresh intersect_ray did,
## the wall a line strikes, where, and which way it faces included.


## A Combat on this test's own small physics space (a World with no map is
## never added to the tree, so it has no space of its own).
class TestCombat extends Combat:
	var test_space: PhysicsDirectSpaceState3D

	func space() -> PhysicsDirectSpaceState3D:
		return test_space


## A target whose exposed points are given.
class Target extends Entity:
	var pts: Array = []

	func exposed_points() -> Array:
		return pts


func _walls() -> Array[StaticBody3D]:
	var bodies: Array[StaticBody3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 14:
		var b := StaticBody3D.new()
		b.collision_layer = 2 if i % 2 == 0 else 4
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rng.randf_range(0.3, 4.0), rng.randf_range(0.5, 3.0), rng.randf_range(0.3, 4.0))
		cs.shape = box
		b.add_child(cs)
		b.position = Vector3(rng.randf_range(-20, 20), box.size.y * 0.5, rng.randf_range(-20, 20))
		b.rotation.y = rng.randf_range(-PI, PI)
		add_child(b)
		bodies.append(b)
	# one on a layer the rays don't look at
	var ghost := StaticBody3D.new()
	ghost.collision_layer = 8
	var gs := CollisionShape3D.new()
	gs.shape = BoxShape3D.new()
	gs.shape.size = Vector3(40, 4, 0.5)
	ghost.add_child(gs)
	add_child(ghost)
	return bodies


func _setup() -> TestCombat:
	var world := World.new()
	world.has_view = false
	world.fires = Fires.new(world)
	var c := TestCombat.new(world)
	c.test_space = get_viewport().world_3d.direct_space_state
	return c


## The answer a fresh query gives (the old Combat.ray, with no ground).
func _reference(sp: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, ex: Array) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(a, b, Combat.MASK)
	var t: Array[RID] = []
	t.assign(ex)
	q.exclude = t
	return sp.intersect_ray(q)


func test_rays_answer_as_a_fresh_query_did() -> void:
	var bodies := _walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var c := _setup()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var hits := 0
	for i in 600:
		var a := Vector3(rng.randf_range(-25, 25), rng.randf_range(0.2, 2.5), rng.randf_range(-25, 25))
		var b := Vector3(rng.randf_range(-25, 25), rng.randf_range(0.2, 2.5), rng.randf_range(-25, 25))
		var ex: Array = [bodies[i % bodies.size()].get_rid()] if i % 3 == 0 else []
		var want := _reference(c.test_space, a, b, ex)
		var got := c.ray(a, b, ex)
		eq(got.is_empty(), want.is_empty(), "ray %d open" % i)
		eq(c.line_blocked(a, b, ex), not want.is_empty(), "line_blocked %d" % i)
		eq(c.clear_line(a, b, ex), want.is_empty(), "clear_line %d" % i)
		var stop := c.ray_stop(a, b, ex)
		if want.is_empty():
			eq(stop, Vector3.INF, "ray_stop %d on an open line" % i)
			continue
		hits += 1
		eq(stop, want.position, "ray_stop %d" % i)
		eq(got.position, want.position, "ray %d position" % i)
		eq(got.normal, want.normal, "ray %d normal" % i)
		eq(got.collider, want.collider, "ray %d collider" % i)
		eq(got.shape, want.shape, "ray %d shape" % i)
	check(hits > 100 and hits < 500, "the lines should be a mix of open and closed (%d struck)" % hits)
	c.world.free()


func test_a_look_answers_as_the_rays_do() -> void:
	var bodies := _walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var c := _setup()
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	var target := Target.new()
	var seen := 0
	for i in 200:
		var eye := Vector3(rng.randf_range(-25, 25), 1.6, rng.randf_range(-25, 25))
		var at := Vector3(rng.randf_range(-25, 25), 0.0, rng.randf_range(-25, 25))
		target.pts = [at + Vector3(0, 0.4, 0), at + Vector3(0, 1.0, 0), at + Vector3(0, 1.5, 0)]
		var ex: Array = [bodies[i % bodies.size()].get_rid()] if i % 4 == 0 else []
		var want := false
		for p: Vector3 in target.pts:
			if _reference(c.test_space, eye, p, ex).is_empty():
				want = true
				break
		eq(c.can_see_from(eye, target, ex), want, "look %d" % i)
		# asked again, the same answer (nothing is remembered between looks)
		eq(c.can_see_from(eye, target, ex), want, "look %d again" % i)
		if want:
			seen += 1
	check(seen > 20 and seen < 180, "the looks should be a mix of seen and hidden (%d seen)" % seen)
	target.free()
	c.world.free()


## A vehicle looked at: its three points (two over its middle, one off its
## nose), its own body passed through, smoke between closing a line, asked in
## one call to the native library, answers as the script's own look does.
func test_a_look_at_a_vehicle_answers_as_the_script_did() -> void:
	var bodies := _walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var c := _setup()
	check(c._sight != null, "the native library should be there to ask")
	var old := _setup()  # the script's own look
	old._sight = null
	for w: World in [c.world, old.world]:
		w.fires.smokes = [[Vector3(-6, 1.5, 4), 3.0], [Vector3(9, 1.2, -7), 2.5]]
	c.smoke_changed()
	old.smoke_changed()
	var rng := RandomNumberGenerator.new()
	rng.seed = 23
	var v := Vehicle.new()
	var seen := 0
	for i in 300:
		var eye := Vector3(rng.randf_range(-25, 25), 1.6, rng.randf_range(-25, 25))
		v.position = Vector3(rng.randf_range(-25, 25), 0.0, rng.randf_range(-25, 25))
		v.rotation.y = rng.randf_range(-PI, PI)
		v.body = bodies[i % bodies.size()] if i % 3 != 0 else null
		var want := old.can_see_from(eye, v, [])
		eq(c.can_see_from(eye, v, []), want, "look %d" % i)
		if want:
			seen += 1
	check(seen > 30 and seen < 270, "the looks should be a mix of seen and hidden (%d seen)" % seen)
	v.free()
	c.world.free()
	old.world.free()


## A man's look round (look_round) sees of each thing what can_see_from says of
## it by itself: vehicles (each one's own body passed through, and not the next
## one's), men standing, kneeling and lying, and nothing at all.
func test_a_look_round_sees_what_each_look_would() -> void:
	var bodies := _walls()
	await get_tree().physics_frame
	await get_tree().physics_frame
	var c := _setup()
	check(c._sight != null, "the native library should be there to ask")
	var by_script := _setup()  # the same without it
	by_script._sight = null
	for w: World in [c.world, by_script.world]:
		w.fires.smokes = [[Vector3(-6, 1.5, 4), 3.0], [Vector3(9, 1.2, -7), 2.5]]
	c.smoke_changed()
	by_script.smoke_changed()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	var things: Array[Entity] = []
	for i in 7:
		var e: Entity
		if i % 2 == 0:
			e = Vehicle.new()
			(e as Vehicle).body = bodies[i]
		else:
			e = Soldier.new()
			(e as Soldier).posture = [Soldier.Post.STAND, Soldier.Post.CROUCH, Soldier.Post.PRONE][i / 2]
		things.append(e)
	var seen := 0
	var looks := 0
	for i in 150:
		var eye := Vector3(rng.randf_range(-25, 25), 1.6, rng.randf_range(-25, 25))
		var found := []
		for k in i % 8:
			var e := things[k]
			e.position = Vector3(rng.randf_range(-25, 25), 0.0, rng.randf_range(-25, 25))
			e.rotation.y = rng.randf_range(-PI, PI)
			found.append([e.position.distance_squared_to(eye), e])
		var want := 0
		for k in found.size():
			looks += 1
			if by_script.can_see_from(eye, found[k][1], []):
				want |= 1 << k
				seen += 1
		eq(c.look_round(eye, found, []), want, "look round %d" % i)
		eq(by_script.look_round(eye, found, []), want, "look round %d, by script" % i)
	check(seen > looks / 10 and seen < looks * 9 / 10, "a mix of seen and hidden (%d of %d seen)" % [seen, looks])
	for e in things:
		e.free()
	c.world.free()
	by_script.world.free()
