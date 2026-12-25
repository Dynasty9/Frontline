extends UnitTest
## Scenery that can't throw a shadow into the view is left out of the sun's
## shadow maps (SunReach), and nothing that can is.

var camera: Camera3D
var sun: DirectionalLight3D


func before_each() -> void:
	camera = Camera3D.new()
	camera.fov = 48.0
	add_child(camera)
	sun = DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)


func after_each() -> void:
	camera.free()
	sun.free()


## The commander's view from `height` m up, looking north and down at `at`;
## the sun `elevation` degrees up, its light going the way `azimuth` turns it.
func _aim(at: Vector3, height: float, elevation: float, azimuth: float) -> void:
	camera.look_at_from_position(at + Vector3(0.0, height, height), at)
	sun.rotation_degrees = Vector3(-elevation, azimuth, 0.0)


func _box(at: Vector3, size := Vector3(4.0, 6.0, 4.0)) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	(mi.mesh as BoxMesh).size = size
	mi.position = at + Vector3(0.0, size.y * 0.5, 0.0)
	add_child(mi)
	return mi


func _watch(reach: SunReach, mi: MeshInstance3D) -> void:
	var list: Array[GeometryInstance3D] = [mi]
	reach.watch(list, mi.global_transform * mi.get_aabb())


func test_only_what_can_shade_the_view_casts() -> void:
	var reach := SunReach.new()
	add_child(reach)
	_aim(Vector3.ZERO, 30.0, 30.0, 90.0)  # (the light goes west: shadows fall towards -x)
	var seen := _box(Vector3.ZERO)
	var up_sun := _box(Vector3(38.0, 0.0, 0.0), Vector3(4.0, 24.0, 4.0))
	var down_sun := _box(Vector3(-60.0, 0.0, 0.0), Vector3(4.0, 24.0, 4.0))
	var behind := _box(Vector3(0.0, 0.0, 90.0))
	up_sun.layers = 1 | Res.GROUND_DECAL_LAYER
	down_sun.layers = 1 | Res.GROUND_DECAL_LAYER
	var all: Array[MeshInstance3D] = [seen, up_sun, down_sun, behind]
	for mi in all:
		_watch(reach, mi)
	reach.look(camera, sun)
	check(sun.light_cull_mask & SunReach.OUT_LAYER != 0, "the sun still lights what's out of reach")
	check(sun.shadow_caster_mask & SunReach.OUT_LAYER == 0, "but takes no shadow from it")
	check(sun.shadow_caster_mask & seen.layers != 0, "what's in view casts")
	eq(up_sun.layers, 1 | Res.GROUND_DECAL_LAYER, "a tall thing outside the view whose shadow falls into it casts")
	eq(down_sun.layers, SunReach.OUT_LAYER, "one whose shadow falls away from the view doesn't")
	eq(behind.layers, SunReach.OUT_LAYER, "nor one behind the camera")
	# the sun goes round to the other side
	_aim(Vector3.ZERO, 30.0, 30.0, -90.0)
	reach.look(camera, sun)
	eq(up_sun.layers, SunReach.OUT_LAYER, "with the light the other way its shadow misses")
	eq(down_sun.layers, 1 | Res.GROUND_DECAL_LAYER, "and the other's falls into view, on the layers it had")
	# the camera jumps
	_aim(Vector3(0.0, 0.0, 90.0), 30.0, 30.0, -90.0)
	reach.look(camera, sun)
	eq(behind.layers, 1, "what the camera jumps to casts at once")
	# a block that goes leaves the list, and one that comes is looked at though nothing moved
	behind.free()
	var fresh := _box(Vector3(0.0, 0.0, -400.0))
	_watch(reach, fresh)
	reach.look(camera, sun)
	eq(reach._blocks.size(), 4, "a freed block leaves the list")
	eq(fresh.layers, SunReach.OUT_LAYER, "a new one is looked at the next frame")
	for mi: MeshInstance3D in [seen, up_sun, down_sun, fresh]:
		mi.free()
	reach.free()


## Whether a point is inside the view, as the renderer would find it.
func _shown(p: Vector3) -> bool:
	return -(camera.global_transform.affine_inverse() * p).z <= sun.directional_shadow_max_distance and camera.is_position_in_frustum(p)


## Followed along the light from all over a box, down to the lowest ground: if
## any of its shadow is in the picture, the box must be found in reach, from
## wherever the camera last had the list gone through.
func test_nothing_whose_shadow_shows_is_left_out() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var showing := 0
	var out := 0
	for i in 1200:
		var ground := rng.randf_range(0.0, 60.0)
		_aim(Vector3(0.0, ground, 0.0), rng.randf_range(8.0, 110.0), rng.randf_range(4.0, 80.0), rng.randf_range(-180.0, 180.0))
		var light := -sun.global_transform.basis.z
		var planes := SunReach.planes_of(SunReach.view_corners(camera, sun.directional_shadow_max_distance), SunReach.SLACK + SunReach.SOFT)
		var box := AABB(Vector3(rng.randf_range(-160.0, 160.0), rng.randf_range(-3.0, 60.0), rng.randf_range(-160.0, 160.0)),
			Vector3(rng.randf_range(1.0, 64.0), rng.randf_range(0.5, 25.0), rng.randf_range(1.0, 64.0)))
		var inside := SunReach.reaches(box, light, 0.0, planes)
		if not inside:
			out += 1
		# (the camera may have gone nearly SLACK further since)
		camera.global_position += Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0), rng.randf_range(-1.0, 1.0)).normalized() * SunReach.SLACK * 0.99
		var shows := false
		for k in 60:
			var from := box.position + box.size * Vector3(rng.randf(), rng.randf(), rng.randf())
			var length := (from.y + 4.0) / -light.y
			for step in 40:
				if _shown(from + light * length * step / 39.0):
					shows = true
					break
			if shows:
				break
		if shows:
			showing += 1
			check(inside, "box %d, whose shadow shows, is in reach" % i)
	check(showing > 200 and out > 200, "both kinds were tried (%d show, %d left out)" % [showing, out])


func test_a_wide_or_setting_sun_reaches_further() -> void:
	# a tower 5 m outside the one side of the view there is, its shadow running along it
	var planes: Array[Plane] = [Plane(Vector3.BACK, 0.0)]
	var tower := AABB(Vector3(40.0, 0.0, 5.0), Vector3(2.0, 40.0, 2.0))
	_aim(Vector3.ZERO, 30.0, 30.0, 90.0)
	var light := -sun.global_transform.basis.z
	check(not SunReach.reaches(tower, light, 0.0, planes), "a hard shadow passes the view by")
	check(SunReach.reaches(tower, light, tan(deg_to_rad(9.0)), planes), "an overcast sun's soft one comes into it")
	_aim(Vector3.ZERO, 30.0, 1.0, 90.0)
	check(SunReach.reaches(tower, -sun.global_transform.basis.z, 0.0, planes), "with the sun on the horizon everything casts")


## A block of scenery is listed as it's first shown, with the box round all its
## meshes where they stand; other things in the world aren't.
func test_a_block_of_scenery_is_listed_as_it_is_shown() -> void:
	var world := World.new()
	var reach := SunReach.new()
	reach.world = world
	add_child(reach)
	add_child(world)
	var other := Node3D.new()
	world.add_child(other)
	var holder := Node3D.new()
	holder.set_meta(&"scenery_block", true)
	holder.visible = false
	world.add_child(holder)
	holder.position = Vector3(64.0, 0.0, -64.0)
	for x: float in [2.0, 40.0]:
		var part := MeshInstance3D.new()
		part.mesh = BoxMesh.new()
		part.position = Vector3(x, 0.5, 3.0)
		holder.add_child(part)
	check(reach._blocks.is_empty(), "a block still being made isn't listed")
	holder.visible = true
	eq(reach._blocks.size(), 1, "one that's shown is")
	eq(reach._blocks[0].meshes.size(), 2, "with all its meshes")
	check(reach._blocks[0].bounds.is_equal_approx(AABB(Vector3(65.5, 0.0, -61.5), Vector3(39.0, 1.0, 1.0))), "and the box round them (%s)" % reach._blocks[0].bounds)
	holder.visible = false
	holder.visible = true
	eq(reach._blocks.size(), 1, "and only once")
	reach.free()
	world.free()


## The scenery view's own blocks are found, once their meshes are in.
func test_the_scenery_views_blocks_are_listed() -> void:
	var world := World.new()
	var reach := SunReach.new()
	reach.world = world
	add_child(reach)
	add_child(world)
	var view := StructureView.new()
	view.world = world
	world.structure_view = view
	world.add_child(view)
	for i in 2:
		var st := Structure.new()
		st.world = world
		st.eid = i + 1
		st.skind = StructureKind.HOUSE_WALL
		st.built = true
		st.position = Vector3(2.0 + i * 5.0, 0.0, 3.0)
		world.add_child(st)
		st.model = Node3D.new()
		st.add_child(st.model)
		var mesh := MeshInstance3D.new()
		mesh.mesh = BoxMesh.new()
		mesh.material_override = Mats.get_mat("concrete")
		st.model.add_child(mesh)
		view._queue_draw_batch(st)
	view._build_draw_batch(Vector2i.ZERO)
	eq(reach._blocks.size(), 1, "the merged block is listed")
	if reach._blocks.size() == 1:
		var box := reach._blocks[0].bounds.grow(0.01)
		check(box.has_point(Vector3(2.0, 0.0, 3.0)) and box.has_point(Vector3(7.0, 0.0, 3.0)), "where its walls stand")
		eq(reach._blocks[0].meshes.size(), (view._draw_batches[Vector2i.ZERO].node as Node3D).get_child_count(), "with every mesh it draws and casts with")
	reach.free()
	world.free()
