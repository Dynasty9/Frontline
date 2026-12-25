extends UnitTest
## A ragdoll's skin is posed on its bodies once a frame, however many steps the
## physics took, and comes out exactly as posing it at every step gave it.

var _man: SkinnedRifleman


func before_each() -> void:
	_man = SkinnedRifleman.new()
	_man.model_asset = MocapCharacter.Assets.SWAT
	add_child(_man)
	check(_man.build(), "the rifleman builds")
	_man.pose(0.1, 0.0, "idle")
	_man.kill(Vector3(0.3, 1.5, 1.2), 1)
	# (stepped by hand below, so nothing but the test moves or poses him)
	_man.ragdoll.set_physics_process(false)
	_man.ragdoll.set_process(false)
	for body: RigidBody3D in _man.ragdoll.bodies.values():
		body.freeze = true


func _bones() -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for i in _man.skeleton.get_bone_count():
		out.append(_man.skeleton.global_transform * _man.skeleton.get_bone_global_pose(i))
	return out


## SkinnedRagdoll.draw as it was, at every step.
func _pose_before() -> void:
	var rag := _man.ragdoll
	for part: Variant in SkinnedRagdoll.PARTS:
		var body: RigidBody3D = rag.bodies[part[0]]
		var index: int = _man.bones[part[0]]
		var pose := body.global_transform
		if part[1] != "":
			_man.skeleton.set_bone_pose_position(index, rag.bone_positions[part[0]])
			pose.origin = _man.world_pose(index).origin
		var follow: String = rag.follow_bones[part[0]]
		if rag.bodies.has(follow):
			var direction: Vector3 = pose.basis * (rag.bone_directions[part[0]] as Vector3)
			var target: Vector3 = rag.bodies[follow].global_position - pose.origin
			if direction.length_squared() > 0.000001 and target.length_squared() > 0.000001:
				pose.basis = Basis(Quaternion(direction.normalized(), target.normalized())) * pose.basis
		_man.set_world(index, pose)


func _throw(rng: RandomNumberGenerator) -> void:
	for body: RigidBody3D in _man.ragdoll.bodies.values():
		body.global_transform = body.global_transform.rotated(Vector3(rng.randf() + 0.1, rng.randf(), rng.randf()).normalized(), rng.randf_range(-0.2, 0.2)).translated(Vector3(rng.randf(), rng.randf(), rng.randf()) * 0.05)


func _same(a: Array[Transform3D], b: Array[Transform3D], what: String) -> void:
	for i in a.size():
		near(a[i].origin, b[i].origin, 0.0001, "%s: bone %d's place" % [what, i])
		for axis in 3:
			near(a[i].basis[axis], b[i].basis[axis], 0.0005, "%s: bone %d's turn" % [what, i])


func test_posed_once_a_frame_and_the_same_as_at_every_step() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for frame in 12:
		var before := _bones()
		for step in 3:
			_throw(rng)
			_man.ragdoll._physics_process(1.0 / 120.0)
		eq(_bones(), before, "frame %d: the steps leave the skin to the frame" % frame)
		_man.ragdoll._process(1.0 / 40.0)
		var after := _bones()
		check(after != before, "frame %d: the frame poses it" % frame)
		_man.ragdoll.draw()
		eq(_bones(), after, "frame %d: asked again, nothing to do" % frame)
		_pose_before()
		_same(after, _bones(), "frame %d" % frame)


func test_a_body_whose_owner_moved_is_posed_again() -> void:
	_man.ragdoll.draw()
	var lay := _bones()
	_man.global_position += Vector3(0.4, 0.0, 0.2)
	_man.ragdoll.draw()
	_same(_bones(), lay, "the body stays where the physics has it")


func test_the_last_pose_is_where_the_bodies_ended() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	_man.ragdoll.draw()
	_throw(rng)
	_man.ragdoll.finish()
	var lay := _bones()
	_pose_before()
	_same(lay, _bones(), "finished")
