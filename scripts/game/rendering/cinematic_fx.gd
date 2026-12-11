class_name CinematicFx
extends ComputeFx
## The camera's optics and the eye's adaptation, laid over the rendered scene
## while it is still HDR, just before it is tonemapped (Settings > Lighting &
## Look > Camera and lens). Each is a compute pass in the renderer, so only
## Forward+ runs them: the browser build's OpenGL renderer has no compositor.
##
## - Sun shafts: light scattered by the air streams past what stands against
##   the sun (Mitchell, "Volumetric Light Scattering as a Post-Process", GPU
##   Gems 3, 2007), masked by the sky in the depth buffer.
## - Lens: ghosts and a halo mirrored through the lens centre by reflections
##   between its elements (Hullin et al., "Physically-Based Real-Time Lens
##   Flare Rendering", SIGGRAPH 2011, as approximated in screen space by
##   Chapman 2013), anamorphic streaks (Kawase's streak filter, GDC 2003), and
##   dust and grease on the front glass lit by the glare round bright lights.
##   The bright pass uses Jimenez's Karis-weighted downsample (SIGGRAPH 2014,
##   "Next Generation Post Processing in Call of Duty: Advanced Warfare") so a
##   lone hot pixel can't flare the whole lens.
## - Local exposure: the scene's large-scale brightness ("base") is pulled
##   towards its average while the detail on top of it is kept, so a soldier
##   in a building's shadow and the fire beside him both read (Durand and
##   Dorsey, "Fast Bilateral Filtering for the Display of High-Dynamic-Range
##   Images", SIGGRAPH 2002). The base is blurred at a quarter of the
##   resolution and brought back up edge-aware (Kopf et al., "Joint Bilateral
##   Upsampling", SIGGRAPH 2007), so it doesn't halo round the edges.
## - Eye adaptation: the frame is metered (centre-weighted) every frame, and
##   exposure follows brightness the way an eye does: quickly towards a flash,
##   slowly back into the dark (Pattanaik et al., "Time-Dependent Visual
##   Adaptation for Fast Realistic Image Display", SIGGRAPH 2000). It works
##   against the scene's own long-term level, not an absolute one, so a night
##   battle stays night and midday stays bright: a flash dims the frame, then
##   it recovers. In the dark the eye's rods take over from its cones, and
##   colours drain towards blue (the Purkinje shift, after Thompson, Shirley
##   and Ferwerda, "A Spatial Post-Processing Algorithm for Images of Night
##   Scenes", 2002).
## - Film: halation (bright light scattering back from the film base into
##   the red layer) and contrast-adaptive sharpening (Lottes, AMD FidelityFX
##   CAS, 2019), run in a compressed space so highlights don't ring.
## - Heat haze: hot air is thinner than the air round it and bends light, and
##   it rises in turbulent cells, so what is seen through it swims. Each
##   source (HeatHaze gathers them) is a blob of hot air stretched along its
##   axis, a Gaussian whose line integral along each view ray has a closed
##   form, cut off where the ray meets the scene: so whatever stands in front
##   of a fire is never bent by it. The rising turbulence is noise carried
##   along the source's axis in the world, and the scene behind is pulled
##   sideways by it, more the nearer the hot air (in the spirit of the
##   screen-space refraction of Sousa, "Generic Refraction Simulation", GPU
##   Gems 2, 2005, with the distortion worked out per source, not drawn).
## - Rain on the lens (with the lens on, in the rain): drops gather on the
##   front glass while the camera faces into the rain, sit a few seconds and
##   dry, and now and then one runs down it. Each is a small lens of its own,
##   showing the scene behind it upside down, shrunk and out of focus.
##
## - Motion blur: what moves while the shutter is open smears along its path
##   (McGuire, Hennessy, Bukowski and Osman, "A Reconstruction Filter for
##   Plausible Motion Blur", I3D 2012, with Jimenez's refinements from
##   SIGGRAPH 2014). Each pixel's movement comes from the engine's velocity
##   buffer; the share of it that is only the camera moving is worked out by
##   reprojecting the pixel's depth with last frame's camera, so a commander
##   panning across the map can keep the camera's blur low or off while a
##   rotor, a flung body or a passing jet still blurs. The longest movement in
##   each 32-pixel tile and its neighbours tells each pixel how far to look,
##   and the samples are weighed by depth and speed, so a blurred foreground
##   smears over the background and not the other way round.
##
## Atmosphere fills `params`, `heat` and the switches on the main thread every
## frame; the render thread only reads them. Everything here is looks: none of
## it reaches the simulation.

const CTX := &"frontline_cinematic"
const PARAMS := 36  # floats in the parameter block (nine vec4s, std140)
const USAGE := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
const RGBA16F := RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
## The heat haze's sources: at most this many, each this many floats (three
## vec4s: centre and width; axis and stretch; strength, rise, cell, churn),
## after a header of the camera's two matrices and a vec4 (see HEAT_DECL).
const HEAT_MAX := 48
const HEAT_STRIDE := 12
const HEAT_HEAD := 36

# --- set by Atmosphere on the main thread ------------------------------------
var params := PackedFloat32Array()
var shafts := false
var lens := false
var local_exposure := false
var eye := false
var film := false
var reset_adaptation := true
var heat_haze := false
var heat := PackedFloat32Array()  # this frame's sources, HEAT_STRIDE floats each (HeatHaze.gather)
var heat_time := 0.0  # seconds the hot air has been rising (held still with Reduce motion)
var heat_bend := 0.22  # how far the hottest air bends what's behind it (m, at the hot air)
var motion_blur := false
var blur_shutter := 0.5  # the share of a frame the shutter is open (1/60 s at 30 fps: a 180 degree shutter)
var blur_camera := 0.0  # how much of the camera's own movement blurs (0 for none)

# --- render thread only ---------------------------------------------------------
var rd: RenderingDevice
var _ready_rd := false
var _shaders := {}  # pass name -> shader RID
var _pipes := {}  # pass name -> compute pipeline RID
var _sampler: RID
var _ubo: RID
var _adapt: RID  # adapted log2 luminance [quick, long-term], seconds since primed, this frame's
var _heat_buf: RID  # the camera and the heat sources (HEAT_DECL)
var _motion_buf: RID  # this frame's and last frame's camera, for the motion blur (MOTION_DECL)
var _prev_vp := Projection.IDENTITY  # last frame's projection x world-to-camera
var _prev_ok := false
var _motion_on := false  # what the motion buffer last told the composite
var _sets := {}  # pass name -> uniform set RID, for the textures below
var _set_key := []  # what those sets were built for
var _push_h := PackedByteArray()
var _push_v := PackedByteArray()
var _push_streak: Array[PackedByteArray] = []
var _push_gh := PackedByteArray()
var _push_gv := PackedByteArray()
var _said := false  # FL_DEBUG_CINE: said once that the passes run


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	# with MSAA the passes read and write the resolved image, which is what
	# the tonemapper reads next
	access_resolved_color = true
	access_resolved_depth = true
	params.resize(PARAMS)
	_queue_setup(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		var rids: Array[RID] = []
		for k: Variant in _shaders:
			rids.append(_shaders[k] as RID)  # (its pipeline and uniform sets go with it)
		rids.append_array([_sampler, _ubo, _adapt, _heat_buf, _motion_buf])
		_free_rids(rd, rids)


func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		return
	for k: Variant in PASSES:
		if not _compile(k, String(PASSES[k])):
			return
	var ss := RDSamplerState.new()
	ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	ss.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	ss.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_sampler = rd.sampler_create(ss)
	var zero := PackedByteArray()
	zero.resize(PARAMS * 4)
	_ubo = rd.uniform_buffer_create(PARAMS * 4, zero)
	var a := PackedByteArray()
	a.resize(16)
	_adapt = rd.storage_buffer_create(16, a)
	var hb := PackedByteArray()
	hb.resize((HEAT_HEAD + HEAT_MAX * HEAT_STRIDE) * 4)
	_heat_buf = rd.storage_buffer_create(hb.size(), hb)
	var mb := PackedByteArray()
	mb.resize(MOTION_FLOATS * 4)
	_motion_buf = rd.storage_buffer_create(mb.size(), mb)
	_push_h = PackedFloat32Array([1.0, 0.0, 1.0, 0.0]).to_byte_array()
	_push_v = PackedFloat32Array([0.0, 1.0, 0.0, 0.0]).to_byte_array()
	# the first streak pass takes only the hottest cores, so streaks stay lines
	for stride: float in [1.0, 4.0, 16.0]:
		_push_streak.append(PackedFloat32Array([stride, 1.0 if stride == 1.0 else 0.0, 0.0, 0.0]).to_byte_array())
	_push_gh = PackedFloat32Array([1.0, 0.0, 1.5, 0.0]).to_byte_array()
	_push_gv = PackedFloat32Array([0.0, 1.0, 1.5, 0.0]).to_byte_array()
	_ready_rd = true


func _compile(pass_name: String, body: String) -> bool:
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = HEADER + (HEAT_DECL if pass_name in ["heat", "composite"] else "") \
		+ (MOTION_DECL if pass_name in ["mvel", "composite"] else "") + body
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("Cinematic %s pass: %s" % [pass_name, spirv.compile_error_compute])
		return false
	var sh := rd.shader_create_from_spirv(spirv, "Cinematic " + pass_name)
	if not sh.is_valid():
		push_error("Cinematic %s pass: the driver refused the shader" % pass_name)
		return false
	_shaders[pass_name] = sh
	_pipes[pass_name] = rd.compute_pipeline_create(sh)
	return true


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT or not _ready_rd:
		return
	var use_shafts := shafts
	var use_lens := lens
	var use_local := local_exposure
	var use_eye := eye
	var use_film := film
	var hs: PackedFloat32Array = heat
	# (no whole-number division on the render thread: see AGENTS.md, worker threads)
	var n_heat := mini(floori(hs.size() / float(HEAT_STRIDE)), HEAT_MAX) if heat_haze else 0
	var use_haze := n_heat > 0
	var use_blur := motion_blur
	if not (use_shafts or use_lens or use_local or use_eye or use_film or heat_haze or use_blur):
		_prev_ok = false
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
	var qs := Vector2i((size.x + 3) >> 2, (size.y + 3) >> 2)
	var sharpen: bool = use_film and p[22] > 0.0
	var color: RID = buffers.get_color_layer(0)
	var depth: RID = buffers.get_depth_layer(0)
	var velocity: RID = buffers.get_velocity_layer(0) if use_blur else RID()
	use_blur = use_blur and velocity.is_valid()
	# the sharpening and the haze read the scene's neighbours: from a copy of it
	# (or from the blurred scene, which the motion blur writes there instead)
	var drops := use_lens and p[32] > 0.0
	var need_src := sharpen or use_haze or use_blur or drops
	var tex := _textures(buffers, size, qs, need_src, use_blur)
	var key := [color, depth, velocity, size, need_src, use_blur, tex["bright"]]
	if key != _set_key:
		_build_sets(color, depth, velocity, tex, need_src, use_blur)
		_set_key = key
	_motion_header(render_data, use_blur)
	if use_haze:
		_heat_header(render_data, size, hs, n_heat)
	p[0] = float(size.x)
	p[1] = float(size.y)
	p[2] = float(qs.x)
	p[3] = float(qs.y)
	p[28] = 1.0 if use_shafts else 0.0
	p[29] = 1.0 if use_lens else 0.0
	p[30] = 1.0 if use_local else 0.0
	p[31] = 1.0 if use_eye else 0.0
	if not use_film:
		p[20] = 0.0
		p[22] = 0.0
	if not use_eye:
		p[21] = 0.0
	p[27] = 1.0 if use_haze else 0.0
	if not drops:
		p[32] = 0.0
	rd.buffer_update(_ubo, 0, PARAMS * 4, p.to_byte_array())
	if reset_adaptation:
		reset_adaptation = false
		rd.buffer_clear(_adapt, 0, 16)
	var qg := Vector2i((qs.x + 7) >> 3, (qs.y + 7) >> 3)
	var fg := Vector2i((size.x + 7) >> 3, (size.y + 7) >> 3)
	rd.draw_command_begin_label("Cinematic lighting", Color(1.0, 0.8, 0.4))
	# (the haze and the sharpening alone need no bright pass)
	if use_shafts or use_lens or use_local or use_eye or use_film:
		_run("prep", qg)
	if use_local:
		_run("blur_h", qg, _push_h)
		_run("blur_v", qg, _push_v)
	if use_local or use_eye:
		_run("reduce", Vector2i.ONE)
	if use_shafts:
		_run("shafts", qg)
	if use_lens:
		_run("streak_0", qg, _push_streak[0])
		_run("streak_1", qg, _push_streak[1])
		_run("streak_2", qg, _push_streak[2])
		_run("gauss_h", qg, _push_gh)
		_run("gauss_v", qg, _push_gv)
		_run("flare", qg)
	if use_haze:
		_run("heat", qg)
	if use_blur:
		var tg := Vector2i((size.x + TILE - 1) >> 5, (size.y + TILE - 1) >> 5)  # (TILE is 32: shifts, not division, on the render thread)
		_run("mvel", fg)
		_run("mtile", Vector2i((tg.x + 7) >> 3, (tg.y + 7) >> 3))
		_run("mneigh", Vector2i((tg.x + 7) >> 3, (tg.y + 7) >> 3))
		_run("mblur", fg)
	elif need_src:
		_run("copy", fg)
	_run("composite", fg)
	rd.draw_command_end_label()
	if not _said and OS.has_environment("FL_DEBUG_CINE") and (use_haze or not heat_haze):
		_said = true
		print("CINEMATIC passes running at %dx%d: shafts %s, lens %s, local %s, eye %s, film %s, heat haze %s (%d sources), motion blur %s" % [size.x, size.y,
			use_shafts, use_lens, use_local, use_eye, use_film, use_haze, n_heat, use_blur])


## The camera as this frame draws it, and the heat sources, for the heat pass.
## (The projection comes as the renderer uses it: flipped to the image's rows,
## its depth reversed and remapped to 0..1, so a pixel's depth goes straight in.)
func _heat_header(render_data: RenderData, size: Vector2i, hs: PackedFloat32Array, n: int) -> void:
	var sd := render_data.get_render_scene_data()
	var pr: Projection = sd.get_cam_projection()
	var xf: Transform3D = sd.get_cam_transform()
	var inv := pr.inverse()
	var h := PackedFloat32Array()
	h.resize(HEAT_HEAD)
	for c in 4:
		var col: Vector4 = inv[c]
		h[c * 4] = col.x
		h[c * 4 + 1] = col.y
		h[c * 4 + 2] = col.z
		h[c * 4 + 3] = col.w
	for c in 3:
		var bc: Vector3 = xf.basis[c]
		h[16 + c * 4] = bc.x
		h[17 + c * 4] = bc.y
		h[18 + c * 4] = bc.z
	h[28] = xf.origin.x
	h[29] = xf.origin.y
	h[30] = xf.origin.z
	h[31] = 1.0
	h[32] = heat_time
	h[33] = float(n)
	h[34] = heat_bend
	# pixels per metre at a metre's distance: half the image's height times the focal length
	h[35] = 0.5 * float(size.y) * absf(pr.y.y)
	h.append_array(hs.slice(0, n * HEAT_STRIDE))
	rd.buffer_update(_heat_buf, 0, h.size() * 4, h.to_byte_array())


## The motion blur's camera: this frame's (to find each pixel's point in the
## world) and last frame's (to find where that point was on screen then).
const TILE := 32  # pixels to a side of a motion tile: also the longest blur, as the filter needs
const MOTION_FLOATS := 52


func _motion_header(render_data: RenderData, on: bool) -> void:
	var sd := render_data.get_render_scene_data()
	var pr: Projection = sd.get_cam_projection()
	var xf: Transform3D = sd.get_cam_transform()
	var vp: Projection = pr * Projection(xf.affine_inverse())
	if not on:
		_prev_vp = vp
		_prev_ok = true
		if _motion_on:
			# tell the composite the blurred scene is no longer there to start from
			_motion_on = false
			rd.buffer_update(_motion_buf, 48 * 4, 16, PackedFloat32Array([0.0, 0.0, 0.0, 0.0]).to_byte_array())
		return
	_motion_on = true
	var h := PackedFloat32Array()
	h.resize(MOTION_FLOATS)
	_put(h, 0, pr.inverse())
	_put(h, 16, Projection(xf))
	# the first frame (or the first after the blur was off) has no last frame: no camera movement
	_put(h, 32, _prev_vp if _prev_ok else vp)
	h[48] = blur_shutter
	h[49] = blur_camera
	h[50] = float(TILE)
	h[51] = 1.0
	rd.buffer_update(_motion_buf, 0, MOTION_FLOATS * 4, h.to_byte_array())
	_prev_vp = vp
	_prev_ok = true


## The pass's own pipeline (the blur and streak passes share one each).
const PIPE_OF := {"blur_h": "blur", "blur_v": "blur", "streak_0": "streak", "streak_1": "streak", "streak_2": "streak",
	"gauss_h": "gauss", "gauss_v": "gauss"}


func _run(pass_name: String, groups: Vector2i, push := PackedByteArray()) -> void:
	var pipe: RID = _pipes[PIPE_OF.get(pass_name, pass_name)]
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, pipe)
	rd.compute_list_bind_uniform_set(cl, _sets[pass_name], 0)
	if not push.is_empty():
		rd.compute_list_set_push_constant(cl, push, push.size())
	rd.compute_list_dispatch(cl, groups.x, groups.y, 1)
	rd.compute_list_end()


## The intermediate images, kept with the view's render buffers (they go when
## the view is resized and come back at the new size).
func _textures(buffers: RenderSceneBuffersRD, size: Vector2i, qs: Vector2i, need_src: bool, blur: bool) -> Dictionary:
	if buffers.has_texture(CTX, "bright"):
		var f: RDTextureFormat = buffers.get_texture_format(CTX, "bright")
		if int(f.width) != qs.x or int(f.height) != qs.y:
			buffers.clear_context(CTX)
	var out := {}
	for n: String in ["bright", "mask", "shaft", "base_a", "base_b", "streak_a", "streak_b", "glow_a", "glow_b", "flare", "heat"]:
		if not buffers.has_texture(CTX, n):
			buffers.create_texture(CTX, n, RGBA16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, qs, 1, 1, true, false)
		out[n] = buffers.get_texture(CTX, n)
	if need_src:
		if buffers.has_texture(CTX, "src"):
			var f: RDTextureFormat = buffers.get_texture_format(CTX, "src")
			if int(f.width) != size.x or int(f.height) != size.y:
				buffers.clear_context(CTX)
				return _textures(buffers, size, qs, need_src, blur)
		else:
			buffers.create_texture(CTX, "src", RGBA16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, size, 1, 1, true, false)
		out["src"] = buffers.get_texture(CTX, "src")
	if blur:
		var tg := Vector2i((size.x + TILE - 1) >> 5, (size.y + TILE - 1) >> 5)
		for n: String in ["mvel", "mtile", "mneigh"]:
			var want := size if n == "mvel" else tg
			if buffers.has_texture(CTX, n):
				var f: RDTextureFormat = buffers.get_texture_format(CTX, n)
				if int(f.width) != want.x or int(f.height) != want.y:
					buffers.clear_context(CTX)
					return _textures(buffers, size, qs, need_src, blur)
			else:
				buffers.create_texture(CTX, n, RGBA16F, USAGE, RenderingDevice.TEXTURE_SAMPLES_1, want, 1, 1, true, false)
			out[n] = buffers.get_texture(CTX, n)
	return out


func _build_sets(color: RID, depth: RID, velocity: RID, t: Dictionary, need_src: bool, blur: bool) -> void:
	var bright: RID = t["bright"]
	var src: RID = t["src"] if need_src else bright
	var base_a: RID = t["base_a"]
	var streak_a: RID = t["streak_a"]
	var streak_b: RID = t["streak_b"]
	_sets.clear()
	_sets["prep"] = _uniforms("prep", [_smp(1, color), _smp(2, depth), _img(3, bright), _img(4, t["mask"])])
	_sets["blur_h"] = _uniforms("blur", [_smp(1, bright), _img(2, base_a)])
	_sets["blur_v"] = _uniforms("blur", [_smp(1, base_a), _img(2, t["base_b"])])
	_sets["reduce"] = _uniforms("reduce", [_smp(1, bright), _buf(2, _adapt)])
	_sets["shafts"] = _uniforms("shafts", [_smp(1, t["mask"]), _img(2, t["shaft"])])
	_sets["streak_0"] = _uniforms("streak", [_smp(1, bright), _img(2, streak_a)])
	_sets["streak_1"] = _uniforms("streak", [_smp(1, streak_a), _img(2, streak_b)])
	_sets["streak_2"] = _uniforms("streak", [_smp(1, streak_b), _img(2, streak_a)])
	_sets["gauss_h"] = _uniforms("gauss", [_smp(1, bright), _img(2, t["glow_a"])])
	_sets["gauss_v"] = _uniforms("gauss", [_smp(1, t["glow_a"]), _img(2, t["glow_b"])])
	_sets["flare"] = _uniforms("flare", [_smp(1, t["glow_b"]), _smp(2, streak_a), _img(3, t["flare"])])
	_sets["heat"] = _uniforms("heat", [_smp(1, depth), _img(2, t["heat"]), _buf(10, _heat_buf)])
	if need_src:
		_sets["copy"] = _uniforms("copy", [_img(1, color), _img(2, src)])
	if blur:
		_sets["mvel"] = _uniforms("mvel", [_smp(1, velocity), _smp(2, depth), _img(3, t["mvel"]), _buf(11, _motion_buf)])
		_sets["mtile"] = _uniforms("mtile", [_smp(1, t["mvel"]), _img(2, t["mtile"])])
		_sets["mneigh"] = _uniforms("mneigh", [_smp(1, t["mtile"]), _img(2, t["mneigh"])])
		_sets["mblur"] = _uniforms("mblur", [_smp(1, color), _smp(2, t["mvel"]), _smp(3, t["mneigh"]), _img(4, src)])
	_sets["composite"] = _uniforms("composite", [_img(1, color), _smp(2, src), _smp(3, t["shaft"]), _smp(4, t["flare"]),
		_smp(5, t["base_b"]), _smp(6, bright), _buf(7, _adapt), _smp(8, depth), _smp(9, t["heat"]), _buf(10, _heat_buf),
		_buf(11, _motion_buf)])


func _uniforms(shader: String, uniforms: Array[RDUniform]) -> RID:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = 0
	u.add_id(_ubo)
	var all: Array[RDUniform] = [u]
	all.append_array(uniforms)
	return UniformSetCacheRD.get_cache(_shaders[shader], 0, all)


func _smp(binding: int, tex: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	u.binding = binding
	u.add_id(_sampler)
	u.add_id(tex)
	return u


func _buf(binding: int, buf: RID) -> RDUniform:
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_STORAGE_BUFFER
	u.binding = binding
	u.add_id(buf)
	return u


# --- the passes ---------------------------------------------------------------

const HEADER := """#version 450
layout(set = 0, binding = 0, std140) uniform Params {
	vec4 size;     // full width, height; quarter width, height
	vec4 sun;      // the sun on screen (uv), how much of it is in view, aspect (w / h)
	vec4 sun_col;  // shaft colour in scene units; strength
	vec4 lens;     // ghosts and halo, streaks, dirt, bright threshold (display units)
	vec4 tone;     // local exposure, eye adaptation, scene exposure, frame time (s)
	vec4 film;     // halation, night vision, sharpening, debug view (FL_DEBUG_CINE_VIEW)
	vec4 adapt;    // rate towards brighter, towards darker, long-term (1 / s); heat haze (0 or 1)
	vec4 flags;    // shafts, lens, local exposure, eye adaptation (0 or 1)
	vec4 rain;     // drops on the lens: how many (0..1), the rain's clock (s)
} P;

float luma(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// a NaN or infinity anywhere in the scene would be smeared across the
// screen by the blurs: such pixels count as black
vec3 clean(vec3 c) {
	return (any(isnan(c)) || any(isinf(c))) ? vec3(0.0) : max(c, vec3(0.0));
}

// interleaved gradient noise (Jimenez 2014): dithers ray starts without patterns
float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
"""

## The camera and the heat sources (the heat pass and the composite).
const HEAT_DECL := """
layout(set = 0, binding = 10, std430) restrict readonly buffer Heat {
	mat4 inv_proj;  // the camera's projection as drawn (flipped to the image's rows, depth reversed 0..1), inverted
	mat4 cam;       // camera to world
	vec4 info;      // seconds rising, sources, bend (m), pixels per metre a metre away
	vec4 src[];     // per source: centre, width (m); axis, stretch along it; strength, rise (m/s), cell (m), churn
} H;

// a pixel's point in view space, from its depth (reversed: 1 near, 0 far)
vec3 view_at(vec2 uv, float d) {
	vec4 v = H.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}
"""

const MOTION_DECL := """
layout(set = 0, binding = 11, std430) restrict readonly buffer Motion {
	mat4 inv_proj;  // this frame's projection as drawn, inverted
	mat4 cam;       // camera to world
	mat4 prev_vp;   // last frame's projection x world to camera
	vec4 info;      // shutter (share of a frame), camera's share, longest blur (px), on
} M;
"""

static var PASSES: Dictionary = {
	# the quarter-resolution bright pass, metering and the sky mask for the shafts
	"prep": preload("res://scripts/shaders/cinematic/prep.gdshaderinc").code,
	# separable cross-bilateral blur of log luminance: the base layer for local exposure
	"blur": preload("res://scripts/shaders/cinematic/blur.gdshaderinc").code,
	# meters the frame (centre-weighted) and lets the eye adapt to it
	"reduce": preload("res://scripts/shaders/cinematic/reduce.gdshaderinc").code,
	# radial blur of the sky mask towards the sun
	"shafts": preload("res://scripts/shaders/cinematic/shafts.gdshaderinc").code,
	# one pass of Kawase's streak filter: three of them stretch each light sideways
	"streak": preload("res://scripts/shaders/cinematic/streak.gdshaderinc").code,
	# a separable Gaussian of the bright pass: the soft light the ghosts and the dirt are made of
	"gauss": preload("res://scripts/shaders/cinematic/gauss.gdshaderinc").code,
	# ghosts, halo, streaks and the glare on the dirty glass
	"flare": preload("res://scripts/shaders/cinematic/flare.gdshaderinc").code,
	# the hot air over each heat source, integrated along the view rays, and the shimmer it throws
	"heat": preload("res://scripts/shaders/cinematic/heat.gdshaderinc").code,
	# each pixel's blur: half its streak in pixels, and how far away it is
	"mvel": preload("res://scripts/shaders/cinematic/mvel.gdshaderinc").code,
	# the longest blur in each tile
	"mtile": preload("res://scripts/shaders/cinematic/mtile.gdshaderinc").code,
	# and the longest among each tile's neighbours, which can reach into it
	"mneigh": preload("res://scripts/shaders/cinematic/mneigh.gdshaderinc").code,
	# the gather: samples along the neighbourhood's blur, weighed by depth and speed
	"mblur": preload("res://scripts/shaders/cinematic/mblur.gdshaderinc").code,
	# a copy of the scene for the sharpening and the haze to read its neighbours from
	"copy": preload("res://scripts/shaders/cinematic/copy.gdshaderinc").code,
	# everything back into the full-resolution scene
	"composite": preload("res://scripts/shaders/cinematic/composite.gdshaderinc").code,
}
