extends UnitTest
## A structure's body is made on the physics server itself (StructureBody): a
## line must strike it just where it would strike the same boxes as nodes, and
## name the structure; it follows a tossed crate, loses the box of an opened
## door, and leaves nothing behind.


func _wall(at: Vector3, turn: float, parts: Array) -> Structure:
	var st := Structure.new()
	st.skind = StructureKind.HOUSE_WALL
	st.parts = parts
	st.position = at
	st.rotation.y = turn
	add_child(st)
	st.set_process(false)  # (a structure of no battle: nothing to draw)
	st._make_body()
	return st


func _part(p: Vector3, s: Vector3, r := 0.0, col := true, door := false) -> Dictionary:
	return {"p": p, "s": s, "r": r, "col": col, "door": door}


## The same boxes as nodes, off to one side.
func _as_nodes(st: Structure, off: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.collision_layer = Defs.L_COVER
	for p: Dictionary in st.parts:
		if p.col:
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = p.s
			cs.shape = box
			cs.position = p.p
			cs.rotation.y = p.r
			b.add_child(cs)
	b.position = st.position + off
	b.rotation.y = st.rotation.y
	add_child(b)
	return b


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return get_viewport().world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, Defs.L_COVER))


func test_a_line_strikes_the_body_as_it_would_its_boxes() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var st := _wall(Vector3(400, 1, 400), 0.7, [_part(Vector3(-2, 1, 0), Vector3(3, 2, 0.4)), _part(Vector3(2, 0.6, 1), Vector3(1.5, 1.2, 0.6), 0.9),
		_part(Vector3(0, 3, 0), Vector3(6, 0.3, 4), 0.0, false)])
	var off := Vector3(64, 0, 0)
	var nodes := _as_nodes(st, off)
	var struck := 0
	for i in 400:
		var a := st.position + Vector3(rng.randf_range(-6, 6), rng.randf_range(0, 4), -8)
		var b := st.position + Vector3(rng.randf_range(-6, 6), rng.randf_range(-1, 3), 8)
		var got := _ray(a, b)
		var want := _ray(a + off, b + off)
		eq(got.is_empty(), want.is_empty(), "line %d strikes" % i)
		if got.is_empty() or want.is_empty():
			continue
		struck += 1
		check(got.collider == st, "The body names its structure")
		eq(got.shape, want.shape, "line %d box" % i)
		check((got.position + off).distance_to(want.position) < 0.001 and got.normal.distance_to(want.normal) < 0.001, "line %d strikes the same place" % i)
	check(struck > 100, "Too few lines struck to tell (%d)" % struck)
	st.free()
	nodes.free()


func test_the_body_follows_its_structure() -> void:
	var st := _wall(Vector3(400, 0, 300), 0.0, [_part(Vector3(0, 1, 0), Vector3(2, 2, 2))])
	var a := Vector3(400, 1, 290)
	check(not _ray(a, a + Vector3(0, 0, 20)).is_empty(), "It stands where it was put")
	st.position.x += 10.0
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(_ray(a, a + Vector3(0, 0, 20)).is_empty(), "Tossed away, it's no longer there")
	check(not _ray(a + Vector3(10, 0, 0), a + Vector3(10, 0, 20)).is_empty(), "It lies where it landed")
	remove_child(st)
	check(_ray(a + Vector3(10, 0, 0), a + Vector3(10, 0, 20)).is_empty(), "Out of the scene it stops nothing")
	add_child(st)
	check(not _ray(a + Vector3(10, 0, 0), a + Vector3(10, 0, 20)).is_empty(), "Back in it, it does")
	st.free()


func test_an_opened_door_lets_a_line_through() -> void:
	var st := _wall(Vector3(400, 0, 200), 0.0, [_part(Vector3(0, 3, 0), Vector3(4, 1, 0.4), 0.0, false),
		_part(Vector3(-2, 1, 0), Vector3(2, 2, 0.4)), _part(Vector3(0, 1, 0), Vector3(2, 2, 0.2), 0.0, true, true), _part(Vector3(2, 1, 0), Vector3(2, 2, 0.4))])
	var a := Vector3(400, 1, 195)
	var through := Vector3(0, 0, 10)
	check(not _ray(a, a + through).is_empty(), "A shut door stops it")
	StructureBody.drop_part(st, st.body, 2)
	check(_ray(a, a + through).is_empty(), "An open one doesn't")
	check(not _ray(a + Vector3(2, 0, 0), a + Vector3(2, 0, 0) + through).is_empty(), "The wall beside it still does")
	st.free()


func test_boxes_are_shared_and_let_go() -> void:
	var before := StructureBody._boxes.size()
	var size := Vector3(1.2345, 2.0, 0.777)
	var one := _wall(Vector3(300, 0, 200), 0.0, [_part(Vector3.UP, size), _part(Vector3(3, 1, 0), size)])
	var two := _wall(Vector3(320, 0, 200), 0.0, [_part(Vector3.UP, size)])
	eq(StructureBody._boxes.size(), before + 1, "Three boxes of one size are one")
	one.free()
	check(not _ray(Vector3(320, 1, 190), Vector3(320, 1, 210)).is_empty(), "The other body keeps the box they shared")
	two.free()
	eq(StructureBody._boxes.size(), before, "The last body lets go of it")
