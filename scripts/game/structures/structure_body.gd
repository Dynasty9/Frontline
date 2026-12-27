class_name StructureBody
extends RefCounted
## What a structure is to the physics: a fixed body of boxes, one for each of
## its solid parts, that rounds and sight lines strike and thrown props come to
## rest on. It is made on the physics server itself, and Structure.body is its
## number there. A battle on a 2 km map stands twelve thousand structures; as a
## StaticBody3D and a CollisionShape3D a part they were twenty-nine thousand
## nodes and a tenth of the host's memory, for bodies nothing ever asks
## anything of as nodes. A line that strikes the body finds the Structure as
## its collider (Combat.ent_of).

## The boxes, by size: a wall's panels, a wood's trunks and a street's kerbs
## are the same few hundred over and over, so bodies share them. Each is let go
## of with the last body that holds it.
static var _boxes: Dictionary[Vector3, RID] = {}
static var _sizes: Dictionary[RID, Vector3] = {}
static var _uses: Dictionary[RID, int] = {}


## The body of the parts of `st` that stop a round, where it stands; an empty
## RID if none do. Laid out whole before it enters the battle's space, so the
## physics takes it in once.
static func make(st: Structure) -> RID:
	var body := RID()
	for p: Dictionary in st.parts:
		if not p.col:
			continue
		if not body.is_valid():
			body = PhysicsServer3D.body_create()
			PhysicsServer3D.body_set_mode(body, PhysicsServer3D.BODY_MODE_STATIC)
			PhysicsServer3D.body_attach_object_instance_id(body, st.get_instance_id())
			PhysicsServer3D.body_set_collision_layer(body, Defs.L_COVER)
			PhysicsServer3D.body_set_collision_mask(body, 0)
		PhysicsServer3D.body_add_shape(body, _box(p.s), Transform3D(Basis.from_euler(Vector3(0.0, p.r, 0.0)), p.p))
	if body.is_valid():
		# (a tossed car or a crate takes its body with it: moved)
		st.set_notify_transform(true)
		if st.is_inside_tree():
			enter(st, body)
	return body


## Into the battle's space, or back into it with its structure.
static func enter(st: Structure, body: RID) -> void:
	moved(st, body)
	PhysicsServer3D.body_set_space(body, st.get_world_3d().space)


## Out of the battle's space: the structure has left the scene.
static func leave(body: RID) -> void:
	PhysicsServer3D.body_set_space(body, RID())


static func moved(st: Structure, body: RID) -> void:
	PhysicsServer3D.body_set_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM, st.global_transform)


## The part `at` places along st.parts goes (a door is opened): its box with it.
static func drop_part(st: Structure, body: RID, at: int) -> void:
	if not st.parts[at].col:
		return
	var k := 0
	for i in at:
		if st.parts[i].col:
			k += 1
	var box := PhysicsServer3D.body_get_shape(body, k)
	PhysicsServer3D.body_remove_shape(body, k)
	_let_go(box)


static func free_body(body: RID) -> void:
	var held: Array[RID] = []
	for i in PhysicsServer3D.body_get_shape_count(body):
		held.append(PhysicsServer3D.body_get_shape(body, i))
	PhysicsServer3D.free_rid(body)
	for box in held:
		_let_go(box)


static func _box(size: Vector3) -> RID:
	var box: RID = _boxes.get(size, RID())
	if not box.is_valid():
		box = PhysicsServer3D.box_shape_create()
		PhysicsServer3D.shape_set_data(box, size * 0.5)
		_boxes[size] = box
		_sizes[box] = size
	_uses[box] = _uses.get(box, 0) + 1
	return box


static func _let_go(box: RID) -> void:
	_uses[box] -= 1
	if _uses[box] == 0:
		_boxes.erase(_sizes[box])
		_sizes.erase(box)
		_uses.erase(box)
		PhysicsServer3D.free_rid(box)
