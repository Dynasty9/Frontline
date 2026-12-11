class_name SsgiFx
extends ComputeFx
## Bounce light (Settings > Graphics > Bounce light): sunlight that lands on a
## wall, a roof or a road doesn't stop there. Part of it scatters back out,
## coloured by what it hit, and lights whatever faces it: a sunlit brick wall
## warms the pavement in front of it, a white house brightens the shaded
## alley beside it, and the floor inside a breached room picks up the light
## pouring through the hole. The engine's sky light already fills shadows
## with the sky's blue; this adds the nearby world's own colours.
##
## It is worked out in screen space from what the frame has already drawn
## (in the spirit of Ritschel, Grosch and Seidel, "Approximating Dynamic
## Global Illumination in Image Space", I3D 2009, with rays marched through
## the depth buffer as in Mara, McGuire, Nowrouzezahrai and Luebke, "Deep
## G-Buffers for Stable Global Illumination Approximation", HPG 2016):
##
## - prep: at half resolution, each pixel's place in the world, its facing,
##   and the light it sends out. All of it bounces, the sky's share too: the
##   engine's sky light comes from the open sky, so the sky light a wall
##   throws onto the street is a bounce it never counted. So does what
##   burns or shines: a burning car, a street lamp, a shell's flash light the
##   walls and ground round them in their colour. Last frame's
##   bounce light is added too, so light goes one bounce further each frame.
## - gather: a few rays per pixel leave the surface in cosine-weighted
##   directions and are marched a few metres through the depth buffer. A ray
##   that runs into a surface facing it brings back that surface's light; one
##   that escapes brings back nothing (the sky's share is the engine's).
## - temporal: last frame's answer is found again by putting each pixel back
##   through last frame's camera, so it holds wherever the camera goes. It is
##   kept only where the same surface was there (its depth and facing agree),
##   and it is clipped to what this frame's rays say round the pixel
##   (Salvi's variance clipping, "An Excursion in Temporal Supersampling",
##   GDC 2016), so nothing moving or newly uncovered trails a ghost.
## - denoise: an edge-aware blur that stops at depth and facing changes, so
##   light doesn't bleed from a wall onto the ground in front of it.
## - composite: brought up to full resolution along the same edges (Kopf et
##   al., "Joint Bilateral Upsampling", SIGGRAPH 2007) and laid onto the
##   scene, tinted by each surface's own colour. Forward+ keeps no albedo
##   buffer, so the colour is estimated from the pixel against the sky light
##   it gets (exact in shade, where bounce light shows), or against the sky
##   and the sun together where the sky alone couldn't make it that bright.
##   Further off, where a wall is a few pixels tall, the rays reach further
##   and the light is laid on stronger, so it still shows from the command
##   height. Smoke and dust drawn in front of a hull or a wall hide its
##   bounce light as they hide it (see Snap).
##
## Only Forward+ can run it: the browser build's OpenGL renderer has no
## compositor, so there the setting does nothing. Atmosphere fills `params`
## on the main thread each frame; the render thread only reads them. It is
## looks only: nothing here reaches the simulation.

const CTX := &"frontline_ssgi"
const PARAMS := 40  # floats in the parameter block (ten vec4s, std140)
const CAM_FLOATS := 84  # five matrices and a vec4 (CAM_DECL)
const USAGE := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
const RGBA16F := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const R16F := RenderingDevice.DATA_FORMAT_R16_SFLOAT
## Rays per pixel and steps along each, by quality (Medium, High).
const RAYS := [4, 6]
const STEPS := [6, 8]
## How many frames of history a pixel blends at most: more is smoother, but a
## change in the light (a flare, a burning house) takes longer to show.
const HISTORY := 16.0

# --- set by Atmosphere on the main thread ------------------------------------
var params := PackedFloat32Array()  # ambient (rgb, albedo cap), radius, strength, debug view
var quality := 1  # 1 Medium, 2 High
var reset := false  # forget every view's history (to watch it build up again)
var snap: Snap  # goes into the compositor beside this, and on and off with it

# --- render thread only ---------------------------------------------------------
var rd: RenderingDevice
var _ready_rd := false
var _shaders := {}
var _pipes := {}
var _sampler: RID
var _nearest: RID
var _ubo: RID
var _cam_buf: RID
var _views := {}  # render buffers' instance id -> [last frame's view-projection, world-to-camera, frame]
var _sets := {}
var _set_key := []
var _said := false
var _snapped := false  # whether this frame's opaque picture was taken
## Passes a measuring run leaves out (FL_SSGI_SKIP=gather,composite): the
## picture is wrong, but on a GPU-bound machine with no GPU timer (Metal) the
## frame time it saves is what that pass costs.
static var skip: PackedStringArray = OS.get_environment("FL_SSGI_SKIP").split(",", false)


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	# like the cinematic passes: with MSAA, the resolved image is what the
	# tonemapper reads next
	access_resolved_color = true
	access_resolved_depth = true
	needs_normal_roughness = true
	params.resize(PARAMS)
	snap = Snap.new()
	snap.of = weakref(self)
	_queue_setup(self)


## The world as drawn just before smoke, dust, flames and water are laid over
## it. The bounce light belongs under them: laid on after them (the pass needs
## them drawn, a flame being a light it throws), it showed through a dust
## cloud in front of a sunlit tank. With MSAA, nothing written before they
## are drawn survives (the image is resolved again after them), so the pass
## runs after them, and this picture tells it where they are.
class Snap extends CompositorEffect:
	var of: WeakRef

	func _init() -> void:
		effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT
		access_resolved_color = true

	func _render_callback(callback_type: int, render_data: RenderData) -> void:
		var fx: SsgiFx = of.get_ref() if of != null else null
		if fx != null and callback_type == EFFECT_CALLBACK_TYPE_PRE_TRANSPARENT:
			fx._snap(render_data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		var rids: Array[RID] = []
		for k in _shaders:
			rids.append(_shaders[k] as RID)
		rids.append_array([_sampler, _nearest, _ubo, _cam_buf])
		_free_rids(rd, rids)


func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		return
	for k in PASSES:
		if not _compile(k, String(PASSES[k])):
			return
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = rd.sampler_create(ss)
	var sn := RDSamplerState.new()
	sn.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sn.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_nearest = rd.sampler_create(sn)
	var zero := PackedByteArray()
	zero.resize(PARAMS * 4)
	_ubo = rd.uniform_buffer_create(PARAMS * 4, zero)
	var cb := PackedByteArray()
	cb.resize(CAM_FLOATS * 4)
	_cam_buf = rd.storage_buffer_create(cb.size(), cb)
	_ready_rd = true


func _compile(pass_name: String, body: String) -> bool:
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = HEADER + body
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("Bounce light %s pass: %s" % [pass_name, spirv.compile_error_compute])
		return false
	var sh := rd.shader_create_from_spirv(spirv, "Bounce light " + pass_name)
	if not sh.is_valid():
		push_error("Bounce light %s pass: the driver refused the shader" % pass_name)
		return false
	_shaders[pass_name] = sh
	_pipes[pass_name] = rd.compute_pipeline_create(sh)
	return true


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or not _ready_rd:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size: Vector2i = buffers.get_internal_size()
	if size.x < 16 or size.y < 16:
		return
	var p: PackedFloat32Array = params
	if p.size() != PARAMS:
		return
	var normal: RID = buffers.get_texture(&"forward_clustered", &"normal_roughness") if buffers.has_texture(&"forward_clustered", &"normal_roughness") else RID()
	if not normal.is_valid():
		return
	var hs := Vector2i((size.x + 1) >> 1, (size.y + 1) >> 1)
	var color: RID = buffers.get_color_layer(0)
	var depth: RID = buffers.get_depth_layer(0)
	var tex := _textures(buffers, hs, size)
	# this view's history: which of the two buffers holds last frame's
	var id := buffers.get_instance_id()
	if reset:
		reset = false
		_views.clear()
	if not _views.has(id) and _views.size() >= 8:
		_views.clear()  # (views come and go with resizes: forget the old ones)
	var view: Array = _views.get(id, [])
	var fresh := view.is_empty()
	var frame: int = 0 if fresh else int(view[2]) + 1
	var odd := frame & 1
	var key := [color, depth, normal, size, tex["gbuf_0"]]
	if key != _set_key:
		_build_sets(color, depth, normal, tex)
		_set_key = key
		fresh = true  # (new buffers hold no history)
	_cam_header(render_data, view, fresh, frame)
	_views[id] = view
	var q := clampi(quality, 1, 2) - 1
	p[0] = float(size.x)
	p[1] = float(size.y)
	p[2] = float(hs.x)
	p[3] = float(hs.y)
	p[10] = float(RAYS[q])
	p[11] = float(STEPS[q])
	p[12] = float(frame & 1023)
	p[13] = HISTORY
	p[31] = 1.0 if _snapped else 0.0
	_snapped = false
	rd.buffer_update(_ubo, 0, PARAMS * 4, p.to_byte_array())
	var hg := Vector2i((hs.x + 7) >> 3, (hs.y + 7) >> 3)
	var fg := Vector2i((size.x + 7) >> 3, (size.y + 7) >> 3)
	var cur := str(odd)
	rd.draw_command_begin_label("Bounce light", Color(0.9, 0.6, 0.3))
	_run("prep_" + cur, hg)
	_run("gather_" + cur, hg)
	_run("temporal_" + cur, hg)
	_run("denoise_" + cur, hg)
	_run("composite_" + cur, fg)
	rd.draw_command_end_label()
	if not _said and OS.has_environment("FL_DEBUG_SSGI"):
		_said = true
		print("SSGI passes running at %dx%d (half %dx%d), %d rays x %d steps" % [size.x, size.y, hs.x, hs.y, RAYS[q], STEPS[q]])


## This frame's camera and last frame's, for marching rays and finding each
## pixel again in last frame's history. (The projection comes as the renderer
## uses it: flipped to the image's rows, depth reversed and remapped to 0..1.)
func _cam_header(render_data: RenderData, view: Array, fresh: bool, frame: int) -> void:
	var sd := render_data.get_render_scene_data()
	var pr: Projection = sd.get_cam_projection()
	var xf: Transform3D = sd.get_cam_transform()
	var w2c := Projection(xf.affine_inverse())
	var vp: Projection = pr * w2c
	var h := PackedFloat32Array()
	h.resize(CAM_FLOATS)
	_put(h, 0, pr.inverse())
	_put(h, 16, pr)
	_put(h, 32, Projection(xf))
	_put(h, 48, vp if fresh else view[0] as Projection)
	_put(h, 64, w2c if fresh else view[1] as Projection)
	h[80] = 0.0 if fresh else 1.0
	rd.buffer_update(_cam_buf, 0, CAM_FLOATS * 4, h.to_byte_array())
	view.resize(3)
	view[0] = vp
	view[1] = w2c
	view[2] = frame


func _run(pass_name: String, groups: Vector2i) -> void:
	if not skip.is_empty() and skip.has(pass_name.get_slice("_", 0)):
		return
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipes[pass_name.get_slice("_", 0)])
	rd.compute_list_bind_uniform_set(cl, _sets[pass_name], 0)
	rd.compute_list_dispatch(cl, groups.x, groups.y, 1)
	rd.compute_list_end()


## The half-resolution images, kept with the view's render buffers (they go
## when the view is resized and come back at the new size). Two of the
## surface and history images, so last frame's can be read while this
## frame's is written. "dist" is this frame's surface distances alone, for the
## gather's rays to march through.
const IMAGES := ["gbuf_0", "gbuf_1", "rad", "raw", "hist_0", "hist_1", "filt"]


func _textures(buffers: RenderSceneBuffersRD, hs: Vector2i, size: Vector2i) -> Dictionary:
	if buffers.has_texture(CTX, "opaque"):
		var f: RDTextureFormat = buffers.get_texture_format(CTX, "opaque")
		if int(f.width) != size.x or int(f.height) != size.y:
			buffers.clear_context(CTX)
	var out := {}
	for n: String in IMAGES:
		if not buffers.has_texture(CTX, n):
			buffers.create_texture(CTX, n, RGBA16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, hs, 1, 1, true, false)
		out[n] = buffers.get_texture(CTX, n)
	if not buffers.has_texture(CTX, "dist"):
		buffers.create_texture(CTX, "dist", R16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, hs, 1, 1, true, false)
	out["dist"] = buffers.get_texture(CTX, "dist")
	if not buffers.has_texture(CTX, "opaque"):
		buffers.create_texture(CTX, "opaque", RGBA16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
	out["opaque"] = buffers.get_texture(CTX, "opaque")
	return out


## (render thread, before the transparent things are drawn: see Snap)
func _snap(render_data: RenderData) -> void:
	if not _ready_rd or not enabled or (not skip.is_empty() and skip.has("snap")):
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size: Vector2i = buffers.get_internal_size()
	if size.x < 16 or size.y < 16:
		return
	var tex := _textures(buffers, Vector2i((size.x + 1) >> 1, (size.y + 1) >> 1), size)
	var us := _uniforms("snap", [_smp(1, buffers.get_color_layer(0), true), _img(2, tex["opaque"])])
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipes["snap"])
	rd.compute_list_bind_uniform_set(cl, us, 0)
	rd.compute_list_dispatch(cl, (size.x + 7) >> 3, (size.y + 7) >> 3, 1)
	rd.compute_list_end()
	_snapped = true


func _build_sets(color: RID, depth: RID, normal: RID, t: Dictionary) -> void:
	_sets.clear()
	for odd in 2:
		var cur := str(odd)
		var prev := str(1 - odd)
		var gb: RID = t["gbuf_" + cur]
		var gb_prev: RID = t["gbuf_" + prev]
		var hist: RID = t["hist_" + cur]
		var hist_prev: RID = t["hist_" + prev]
		_sets["prep_" + cur] = _uniforms("prep", [_smp(1, color, true), _smp(2, depth, true), _smp(3, normal, true),
			_img(4, gb), _img(5, t["rad"]), _smp(6, t["filt"], false), _smp(7, t["opaque"], true), _smp(8, gb_prev, true), _img(9, t["dist"])])
		_sets["gather_" + cur] = _uniforms("gather", [_smp(1, gb, true), _smp(2, t["rad"], true), _img(3, t["raw"]),
			_smp(4, t["dist"], true)])
		_sets["temporal_" + cur] = _uniforms("temporal", [_smp(1, gb, true), _smp(2, t["raw"], true), _smp(3, gb_prev, true),
			_smp(4, hist_prev, false), _img(5, hist)])
		_sets["denoise_" + cur] = _uniforms("denoise", [_smp(1, gb, true), _smp(2, hist, true), _img(3, t["filt"])])
		_sets["composite_" + cur] = _uniforms("composite", [_img(1, color), _smp(2, depth, true), _smp(3, normal, true),
			_smp(4, gb, true), _smp(5, t["filt"], true), _smp(6, t["rad"], true), _smp(7, t["raw"], true), _smp(8, hist, true),
			_smp(9, t["opaque"], true)])


func _uniforms(shader: String, uniforms: Array[RDUniform]) -> RID:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = 0
	u.add_id(_ubo)
	var c := RDUniform.new()
	c.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	c.binding = 10
	c.add_id(_cam_buf)
	var all: Array[RDUniform] = [u, c]
	all.append_array(uniforms)
	return UniformSetCacheRD.get_cache(_shaders[shader], 0, all)


func _smp(binding: int, tex: RID, nearest: bool) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_nearest if nearest else _sampler)
	u.add_id(tex)
	return u


# --- the passes ---------------------------------------------------------------

static var HEADER: String = preload("res://scripts/shaders/ssgi/header.gdshaderinc").code

static var PASSES: Dictionary = {
	# the world before the transparent things are drawn over it
	"snap": preload("res://scripts/shaders/ssgi/snap.gdshaderinc").code,
	# each half-resolution pixel's surface (world facing, distance) and the
	# light it sends out
	"prep": preload("res://scripts/shaders/ssgi/prep.gdshaderinc").code,
	# a few rays from each pixel through the depth buffer
	"gather": preload("res://scripts/shaders/ssgi/gather.gdshaderinc").code,
	# last frame's answer, found again through last frame's camera
	"temporal": preload("res://scripts/shaders/ssgi/temporal.gdshaderinc").code,
	# an edge-aware blur: it stops where the surface changes
	"denoise": preload("res://scripts/shaders/ssgi/denoise.gdshaderinc").code,
	# up to full resolution along the edges, and onto the scene
	"composite": preload("res://scripts/shaders/ssgi/composite.gdshaderinc").code,
}
