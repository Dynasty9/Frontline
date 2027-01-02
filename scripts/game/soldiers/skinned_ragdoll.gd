class_name SkinnedRagdoll
extends Node3D
## Physics owns the same Skeleton3D that deforms the living character. Bodies
## begin at the current bone pose; there is no mesh swap or death-pose snap.

const PARTS := [
	["Hips", "", "Spine", 12.0, 0.12],
	["Spine2", "Hips", "Neck", 18.0, 0.16],
	["Head", "Spine2", "HeadTop_End", 5.0, 0.105],
	["LeftArm", "Spine2", "LeftForeArm", 2.5, 0.065],
	["LeftForeArm", "LeftArm", "LeftHand", 1.5, 0.055],
	["RightArm", "Spine2", "RightForeArm", 2.5, 0.065],
	["RightForeArm", "RightArm", "RightHand", 1.5, 0.055],
	["LeftUpLeg", "Hips", "LeftLeg", 8.0, 0.085],
	["LeftLeg", "LeftUpLeg", "LeftFoot", 4.0, 0.065],
	["LeftFoot", "LeftLeg", "LeftToeBase", 1.0, 0.065],
	["RightUpLeg", "Hips", "RightLeg", 8.0, 0.085],
	["RightLeg", "RightUpLeg", "RightFoot", 4.0, 0.065],
	["RightFoot", "RightLeg", "RightToeBase", 1.0, 0.065],
]
const AXES: Array[Vector3.Axis] = [Vector3.AXIS_X, Vector3.AXIS_Y, Vector3.AXIS_Z]
const LIES_STILL := 30.0  # a wounded man stirs no longer than this (s)
var actor: SkinnedRifleman
var bodies := {}
## The joints between the parts, made on the physics server itself: a joint
## node would hook itself up twice over (once for each body it is given),
## remaking the joint and every limit each time, before ours replaced it.
var joints: Array[RID] = []
var anchors := {}
var bone_positions := {}
var bone_directions := {}
var follow_bones := {}
var weapon_body: RigidBody3D
var magazine_body: RigidBody3D
var tool_body: RigidBody3D
var handoff_error := 0.0
var done := false
var elapsed := 0.0
var collision_layer := 2
var collision_mask := 1
var prop_query := PhysicsShapeQueryParameters3D.new()
## What his nerves are still doing with him (none: he's only a body).
var reflexes: BodyReflexes
var _grip := RID()  # his trigger hand on the rifle, until he lets it go
var _gone_for := 0.0  # since the last of his nerves went
var _moved := true  # the physics has stepped since the skin was last posed
var _posed_at := Transform3D()  # where the skeleton stood then: the pose is worked out against it


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		# (before the bodies they join go)
		if _grip.is_valid(): PhysicsServer3D.free_rid(_grip)
		for rid: RID in joints: PhysicsServer3D.free_rid(rid)
		joints.clear()


func _ready() -> void:
	# (posed before anything else this frame looks at the body)
	process_priority = -200


func build(character: SkinnedRifleman, travel: Vector3, impulse: Vector3, kind := 1, nerves: NervousSystem = null) -> void:
	actor = character
	top_level = true
	var poses := {}
	var rests := {}
	var material := PhysicsMaterial.new()
	material.friction = 0.8
	material.bounce = 0.02
	for part: Variant in PARTS:
		var nm: String = part[0]
		poses[nm] = actor.joint(nm)
		var follow: String = "Spine2" if nm == "Hips" else ("Head" if nm == "Spine2" else part[2])
		follow_bones[nm] = follow
		if actor.bones.has(follow):
			bone_directions[nm] = (poses[nm] as Transform3D).affine_inverse() * actor.joint(follow).origin
		bone_positions[nm] = actor.skeleton.get_bone_pose_position(int(actor.bones[nm]))
		var rest: Transform3D = actor.global_transform * actor.target_rest[int(actor.bones[nm])]
		rests[nm] = rest
		var end: Vector3 = actor.global_transform * actor.target_rest[int(actor.bones[part[2]])].origin if actor.bones.has(part[2]) else rest.origin + Vector3.UP * 0.22
		var segment := end - rest.origin
		var body := RigidBody3D.new()
		body.mass = part[3]
		body.physics_material_override = material
		body.collision_layer = collision_layer
		body.collision_mask = collision_mask | collision_layer
		body.continuous_cd = true
		body.linear_damp = 0.12
		body.angular_damp = 0.8
		body.contact_monitor = true
		body.max_contacts_reported = 8
		var shape2 := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		# Spine2 sits near the shoulders; its collider must also cover the
		# abdomen, otherwise a thigh can enter the gap above the pelvis.
		var start := rest.origin
		if nm == "Spine2": start = (rests["Hips"] as Transform3D).origin + actor.global_basis.y * 0.1
		segment = end - start
		capsule.radius = part[4]
		capsule.height = maxf(segment.length(), capsule.radius * 2.0 + 0.01)
		shape2.shape = capsule
		shape2.position = rest.basis.inverse() * ((start + end) * 0.5 - rest.origin)
		shape2.basis = Basis(Quaternion(Vector3.UP, (rest.basis.inverse() * segment).normalized()))
		body.add_child(shape2)
		add_child(body)
		body.global_transform = rest
		bodies[nm] = body
	for part: Variant in PARTS:
		if part[1] == "":
			continue
		var nm: String = part[0]
		var limits := Vector3(0.35, 0.25, 0.25)
		var low := -limits
		var high := limits
		if nm in ["LeftArm", "RightArm"]:
			low = Vector3(-1.1,-2.2,-2.2)
			high = -low
		elif nm.ends_with("ForeArm"):
			low = Vector3(-0.08, -0.03 if nm.begins_with("Left") else -2.4, -0.08)
			high = Vector3(0.08, 2.4 if nm.begins_with("Left") else 0.03, 0.08)
		elif nm.ends_with("UpLeg"):
			low = Vector3(-1.7,-0.4,-0.65)
			high = Vector3(1.2,0.4,0.65)
		elif nm.ends_with("Leg"):
			low = Vector3(-0.03,-0.04,-0.04)
			high = Vector3(2.4,0.04,0.04)
		elif nm.ends_with("Foot"):
			# A planted crouch flexes the ankle farther than the torso joints.
			low = Vector3(-0.6, -0.25, -0.25)
			high = -low
		elif nm == "Head":
			low = Vector3(-0.65,-0.8,-0.5)
			high = -low
		# Shoulder/spine bones between simulated parts move the attachment point.
		# Match their captured positions without redefining anatomical angle limits.
		var parent_pose: Transform3D = poses[part[1]]
		var child_pose: Transform3D = poses[nm]
		var parent_rest: Transform3D = rests[part[1]]
		var child_rest: Transform3D = rests[nm]
		var parent_anchor := parent_pose.affine_inverse() * child_pose.origin
		anchors[nm] = parent_anchor
		var frame_a := Transform3D(parent_rest.basis.inverse() * actor.global_basis, parent_anchor)
		var frame_b := Transform3D(child_rest.basis.inverse() * actor.global_basis, Vector3.ZERO)
		if nm.ends_with("ForeArm") or (nm.ends_with("Leg") and not nm.ends_with("UpLeg")):
			var upper := (child_pose.origin - parent_pose.origin).normalized()
			var lower := (actor.joint(part[2]).origin - child_pose.origin).normalized()
			var hinge := upper.cross(lower)
			if hinge.length_squared() > 0.0001:
				# Calibrate the hinge to the captured bend plane, not the rig's bone roll.
				hinge = hinge.normalized()
				var parent_frame := Basis(hinge, upper, hinge.cross(upper))
				var child_frame := Basis(hinge, lower, hinge.cross(lower))
				frame_a.basis = parent_pose.basis.inverse() * parent_frame
				frame_b.basis = child_pose.basis.inverse() * child_frame
				# Godot's angular limits use the opposite sign to this frame's rotation.
				var lateral := 0.08 if nm.ends_with("ForeArm") else 0.04
				low = Vector3(-2.4, -lateral, -lateral)
				high = Vector3(0.03, lateral, lateral)
		var rid := PhysicsServer3D.joint_create()
		joints.append(rid)
		PhysicsServer3D.joint_make_generic_6dof(rid, bodies[part[1]].get_rid(), frame_a, bodies[nm].get_rid(), frame_b)
		PhysicsServer3D.joint_disable_collisions_between_bodies(rid, true)
		for axis in 3:
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT, true)
			PhysicsServer3D.generic_6dof_joint_set_flag(rid, axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT, true)
			PhysicsServer3D.generic_6dof_joint_set_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT, 0.0)
			PhysicsServer3D.generic_6dof_joint_set_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT, 0.0)
			PhysicsServer3D.generic_6dof_joint_set_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, low[axis])
			PhysicsServer3D.generic_6dof_joint_set_param(rid, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, high[axis])

	# Connected capsules meet at the joint and intentionally overlap there.
	# Every other pair must collide so limbs cannot pass through the torso.
	for part: Variant in PARTS:
		if part[1] != "": bodies[part[0]].add_collision_exception_with(bodies[part[1]])
	var blast_center := Vector3.ZERO
	var total_mass := 0.0
	for nm: Variant in bodies:
		var body: RigidBody3D = bodies[nm]
		blast_center += (poses[nm] * body.get_child(0).position) * body.mass
		total_mass += body.mass
	blast_center /= total_mass
	var blast_spin := Vector3.UP.cross(impulse) * 0.35 if kind == 1 else Vector3.ZERO
	for nm: Variant in bodies:
		var body: RigidBody3D = bodies[nm]
		body.global_transform = poses[nm]
		body.linear_velocity = ImpactResponse.death_velocity(travel, impulse, kind, "torso" if nm == "Spine2" else nm)
		body.angular_velocity = actor.limb_spin.get(nm, Vector3.ZERO)
		body.linear_velocity += actor.limb_velocity.get(nm, Vector3.ZERO) + body.angular_velocity.cross(body.global_basis * body.get_child(0).position)
		# A whole-body spin needs matching tangential motion at each limb's center of mass.
		body.linear_velocity += blast_spin.cross(body.global_transform * body.get_child(0).position - blast_center)
		body.angular_velocity += blast_spin
		handoff_error = maxf(handoff_error, body.global_position.distance_to((poses[nm] as Transform3D).origin))
	# The rifle is a separate object after the trigger hand releases it.
	weapon_body = RigidBody3D.new()
	weapon_body.mass = 3.5
	weapon_body.collision_layer = collision_layer
	weapon_body.collision_mask = collision_mask | collision_layer
	weapon_body.continuous_cd = true
	weapon_body.physics_material_override = material
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.09, 0.18, 0.8)
	shape.shape = box
	shape.position.z = 0.18
	weapon_body.add_child(shape)
	add_child(weapon_body)
	weapon_body.global_transform = actor.weapon.global_transform
	actor.weapon.reparent(weapon_body)
	weapon_body.linear_velocity = ImpactResponse.death_velocity(travel, impulse * 0.7, kind, "weapon")
	weapon_body.angular_velocity = actor.limb_spin.get("weapon", Vector3.ZERO)
	weapon_body.linear_velocity += actor.limb_velocity.get("weapon", Vector3.ZERO) + weapon_body.angular_velocity.cross(weapon_body.global_basis * shape.position)
	if kind == 1: weapon_body.angular_velocity += Vector3(1.2, 0.7, 0.4)
	# Ignore the initial grip overlap; restore each collision after separation.
	for body: Variant in bodies.values(): weapon_body.add_collision_exception_with(body)
	if actor.shovel != null and actor.shovel.visible:
		tool_body = RigidBody3D.new()
		tool_body.mass = 1.8
		tool_body.collision_layer = collision_layer
		tool_body.collision_mask = collision_mask | collision_layer
		tool_body.continuous_cd = true
		tool_body.physics_material_override = material
		var tool_shape := CollisionShape3D.new()
		var tool_box := BoxShape3D.new()
		tool_box.size = Vector3(0.22, 1.35, 0.05)
		tool_shape.shape = tool_box
		tool_shape.position.y = -0.115
		tool_body.add_child(tool_shape)
		add_child(tool_body)
		tool_body.global_transform = actor.shovel.global_transform
		actor.shovel.reparent(tool_body)
		tool_body.linear_velocity = ImpactResponse.death_velocity(travel, impulse * 0.7, kind, "tool") + actor.limb_velocity.get("tool", Vector3.ZERO)
		tool_body.angular_velocity = actor.limb_spin.get("tool", Vector3.ZERO)
		for body: Variant in bodies.values(): tool_body.add_collision_exception_with(body)
		tool_body.add_collision_exception_with(weapon_body)
	if actor.magazine.mesh != null and actor.magazine.mesh.visible and actor.magazine.detached_weight > 0.001:
		var mesh: MeshInstance3D = actor.magazine.mesh
		magazine_body = RigidBody3D.new()
		magazine_body.mass = 0.45
		magazine_body.physics_material_override = material
		magazine_body.collision_layer = collision_layer
		magazine_body.collision_mask = collision_mask | collision_layer
		magazine_body.continuous_cd = true
		add_child(magazine_body)
		magazine_body.global_transform = Transform3D(mesh.global_basis.orthonormalized(), mesh.global_position)
		var local := magazine_body.global_transform.affine_inverse() * mesh.global_transform
		# (the magazine's own corners, as RifleMagazine split them off: never the
		# mesh read back from the renderer, which waits on its thread)
		var points: PackedVector3Array = actor.magazine.points()
		var bounds := AABB(local * points[0], Vector3.ZERO)
		for p in points: bounds = bounds.expand(local * p)
		var magazine_shape := CollisionShape3D.new()
		var magazine_box := BoxShape3D.new()
		magazine_box.size = bounds.size.max(Vector3.ONE * 0.005)
		magazine_shape.shape = magazine_box
		magazine_shape.position = bounds.get_center()
		magazine_body.add_child(magazine_shape)
		mesh.reparent(magazine_body)
		magazine_body.angular_velocity = actor.limb_spin.get("magazine", Vector3.ZERO)
		magazine_body.linear_velocity = ImpactResponse.death_velocity(travel, impulse, kind, "magazine") + actor.limb_velocity.get("magazine", Vector3.ZERO) + magazine_body.angular_velocity.cross(magazine_body.global_basis * magazine_shape.position)
		magazine_body.add_collision_exception_with(weapon_body)
		for body: Variant in bodies.values(): magazine_body.add_collision_exception_with(body)
	# Most men die at the end of a game tick, when the physics is about to step
	# and Godot has already passed on everything that moved: tell it where the
	# parts are now, or it starts them from the pose his joints were measured in
	# and he's upside down a step later.
	for body: Node in get_children():
		if body is RigidBody3D: (body as RigidBody3D).force_update_transform()
	if nerves != null:
		for body: RigidBody3D in bodies.values(): body.can_sleep = false
		if actor.weapon.visible and not nerves.arm_hit(1) and nerves.part != NervousSystem.Part.HEAD:
			_hold_weapon()
		reflexes = BodyReflexes.new(self, nerves, impulse if kind == 0 else Vector3.ZERO)
		if kind == 1: reflexes.thrown()
	if OS.has_environment("FL_DEBUG_MOCAP"):
		print("SKIN_RAGDOLL handoff_error=", handoff_error)


## The rifle stays in his trigger hand for as long as he's up to holding it.
func _hold_weapon() -> void:
	var arm: RigidBody3D = bodies["RightForeArm"]
	var at := actor.joint("RightHand").origin
	_grip = PhysicsServer3D.joint_create()
	PhysicsServer3D.joint_make_generic_6dof(_grip, arm.get_rid(), Transform3D(arm.global_basis.inverse(), arm.to_local(at)),
		weapon_body.get_rid(), Transform3D(weapon_body.global_basis.inverse(), weapon_body.to_local(at)))
	for axis: Vector3.Axis in AXES:
		PhysicsServer3D.generic_6dof_joint_set_flag(_grip, axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_LINEAR_LIMIT, true)
		PhysicsServer3D.generic_6dof_joint_set_flag(_grip, axis, PhysicsServer3D.G6DOF_JOINT_FLAG_ENABLE_ANGULAR_LIMIT, true)
		PhysicsServer3D.generic_6dof_joint_set_param(_grip, axis, PhysicsServer3D.G6DOF_JOINT_LINEAR_LOWER_LIMIT, 0.0)
		PhysicsServer3D.generic_6dof_joint_set_param(_grip, axis, PhysicsServer3D.G6DOF_JOINT_LINEAR_UPPER_LIMIT, 0.0)
		PhysicsServer3D.generic_6dof_joint_set_param(_grip, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_LOWER_LIMIT, -0.15)
		PhysicsServer3D.generic_6dof_joint_set_param(_grip, axis, PhysicsServer3D.G6DOF_JOINT_ANGULAR_UPPER_LIMIT, 0.15)


func holding_weapon() -> bool:
	return _grip.is_valid()


func let_go() -> void:
	if _grip.is_valid():
		PhysicsServer3D.free_rid(_grip)
		_grip = RID()


## Whether his nerves are still at work (what the budget counts).
func driven() -> bool:
	return reflexes != null and not reflexes.done


## Poses the skin on its bodies, if either has moved since it last was. The
## physics takes two steps or more to a frame (120 a second), and several places
## ask for the pose each frame, but only the one that is drawn is ever seen.
func draw() -> void:
	if done or not is_instance_valid(actor): return
	var skeleton := actor.skeleton
	var at := skeleton.global_transform
	if not _moved and at == _posed_at: return
	_moved = false
	_posed_at = at
	var inverse := at.affine_inverse()
	for part: Variant in PARTS:
		var body: RigidBody3D = bodies[part[0]]
		var index: int = actor.bones[part[0]]
		var pose := body.global_transform
		if part[1] != "":
			# Solver drift must not change limb lengths in the rendered skin.
			skeleton.set_bone_pose_position(index, bone_positions[part[0]])
			pose.origin = at * skeleton.get_bone_global_pose(index).origin
		var follow: String = follow_bones[part[0]]
		if bodies.has(follow):
			var direction: Vector3 = pose.basis * (bone_directions[part[0]] as Vector3)
			var target: Vector3 = bodies[follow].global_position - pose.origin
			if direction.length_squared() > 0.000001 and target.length_squared() > 0.000001:
				pose.basis = Basis(Quaternion(direction.normalized(), target.normalized())) * pose.basis
		# (SkinnedRifleman.set_world, with the skeleton's place worked out once)
		var local := inverse * pose
		local.basis = local.basis.orthonormalized()
		skeleton.set_bone_global_pose(index, local)


## How many contacts the body's parts have now.
func contacts() -> int:
	var n := 0
	for body: RigidBody3D in bodies.values():
		n += body.get_contact_count()
	return n


func _process(_dt: float) -> void:
	draw()


func _physics_process(dt: float) -> void:
	if not is_instance_valid(actor):
		queue_free()
		return
	elapsed += dt
	if driven():
		reflexes.step(dt)
		# (he lets the rifle go as he hits the ground, or as he goes)
		if holding_weapon() and (reflexes.phase == BodyReflexes.GROUND or reflexes.nerves.awake() < 0.35): let_go()
		if reflexes.done:
			let_go()
			for body: RigidBody3D in bodies.values(): body.can_sleep = true
	else:
		_gone_for += dt
	if not holding_weapon(): _release_contacts(weapon_body)
	if is_instance_valid(tool_body): _release_contacts(tool_body)
	if is_instance_valid(magazine_body): _release_contacts(magazine_body)
	_moved = true  # (drawn once the frame's steps are done)
	# (a dead man has settled by then; a wounded one lies still at last)
	if _gone_for > (9.0 if reflexes == null else 4.0) or elapsed > LIES_STILL: finish()


func _release_contacts(prop: RigidBody3D) -> void:
	var ignored := prop.get_collision_exceptions()
	if ignored.is_empty(): return
	var shape: CollisionShape3D = prop.get_child(0)
	prop_query.shape = shape.shape
	prop_query.transform = shape.global_transform
	prop_query.collision_mask = collision_layer
	prop_query.exclude = [prop.get_rid()]
	prop_query.margin = 0.02
	var overlaps := get_world_3d().direct_space_state.intersect_shape(prop_query, 32)
	# A saturated query cannot prove that an ignored part is clear.
	if overlaps.size() == 32: return
	for body in ignored:
		var touching := false
		for overlap in overlaps:
			if overlap.collider == body:
				touching = true
				break
		if not touching: prop.remove_collision_exception_with(body)


func capture() -> void:
	pass


func update(_dt: float, _alpha: float) -> void:
	draw()


func finish() -> void:
	if done: return
	let_go()
	_moved = true  # (the last pose is the one he keeps)
	draw()
	done = true
	if is_instance_valid(actor) and is_instance_valid(actor.weapon):
		actor.weapon.reparent(actor)
		if is_instance_valid(tool_body): actor.shovel.reparent(actor)
		if is_instance_valid(magazine_body): actor.magazine.mesh.reparent(actor.magazine.receiver)
	queue_free()


func set_collision_layers(layer: int, mask: int) -> void:
	collision_layer = layer
	collision_mask = mask
	for body: Variant in bodies.values():
		body.collision_layer = layer
		body.collision_mask = mask | layer
	weapon_body.collision_layer = layer
	weapon_body.collision_mask = mask | layer
	if is_instance_valid(tool_body):
		tool_body.collision_layer = layer
		tool_body.collision_mask = mask | layer
	if is_instance_valid(magazine_body):
		magazine_body.collision_layer = layer
		magazine_body.collision_mask = mask | layer
