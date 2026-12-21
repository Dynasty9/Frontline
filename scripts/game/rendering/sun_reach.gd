class_name SunReach
extends Node
## Keeps scenery that can't throw a shadow into the view out of the sun's
## shadow maps.
##
## The engine draws into each of the sun's four shadow maps whatever stands in
## the box round that map's slice of the view, seen from the sun, however far
## up the light. The box is a loose fit: looking down on a battle, much of what
## was drawn into it stood beside or behind the view, or down-sun of it, and
## its shadow fell where nobody was looking.
##
## So each block of merged scenery (StructureView's, found as it is first shown)
## and square of rip rap (RipRapView) is listed here with its bounds. Its
## shadow can only fall in those bounds swept along the light down to the
## lowest ground there is; when that misses the view, its meshes move to a
## layer of their own that the sun's shadows leave out
## (Light3D.shadow_caster_mask). Every other light still casts from them, and
## any camera still sees them. The view is looked at just before each frame is
## drawn, so a camera that jumps finds its shadows there.

## The layer of what's out of reach. The sun lights it, but takes no shadow from it.
const OUT_LAYER := 1 << 19
## How far (m) the view may shift before the blocks are gone through again:
## the view is tested that much larger than it is.
const SLACK := 6.0
## (and this much for a blurred edge, and leaves that sway out of their bounds)
const SOFT := 2.0
## No ground lies lower (m): the river's bed is at about -3, a crater's at -1.4.
const LOWEST := -6.0
## A sun lower than this (the sine of its height) throws shadows across the
## whole map: everything is in reach of it.
const LOW_SUN := 0.03


## What goes in and out of reach together.
class Block:
	var bounds: AABB
	var meshes: Array = []  # (freed with their block: checked before they're touched)
	var layers := PackedInt32Array()  # each one's own
	var out := false


var world: World
var _blocks: Array[Block] = []
var _fresh := false  # something was listed since the last look
var _seen := PackedVector3Array()  # the view's corners when the list was last gone through
var _light := Vector3.ZERO  # and which way the sun shone
var _spread := 0.0  # and how much its shadows' edges widened for each metre they fell
var _xf := Transform3D()
var _proj := Projection()
var _far := -1.0


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_before_draw)
	if world != null:
		world.child_entered_tree.connect(_on_world_child)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_before_draw)
	if world != null:
		world.child_entered_tree.disconnect(_on_world_child)


## A block of scenery comes into the world hidden, and is shown once all its
## meshes hang under it (StructureView._finish_batch): that's when it's listed.
func _on_world_child(node: Node) -> void:
	if node.has_meta(&"scenery_block"):
		(node as Node3D).visibility_changed.connect(_on_block_shown.bind(node))


func _on_block_shown(holder: Node3D) -> void:
	if not holder.visible:
		return
	holder.visibility_changed.disconnect(_on_block_shown)
	var meshes: Array[GeometryInstance3D] = []
	var bounds := AABB()
	for mesh: MeshInstance3D in holder.get_children():
		var box := mesh.global_transform * mesh.get_aabb()
		bounds = box if meshes.is_empty() else bounds.merge(box)
		meshes.append(mesh)
	watch(meshes, bounds)


## Lists scenery that stays where it is: `meshes` go in and out of reach
## together, and leave the list when they're freed. `bounds` is the box round
## them all, in the world (a MultiMesh's own is asked of the renderer, which
## the frame would wait for).
func watch(meshes: Array[GeometryInstance3D], bounds: AABB) -> void:
	if meshes.is_empty():
		return
	var block := Block.new()
	block.bounds = bounds
	for mesh in meshes:
		block.meshes.append(mesh)
		block.layers.append(mesh.layers)
	_blocks.append(block)
	_fresh = true


func _before_draw() -> void:
	var sun: DirectionalLight3D = world.atmo.sun if world != null and world.atmo != null else null
	if _blocks.is_empty() or sun == null or not sun.shadow_enabled or not is_inside_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		look(camera, sun)


## Goes through the list for this view and sun, if either has changed enough
## to matter since the last time.
func look(camera: Camera3D, sun: DirectionalLight3D) -> void:
	var light := -sun.global_transform.basis.z.normalized()
	var spread := tan(deg_to_rad(sun.light_angular_distance))
	var xf := camera.global_transform
	var proj := camera.get_camera_projection()
	var far := sun.directional_shadow_max_distance
	var same_sun := light == _light and spread == _spread
	if not _fresh and same_sun and xf == _xf and proj == _proj and far == _far:
		return
	_xf = xf
	_proj = proj
	_far = far
	var corners := view_corners(camera, far)
	if not _fresh and same_sun and _near(corners, _seen):
		return
	_fresh = false
	_light = light
	_spread = spread
	_seen = corners
	sun.shadow_caster_mask = 0xFFFFFFFF & ~OUT_LAYER
	var planes := planes_of(corners, SLACK + SOFT)
	for i in range(_blocks.size() - 1, -1, -1):
		var block := _blocks[i]
		if not is_instance_valid(block.meshes[0]):
			_blocks.remove_at(i)
			continue
		var out := not reaches(block.bounds, light, spread, planes)
		if out == block.out:
			continue
		block.out = out
		for k in block.meshes.size():
			if is_instance_valid(block.meshes[k]):
				(block.meshes[k] as GeometryInstance3D).layers = OUT_LAYER if out else block.layers[k]


## Whether each corner is within SLACK of where it was: the view between them
## is then inside the old one grown by as much.
static func _near(a: PackedVector3Array, b: PackedVector3Array) -> bool:
	if a.size() != b.size():
		return false
	for i in a.size():
		if a[i].distance_squared_to(b[i]) > SLACK * SLACK:
			return false
	return true


## The corners of what the camera sees out to `far`, where the sun's shadows
## end: four at the near plane, then the four furthest, each round the picture.
static func view_corners(camera: Camera3D, far: float) -> PackedVector3Array:
	var size := camera.get_viewport().get_visible_rect().size
	var out := PackedVector3Array()
	for depth: float in [camera.near, minf(far, camera.far)]:
		for corner: Vector2 in [Vector2.ZERO, Vector2(size.x, 0.0), size, Vector2(0.0, size.y)]:
			out.append(camera.project_position(corner, depth))
	return out


## The six sides of the view with these corners, facing out, `grow` m further out.
static func planes_of(c: PackedVector3Array, grow: float) -> Array[Plane]:
	var mid := Vector3.ZERO
	for p in c:
		mid += p / c.size()
	var planes: Array[Plane] = []
	for side: Vector3i in [Vector3i(0, 1, 2), Vector3i(4, 5, 6), Vector3i(4, 5, 0), Vector3i(5, 6, 1), Vector3i(6, 7, 2), Vector3i(7, 4, 3)]:
		var plane := Plane(c[side.x], c[side.y], c[side.z])
		if plane.distance_to(mid) > 0.0:
			plane = -plane
		plane.d += grow
		planes.append(plane)
	return planes


## Whether what's inside `bounds` could be seen, or throw a shadow that could,
## between these planes: the bounds, swept along the light until all of them
## are under the lowest ground, aren't wholly outside any one plane. `spread`
## is how much wider a shadow's edge gets for each metre it falls (an overcast
## sun is a wide one, and its shadows are soft).
static func reaches(bounds: AABB, light: Vector3, spread: float, planes: Array[Plane]) -> bool:
	if light.y > -LOW_SUN:
		return true
	var length := maxf(0.0, bounds.end.y - LOWEST) / -light.y
	for plane in planes:
		var nearest := plane.distance_to(bounds.get_support(-plane.normal))
		if nearest > 0.0 and nearest + (plane.normal.dot(light) - spread) * length > 0.0:
			return false
	return true
