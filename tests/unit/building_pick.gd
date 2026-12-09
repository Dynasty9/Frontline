extends UnitTest
## The box a building is picked by: all of it that's drawn, not only its
## footprint, so a click on its roof, its aerial or the scaffolding round it
## takes it.


var _world: World


func after_each() -> void:
	if _world:
		_world.free()
		_world = null


func _building(foot: Vector2, drawn: Vector3) -> Structure:
	var st := Structure.new()
	st.skind = "barracks"
	st.team = 0
	st.foot = foot
	st.yaw = 0.6
	st.rotation.y = st.yaw
	st.position = Vector3(10, 0, -4)
	# (a world without a view: the building only draws, and only with one)
	_world = World.new()
	_world.has_view = false
	st.world = _world
	st.model = Node3D.new()
	st.add_child(st.model)
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = drawn
	mi.mesh = box
	mi.position.y = drawn.y * 0.5
	st.model.add_child(mi)
	# a decal's box is the volume it projects through, not the mark: left out
	var mark := Decal.new()
	mark.size = Vector3(60, 4, 60)
	st.model.add_child(mark)
	get_tree().root.add_child.call_deferred(st)
	await get_tree().process_frame
	return st


func test_box_covers_what_is_drawn_and_never_less_than_the_footprint() -> void:
	var st: Structure = await _building(Vector2(3, 2), Vector3(12, 9, 4))
	var box := st.pick_box()
	check(box.position.x <= -6.0 and box.end.x >= 6.0, "as wide as the model (%s)" % box)
	check(box.end.y >= 9.0, "as tall as the model (%s)" % box)
	check(box.position.z <= -2.4 and box.end.z >= 2.4, "at least the footprint where the model is narrower (%s)" % box)
	check(box.end.x < 20.0, "a decal doesn't stretch it (%s)" % box)
	# rising out of the ground: what's still under it can't be clicked
	st.model.position.y = -7.0
	box = st.pick_box()
	check(box.position.y >= -1.0, "no deeper than a trench (%s)" % box)
	check(box.end.y < 6.0, "not the whole of it while most is still underground (%s)" % box)


func test_cursor_on_the_roof_beyond_the_footprint_picks_it() -> void:
	var st: Structure = await _building(Vector2(2, 2), Vector3(12, 8, 12))
	var inp := PlayerInput.new()
	# looking straight down at a point of the roof 5 m off the centre (in the
	# building's own frame): outside its 2 m footprint, inside what's drawn
	var roof := st.global_transform * Vector3(5, 8, 0)
	var hit := inp._ray_pick_box(st, roof + Vector3(0, 30, 0), Vector3.DOWN)
	check(hit.x != INF, "the ray meets the box")
	check(absf(hit.x - 30.0) < 0.05, "at the roof, 30 m down (%.2f)" % hit.x)
	var miss := inp._ray_pick_box(st, st.global_transform * Vector3(9, 38, 0), Vector3.DOWN)
	check(miss.x == INF, "and misses beside the building")
	inp.free()


func test_ray_aabb_slabs() -> void:
	var box := AABB(Vector3(-1, -1, -1), Vector3(2, 2, 2))
	var t := PlayerInput._ray_aabb(Vector3(-5, 0, 0), Vector3(1, 0, 0), box)
	check(absf(t.x - 4.0) < 1e-4 and absf(t.y - 6.0) < 1e-4, "through the middle (%s)" % t)
	t = PlayerInput._ray_aabb(Vector3(-5, 3, 0), Vector3(1, 0, 0), box)
	check(t.x == INF, "parallel and above misses")
	t = PlayerInput._ray_aabb(Vector3(5, 0, 0), Vector3(1, 0, 0), box)
	check(t.x == INF, "behind the ray misses")
