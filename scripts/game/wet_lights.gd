class_name WetLights
extends Node
## (view) The lights of a wet night seen in the road: a street lamp, a pair
## of headlights, a lit window or a burning wreck smeared down the wet asphalt
## and the puddles towards the eye, the long streak every film of a city in the
## rain shows.
##
## Physically it is the light's reflection in a rough wet surface: a sheet of
## water stippled by the rain and the grain of the stone under it is a mirror
## broken into countless tilted facets, and the facets that send the light to
## the eye are spread out along the line from the light to the viewer, far
## more along it than across it at a low angle (the facets' tilt toward or
## away from the eye matters little there, their tilt sideways a great deal).
## The engine draws a light's highlight only within the light's range, a
## round spot, and its screen-space reflections can't show a light that isn't
## geometry, so the ground, the roads and the town's streets draw it
## themselves (GLSL below): for the few lights that matter most (MAX) a
## microfacet highlight, stretched along the view direction on the ground, of
## the light's colour and strength, as rough or as glassy as the surface is
## there (a puddle a sharp short stripe, wet asphalt a long soft one).
##
## Only on wet ground (each surface's own film and puddles, which fill as the
## rain sets in and shrink as the ground dries: Atmosphere.rain_wet), and only
## from lights a reflection would show: the street
## lamps, the fires and flares (Atmosphere.LIGHT_GROUP), the vehicles'
## headlights and tail lights (Headlights), the lit windows (WindowLights) and
## the bigger flashes (a shell bursting in the street flares in every puddle
## for the moment it burns; a rifle's muzzle flash is too small and too short
## to see in one). Tracers stay out: their light on the ground was judged
## wrong, and their reflection would be a hair-thin line. Looks only: nothing
## here touches the simulation or world.rng. None in the browser, which has no
## headlights or window lights and draws the ground the cheap way.

## How many lights the wet ground reflects at once.
const MAX := 12
## How far (m) from the camera a light may be and still be reflected.
const REACH := 260.0
## A flash this strong (light energy times range) or more is reflected.
const FLASH_MIN := 20.0
## The reflection's strength (the shaders' scale for the lights' energies),
## and a lamp's bulb against the light it throws.
const K := 2.5
const BULB := 3.0

var world
## (FL_DEBUG_WET_LIGHTS_OFF leaves it off, for "before" renders)
var on := not OS.has_environment("FL_DEBUG_WET_LIGHTS_OFF")
var count := 0  # how many lights the wet ground reflected last frame (for tests)
var strength := 0.0  # and how strongly (K, or 0 on dry ground)
var mirror := 0.0  # whether the wet road mirrors the street (1) or not
## FL_DEBUG_WET_LIGHTS: a line a second of what's reflected.
var _debug := OS.has_environment("FL_DEBUG_WET_LIGHTS")
var _debug_t := 0
## (FL_DEBUG_WET_MIRROR_OFF leaves the road ribbons' own mirror off, to tell
## it apart from the engine's screen-space reflections in a render)
var _mirror_off := OS.has_environment("FL_DEBUG_WET_MIRROR_OFF")
var _img: Image
var _tex: ImageTexture
var _buf := PackedFloat32Array()
var _was := false
var _mirror_was := 0.0
var _score := PackedFloat32Array()
var _cand := PackedFloat32Array()
var _nc := 0
const CANDS := MAX * 3
const VALS := 12  # three texels of four values each


func setup(w) -> void:
	world = w
	name = "WetLights"
	_buf.resize(MAX * VALS)
	_score.resize(CANDS)
	_cand.resize(CANDS * VALS)
	_img = Image.create_from_data(MAX, 3, false, Image.FORMAT_RGBAF, _buf.to_byte_array())
	_tex = ImageTexture.create_from_image(_img)
	RenderingServer.global_shader_parameter_set(&"wet_lights", _tex)
	RenderingServer.global_shader_parameter_set(&"wet_light_info", Vector4.ZERO)


func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set(&"wet_light_info", Vector4.ZERO)


## FL_DEBUG_WET_LIGHTS_AB: what it costs the graphics card, the reflections
## switched off and on every 45 frames and each half's quicker frames
## compared (as AirLayers' FL_DEBUG_AIR_AB), a line every 10 switches.
var _ab := OS.has_environment("FL_DEBUG_WET_LIGHTS_AB")
var _ab_frame := 0
var _ab_ms: Array[PackedFloat32Array] = [PackedFloat32Array(), PackedFloat32Array()]


func _ab_tick() -> void:
	var vp := get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(vp, true)
	_ab_frame += 1
	var k := _ab_frame % 45
	if k >= 8:  # (the frames just after a switch report the last one's time)
		_ab_ms[1 if on else 0].append(RenderingServer.viewport_get_measured_render_time_gpu(vp))
	if k == 0:
		on = not on
		if _ab_frame % (45 * 10) == 0:
			var q := []
			for half in _ab_ms:
				var a := half.duplicate()
				a.sort()
				q.append(a[int(a.size() * 0.2)] if a.size() > 0 else 0.0)
			print("WETL AB gpu ms (quick fifth): off %.3f on %.3f cost %+.3f (%d frames)" % [q[0], q[1], q[1] - q[0], _ab_ms[0].size() + _ab_ms[1].size()])


## The lights this frame: none on dry ground, by day with nothing lit, or
## with the effects on Low.
func tick(air: AirLights, headlights: Headlights) -> void:
	if _ab:
		_ab_tick()
	var cam: Camera3D = world.cam.cam if world.cam else null
	var wet: float = maxf(world.atmo.rain_wet, 0.0) if world.atmo else 0.0
	if not on or cam == null or wet <= 0.0 or Vfx.gl or Settings.fx_mult() < 0.5:
		_upload(0, 0.0)
		return
	_nc = 0
	var c := cam.global_position
	var fwd := -cam.global_basis.z
	if air:
		for l in air.steady_lights():
			if not is_instance_valid(l) or l.light_energy < 0.05 or not l.is_inside_tree():
				continue
			# (a fire's glow is a big source, flames a metre or two across; a
			# lamp's or a flare's a bulb, far brighter to look at than the pool
			# its light throws on the street makes it seem)
			var fire: bool = l.name == &"Glow"  # (Vfx's fires)
			offer(l.global_position, l.light_color.srgb_to_linear() * (l.light_energy * (1.0 if fire else BULB)), 0.9 if fire else 0.2, Vector3.ZERO, 0.0, c, fwd)
		for f: Array in air.flashes():
			var e := float(f[2])
			if e * float(f[3]) >= FLASH_MIN:
				offer(f[0], (f[1] as Color) * e, 0.6, Vector3.ZERO, 0.0, c, fwd)
	if headlights:
		headlights.wet_sources(self, c, fwd)
	if world.atmo and world.atmo.window_lights:
		world.atmo.window_lights.wet_sources(self, c, fwd)
	# the strongest MAX
	var n := 0
	while n < MAX:
		var best := -1
		for i in _nc:
			if _score[i] > 0.0 and (best < 0 or _score[i] > _score[best]):
				best = i
		if best < 0:
			break
		_score[best] = -1.0
		for k in VALS:
			_buf[((k >> 2) * MAX + n) * 4 + (k & 3)] = _cand[best * VALS + k]
		n += 1
	_upload(n, wet)


## One light the wet ground may show: at p, of `col` (linear, times its
## energy), `size` metres across; `face` the way it shines (zero: all ways)
## and `spread` how far round from that it's still seen (the cosine it fades
## to nothing at). Kept if it's among the strongest to the camera at `cam`
## looking along `fwd`.
func offer(p: Vector3, col: Color, size: float, face: Vector3, spread: float, cam: Vector3, fwd: Vector3) -> void:
	var to := p - cam
	var d2 := to.length_squared()
	# (its reflection lies below it, toward the camera: behind the camera, out of sight)
	if d2 > REACH * REACH or to.dot(fwd) < -8.0:
		return
	var e := col.r + col.g + col.b
	if e <= 0.01:
		return
	var s := e * (1.0 + size) / (1.0 + d2 / 900.0)
	if face != Vector3.ZERO:
		# a lamp turned away shows the camera little of its glare
		s *= 0.25 + 0.75 * clampf((-to.normalized().dot(face) - spread) / maxf(1.0 - spread, 0.01), 0.0, 1.0)
	var at := _nc
	if _nc >= CANDS:
		at = 0
		for i in CANDS:
			if _score[i] < _score[at]:
				at = i
		if _score[at] >= s:
			return
	else:
		_nc += 1
	_score[at] = s
	var o := at * VALS
	_cand[o] = p.x
	_cand[o + 1] = p.y
	_cand[o + 2] = p.z
	_cand[o + 3] = size
	_cand[o + 4] = col.r
	_cand[o + 5] = col.g
	_cand[o + 6] = col.b
	_cand[o + 7] = 0.0
	_cand[o + 8] = face.x
	_cand[o + 9] = face.y
	_cand[o + 10] = face.z
	_cand[o + 11] = spread


func _upload(n: int, wet: float) -> void:
	count = n
	strength = K if n > 0 and wet > 0.0 else 0.0
	# (the wet road's mirror of the street, WetLights.MIRROR_GLSL, by day as
	# well as by night: on wherever the ground is wet and the effects allow)
	mirror = 1.0 if wet > 0.0 and not _mirror_off else 0.0
	if n == 0 and not _was and mirror == _mirror_was:
		return
	_was = n > 0
	_mirror_was = mirror
	if n > 0:
		_img = Image.create_from_data(MAX, 3, false, Image.FORMAT_RGBAF, _buf.to_byte_array())  # (new each time: the renderer's thread may still read the last)
		_tex.update(_img)
	RenderingServer.global_shader_parameter_set(&"wet_light_info", Vector4(n, strength, mirror, 0.0))
	if _debug and Time.get_ticks_msec() > _debug_t:
		_debug_t = Time.get_ticks_msec() + 1000
		var at := []
		for i in n:
			at.append("(%.0f %.0f %.0f e%.1f)" % [_buf[i * 4], _buf[i * 4 + 1], _buf[i * 4 + 2], _buf[(MAX + i) * 4] + _buf[(MAX + i) * 4 + 1] + _buf[(MAX + i) * 4 + 2]])
		print("WETL n=%d k=%.2f %s" % [n, strength, " ".join(at)])


## What the ground, road and street shaders include (Atmosphere's GROUND_SHADER
## and ROAD_SHADER, Mats' street paving): wet_light_streaks(p, n, eye, wl_rough,
## wl_wet), the light the reflected lamps send to the eye (the camera's
## position) from the surface at p (world position) with the normal n (world),
## as rough as wl_rough, wl_wet how much water lies on it (0 dry, the film 0.5
## or so, a puddle 1). Added to EMISSION, as a reflection is light the surface
## sends on, not light it takes in.
const GLSL := """
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
// The lights reflected in wet ground (WetLights): three texels each (where,
// and the source's size; its colour times its strength; the way it faces and
// how far round from that it's seen, or nothing for all ways).
global uniform sampler2D wet_lights : filter_nearest;
global uniform vec4 wet_light_info;  // how many, the reflection's strength (0: nothing wet), and the mirror on (1) or off

vec3 wet_light_streaks(vec3 p, vec3 n, vec3 eye, float wl_rough, float wl_wet) {
	int count = int(wet_light_info.x);
	float w = wl_wet * wet_light_info.y;
	vec3 to_eye = eye - p;
	// (no light is reflected from beyond its reach: the far hills skip the loop)
	if (count == 0 || w <= 0.001 || dot(to_eye, to_eye) > 129600.0) {
		return vec3(0.0);
	}
	vec3 v = normalize(to_eye);
	float ndv = max(dot(n, v), 0.02);
	// the frame on the surface: t along the ground toward the eye, b across
	vec3 t = v - n * dot(n, v);
	t = dot(t, t) > 1e-6 ? normalize(t) : normalize(cross(n, vec3(0.0, 0.0, 1.0)));
	vec3 b = cross(n, t);
	// the water's surface broken by the rain and the grain beneath: the
	// facets lean toward or away from the eye far more than sideways, the
	// more so the lower the eye (the streak lengthens toward the horizon)
	// (the water's own surface, not the stone's under it: a film over rough
	// ground is far smoother than the ground)
	float wr = min(wl_rough, mix(0.28, 0.1, clamp(wl_wet * 2.0 - 1.0, 0.0, 1.0)));
	float a0 = max(wr * wr, 0.002);
	// how low the eye is over the water (1 looking along the street, 0 from
	// the command camera's height): the long narrow streak with its hot core
	// is a low eye's sight; looked down on, the ripples' tilts spread a lamp's
	// mirror image about as much across as along, a short soft glint (kept a
	// streak from up there it read as a comet with a white head)
	float graze = 1.0 - smoothstep(0.25, 0.75, ndv);
	float narrow = mix(1.0, 0.3, graze);
	float core_k = 0.3 * graze;
	float stretch = 1.0 + (6.0 * (1.0 - ndv) * (1.0 - ndv) + wr * 3.0) * graze;
	// (and its fall-off steeper: the microfacet lobe's long tail is what drew
	// the comet's tail out toward the camera)
	float tail = 1.0 + 1.5 * (1.0 - graze);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec4 at = texelFetch(wet_lights, ivec2(i, 0), 0);
		vec3 l = at.xyz - p;
		float d2 = dot(l, l);
		if (d2 > 6400.0) {
			continue;
		}
		l *= inversesqrt(d2);
		float ndl = dot(n, l);
		if (ndl <= 0.0) {
			continue;
		}
		// a source a metre across blurs its own reflection (Karis: widen the
		// roughness by its angular size)
		float a = clamp(a0 + at.w * inversesqrt(d2) * 0.5, 0.002, 1.0);
		// the ripples tilt the water toward and away from the eye far more
		// than sideways, so the streak is long and narrow: a third as wide
		// as the water's roughness alone would make it (the source's own size
		// still widens it), and a hot core runs down its middle, where the
		// calmest water mirrors the light whole
		float ay = max(a0 * narrow, 0.0015) + at.w * inversesqrt(d2) * 0.5;
		float ax = a * stretch;
		vec3 h = normalize(l + v);
		float hx = dot(h, t);
		float hy = dot(h, b);
		float hz = dot(h, n);
		float q = (hx * hx) / (ax * ax) + (hy * hy) / (ay * ay) + hz * hz;
		float cx = ax * 0.35;
		float cy = ay * 0.5;
		float qc = (hx * hx) / (cx * cx) + (hy * hy) / (cy * cy) + hz * hz;
		float D = (1.0 - core_k) / (3.14159 * ax * ay * pow(q, tail + 1.0)) + core_k / (3.14159 * cx * cy * qc * qc);
		// water's Fresnel, near nothing looked into, a mirror at a glance
		// (with a floor: from high above, as the command camera looks, the
		// water still gives back the lamps as glints, as the eye expects of a
		// wet street, where the true 2% would leave the ground looking dry)
		float f = 0.06 + 0.94 * pow(1.0 - clamp(dot(v, h), 0.0, 1.0), 5.0);
		float vis = 0.5 / (ndl * (ndv * (1.0 - a) + a) + ndv * (ndl * (1.0 - a) + a));
		vec4 face = texelFetch(wet_lights, ivec2(i, 2), 0);
		float seen = 1.0;
		if (dot(face.xyz, face.xyz) > 0.01) {
			float c = dot(-l, face.xyz);
			seen = clamp((c - face.w) / max(1.0 - face.w, 0.01), 0.0, 1.0);
			seen *= seen;
		}
		vec3 col = texelFetch(wet_lights, ivec2(i, 1), 0).rgb;
		// (the light's own falloff: it doesn't stop at the engine's range)
		sum += col * (D * vis * f * ndl * seen / max(d2, 1.0));
	}
	// (a lamp's mirror image is far brighter than anything round it: kept
	// below the point where it would bloom every puddle white)
	// (and from up high below the point where a lamp's glint whites out)
	return min(sum * w, vec3(mix(1.5, 6.0, graze)));
}

// Wet grass: the water beaded on blades turned every way is a scatter of tiny
// mirrors, so a lamp facing the eye shows as a dim, broad sheen across the
// verge round its reflection, not a streak (the near lights only).
vec3 wet_light_sheen(vec3 p, vec3 n, vec3 eye, float wl_wet) {
	int count = int(wet_light_info.x);
	float w = wl_wet * wet_light_info.y;
	vec3 to_eye = eye - p;
	if (count == 0 || w <= 0.001 || dot(to_eye, to_eye) > 6400.0) {
		return vec3(0.0);
	}
	vec3 v = normalize(to_eye);
	vec3 sum = vec3(0.0);
	for (int i = 0; i < count; i++) {
		vec4 at = texelFetch(wet_lights, ivec2(i, 0), 0);
		vec3 l = at.xyz - p;
		float d2 = dot(l, l);
		if (d2 > 1600.0) {
			continue;
		}
		l *= inversesqrt(d2);
		vec3 h = normalize(l + v);
		// (GGX at roughness 0.6: the blades' many tilts, two-sided)
		float nh = abs(dot(n, h));
		float k = nh * nh * (0.13 - 1.0) + 1.0;
		float D = 0.13 / (3.14159 * k * k);
		float f = 0.02 + 0.98 * pow(1.0 - clamp(dot(v, h), 0.0, 1.0), 5.0);
		vec4 face = texelFetch(wet_lights, ivec2(i, 2), 0);
		float seen = 1.0;
		if (dot(face.xyz, face.xyz) > 0.01) {
			float c = dot(-l, face.xyz);
			seen = clamp((c - face.w) / max(1.0 - face.w, 0.01), 0.0, 1.0);
			seen *= seen;
		}
		vec3 col = texelFetch(wet_lights, ivec2(i, 1), 0).rgb;
		sum += col * (D * f * 1.5 * seen / max(d2, 1.0));
	}
	return min(sum * w, vec3(1.0));
}
#else
vec3 wet_light_streaks(vec3 p, vec3 n, vec3 eye, float wl_rough, float wl_wet) {
	return vec3(0.0);
}
vec3 wet_light_sheen(vec3 p, vec3 n, vec3 eye, float wl_wet) {
	return vec3(0.0);
}
#endif
"""

## The wet road as a mirror, for surfaces drawn after the scene's solid ones
## (the town's road ribbons, which blend into the ground at their edges, so
## the engine's own screen-space reflections never reach them): the scene
## already drawn is marched along the reflected ray, and where the ray meets
## something (a lit window, a shopfront, a lamp's head, a wall) its colour is
## what the water shows, blurred as the water roughens. Bounded: a fixed
## number of steps, only on the wet, near road, none in the browser's renderer.
## Returns the reflection (rgb) and how sure it is (a: 0 where it found nothing,
## at the screen's edges, or far off), for the caller to weigh by the water's
## Fresnel and lay over the sky's reflection.
const MIRROR_GLSL := """
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D wet_screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D wet_depth : hint_depth_texture, filter_nearest;

vec4 wet_mirror(vec3 vp, vec3 vn, mat4 proj, mat4 inv_proj, float wm_rough, float wm_wet) {
	if (wet_light_info.z <= 0.0 || wm_wet <= 0.01 || vp.z < -90.0) {
		return vec4(0.0);
	}
	vec3 v = normalize(vp);
	vec3 r = reflect(v, vn);
	// (a ray back toward the camera leaves the picture)
	if (r.z > 0.2) {
		return vec4(0.0);
	}
	// steps that lengthen with the distance travelled: fine near the
	// surface, where contact matters, coarse far off (but never so coarse that
	// an edge's outline falls into stair steps a step long: a fifth longer
	// each time)
	float t = 0.25 + 0.02 * -vp.z;
	vec2 hit_uv = vec2(-1.0);
	float prev_t = 0.0;
	float fit = 1.0;
	for (int i = 0; i < 28; i++) {
		vec3 q = vp + r * t;
		vec4 c = proj * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 || q.z > -0.05) {
			break;
		}
		float zd = textureLod(wet_depth, uv, 0.0).r;
		vec4 sp = inv_proj * vec4(uv * 2.0 - 1.0, zd, 1.0);
		float scene_z = sp.z / sp.w;
		float behind = scene_z - q.z;  // (> 0: the ray has passed behind what's drawn there)
		// (as thick as the step just taken, so a ray can't step clean over an
		// edge it passed behind)
		float tol = max(0.6, (t - prev_t) * 1.2);
		if (behind > 0.0 && behind < tol) {
			// (a ray that only just counts as passing behind the surface,
			// at the edge of what it's sure of, shows its find faintly)
			fit = 1.0 - smoothstep(0.5, 1.0, behind / tol);
			// halve back onto the surface it went through
			float lo = prev_t;
			float hi = t;
			for (int k = 0; k < 5; k++) {
				float mid = (lo + hi) * 0.5;
				vec3 m = vp + r * mid;
				vec4 mc = proj * vec4(m, 1.0);
				vec2 muv = mc.xy / mc.w * 0.5 + 0.5;
				vec4 ms = inv_proj * vec4(muv * 2.0 - 1.0, textureLod(wet_depth, muv, 0.0).r, 1.0);
				if (ms.z / ms.w - m.z > 0.0) {
					hi = mid;
				} else {
					lo = mid;
				}
			}
			vec3 hq = vp + r * hi;
			vec4 hc = proj * vec4(hq, 1.0);
			hit_uv = hc.xy / hc.w * 0.5 + 0.5;
			t = hi;
			break;
		}
		prev_t = t;
		t *= 1.2;
	}
	if (hit_uv.x < 0.0) {
		return vec4(0.0);
	}
	// fade at the picture's edges and with the distance the ray ran (what lies
	// beyond the screen or far up the street isn't known)
	vec2 edge = smoothstep(vec2(0.0), vec2(0.08), hit_uv) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), hit_uv));
	float sure = edge.x * edge.y * (1.0 - smoothstep(30.0, 70.0, t)) * (1.0 - smoothstep(50.0, 90.0, -vp.z)) * (0.35 + 0.65 * fit);
	// the rougher the water, the more the image blurs, and the more with the
	// distance to what it shows; and the ripples draw it out up and down the
	// screen far more than across (a reflection in a wet street is smeared
	// toward the eye, never a sharp copy), so it's gathered from a few taps
	// spread mostly vertically, softening the edges of what it shows
	float lod = clamp(wm_rough * (2.0 + t * 0.25) * 6.0, 0.5, 6.0);
	float spread = (0.003 + wm_rough * 0.03) * (1.0 + t * 0.04);
	vec2 sv = vec2(spread * 0.3, spread);
	vec3 img = textureLod(wet_screen, hit_uv, lod).rgb * 0.36;
	img += textureLod(wet_screen, hit_uv + sv * vec2(1.0, 1.0), lod).rgb * 0.18;
	img += textureLod(wet_screen, hit_uv - sv * vec2(1.0, 1.0), lod).rgb * 0.18;
	img += textureLod(wet_screen, hit_uv + sv * vec2(-0.5, 2.2), lod + 0.5).rgb * 0.14;
	img += textureLod(wet_screen, hit_uv - sv * vec2(-0.5, 2.2), lod + 0.5).rgb * 0.14;
	return vec4(img, sure);
}
#else
vec4 wet_mirror(vec3 vp, vec3 vn, mat4 proj, mat4 inv_proj, float wm_rough, float wm_wet) {
	return vec4(0.0);
}
#endif
"""
