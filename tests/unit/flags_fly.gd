extends UnitTest
## Every building's flag is cloth on its pole, out with the wind (they were
## flat boards, each facing its building's way).


func test_a_flag_is_folded_cloth_of_its_size() -> void:
	for size: Vector2 in [Vector2(0.95, 0.6), Vector2(1.4, 0.86)]:
		var box := BuildingAirfield.flag_mesh(size.x, size.y).get_aabb()
		check(box.size.z > 0.08, "%s has folds: %s" % [size, box])
		check(absf(box.size.x - size.x) < 0.25 and box.size.y >= size.y * 0.95 and box.size.y < size.y * 1.8, "%s keeps its size: %s" % [size, box])
		check(absf(box.position.x) < 0.02 and absf(box.end.y) < 0.02, "%s hangs from its top corner: %s" % [size, box])


func test_flags_of_buildings_turned_any_way_fly_downwind() -> void:
	var downwind := Vector3(Fires.WIND.x, 0, Fires.WIND.z).normalized()
	for yaw: float in [0.0, 1.0, PI]:
		var st := Structure.new()
		st.yaw = yaw
		st.model = Node3D.new()
		st.add_child(st.model)
		BaseModels.fly_flag(st, Vector3(0, 6, 0), 0.08, Vector2(1.4, 0.8), Color.BLUE)
		var fly := Basis(Vector3.UP, yaw) * st._flag.transform.basis.x
		check(fly.dot(downwind) > 0.99, "at yaw %.1f it flies along %s" % [yaw, fly])
		st.free()
