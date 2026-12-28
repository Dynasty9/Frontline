extends UnitTest
## The box round each group of distant men (SoldierDraw). The renderer
## culls the group by it and takes its level of detail from its nearest point,
## so it must hold every man, on a hill too, and be no larger than it need be.


class Field extends World:
	func _ready() -> void:
		set_process(false)
		set_physics_process(false)


var field: Field
var batch: SoldierViewBatch


func before_each() -> void:
	super()
	field = Field.new()
	add_child(field)
	batch = SoldierViewBatch.new()
	batch.world = field
	field.add_child(batch)
	batch.set_process(false)
	batch.prepare("rifleman", 0)
	for pose: Array in batch._warmup:
		batch._make_pose(pose[0], pose[1], pose[2], pose[3], pose[4])
	batch._warmup.clear()


func after_each() -> void:
	for s: Soldier in field.soldiers:
		s.free()
	field.soldiers.clear()
	field.free()
	super()


func _man(pos: Vector3, yaw := 0.0, posture := Soldier.Post.STAND) -> Soldier:
	var s := Soldier.new()
	s.world = field
	s.team = 0
	s.utype = "rifleman"
	s.position = pos
	s.rotation.y = yaw
	s.posture = posture
	s.view_lod = true
	# (drawn as large as a man far off is)
	s.body_offset = Transform3D.IDENTITY.scaled_local(Vector3.ONE * Soldier.VIEW_GROW)
	field.soldiers.append(s)
	return s


## Every group's box, checked to hold its men as they're drawn.
func _boxes() -> Array[AABB]:
	batch._process(0.0)
	var out: Array[AABB] = []
	for group: SoldierViewBatch.DrawGroup in batch.groups.values():
		if group.count == 0:
			continue
		var room := group.box.grow(0.001)
		for i in group.count:
			var o := i * 12
			var b := group.buf
			var xf := Transform3D(Vector3(b[o], b[o + 4], b[o + 8]), Vector3(b[o + 1], b[o + 5], b[o + 9]),
				Vector3(b[o + 2], b[o + 6], b[o + 10]), Vector3(b[o + 3], b[o + 7], b[o + 11]))
			check(room.encloses(xf * group.mm.mesh.get_aabb()), "a man at %s is outside his group's box %s" % [xf.origin, group.box])
		out.append(group.box)
	return out


func test_every_man_is_in_his_groups_box_wherever_he_stands() -> void:
	for i in 8:
		_man(Vector3(3.0 + i * 8.0, 0.0, 60.0 - i * 7.0), i * 0.8)
		_man(Vector3(3.0 + i * 8.0, 85.0 + i, 5.0 + i * 7.0), i * 1.1, Soldier.Post.PRONE)
		_man(Vector3(-3.0 - i * 8.0, -9.0, -5.0), i * 0.5, Soldier.Post.CROUCH)
	check(_boxes().size() >= 3, "a group for each stance")


func test_the_box_is_drawn_in_round_the_men() -> void:
	_man(Vector3(50, 2, 50))
	var far := _man(Vector3(52, 2, 50))
	var box := _boxes()[0]
	check(box.size.x < 12.0 and box.size.y < 12.0 and box.size.z < 12.0, "two men side by side in a box of %s" % box.size)
	# One walks off across the cell: the box goes with him, and back.
	far.position = Vector3(4, 2, 6)
	check(_boxes()[0].size.x > 40.0, "the box holds them both")
	far.position = Vector3(52, 2, 50)
	check(_boxes()[0].size.x < 14.0, "and is drawn in again")


func test_men_hardly_moving_keep_their_box() -> void:
	var s := _man(Vector3(30, 0, 30))
	var box := _boxes()[0]
	s.position.x += 0.5
	eq(_boxes()[0], box, "the box after half a metre")


func test_a_group_casts_its_shadow_through_a_lighter_twin() -> void:
	_man(Vector3(30, 2, 30))
	_man(Vector3(34, 2, 30))
	_boxes()
	var group: SoldierViewBatch.DrawGroup = batch.groups.values()[0]
	var twins := group.node.get_children()
	eq(twins.size(), 1, "one twin")
	var twin: MultiMeshInstance3D = twins[0]
	eq(group.node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the men the eye sees cast nothing themselves")
	eq(twin.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY, "the twin is never seen")
	eq(twin.multimesh, group.mm, "the same men, where they stand, in the same box")
	eq(twin.global_transform, group.node.global_transform, "the twin lies where they do")
	check(twin.lod_bias < group.node.lod_bias, "their shadow is drawn lighter")
	check(ModelLod.has_levels(group.mm.mesh), "with lighter versions for it to use")


func test_a_mans_outline_casts_no_shadow() -> void:
	var outline := batch._shape_for(batch.poses.keys()[0], Vector2i.ZERO, 0, false)
	eq(outline.node.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "the outline casts nothing")
	eq(outline.node.get_child_count(), 0, "and has no twin that would")
