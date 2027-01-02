class_name GrassField
extends Node3D
## The meadow's tufts, chosen by the graphics card each frame. Grass places
## them as ever, a patch at a time; a patch is handed over once, into one
## store of every tuft round the camera, and a compute pass then goes through
## the store and lists the tufts to draw: those in view and in reach, each at
## the detail its distance calls for (TIERS). Each list is one draw, its count
## filled in by the card itself (an indirect draw).
##
## Drawn a patch at a time, every tuft of a patch with a corner in view was
## worked out in full, near or far, 150 corners each.
##
## The pass also gives the tufts what they have in common: those round one
## spot lean one way and grow to one height, as grass does in clumps.
##
## Forward+ only, and reached by path (GpuPasses): the browser, and anything
## else, draws the patches themselves. FL_NO_GRASS_FIELD=1 does too, to compare.
## The tufts are chosen for the main camera alone.

const SLOT := 1024  # tufts a patch can hold (Grass.CHUNK squared, at its thickest)
const SLOTS := 384  # patches held at once
const GROUPS := SLOT / 64
const FLOATS := 16  # a tuft, as a MultiMesh lays it out
## Each detail's blades, sides up each blade, how far out (m) it's drawn to,
## and the most tufts its list holds. The far ones keep KEEP of the blades,
## broadened to cover as much; the shader draws the rest in on the way there.
const TIERS: Array[Array] = [[1.0, 3, 14.0, 2048], [1.0, 2, 42.0, 10240], [0.5, 1, 1000.0, 40960]]
const KEEP := 0.5
const THIN_FROM := 24.0
const THIN_TO := 39.0
const UBO_FLOATS := 32

## The nodes that draw the lists, nearest first.
var draws: Array[MultiMeshInstance3D] = []
var rd: RenderingDevice
var _free: Array[int] = []
var _patches: Dictionary[int, Patch] = {}
var _pool: RID
var _list: RID
var _ubo: RID
var _shader: RID
var _pipe: RID
var _set: RID
var _reach := 105.0


## A patch of tufts in the store. It stands in for the patch's MultiMesh:
## hidden or freed, its tufts are no longer drawn.
class Patch:
	extends Node3D
	var field: GrassField
	var slot := -1
	var count := 0
	var bounds := AABB()

	func _exit_tree() -> void:
		if is_queued_for_deletion():
			field.release(slot)


static func usable() -> bool:
	return GpuPasses.supported() and not OS.has_environment("FL_NO_GRASS_FIELD")


func setup(material: Material, blades: Callable) -> void:
	name = "GrassField"
	rd = RenderingServer.get_rendering_device()
	for i in range(SLOTS - 1, -1, -1):
		_free.append(i)
	var buffers: Array[RID] = []
	for i in TIERS.size():
		var tier: Array = TIERS[i]
		var mm := MultiMesh.new()
		mm.mesh = blades.call(float(tier[0]), int(tier[1]))
		RenderingServer.multimesh_allocate_data(mm.get_rid(), int(tier[3]), RenderingServer.MULTIMESH_TRANSFORM_3D, false, true, true)
		buffers.append(mm.get_rid())
		var mi := MultiMeshInstance3D.new()
		mi.name = "Blades%d" % i
		mi.multimesh = mm
		mi.material_override = material
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		add_child(mi)
		draws.append(mi)
	RenderingServer.call_on_render_thread(_create.bind(buffers))


func _enter_tree() -> void:
	RenderingServer.frame_pre_draw.connect(_choose)


func _exit_tree() -> void:
	RenderingServer.frame_pre_draw.disconnect(_choose)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		var mine: Array[RID] = [_set, _pipe, _shader, _pool, _list, _ubo]
		ComputeFx._free_rids(rd, mine)


## The patch's tufts into the store (`data`: Grass.instance_buffer, with the
## ground's height in each tuft's place), or null when the store is full.
func add(data: PackedFloat32Array, bounds: AABB, reach: float) -> Patch:
	var count := mini(data.size() / FLOATS, SLOT)
	if _free.is_empty():
		return null
	_reach = reach
	var patch := Patch.new()
	patch.field = self
	patch.slot = _free.pop_back()
	patch.count = count
	patch.bounds = bounds
	_patches[patch.slot] = patch
	add_child(patch)
	var bytes := data.slice(0, count * FLOATS).to_byte_array()
	RenderingServer.call_on_render_thread(_store.bind(patch.slot, bytes))
	return patch


func release(slot: int) -> void:
	if _patches.erase(slot):
		_free.append(slot)


func _store(slot: int, bytes: PackedByteArray) -> void:
	if _pool.is_valid():
		rd.buffer_update(_pool, slot * SLOT * FLOATS * 4, bytes.size(), bytes)


## (on the render thread)
func _create(lists: Array[RID]) -> void:
	_pool = rd.storage_buffer_create(SLOTS * SLOT * FLOATS * 4)
	_list = rd.storage_buffer_create(SLOTS * 4)
	_ubo = ComputeFx._zeroed_ubo(rd, UBO_FLOATS * 4)
	_shader = ComputeFx._compute_shader(rd, SOURCE, "grass field", "Grass field")
	if not _shader.is_valid():
		return
	_pipe = rd.compute_pipeline_create(_shader)
	var uniforms: Array[RDUniform] = []
	var buffers: Array[RID] = [_ubo, _pool, _list]
	for mm in lists:
		buffers.append(RenderingServer.multimesh_get_buffer_rd_rid(mm))
		buffers.append(RenderingServer.multimesh_get_command_buffer_rd_rid(mm))
	for i in buffers.size():
		var u := RDUniform.new()
		u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER if i == 0 else RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
		u.binding = i
		u.add_id(buffers[i])
		uniforms.append(u)
	_set = rd.uniform_set_create(uniforms, _shader, 0)


## The frame's tufts, once the camera stands where the frame is drawn from.
func _choose() -> void:
	if not is_inside_tree() or not is_visible_in_tree():
		return
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var eye := camera.global_position
	var planes := camera.get_frustum()
	var wanted := PackedInt32Array()
	for slot: int in _patches:
		var patch := _patches[slot]
		if patch.visible and patch.count > 0 and in_view(patch.bounds, eye, _reach + 6.0, planes):
			wanted.append(slot | patch.count << 16)
	var head := PackedFloat32Array()
	for plane in planes:
		head.append_array([plane.normal.x, plane.normal.y, plane.normal.z, plane.d])
	head.append_array([eye.x, eye.y, eye.z, _reach, float(TIERS[0][2]), float(TIERS[1][2]), 0.0, 0.0])
	for mi in draws:
		# (the lists lie all round the eye: what the engine needs to know to
		# draw them, without reading them back)
		mi.multimesh.custom_aabb = AABB(eye.snappedf(16.0) - Vector3.ONE * (_reach + 24.0), Vector3.ONE * (_reach + 24.0) * 2.0)
	RenderingServer.call_on_render_thread(_dispatch.bind(wanted, head))


## Whether any of a patch is within `reach` of the eye and inside the view.
static func in_view(bounds: AABB, eye: Vector3, reach: float, planes: Array[Plane]) -> bool:
	if eye.distance_squared_to(eye.clamp(bounds.position, bounds.end)) > reach * reach:
		return false
	for plane in planes:
		if plane.is_point_over(bounds.get_support(-plane.normal)):
			return false
	return true


func _dispatch(wanted: PackedInt32Array, head: PackedFloat32Array) -> void:
	if not _set.is_valid():
		return
	head.resize(UBO_FLOATS)
	rd.buffer_update(_ubo, 0, UBO_FLOATS * 4, head.to_byte_array())
	if not wanted.is_empty():
		rd.buffer_update(_list, 0, wanted.size() * 4, wanted.to_byte_array())
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipe)
	rd.compute_list_bind_uniform_set(cl, _set, 0)
	# (first the lists emptied, then filled)
	for step: int in 2:
		var push := PackedInt32Array([step, 0, 0, 0]).to_byte_array()
		rd.compute_list_set_push_constant(cl, push, push.size())
		if step == 0:
			rd.compute_list_dispatch(cl, 1, 1, 1)
			rd.compute_list_add_barrier(cl)
		elif not wanted.is_empty():
			rd.compute_list_dispatch(cl, GROUPS, wanted.size(), 1)
	rd.compute_list_end()


const SOURCE := """
#version 450
layout(local_size_x = 64) in;
layout(push_constant) uniform Push { int step; int p0; int p1; int p2; } push;
layout(set = 0, binding = 0) uniform Frame {
	vec4 planes[6];
	vec4 eye;  // w: how far the grass reaches
	vec4 tiers;  // how far out the first two details go
} frame;
struct Tuft { vec4 x; vec4 y; vec4 z; vec4 data; };
layout(set = 0, binding = 1, std430) restrict readonly buffer Pool { Tuft pool[]; };
layout(set = 0, binding = 2, std430) restrict readonly buffer Wanted { uint wanted[]; };
layout(set = 0, binding = 3, std430) restrict writeonly buffer A { Tuft near_list[]; };
layout(set = 0, binding = 4, std430) restrict buffer AC { uint near_draw[5]; };
layout(set = 0, binding = 5, std430) restrict writeonly buffer B { Tuft mid_list[]; };
layout(set = 0, binding = 6, std430) restrict buffer BC { uint mid_draw[5]; };
layout(set = 0, binding = 7, std430) restrict writeonly buffer C { Tuft far_list[]; };
layout(set = 0, binding = 8, std430) restrict buffer CC { uint far_draw[5]; };

vec3 hash3(vec2 p) {
	uvec2 q = uvec2(ivec2(p)) * uvec2(1597334673u, 3812015801u);
	uint n = (q.x ^ q.y) * 1597334673u;
	uvec3 k = n * uvec3(1u, 2654435761u, 3266489917u);
	k ^= k >> 15;
	return vec3(k >> 8) / 16777215.0;
}

void main() {
	if (push.step == 0) {
		if (gl_LocalInvocationIndex == 0u) {
			near_draw[1] = 0u;
			mid_draw[1] = 0u;
			far_draw[1] = 0u;
		}
		return;
	}
	uint patch_of = wanted[gl_WorkGroupID.y];
	uint i = gl_WorkGroupID.x * 64u + gl_LocalInvocationIndex;
	if (i >= patch_of >> 16) {
		return;
	}
	Tuft t = pool[(patch_of & 0xffffu) * 1024u + i];
	vec3 at = vec3(t.x.w, t.y.w, t.z.w);
	float away = distance(at, frame.eye.xyz);
	float spread = fract(t.data.g * 13.71) - 0.5;
	// (the shader's own reach, GRASS_SHADER: JITTER 12 m)
	if (away + spread * 12.0 >= frame.eye.w - 6.0) {
		return;
	}
	// (its middle, and room for what a shell has dug or heaped up since)
	for (int k = 0; k < 6; k++) {
		vec4 p = frame.planes[k];
		if (dot(p.xyz, at + vec3(0.0, 0.5, 0.0)) - p.w > 1.3 + 2.0 * abs(p.y)) {
			return;
		}
	}
	// the clump it grows in: the nearest of the spots scattered over the field
	vec2 cell = floor(at.xz / 1.9);
	float best = 1e9;
	vec3 clump = vec3(0.5);
	vec2 out_from = vec2(0.0);
	for (int z = -1; z <= 1; z++) {
		for (int x = -1; x <= 1; x++) {
			vec3 h = hash3(cell + vec2(x, z) + 4096.0);
			vec2 d = at.xz - (cell + vec2(x, z) + h.xy) * 1.9;
			if (dot(d, d) < best) {
				best = dot(d, d);
				clump = h;
				out_from = d;
			}
		}
	}
	// it leans the clump's way, and a little out from its middle
	float way = clump.x * 6.2832;
	vec2 lean = vec2(cos(way), sin(way)) * (0.35 + 0.65 * clump.y) + out_from * 0.55;
	float angle = fract(atan(lean.y, lean.x) / 6.2832 + 1.0);
	float how_far = clamp(length(lean), 0.0, 1.0);
	t.data.a = min(t.data.a, 0.999) + floor(angle * 63.99) + 64.0 * floor(how_far * 15.99);
	float tall = mix(0.78, 1.28, clump.z);
	t.x.y *= tall;
	t.y.y *= tall;
	t.z.y *= tall;
	float d = away + spread * 3.0;
	uint n;
	if (d < frame.tiers.x) {
		n = atomicAdd(near_draw[1], 1u);
		if (n < 2048u) {
			near_list[n] = t;
		} else {
			atomicAdd(near_draw[1], 0xffffffffu);
		}
	} else if (d < frame.tiers.y) {
		n = atomicAdd(mid_draw[1], 1u);
		if (n < 10240u) {
			mid_list[n] = t;
		} else {
			atomicAdd(mid_draw[1], 0xffffffffu);
		}
	} else {
		n = atomicAdd(far_draw[1], 1u);
		if (n < 40960u) {
			far_list[n] = t;
		} else {
			atomicAdd(far_draw[1], 0xffffffffu);
		}
	}
}
"""
