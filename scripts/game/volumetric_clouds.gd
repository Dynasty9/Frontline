class_name VolumetricClouds
extends RefCounted
## Clouds with depth (Settings > Lighting & Look > Volumetric clouds): cumulus
## heaped up out of the battle's cloud pattern, their sunlit tops bright, their
## bases dark, a silver rim round the ones in front of the sun, and the low sun
## of golden hour and dusk colouring them; under rain a dark, ragged deck.
##
## After Schneider, "The Real-time Volumetric Cloudscapes of Horizon Zero
## Dawn" (SIGGRAPH 2015): a slab of air over the battle, a kilometre and more up,
## where each ray from the eye is marched. A 2D pattern says where the cloud is
## and how thick (the same `cloud_noise` the cloud shadows read, at the same
## drift, so the shade crossing the field is under the cloud that casts it,
## CloudShadow), and two small tiling volumes carve it: a billowy Perlin-Worley
## shape and finer Worley wisps eating at its edges (baked by
## tools/vfx/bake_sky_clouds.py). Each sample is lit by the sunlight left after
## a short march towards the sun (Beer-Lambert), with a dual-lobe
## Henyey-Greenstein phase for the bright forward scatter of the silver lining,
## a few octaves of the same falling off slower for the light scattered over and
## over inside a cloud (Wrenninge, "Oz: The Great and Volumetric", 2013), the
## "powder" darkening of a cloud's sunward edges, and the sky's light from above
## and below. The light gathered over each step is integrated the
## energy-conserving way (Hillaire, "Physically Based Sky, Atmosphere and Cloud
## Rendering in Frostbite", 2016), so a coarse step neither brightens nor dims.
##
## It costs: the main view's clouds are marched at a quarter of the resolution
## (the sky shader's quarter-res pass) and filtered up, a dithered start along
## each ray hiding the steps (FSR 2 and TAA average the dither over frames),
## and the sky's lighting map takes a cheap march of its own. It goes into the
## painted and the physical sky alike (inject), and draws nothing where the
## renderer has no quarter-res pass (the browser's: supported()).

## The slab of cloud by mood: [base (m), thickness (m), fill (how much of the
## sky is cloud whatever the pattern says: a deck), cumulus (1: heaped, tallest
## where thickest; 0: a flat-topped deck), density (per metre at full)].
const LAYERS := {
	"day": [1300.0, 1100.0, 0.0, 1.0, 0.07],
	"golden": [1400.0, 950.0, 0.0, 1.0, 0.07],
	"dawn": [1300.0, 800.0, 0.0, 0.8, 0.06],
	"dusk": [1500.0, 850.0, 0.0, 0.9, 0.06],
	"hazy": [1700.0, 600.0, 0.05, 0.6, 0.03],
	"night": [1400.0, 900.0, 0.0, 0.8, 0.04],
	"overcast": [1000.0, 1300.0, 0.62, 0.15, 0.035],
	"rain": [800.0, 1500.0, 0.45, 0.35, 0.035],
	"snow": [900.0, 1400.0, 0.66, 0.1, 0.035],
}
## How strongly the sun lights the cloud, as against the sky's light, by mood:
## under a deck the sunlight that reaches the cloud is already the deck's.
const SUN_GAIN := {"overcast": 0.6, "rain": 0.45, "snow": 0.55, "night": 0.3}
## How much wider the cloud pattern (and so the shadows) is spread while these
## clouds are drawn (CloudShadow.set_spread).
const SPREAD := 2.5
## The shape volume spans about this many metres, the detail this many: each
## made to divide the cloud pattern's own tile (MapDims.BIOME *
## CloudShadow.STRETCH * SPREAD) a whole number of times, so the drift wraps
## round with no seam.
const SHAPE_SPAN := 2880.0
const DETAIL_SPAN := 360.0

static var _shape: Texture3D
static var _detail: Texture3D
static var _shaders := {}  # a sky's own Shader -> its copy with the clouds
static var _cover_of: Image  # the pattern the cover below was made from
static var _cover: ImageTexture


## Whether the renderer can draw them: Forward+ or Mobile, with their
## quarter-res sky pass, not the browser's Compatibility renderer.
static func supported() -> bool:
	return not OS.has_feature("web") and RenderingServer.get_current_rendering_method() != "gl_compatibility"


## The noise volumes, stacked from their slice atlases once.
static func noise() -> Array[Texture3D]:
	if _shape == null:
		_shape = _volume(preload("res://assets/sky/cloud_shape.png"), 64, 8)
		_detail = _volume(preload("res://assets/sky/cloud_detail.png"), 32, 8)
	return [_shape, _detail]


static func _volume(atlas: Texture2D, n: int, across: int) -> Texture3D:
	var img := atlas.get_image()
	if img.is_compressed():
		img.decompress()
	img.convert(Image.FORMAT_R8)
	var slices: Array[Image] = []
	for s in n:
		slices.append(img.get_region(Rect2i((s % across) * n, (s / across) * n, n, n)))
	var tex := ImageTexture3D.new()
	tex.create(Image.FORMAT_R8, n, n, n, false, slices)
	return tex


## The cloud pattern softened for the clouds' own use: its finest grain,
## barely seen in the shade on the ground, stood up through a kilometre of
## cloud as a comb of vertical streaks. Halved twice (a box filter each time),
## so a texel is some 45 m.
static func cover(pattern: Image) -> Texture2D:
	if pattern == null:
		return null
	if pattern != _cover_of:
		var img := pattern.duplicate() as Image
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RF)
		for i in 2:
			img.resize(maxi(img.get_width() >> 1, 1), maxi(img.get_height() >> 1, 1), Image.INTERPOLATE_BILINEAR)
		_cover_of = pattern
		_cover = ImageTexture.create_from_image(img)
	return _cover


## The sky shader `base` with the clouds in it (made once a shader). Its source
## must end its sky() with `COLOR = col;`.
static func shader_for(base: Shader) -> Shader:
	if _shaders.has(base):
		return _shaders[base]
	var sh := Shader.new()
	sh.code = inject(base.code)
	_shaders[base] = sh
	return sh


static func inject(code: String) -> String:
	var mode := code.find("render_mode ")
	if mode >= 0:
		code = code.substr(0, mode + 12) + "use_quarter_res_pass, " + code.substr(mode + 12)
	else:
		var eol := code.find("\n", code.find("shader_type sky"))
		code = code.substr(0, eol + 1) + "render_mode use_quarter_res_pass;\n" + code.substr(eol + 1)
	var start := code.find("void sky()")
	var body := code.find("{", start) + 1
	var at := code.rfind("COLOR = col;")
	assert(start > 0 and at > body)
	var after := at + "COLOR = col;".length()
	# (a sky shader may not return: the sky's own drawing goes in the else)
	return code.substr(0, start) + SHADER + code.substr(start, body - start) + QUARTER \
		+ code.substr(body, at - body) + COMPOSITE + code.substr(at, after - at) + "\n\t}" + code.substr(after)


## Sets a sky material's clouds for the light now: `atmo`'s mood (or blend of
## moods, by_mood), its sun or moon, and its sky's colours.
static func apply(m: ShaderMaterial, atmo: Atmosphere, on: bool) -> void:
	m.set_shader_parameter("vc_on", 1.0 if on else 0.0)
	m.set_shader_parameter("flat_clouds", 0.0 if on else 1.0)
	if not on:
		return
	var n := noise()
	m.set_shader_parameter("vc_shape", n[0])
	m.set_shader_parameter("vc_detail", n[1])
	m.set_shader_parameter("vc_pattern", cover(atmo.biome_img))
	var layer := Vector4.ZERO
	var density := 0.0
	for i in 4:
		layer[i] = _by_mood(atmo, i)
	density = _by_mood(atmo, 4)
	m.set_shader_parameter("vc_layer", layer)
	m.set_shader_parameter("vc_density", density)
	var tile := float(MapDims.BIOME) * CloudShadow.STRETCH * SPREAD
	m.set_shader_parameter("vc_spans", Vector2(maxf(roundf(tile / SHAPE_SPAN), 1.0), maxf(roundf(tile / DETAIL_SPAN), 1.0)) / tile)
	var to_sun := Vector3.UP
	if atmo.sun:
		to_sun = (atmo.sun.global_transform.basis if atmo.sun.is_inside_tree() else atmo.sun.basis).z.normalized()
	m.set_shader_parameter("vc_light_dir", to_sun)
	# the column of cloud over the patch of ground it shades: the pattern is
	# read where the sun's ray through the slab's middle comes down
	var mid := layer.x + layer.y * 0.4
	var shift := Vector2(to_sun.x, to_sun.z) / maxf(to_sun.y, 0.12) * mid
	m.set_shader_parameter("vc_shift", shift)
	var d: Dictionary = atmo._d
	var sun_col: Color = d.sun
	var energy := float(d.energy) * atmo.by_mood(SUN_GAIN, 1.0)
	m.set_shader_parameter("vc_light", Vector3(sun_col.r, sun_col.g, sun_col.b) * energy)
	var zen: Color = (d.zenith as Color).srgb_to_linear()
	var hz: Color = (d.horizon as Color).srgb_to_linear()
	# the sky's light on a cloud: the dome above its top, the duller horizon and
	# the ground under its base
	m.set_shader_parameter("vc_amb_top", Vector3(zen.r + hz.r, zen.g + hz.g, zen.b + hz.b) * 0.5 * float(d.ambient) * 1.4)
	m.set_shader_parameter("vc_amb_base", Vector3(hz.r, hz.g, hz.b) * float(d.ambient) * 0.3)
	m.set_shader_parameter("vc_temporal", 1.0 if _temporal() else 0.0)
	# FL_DEBUG_VC=1..6 draws one term in place of the clouds: the cover, the shape noise and the distance where each
	# ray meets the slab, the pattern's scale, then what shows through and what is scattered
	m.set_shader_parameter("vc_debug", OS.get_environment("FL_DEBUG_VC").to_float())


static func _by_mood(atmo: Atmosphere, i: int) -> float:
	var v := 0.0
	var w := atmo.weights if not atmo.weights.is_empty() else {atmo.mood: 1.0}
	for k in w:
		v += float(w[k]) * float((LAYERS.get(k, LAYERS.golden) as Array)[i])
	return v


## Whether the frame is resolved over several (FSR 2, TAA): then the dither
## along each ray moves every frame and they average it away.
static func _temporal() -> bool:
	return int(Settings.get_v("upscaler")) == 2 or int(Settings.get_v("aa")) == 4


## The eye, for the clouds' march (a global, so moving the camera doesn't make
## the sky's lighting be worked out again every frame), and the frame for the dither.
static func set_eye(pos: Vector3, frame: int) -> void:
	RenderingServer.global_shader_parameter_set("vc_eye", Vector4(pos.x, pos.y, pos.z, float(frame % 64)))


const SHADER := """
// --- volumetric clouds (VolumetricClouds) ---
uniform sampler3D vc_shape : filter_linear, repeat_enable;
uniform sampler3D vc_detail : filter_linear, repeat_enable;
uniform sampler2D vc_pattern : filter_linear, repeat_enable;  // the cloud shadows' pattern, softened (cover())
uniform float vc_on = 0.0;
uniform vec4 vc_layer = vec4(1400.0, 1500.0, 0.0, 1.0);  // base, thickness (m), fill, cumulus
uniform float vc_density = 0.04;
uniform vec3 vc_light_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 vc_light = vec3(2.0);
uniform vec3 vc_amb_top = vec3(0.4);
uniform vec3 vc_amb_base = vec3(0.2);
uniform vec2 vc_shift = vec2(0.0);
uniform float vc_temporal = 0.0;
uniform float vc_debug = 0.0;
uniform vec2 vc_spans = vec2(0.000434, 0.00347);  // the shape and detail volumes a metre
global uniform vec4 cloud_shadow;  // (CloudShadow: strength, drift, scale)
global uniform vec4 vc_eye;  // the camera, the frame (for the dither)

const float VC_EARTH = 6360000.0;

// how far along a ray from height e (rising mu) to height h above a round earth
float vc_shell(float e, float mu, float h) {
	float b = (VC_EARTH + e) * mu;
	float c = (h - e) * (2.0 * VC_EARTH + h + e);
	float s = sqrt(max(b * b + c, 0.0));
	return c / max(b + s, 1e-3);  // (-b + s, without the cancellation)
}

// how much cloud the pattern puts over a point, 0..1: the cloud shadows' own
// pattern and drift, read where the sun's ray through this column meets the ground
float vc_cover(vec2 xz) {
	vec2 q = xz - vc_shift;
	float c = textureLod(vc_pattern, q * cloud_shadow.w + cloud_shadow.yz, 0.0).r;
	// far off, a second reading turned and stretched, so the pattern's tile
	// doesn't repeat across the sky
	float far = smoothstep(5000.0, 14000.0, length(xz - vc_eye.xz));
	if (far > 0.0) {
		vec2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 0.37;
		float c2 = textureLod(vc_pattern, r * cloud_shadow.w + vec2(0.37, 0.71), 0.0).r;
		c = mix(c, c2 + (c - 0.5) * 0.4, far);
	}
	return clamp(smoothstep(0.45, 0.75, c) + vc_layer.z, 0.0, 1.0);
}

float vc_remap(float v, float lo, float hi) {
	return (v - lo) / max(hi - lo, 1e-4);
}

// cloud density at p (0..1): h the height through the slab (0 base, 1 top), a the cover
float vc_density_at(vec3 p, float h, float a, vec3 drift, bool fine) {
	// cumulus: rounded below, towering where the cover is thickest; a deck: flat
	// cumulus: flat-bottomed, domed, towering only where the cover is thickest; a deck: flat
	float top = mix(0.75, 0.2 + 0.8 * sqrt(a), vc_layer.w);
	float profile = smoothstep(0.0, 0.05, h) * (1.0 - smoothstep(top * mix(0.6, 0.2, vc_layer.w), top, h));
	// (its contrast raised, so the billows, not the pattern's outline, shape the cloud's sides)
	float s = smoothstep(0.25, 0.95, texture(vc_shape, (p + drift) * vc_spans.x).r);
	float base = clamp(vc_remap(s * profile, 1.0 - a, 1.0), 0.0, 1.0) * a;
	if (base <= 0.0 || !fine) {
		return base;
	}
	// the wisps: billows low down, whispy higher up
	float dn = texture(vc_detail, (p + drift * 1.3) * vc_spans.y).r;
	float dm = mix(dn, 1.0 - dn, clamp(h * 4.0, 0.0, 1.0));
	return clamp(vc_remap(base, dm * 0.5, 1.0), 0.0, 1.0);
}

float vc_hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * c, 1.5);  // (x 4 pi: 1 where it scatters evenly)
}

// The clouds along direction d: what they scatter towards the eye (rgb) and
// how much of the sky behind still shows (a).
vec4 vol_clouds(vec3 d, vec2 frag, bool cheap) {
	if (vc_on <= 0.0 || d.y < -0.012) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float base = vc_layer.x;
	float thick = vc_layer.y;
	float e = min(vc_eye.y, base - 30.0);
	float mu = d.y;
	float t0 = vc_shell(e, mu, base);
	float t1 = vc_shell(e, mu, base + thick);
	if (t0 > 70000.0) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	if (vc_debug > 0.5 && vc_debug < 4.5) {
		vec3 pd = vec3(vc_eye.x, e, vc_eye.z) + d * t0;
		vec2 offd = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
		float v = vc_debug < 1.5 ? vc_cover(pd.xz) : (vc_debug < 2.5 ? texture(vc_shape, (pd + vec3(offd.x, 0.0, offd.y)) * vc_spans.x).r : (vc_debug < 3.5 ? t0 / 20000.0 : cloud_shadow.w * 4608.0));
		return vec4(vec3(v), 0.0);
	}
	int n = cheap ? 12 : 56;
	float max_step = cheap ? 600.0 : 170.0;
	float len = min(t1 - t0, float(n) * max_step);
	float dt = len / float(n);
	// (white noise: a gradient pattern's lines showed through as streaks)
	vec3 dq = fract(vec3(frag.xyx + vc_eye.w * vc_temporal * 17.0) * vec3(0.1031, 0.1030, 0.0973));
	dq += dot(dq, dq.yzx + 33.33);
	float dither = fract((dq.x + dq.y) * dq.z);
	vec3 ro = vec3(vc_eye.x, e, vc_eye.z);
	vec2 off = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
	vec3 drift = vec3(off.x, 0.0, off.y);
	vec3 L = normalize(vc_light_dir);
	float cosl = dot(d, L);
	// forward scatter round the sun (the silver lining) and a little back
	float ph[3];
	float gk = 1.0;
	for (int k = 0; k < 3; k++) {
		ph[k] = mix(vc_hg(cosl, -0.2 * gk), vc_hg(cosl, 0.78 * gk), 0.62);
		gk *= 0.5;
	}
	float curve = (1.0 - mu * mu) / (2.0 * VC_EARTH);
	float light_step = thick * (cheap ? 0.2 : 0.07);
	vec3 S = vec3(0.0);
	float T = 1.0;
	for (int i = 0; i < n; i++) {
		float t = t0 + (float(i) + dither) * dt;
		vec3 p = ro + d * t;
		p.y = e + t * mu + t * t * curve;
		float h = (p.y - base) / thick;
		if (h < 0.0 || h > 1.0) {
			continue;
		}
		float a = vc_cover(p.xz);
		if (a <= 0.01) {
			continue;
		}
		float den = vc_density_at(p, h, a, drift, !cheap);
		if (den <= 0.002) {
			continue;
		}
		float sigma = den * vc_density;
		// the sunlight left after its way in through the cloud towards p
		float od = 0.0;
		float ls = light_step;
		float lt = 0.0;
		int nl = cheap ? 2 : 5;
		for (int j = 0; j < nl; j++) {
			lt += ls;
			vec3 q = p + L * (lt - ls * 0.5);
			float qh = (q.y - base) / thick;
			if (qh > 1.0) {
				break;
			}
			od += vc_density_at(q, qh, vc_cover(q.xz), drift, false) * ls;
			ls *= 1.7;
		}
		od *= vc_density;
		// single scattering and the octaves of light scattered over and over
		float sun = 0.0;
		float ak = 1.0;
		float bk = 1.0;
		for (int k = 0; k < 3; k++) {
			sun += ak * exp(-bk * od) * ph[k];
			ak *= 0.5;
			bk *= 0.5;
		}
		// powder: the sunward skin of a cloud, not yet filled with scattered light, is darker
		float powder = 1.0 - exp(-od * 3.0 - sigma * 60.0);
		sun *= mix(1.0, powder, 0.55 * (0.5 - 0.5 * cosl) + 0.25);
		vec3 amb = mix(vc_amb_base, vc_amb_top, smoothstep(0.0, 1.0, h)) * (1.0 - 0.5 * den);
		vec3 lum = (vc_light * sun * 0.8 + amb) * sigma;
		float tr = exp(-sigma * dt);
		S += T * (lum - lum * tr) / max(sigma, 1e-7);
		T *= tr;
		if (T < 0.02) {
			break;
		}
	}
	// far off, the clouds sink into the haze of the sky behind them
	float fade = exp(-max(t0 - 3000.0, 0.0) / 26000.0) * smoothstep(70000.0, 40000.0, t0) * smoothstep(-0.012, 0.01, mu);
	if (vc_debug > 4.5) {
		return vec4(vc_debug < 5.5 ? vec3(T) : S, 0.0);
	}
	return vec4(S * fade, mix(1.0, T, fade));
}
"""

## The quarter-res pass: only the clouds (the sky behind is drawn at full res).
const QUARTER := """
	if (AT_QUARTER_RES_PASS) {
		vec4 vcq = AT_CUBEMAP_PASS ? vec4(0.0, 0.0, 0.0, 1.0) : vol_clouds(normalize(EYEDIR), FRAGCOORD.xy, false);
		COLOR = vcq.rgb;
		ALPHA = vcq.a;
	} else {
"""

## The full-res pass lays the clouds over the sky: the view's from the quarter-res
## pass, the lighting map's marched coarsely here (it is small).
const COMPOSITE := """if (vc_on > 0.0) {
		vec4 vcf = AT_CUBEMAP_PASS ? vol_clouds(normalize(EYEDIR), FRAGCOORD.xy, true) : QUARTER_RES_COLOR;
		col = col * vcf.a + vcf.rgb;
	}
	"""
