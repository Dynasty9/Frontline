extends ComputeFx
## Counts the pixels of a view whose light isn't a number, or is past what the
## picture can hold, before anything tidies them away (black_hunt.gd). The
## bits are read, not isnan(): Metal may compile that away.

const MOST := 12  # bad pixels whose place is kept
const COUNT := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D color_tex;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(set = 0, binding = 2, std430) restrict buffer Out {
	uint nans; uint infs; uint brightest; uint pad;
	vec4 at[12];  // pixel, depth, 1 not a number or 2 infinite
};
void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(px, textureSize(color_tex, 0)))) {
		return;
	}
	uvec3 b = floatBitsToUint(texelFetch(color_tex, px, 0).rgb) & 0x7FFFFFFFu;
	uint worst = max(b.x, max(b.y, b.z));
	if (worst < 0x7F800000u) {
		atomicMax(brightest, worst);
		return;
	}
	uint n = worst > 0x7F800000u ? atomicAdd(nans, 1u) : atomicAdd(infs, 1u) + 6u;
	bool nan = worst > 0x7F800000u;
	if (nan ? n < 6u : n < 12u) {
		at[n] = vec4(vec2(px), texelFetch(depth_tex, px, 0).r, nan ? 1.0 : 2.0);
	}
}
"""

var rd: RenderingDevice
var result := PackedByteArray()  # the last frame's count, as the shader lays it out
var _shader: RID
var _pipe: RID
var _nearest: RID
var _out: RID


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	access_resolved_depth = true
	_queue_setup(self)


func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		return
	_shader = _compute_shader(rd, COUNT, "Bad pixels", "Bad pixels")
	if _shader.is_valid():
		_nearest = _clamped_sampler(rd, false)
		_out = _zeroed_storage(rd, 16 + 16 * MOST)
		_pipe = rd.compute_pipeline_create(_shader)


func _render_callback(_type: int, render_data: RenderData) -> void:
	var buffers := _scene_buffers(render_data)
	if buffers == null or not _pipe.is_valid():
		return
	rd.buffer_update(_out, 0, 16 + 16 * MOST, _zeros(16 + 16 * MOST))
	var size: Vector2i = buffers.get_internal_size()
	var us := UniformSetCacheRD.get_cache(_shader, 0, [_sampled(0, _nearest, buffers.get_color_layer(0)), _sampled(1, _nearest, buffers.get_depth_layer(0)), _buf(2, _out)])
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipe)
	rd.compute_list_bind_uniform_set(cl, us, 0)
	rd.compute_list_dispatch(cl, (size.x + 7) >> 3, (size.y + 7) >> 3, 1)
	rd.compute_list_end()
	rd.buffer_get_data_async(_out, func(b: PackedByteArray) -> void: result = b)
