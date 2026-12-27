extends UnitTest
## A man's look for room to lie down (Soldier._room_for_prone) is his body's
## (SoldierBody.prone_room, prone_room_at): it must find room exactly where
## the old look did (the same box, set the same way on him, against the same
## cover), and hold its answer as the old one did: for 0.2 s, while he stands
## where he stood to within Transform3D.is_equal_approx.


var _box: BoxShape3D
var _q := PhysicsShapeQueryParameters3D.new()


## The old look, as the script made it: the box 0.88 up and 0.1 forward of
## him, turned with him.
func _old_look(s: Soldier) -> bool:
	if _box == null:
		_box = BoxShape3D.new()
		_box.size = Vector3(1.6, 1.6, 2.6)
		_q.shape = _box
		_q.collision_mask = Defs.L_COVER
	var pose := s.global_transform
	var box := pose * Transform3D(Basis.IDENTITY, Vector3(0, 0.88, -0.1))
	_q.transform = box
	return get_viewport().world_3d.direct_space_state.intersect_shape(_q, 1).is_empty()


func _walls(rng: RandomNumberGenerator) -> void:
	for i in 40:
		var b := StaticBody3D.new()
		b.collision_layer = Defs.L_COVER if i % 5 != 0 else 1  # (some on another layer: no cover)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(rng.randf_range(0.3, 4.0), rng.randf_range(0.3, 2.5), rng.randf_range(0.3, 4.0))
		cs.shape = box
		b.add_child(cs)
		b.position = Vector3(rng.randf_range(-25, 25), box.size.y * 0.5, rng.randf_range(-25, 25))
		b.rotation.y = rng.randf_range(-PI, PI)
		add_child(b)


func test_the_body_finds_room_where_the_old_look_did() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 2412
	_walls(rng)
	var men: Array[Soldier] = []
	for i in 400:
		var s := Soldier.new()
		s.position = Vector3(rng.randf_range(-27, 27), rng.randf_range(-0.2, 0.3), rng.randf_range(-27, 27))
		s.rotation.y = rng.randf_range(-PI, PI)
		add_child(s)
		s.set_process(false)  # (no world to draw him in)
		men.append(s)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var room := 0
	var none := 0
	var off := 0
	for s in men:
		var want := _old_look(s)
		var got := s._room_for_prone()
		if got != want:
			off += 1
		if want:
			room += 1
		else:
			none += 1
	eq(off, 0, "every man finds room where the old look did")
	check(room > 50 and none > 50, "some men should have room and some none (%d, %d)" % [room, none])
	for s in men:
		s.queue_free()


func test_the_answer_holds_as_the_old_one_did() -> void:
	# (he's moved by what holds him: his own setters want a world)
	var holder := Node3D.new()
	holder.position = Vector3(40, 0, 40)
	add_child(holder)
	var s := Soldier.new()
	holder.add_child(s)
	s.set_process(false)  # (no world to draw him in)
	await get_tree().physics_frame
	check(s._room_for_prone(), "room in the open")
	# a wall comes up where he'd lie: his look still holds for now
	var b := StaticBody3D.new()
	b.collision_layer = Defs.L_COVER
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1, 1, 1)
	cs.shape = box
	b.add_child(cs)
	b.position = Vector3(40, 0.5, 40)
	add_child(b)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(s._room_for_prone(), "his look holds for 0.2 s")
	# (a hair's turn is the same place to is_equal_approx: it still holds)
	holder.rotation.y += 0.000001
	check(s._room_for_prone(), "a hair's turn keeps his look")
	# a real step and he looks again, and finds the wall
	holder.position.x += 0.01
	check(not s._room_for_prone(), "a step and he looks again")
	# back where he was, the look is his new one
	holder.position.x -= 0.01
	check(not s._room_for_prone(), "his new look")
	# once it's old he looks again
	b.queue_free()
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(not s._room_for_prone(), "under 0.2 s: the look holds")
	s.body.prone_check_t = 0.0
	check(s._room_for_prone(), "out of date: he looks again and finds room")
	holder.queue_free()
