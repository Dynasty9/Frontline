extends UnitTest
## The tufts the graphics card picks (GrassField): which patches it goes
## through, and the blades each detail is drawn with.


func test_patches_out_of_view_or_reach_are_left_out() -> void:
	var field: GDScript = load(GpuPasses.GRASS_FIELD)
	# (a view looking down -z: nothing behind it, nothing past 200 m)
	var planes: Array[Plane] = [Plane(Vector3(0, 0, 1), 0.0), Plane(Vector3(0, 0, -1), 200.0)]
	var box := Vector3(32, 2, 32)
	check(field.call(&"in_view", AABB(Vector3(-16, 0, -60), box), Vector3.ZERO, 105.0, planes), "ahead and in reach")
	check(not field.call(&"in_view", AABB(Vector3(-16, 0, 20), box), Vector3.ZERO, 105.0, planes), "behind the eye")
	check(field.call(&"in_view", AABB(Vector3(-16, 0, -16), box), Vector3.ZERO, 105.0, planes), "half behind it")
	check(not field.call(&"in_view", AABB(Vector3(-16, 0, -160), box), Vector3.ZERO, 105.0, planes), "past the grass's reach")


## The far tufts' blades must be the very ones the shader leaves standing by
## then, or they'd change as a tuft goes from one detail to the next.
func test_far_blades_are_the_first_of_the_near_ones() -> void:
	var grass := Grass.new()
	var whole := _roots(grass.blades(1.0, 2))
	var far := _roots(grass.blades(0.5, 1))
	eq(whole.size(), 30, "every blade close by")
	eq(far.size(), 15, "half of them far off")
	for rank: float in far:
		check(rank * 2.0 < 0.5, "a blade the shader keeps")
		check((far[rank] as Vector3).is_equal_approx(whole[rank]), "standing where it stood")
	grass.free()


## Each blade's place in the order, and the middle of its foot.
func _roots(mesh: ArrayMesh) -> Dictionary:
	var arrays := mesh.surface_get_arrays(0)
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var off: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var out := {}
	for i in at.size():
		if uv[i].y < 0.001:
			out[uv[i].x] = at[i] - Vector3(off[i].x, 0, off[i].y)
	return out
