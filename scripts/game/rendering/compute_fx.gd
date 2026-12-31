@abstract
class_name ComputeFx
extends CompositorEffect
## What the game's compute post effects (cinematic lighting, SSGI, contact
## shadows) share: whether they can run, building and freeing their GPU objects
## on the render thread that owns them, and packing values for their shaders.


## (measuring, FL_FX_TIMES=1 with the engine's --gpu-profile: a mark before
## every pass of the game's own effects, so the frame trace times each)
static var TIMES := OS.has_environment("FL_FX_TIMES")


## Whether this renderer can run the passes at all (Forward+ with a device).
static func supported() -> bool:
	return GpuPasses.supported()


## Builds the passes on the render thread, which owns the GPU objects. The
## queued call holds only a weak reference: an effect dropped before the
## render thread gets to it (a settings preview, a test) is skipped instead of
## crashing on a freed object ("Bad address index").
static func _queue_setup(fx: Object) -> void:
	RenderingServer.call_on_render_thread(_setup_if_alive.bind(weakref(fx)))


static func _setup_if_alive(ref: WeakRef) -> void:
	var fx: Object = ref.get_ref()
	if fx != null:
		fx.call(&"_setup")


## A compute shader built from GLSL `source` on `device`, named `name` in GPU
## captures. If it won't compile or the driver refuses it, the error is pushed
## under `label` (the pass it is for) and the RID is invalid.
static func _compute_shader(device: RenderingDevice, source: String, name: String, label: String) -> RID:
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = source
	var spirv := device.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("%s: %s" % [label, spirv.compile_error_compute])
		return RID()
	var sh := device.shader_create_from_spirv(spirv, name)
	if not sh.is_valid():
		push_error("%s: the driver refused the shader" % label)
	return sh


## A uniform buffer of `bytes` bytes on `device` (a pass's settings), all
## zero until the first frame writes it.
static func _zeroed_ubo(device: RenderingDevice, bytes: int) -> RID:
	return device.uniform_buffer_create(bytes, _zeros(bytes))


## A storage buffer of `bytes` bytes on `device`, all zero until a pass
## writes it.
static func _zeroed_storage(device: RenderingDevice, bytes: int) -> RID:
	return device.storage_buffer_create(bytes, _zeros(bytes))


## A sampler on `device` that clamps at the texture's edges, so taps past the
## border repeat the edge texel instead of wrapping to the far side; `linear`
## blends between texels, otherwise it reads the nearest one.
static func _clamped_sampler(device: RenderingDevice, linear: bool) -> RID:
	var state := RDSamplerState.new()
	if linear:
		state.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
		state.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	state.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	state.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	return device.sampler_create(state)


static func _zeros(bytes: int) -> PackedByteArray:
	var zero := PackedByteArray()
	zero.resize(bytes)
	return zero


## Frees the effect's GPU objects on the render thread, which owns them: with
## the renderer on a thread of its own, freeing them from the main thread is
## refused (and they leak).
static func _free_rids(device: RenderingDevice, rids: Array[RID]) -> void:
	if RenderingServer.is_on_render_thread():
		for r in rids:
			if r.is_valid():
				device.free_rid(r)
	else:
		RenderingServer.call_on_render_thread(_free_rids.bind(device, rids))


## The frame's scene buffers, or null when there are none or the view is
## under 16 pixels a side (too small for the passes' tiles to be worth a
## dispatch): every pass checks this before it touches the frame.
static func _scene_buffers(render_data: RenderData) -> RenderSceneBuffersRD:
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return null
	var size: Vector2i = buffers.get_internal_size()
	if size.x < 16 or size.y < 16:
		return null
	return buffers


## A matrix into a shader's float buffer at `at`, column by column.
static func _put(h: PackedFloat32Array, at: int, m: Projection) -> void:
	for c in 4:
		var col: Vector4 = m[c]
		h[at + c * 4] = col.x
		h[at + c * 4 + 1] = col.y
		h[at + c * 4 + 2] = col.z
		h[at + c * 4 + 3] = col.w


## A storage image uniform.
func _img(binding: int, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	u.binding = binding
	u.add_id(tex)
	return u


## The pass's parameter block: a uniform buffer, always at binding 0.
func _params(ubo: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = 0
	u.add_id(ubo)
	return u


## A texture read through `sampler`.
func _sampled(binding: int, sampler: RID, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(sampler)
	u.add_id(tex)
	return u


## A storage buffer uniform.
func _buf(binding: int, buf: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(buf)
	return u
