extends RefCounted
## Separate the vendor M4's disconnected magazine geometry without changing
## its UVs or material. The rifle and magazine then have independent transforms.
static var body_mesh: ArrayMesh
static var magazine_mesh: ArrayMesh
## The magazine's own corners (the split mesh keeps the rifle's unused ones
## too), for its box when it falls free. Kept here so a dying soldier never
## reads the mesh back from the renderer: with the renderer on a thread of its
## own that read waits on it, and is the likeliest cause of a crash seen there.
static var magazine_points := PackedVector3Array()
var mesh: MeshInstance3D
var receiver: MeshInstance3D
var hand_socket := Transform3D.IDENTITY
var actor: SkinnedRifleman
var detached_weight := 0.0
const GRIP := Vector3(0, -0.035, 0.145)
## The most (m) a lighter version of the rifle may be off by: past this they
## lose the barrel, and nobody is drawn with his own rifle from that far.
const LEVEL_MOST := 0.1

func setup(character: SkinnedRifleman) -> void:
	actor = character
	receiver = actor.weapon.find_children("*", "MeshInstance3D", true, false)[0]
	if body_mesh == null: _split(receiver.mesh)
	if magazine_mesh == null: return
	receiver.mesh = body_mesh
	mesh = MeshInstance3D.new()
	mesh.mesh = magazine_mesh
	mesh.material_override = receiver.material_override
	receiver.add_child(mesh)

static func _root(parents: PackedInt32Array, index: int) -> int:
	while parents[index] != index: index = parents[index]
	return index

static func _split(original: Mesh) -> void:
	var arrays := original.surface_get_arrays(0)
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var parents := PackedInt32Array()
	parents.resize(vertices.size())
	var welded := {}
	for i in vertices.size():
		parents[i] = i
		var key := Vector3i((vertices[i] * 100000.0).round())
		if welded.has(key): parents[i] = welded[key]
		else: welded[key] = i
	for i in range(0, indices.size(), 3):
		var a := _root(parents, indices[i])
		for corner: int in [1, 2]:
			var b := _root(parents, indices[i + corner])
			parents[b] = a
	var low := 0
	for i in vertices.size():
		if vertices[i].y < vertices[low].y: low = i
	var magazine_root := _root(parents, low)
	var body_indices := PackedInt32Array()
	var mag_indices := PackedInt32Array()
	for i in range(0, indices.size(), 3):
		var is_mag := _root(parents, indices[i]) == magazine_root
		for corner in 3:
			if is_mag: mag_indices.append(indices[i + corner])
			else: body_indices.append(indices[i + corner])
	# This adapter is deliberately specific to the supplied M4, not arbitrary
	# weapons: fail closed if its geometry changes rather than remove a barrel.
	if mag_indices.size() < 100 or mag_indices.size() > 2000:
		push_error("M4 magazine component could not be identified")
		return
	body_mesh = ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = body_indices
	body_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], _levels(arrays), original.surface_get_format(0))
	var used := {}
	magazine_points = PackedVector3Array()
	for index in mag_indices:
		if not used.has(index):
			used[index] = true
			magazine_points.append(vertices[index])
	magazine_mesh = ArrayMesh.new()
	arrays[Mesh.ARRAY_INDEX] = mag_indices
	magazine_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, original.surface_get_format(0))


## Lighter versions of the rifle, as add_surface_from_arrays takes
## them: how far off each is from the full one (m; the renderer draws it once
## that is under a pixel or so, Settings' mesh LOD threshold) and its triangles,
## in the full one's own corners. Without them a rifle forty metres off, a few
## dozen pixels long, was more triangles than the man carrying it.
## The vendor's hard edges split nearly every corner into several, which holds
## a simplifier to almost all of it, and the versions the rifle was imported
## with drop whole parts. So it's thinned by shape alone, with the split corners
## joined, and each triangle left takes the corners that face its way.
static func _levels(arrays: Array) -> Dictionary:
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var ids := {}  # a place -> its joined corner
	var places := PackedVector3Array()
	var splits: Array[PackedInt32Array] = []  # each joined corner's own ones
	var joined := PackedInt32Array()
	var seen := {}
	for index in indices:
		var key := Vector3i((vertices[index] * 100000.0).round())
		var id: int = ids.get(key, -1)
		if id < 0:
			id = places.size()
			ids[key] = id
			places.append(vertices[index])
			splits.append(PackedInt32Array())
		joined.append(id)
		if not seen.has(index):
			seen[index] = true
			splits[id].append(index)
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = places
	shape[Mesh.ARRAY_INDEX] = joined
	var importer := ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, shape)
	importer.generate_lods(25.0, 60.0, [])
	var out := {}
	for i in importer.get_surface_lod_count(0):
		var off := importer.get_surface_lod_size(0, i)
		if off > LEVEL_MOST:
			break
		out[off] = _corners_facing(importer.get_surface_lod_indices(0, i), places, splits, arrays)
	return out


## The joined corners of `thin` back as the rifle's own: of the corners split at
## a place, the one whose surface faces most as the triangle does, near the
## triangle's first on the texture so it isn't smeared across it.
static func _corners_facing(thin: PackedInt32Array, places: PackedVector3Array, splits: Array[PackedInt32Array], arrays: Array) -> PackedInt32Array:
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var out := PackedInt32Array()
	out.resize(thin.size())
	for t in range(0, thin.size(), 3):
		var a := places[thin[t]]
		var facing := (places[thin[t + 2]] - a).cross(places[thin[t + 1]] - a).normalized()
		for corner in 3:
			var best := -INF
			for index in splits[thin[t + corner]]:
				var fit := normals[index].dot(facing)
				if corner > 0:
					fit -= uvs[index].distance_to(uvs[out[t]])
				if fit > best:
					best = fit
					out[t + corner] = index
	return out


## The magazine's corners, in its mesh's space.
func points() -> PackedVector3Array:
	return magazine_points


func calibrate() -> void:
	if mesh == null: return
	var hand := actor.joint("LeftHand")
	hand_socket = hand.affine_inverse() * receiver.global_transform
	# Different rifle proportions must not leave the detached prop floating
	# at the source weapon's magwell offset from the animated palm.
	hand_socket.origin = hand.affine_inverse() * actor.joint("LeftHandMiddle1").origin - hand_socket.basis * GRIP

func update(seconds: float, active: bool) -> void:
	if mesh == null: return
	detached_weight = 0.0
	mesh.transform = Transform3D.IDENTITY
	# The old magazine is stowed before the replacement leaves the pouch.
	# Derive visibility from clip time so scrubbing and replay restore it too.
	mesh.visible = not active or seconds < 0.68 or seconds >= 1.12
	if not active: return
	# Release, pouch visit, and insertion follow the captured reload. Contact
	# correction is strongest at the magwell and releases the arm in between.
	var contact := (1.0 - smoothstep(0.40, 0.62, seconds)) * smoothstep(0.12, 0.32, seconds)
	contact = maxf(contact, smoothstep(1.65, 1.95, seconds) * (1.0 - smoothstep(2.1, 2.35, seconds)))
	if contact > 0.0:
		var hand := actor.joint("LeftHand")
		var fingers := actor.joint("LeftHandMiddle1").origin
		var target := receiver.global_transform * GRIP - (fingers - hand.origin)
		actor.solve_limb("LeftArm", "LeftForeArm", "LeftHand", hand.origin.lerp(target, contact), actor.joint("LeftForeArm").origin - actor.joint("LeftArm").origin)
	var detached := smoothstep(0.40, 0.62, seconds) * (1.0 - smoothstep(1.65, 1.95, seconds))
	detached_weight = detached
	mesh.global_transform = receiver.global_transform.interpolate_with(actor.joint("LeftHand") * hand_socket, detached)
