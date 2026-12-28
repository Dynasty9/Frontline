extends UnitTest
## Men out of the camera's sight behind buildings and trees are drawn as a
## shape in their side's colour (UnitSilhouette, SoldierViewBatch): the
## player's own men and the enemy he can see, never an enemy the fog of war
## hides, nor the dead, nor a man riding in a vehicle.


class Field extends World:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)

	func ground_y(_pos: Vector3) -> float:
		return 0.0


var field: Field
var batch: SoldierViewBatch
var _next_id := 1


func before_each() -> void:
	super()
	field = Field.new()
	field.has_view = true
	field.view_team = 0
	add_child(field)
	field.terrain = TerrainMap.new(field)
	batch = SoldierViewBatch.new()
	batch.world = field
	field.add_child(batch)
	_next_id = 1


func after_each() -> void:
	field.free()
	super()


func _man(team: int, pos: Vector3, seen_by_enemy := true) -> Soldier:
	var s := Soldier.new()
	s.world = field
	s.team = team
	s.utype = "rifleman"
	s.eid = _next_id
	_next_id += 1
	s.position = pos
	s.vis_mask = 3 if seen_by_enemy else (1 << team)
	field.add_child(s)
	field.soldiers.append(s)
	return s


## The men drawn as shapes this frame, by side.
func _shapes() -> Array[int]:
	var by_team: Array[int] = [0, 0]
	for key: Vector4i in batch.shape_groups:
		var group: SoldierViewBatch.DrawGroup = batch.shape_groups[key]
		if group.mm.visible_instance_count == 0:
			continue
		var mat := group.node.material_override as ShaderMaterial
		var tint: Color = mat.get_shader_parameter("tint")
		by_team[0 if tint.b > tint.r else 1] += group.mm.visible_instance_count
	return by_team


func _frame() -> void:
	# Fog of war hides a man as his own view does each frame (Soldier._view_process).
	for s: Soldier in field.soldiers:
		s.visible = s.life != Soldier.Life.HIDDEN and s.seen_by_local()
	# (every stance's poses made here and now, as play bakes them on workers)
	batch._process(0.1)
	for pose: Array in batch._warmup:
		batch._make_pose(pose[0], pose[1], pose[2], pose[3], pose[4])
	batch._warmup.clear()
	batch._process(0.1)


func test_own_men_and_the_enemy_in_sight_have_shapes_and_the_hidden_enemy_none() -> void:
	for i in 3:
		_man(0, Vector3(i * 2.0, 0, 0))
	_man(1, Vector3(0, 0, -40), true)
	_man(1, Vector3(4, 0, -40), true)
	var hidden := _man(1, Vector3(8, 0, -40), false)
	_frame()
	check(not hidden.visible, "the enemy in the fog of war is drawn at all")
	var shapes := _shapes()
	eq(shapes[0], 3, "the player's own men drawn as shapes")
	eq(shapes[1], 2, "the enemy drawn as shapes (two seen, one in the fog)")
	# Seen, he gets his shape; lost to sight again, it goes with him.
	hidden.vis_mask = 3
	_frame()
	eq(_shapes()[1], 3, "the enemy drawn as shapes once the third is seen")
	hidden.vis_mask = 2
	_frame()
	eq(_shapes()[1], 2, "the enemy drawn as shapes once he's lost again")


func test_the_dead_and_the_riding_have_none() -> void:
	var dead := _man(0, Vector3.ZERO)
	dead.life = Soldier.Life.DEAD
	var rider := _man(0, Vector3(3, 0, 0))
	rider.riding = Node3D.new()
	field.add_child(rider.riding)
	_man(0, Vector3(6, 0, 0))
	_frame()
	eq(_shapes()[0], 1, "own men drawn as shapes (one alive and afoot, one dead, one riding)")


func test_an_observer_sees_both_sides_as_their_own() -> void:
	field.view_team = -1
	_man(0, Vector3.ZERO)
	_man(1, Vector3(0, 0, -40), false)
	_frame()
	eq(_shapes(), [1, 1] as Array[int], "shapes by side for an observer")
	var own := UnitSilhouette.material(1, -1, false).get_shader_parameter("tint") as Color
	var enemy := UnitSilhouette.material(1, 0, false).get_shader_parameter("tint") as Color
	check(own.a > enemy.a, "an observer sees each side's shapes as strong as its own")


func test_none_when_turned_off() -> void:
	_man(0, Vector3.ZERO)
	var was := UnitSilhouette.enabled
	UnitSilhouette.enabled = false
	_frame()
	UnitSilhouette.enabled = was
	eq(_shapes()[0], 0, "shapes drawn when turned off")


## Whether something may hide a man from a camera at `eye` (with `by_a_man`,
## another man), as the draw finds it for every man it places.
func _hidden(s: Soldier, eye: Vector3, by_a_man := false) -> bool:
	var tm := field.terrain
	batch.draw.begin()
	batch.draw.place(field.soldier_rows(), field.time, 0, [] as Array[Plane], eye, true, by_a_man, tm.woods, tm.solid, tm.cov, {}, {}, true)
	return SoldierDraw.hidden(s.body.slot()) == (2 if by_a_man else 1)


func test_only_men_a_building_or_trees_may_hide_get_shapes() -> void:
	var tm := field.terrain
	var eye := Vector3(0, 55, 60)  # the camera, south of them
	var open := _man(0, Vector3(0, 0, 0))
	var behind := _man(0, Vector3(40, 0, 0))
	var under := _man(0, Vector3(-40, 0, 0))
	# a house's back wall 6 m towards the camera from one (a cell thick, with
	# the heavy cover it gives along both faces), trees over another
	for x in range(36, 45):
		tm.solid[tm.idx_of(Vector3(x, 0, 6.5))] = 1
		for z: float in [5.5, 7.5]:
			tm.cov[tm.idx_of(Vector3(x, 0, z))] = TerrainMap.HEAVY + 1
	tm.woods[tm.idx_of(under.position)] = 3
	check(not _hidden(open, Vector3(0, 55, 60)), "a man in the open is taken as hideable")
	field.time += 1.0
	check(_hidden(behind, Vector3(40, 55, 60)), "a man behind a house isn't taken as hideable")
	field.time += 1.0
	check(_hidden(under, Vector3(-40, 55, 60)), "a man under trees isn't taken as hideable")
	# (looked at again a moment later, as the camera has moved round)
	field.time += 1.0
	check(not _hidden(behind, Vector3(40, 55, -60)), "the house is behind him from the north")
	field.time += 1.0
	check(_hidden(behind, eye + Vector3(40, 0, 0)), "and between him and the camera from the south again")


func test_a_squadmate_in_front_hides_no_one_but_a_wall_as_high_does() -> void:
	var eye := Vector3(0, 20, 30)
	var back := _man(0, Vector3(0, 0, 0))
	var front := _man(0, Vector3(0.3, 0, 1.5))
	var alone := _man(0, Vector3(30, 0, 0))
	for s: Soldier in field.soldiers:
		s.visible = true
	check(_hidden(back, eye, true), "the man behind has another in front of him")
	check(not _hidden(front, eye, true), "the man in front has none")
	check(not _hidden(alone, eye, true), "nor has one on his own")
	eq(UnitSilhouette.material(0, 0, false).get_shader_parameter("comrade_near"), 0.0, "a man on his own is shaped behind anything man-high")
	check(UnitSilhouette.material(0, 0, false, true).get_shader_parameter("comrade_near") > 0.0, "one behind a squadmate isn't shaped through him")


func test_a_vehicle_is_shaped_by_its_coarse_meshes() -> void:
	var k := VehicleModels.build("tank", 0, 7)
	add_child(k.root)
	var coarse := 0
	var close := 0
	for n in k.root.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue  # (the far model's shadow: drawn into the shadow maps only)
		if (n as MeshInstance3D).visibility_range_begin > 0.0:
			coarse += 1
		elif (n as MeshInstance3D).mesh != null:
			close += (n as MeshInstance3D).mesh.get_surface_count()
	check(coarse > 0, "a tank has coarse meshes to draw her shape from")
	var mat := UnitSilhouette.material(0, 0, true)
	check(UnitSilhouette.dress(k.root, mat), "the tank dressed in her shape")
	var shapes := k.root.find_children(UnitSilhouette.SHAPE_NODE, "MeshInstance3D", true, false)
	eq(shapes.size(), coarse, "shapes, one a coarse mesh")
	var drawn := 0
	for shape: Node in shapes:
		drawn += (shape as MeshInstance3D).mesh.get_surface_count()
	check(drawn * 3 < close, "far fewer draws than her close-up surfaces (%d of %d)" % [drawn, close])
	for shape: Node in shapes:
		check((shape as MeshInstance3D).material_override == mat and (shape as MeshInstance3D).cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "a shape drawn as a shape, casting no shadow")
	UnitSilhouette.dress(k.root, null)
	await get_tree().process_frame
	eq(k.root.find_children(UnitSilhouette.SHAPE_NODE, "MeshInstance3D", true, false).size(), 0, "shapes left once taken away")
	k.root.free()


func test_a_vehicle_knows_her_own_body_however_long_she_is() -> void:
	var k := VehicleModels.build("supply", 0, 7)
	add_child(k.root)
	check(UnitSilhouette.dress(k.root, UnitSilhouette.material(0, 0, true)), "the truck dressed in her shape")
	var back := Vector3(0, 2.0, INF)
	var front := Vector3(0, 2.0, -INF)
	for coarse: Node in k.root.find_children("*", "MeshInstance3D", true, false):
		var part := coarse as MeshInstance3D
		if part.visibility_range_begin > 0.0 and part.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			var box := part.global_transform * part.mesh.get_aabb()
			back.z = minf(back.z, box.position.z)
			front.z = maxf(front.z, box.end.z)
	check(front.z - back.z > UnitSilhouette.VEHICLE_SELF_DEPTH, "she is longer than the shape's own depth: %.1f m" % (front.z - back.z))
	for shape: Node in k.root.find_children(UnitSilhouette.SHAPE_NODE, "MeshInstance3D", true, false):
		var part := shape as MeshInstance3D
		var from: Vector3 = part.get_instance_shader_parameter(&"own_from")
		var to: Vector3 = part.get_instance_shader_parameter(&"own_to")
		var own := AABB(from, to - from)
		var into := part.global_transform.affine_inverse()
		check(own.has_point(into * back) and own.has_point(into * front), "her tail and her nose are both her own")
		if (part.get_parent() as MeshInstance3D).mesh.get_aabb().get_longest_axis_size() < 1.8 and part.get_parent().get_parent() != k.root:
			for turn in 8:
				var rolled := Basis(Vector3.RIGHT, turn * TAU / 8.0)
				check(own.has_point(rolled * (into * back)), "a wheel knows her tail however far it has rolled")
		check(not own.has_point(into * (back + Vector3(0, 0, -8.0))), "a wall 8 m behind her isn't")
	k.root.free()


func test_the_shader_keeps_ground_and_own_body_out() -> void:
	var code := UnitSilhouette.SHADER
	check("depth_test_disabled" in code and "hint_depth_texture" in code, "the shape is tested against the depth it's drawn over")
	check("self_depth" in code and "ground_clear" in code, "what hides it must be neither its own body nor the ground")
	check(UnitSilhouette.MAN_SELF_DEPTH < 1.0, "a man's own body is under a metre through")
	check(UnitSilhouette.GROUND_CLEAR < 1.8, "a man-high wall hides a man as a building does")


func test_the_count_drawn_follows_men_who_join_leave_and_come_back() -> void:
	# (more than the sixteen a group starts with room for, all in one cell)
	var men: Array[Soldier] = []
	for i in 20:
		men.append(_man(0, Vector3(1.0 + i, 0, 10)))
	_frame()
	eq(_shapes()[0], 20, "twenty men in one cell")
	for s: Soldier in men.slice(0, 5):
		s.life = Soldier.Life.DEAD
	_frame()
	eq(_shapes()[0], 15, "fifteen left standing")
	for s: Soldier in men:
		s.position.x += SoldierViewBatch.CELL
	_frame()
	eq(_shapes()[0], 15, "all gone to the next cell, none left behind")
	for s: Soldier in men:
		s.position.x -= SoldierViewBatch.CELL
	_frame()
	eq(_shapes()[0], 15, "and back where they were")
