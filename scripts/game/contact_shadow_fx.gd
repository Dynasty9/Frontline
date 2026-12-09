class_name ContactShadowFx
extends CompositorEffect
## Contact shadows (Settings > Graphics > Contact shadows): the thin, sharp
## shadow where a thing meets the ground. The sun's shadow map covers the
## whole battlefield, so a texel of it is a hand's width at best and more like
## half a metre further off; and it is pushed off the surfaces it falls on so
## they don't shadow themselves. Between the two, the shadow under a man's
## boots, a bollard's foot, a kerb's edge, a sandbag's seam or a tuft of grass
## comes loose from what throws it, and small things look pasted on the
## ground rather than standing on it.
##
## So, after the depth pre-pass and before anything is lit, every pixel sends
## a short ray towards the sun through the depth buffer, a metre or two long
## (longer the further off the pixel, so it stays a fixed share of the
## screen), and asks whether anything drawn stands in its way within a thin
## shell behind it (Sousa, Kasyan and Schulz, "Secrets of CryENGINE 3
## Graphics Technology", SIGGRAPH 2011; Aldridge, "Bend Studio's Screen Space
## Shadows", SIGGRAPH 2023). The answer goes into a screen-sized image every
## lit surface reads (`contact_shadow`): CloudShadow's light model takes it off
## the sun's light only, so the sky's light stays in the shade, as it does in
## the shadow map's. Alongside it the image keeps the depth it was worked out
## at, so a surface drawn over another (a pane of glass, smoke, water) never
## takes the shadow meant for what is behind it.
##
## Forward+ only (the browser build's OpenGL renderer has no compositor), and
## only with Cloud shadows on everything on, whose light model applies it.
## Looks only: nothing here reaches the simulation.

const CTX := &"frontline_contact"
const PARAMS := 44  # floats in the parameter block (eleven vec4s, std140)
const USAGE := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
	| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
## Steps along each ray.
const STEPS := 16
## The ray's length (m) is this share of the distance to the camera, kept
## within REACH: at the command camera's usual 40-80 m a metre or two.
const REACH_K := 0.03
const REACH := Vector2(0.35, 4.0)
## Out beyond these distances (m) it fades away: the shadow map's own detail
## is enough there for what a pixel can show.
const FADE := Vector2(160.0, 260.0)

# --- set on the main thread ------------------------------------------------------
var to_sun := Vector3.UP  # towards the sun, in the world
var strength := 0.0  # how much of the sun an occluder takes (0..1)
## The image every surface reads, as a texture the shaders can take as a
## global (its render-device texture is swapped in when the view's size changes).
var tex := Texture2DRD.new()
var live := false  # whether tex holds a worked-out image yet

# --- render thread only -------------------------------------------------------------
var rd: RenderingDevice
var _ready_rd := false
var _shader: RID
var _pipe: RID
var _ubo: RID
var _nearest: RID
var _mask: RID  # the image (R: the share of the sun that gets through, G: the depth it was worked out at)
var _mask_size := Vector2i.ZERO
var _old: Array = []  # [rid, frames left] of images given up, freed once no frame can still read them


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_PRE_OPAQUE
	access_resolved_depth = true
	_queue_setup(self)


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


static func supported() -> bool:
	return RenderingServer.get_rendering_device() != null and RenderingServer.get_current_rendering_method() == "forward_plus"


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd != null:
		# every lit surface reads the image through `tex`: point it at nothing
		# before the image goes, or the next frame binds a freed texture
		if live:
			RenderingServer.global_shader_parameter_set(&"contact_shadow_on", Vector4.ZERO)
			tex.texture_rd_rid = RID()
		var rids: Array[RID] = [_mask, _ubo, _nearest, _shader]
		for o: Array in _old:
			rids.append(o[0] as RID)
		_free_rids(rd, rids)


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


func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null:
		return
	var src := RDShaderSource.new()
	src.language = RenderingDevice.SHADER_LANGUAGE_GLSL
	src.source_compute = MARCH
	var spirv := rd.shader_compile_spirv_from_source(src)
	if spirv.compile_error_compute != "":
		push_error("Contact shadows: " + spirv.compile_error_compute)
		return
	_shader = rd.shader_create_from_spirv(spirv, "Contact shadows")
	if not _shader.is_valid():
		push_error("Contact shadows: the driver refused the shader")
		return
	_pipe = rd.compute_pipeline_create(_shader)
	var sn := RDSamplerState.new()
	sn.repeat_u = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	sn.repeat_v = RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	_nearest = rd.sampler_create(sn)
	var zero := PackedByteArray()
	zero.resize(PARAMS * 4)
	_ubo = rd.uniform_buffer_create(PARAMS * 4, zero)
	_ready_rd = true


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if callback_type != EFFECT_CALLBACK_TYPE_PRE_OPAQUE or not _ready_rd:
		return
	for i in range(_old.size() - 1, -1, -1):
		_old[i][1] = int(_old[i][1]) - 1
		if int(_old[i][1]) <= 0:
			rd.free_rid(_old[i][0])
			_old.remove_at(i)
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size: Vector2i = buffers.get_internal_size()
	if size.x < 16 or size.y < 16:
		return
	if size != _mask_size:
		_resize(size)
	var depth: RID = buffers.get_depth_layer(0)
	var sd := render_data.get_render_scene_data()
	var pr: Projection = sd.get_cam_projection()
	var xf: Transform3D = sd.get_cam_transform()
	var l: Vector3 = (xf.basis.inverse() * to_sun).normalized()
	var p := PackedFloat32Array()
	p.resize(PARAMS)
	_put(p, 0, pr)
	_put(p, 16, pr.inverse())
	p[32] = l.x
	p[33] = l.y
	p[34] = l.z
	p[35] = strength
	p[36] = float(size.x)
	p[37] = float(size.y)
	p[38] = REACH_K
	p[39] = float(STEPS)
	p[40] = REACH.x
	p[41] = REACH.y
	p[42] = FADE.x
	p[43] = FADE.y
	rd.buffer_update(_ubo, 0, PARAMS * 4, p.to_byte_array())
	var u := RDUniform.new()
	u.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
	u.binding = 0
	u.add_id(_ubo)
	var d := RDUniform.new()
	d.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	d.binding = 1
	d.add_id(_nearest)
	d.add_id(depth)
	var m := RDUniform.new()
	m.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	m.binding = 2
	m.add_id(_mask)
	var us := UniformSetCacheRD.get_cache(_shader, 0, [u, d, m])
	rd.draw_command_begin_label("Contact shadows", Color(0.4, 0.5, 0.9))
	var cl := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(cl, _pipe)
	rd.compute_list_bind_uniform_set(cl, us, 0)
	rd.compute_list_dispatch(cl, (size.x + 7) >> 3, (size.y + 7) >> 3, 1)
	rd.compute_list_end()
	rd.draw_command_end_label()


## A new image for a new size. The shaders keep reading the old one until the
## main thread has handed them this one, so the old one is freed a few frames on.
func _resize(size: Vector2i) -> void:
	if _mask.is_valid():
		_old.append([_mask, 4])
	var f := RDTextureFormat.new()
	f.format = RenderingDevice.DATA_FORMAT_R16G16_SFLOAT
	f.width = size.x
	f.height = size.y
	f.usage_bits = USAGE
	_mask = rd.texture_create(f, RDTextureView.new())
	rd.texture_clear(_mask, Color(1, 0, 0, 0), 0, 1, 0, 1)
	_mask_size = size
	_hand_over.call_deferred(_mask)


func _hand_over(rid: RID) -> void:
	tex.texture_rd_rid = rid
	if not live:
		live = true
		RenderingServer.global_shader_parameter_set(&"contact_shadow", tex)


static func _put(h: PackedFloat32Array, at: int, m: Projection) -> void:
	for c in 4:
		var col: Vector4 = m[c]
		h[at + c * 4] = col.x
		h[at + c * 4 + 1] = col.y
		h[at + c * 4 + 2] = col.z
		h[at + c * 4 + 3] = col.w


## The ray march. View space throughout: the camera looks down -z, and the
## projection is the renderer's (rows flipped to the image's, depth reversed
## into 0..1), so a pixel's place is inverse(proj) * (uv * 2 - 1, depth, 1).
const MARCH := """#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0, std140) uniform Params {
	mat4 proj;
	mat4 inv_proj;
	vec4 light;  // towards the sun (view space), strength
	vec4 size;   // width, height, reach share, steps
	vec4 reach;  // shortest and longest ray (m), fade start and end (m)
};
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D mask;

vec3 view_at(vec2 uv, float d) {
	vec4 p = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return p.xyz / p.w;
}

// Jimenez's interleaved gradient noise: a different start along the ray for
// each pixel of a small tile, so sixteen steps look like many more, and the
// same each frame (nothing here is blended over time, so nothing shimmers).
float ign(vec2 px) {
	return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(size.x) || px.y >= int(size.y)) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / size.xy;
	float d = texelFetch(depth_tex, px, 0).r;
	if (d <= 0.0 || light.w <= 0.0) {
		imageStore(mask, px, vec4(1.0, 0.0, 0.0, 0.0));  // the sky, or off
		return;
	}
	vec3 p = view_at(uv, d);
	float dist = -p.z;
	float fade = 1.0 - smoothstep(reach.z, reach.w, dist);
	if (fade <= 0.0 || light.y < -0.999) {
		imageStore(mask, px, vec4(1.0, dist, 0.0, 0.0));
		return;
	}
	float len = clamp(dist * size.z, reach.x, reach.y);
	// how deep behind the depth buffer a surface is taken to go: thinner, and
	// a ray slips behind a pole's edge; thicker, and the front of a house
	// shadows the street behind it, and every blade of grass is a wall
	float thick = 0.1 + dist * 0.005;
	// a step clear of the surface itself, more the further off (depth precision)
	float bias = 0.004 + dist * 0.0012;
	vec3 o = p + light.xyz * (bias * 2.0);
	float steps = size.w;
	float j = ign(vec2(px));
	float occ = 0.0;
	for (float i = 0.0; i < steps; i += 1.0) {
		float t = (i + j) / steps;
		t *= t;  // closer together near the surface, where contact is
		vec3 q = o + light.xyz * (len * t);
		vec4 c = proj * vec4(q, 1.0);
		vec2 quv = c.xy / c.w * 0.5 + 0.5;
		if (any(lessThan(quv, vec2(0.0))) || any(greaterThan(quv, vec2(1.0)))) {
			break;
		}
		ivec2 qpx = ivec2(quv * size.xy);
		if (qpx == px) {
			continue;
		}
		float sd = texelFetch(depth_tex, qpx, 0).r;
		if (sd <= 0.0) {
			continue;  // past the sky
		}
		float sz = -view_at(quv, sd).z;
		float behind = -q.z - sz;
		if (behind > bias && behind < thick) {
			// a hit close to the surface is hard; one at the ray's far end
			// fades, so the shadow has no hard end where the ray stops
			occ = 1.0 - smoothstep(0.5, 1.0, t);
			break;
		}
	}
	// near the image's edges the ray may leave it before it finds anything:
	// fade there rather than show a seam
	vec2 e = min(uv, 1.0 - uv);
	float edge = smoothstep(0.0, 0.04, min(e.x, e.y));
	imageStore(mask, px, vec4(1.0 - occ * light.w * fade * edge, dist, 0.0, 0.0));
}
"""
