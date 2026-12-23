extends UnitTest
## Shared measurements for vehicle builders. Each suite checks its own
## envelopes, materials, animation mounts and wreck behaviour.

func kit(burnt := false) -> VehicleModels:
	var k := VehicleModels.new()
	k.root = Node3D.new()
	k._baking = true
	k.burnt = burnt
	return k


## Select one pivot's parts or collect every part in the model.
func parts(k: VehicleModels, node: Node3D = null) -> Array:
	if node != null:
		return k._parts.get(node, [])
	var out := []
	for group: Array in k._parts.values():
		out.append_array(group)
	return out


func _local_transform(part: Array) -> Transform3D:
	if part[7] is Basis:
		return Transform3D(part[7], part[4])
	return Mats.place(part[4], part[5], part[6])


## Pair each part with its transform. A single pivot is measured in its own
## frame. For the whole model, follow each pivot up to the root.
func placed_parts(k: VehicleModels, pivot: Node3D = null) -> Array:
	var out := []
	if pivot != null:
		for part: Array in parts(k, pivot):
			out.append([part, _local_transform(part)])
		return out
	for node: Node3D in k._parts:
		var xf := Transform3D.IDENTITY
		var n := node
		while n != null and n != k.root:
			xf = n.transform * xf
			n = n.get_parent() as Node3D
		for part: Array in k._parts[node]:
			out.append([part, xf * _local_transform(part)])
	return out


func bounds(k: VehicleModels, node: Node3D = null) -> AABB:
	var box := AABB()
	var first := true
	for entry: Array in placed_parts(k, node):
		var xf: Transform3D = entry[1]
		var aabb := xf * ((entry[0] as Array)[0] as Mesh).get_aabb()
		box = aabb if first else box.merge(aabb)
		first = false
	return box


func count_material(k: VehicleModels, kind: String, node: Node3D = null) -> int:
	var mat := Mats.get_mat(VehicleMaterials.key(kind, k.surface_family))
	var total := 0
	for part: Array in parts(k, node):
		if part[1] == mat:
			total += 1
	return total


## Some builders measure the original surface, others the flattened mesh.
func vertices(k: VehicleModels) -> int:
	var total := 0
	for part: Array in parts(k):
		var mesh: Mesh = part[0]
		for i in mesh.get_surface_count():
			total += (mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	return total


func flat_vertices(k: VehicleModels, node: Node3D = null) -> int:
	var total := 0
	for part: Array in parts(k, node):
		var mesh: Mesh = part[0]
		for i in mesh.get_surface_count():
			total += (Mats._flat(mesh, i)[0] as PackedVector3Array).size()
	return total
