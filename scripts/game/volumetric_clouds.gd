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
## shape that draws each cloud's edge, and finer Worley detail that bites its
## surface into small billows and frays its base (baked by
## tools/vfx/bake_sky_clouds.py). Each sample is lit by the sunlight left after
## a short march towards the sun (Beer-Lambert), with a dual-lobe
## Henyey-Greenstein phase for the bright forward scatter of the silver lining,
## a few octaves of the same falling off slower for the light scattered over and
## over inside a cloud (Wrenninge, "Oz: The Great and Volumetric", 2013), the
## gathering of light in a cloud's body that leaves its creases dark (Schneider,
## "Nubis", SIGGRAPH 2017), and the sky's light from above and below. The light gathered over each step is integrated the
## energy-conserving way (Hillaire, "Physically Based Sky, Atmosphere and Cloud
## Rendering in Frostbite", 2016), so a coarse step neither brightens nor dims.
##
## It costs (about 1.7 ms at 1080p with the sky filling the view): the main
## view's clouds are marched at half the resolution (the sky shader's half-res
## pass) and filtered up, long strides through clear air and short steps in
## cloud, a dithered start along each ray hiding the steps (FSR 2 and TAA
## average the dither over frames), and only a cloud's edges marched again
## at full resolution,
## and the sky's lighting map takes a cheap march of its own. It goes into the
## painted and the physical sky alike (inject), and draws nothing where the
## renderer has no half-res pass (the browser's: supported()).

## The slab of cloud by mood: [base (m), thickness (m), fill (how much of the
## sky is cloud whatever the pattern says: a deck), cumulus (1: heaped, tallest
## where thickest; 0: a flat-topped deck), density (per metre at full)].
const LAYERS := {
	"day": [1300.0, 750.0, 0.0, 1.0, 0.07],
	"golden": [1400.0, 700.0, 0.0, 1.0, 0.07],
	"dawn": [1300.0, 650.0, 0.0, 0.8, 0.06],
	"dusk": [1500.0, 650.0, 0.0, 0.9, 0.06],
	"hazy": [1700.0, 600.0, 0.05, 0.6, 0.03],
	"night": [1400.0, 900.0, 0.0, 0.8, 0.04],
	"overcast": [1000.0, 1300.0, 0.52, 0.3, 0.03],
	"rain": [800.0, 1500.0, 0.45, 0.35, 0.035],
	"rain_dusk": [800.0, 1500.0, 0.45, 0.35, 0.035],
	"rain_night": [800.0, 1500.0, 0.45, 0.35, 0.035],
	"snow": [900.0, 1400.0, 0.56, 0.25, 0.03],
}
## How strongly the sun lights the cloud, as against the sky's light, by mood:
## under a deck the sunlight that reaches the cloud is already the deck's.
const SUN_GAIN := {"overcast": 0.6, "rain": 0.45, "rain_dusk": 0.45, "snow": 0.55, "night": 0.3, "rain_night": 0.3}
## How much wider the cloud pattern (and so the shadows) is spread while these
## clouds are drawn (CloudShadow.set_spread).
const SPREAD := 3.5
## How much of the sky's flat cloud layer stays above the cumulus, as cirrus.
const CIRRUS := 0.4
## The shape volume spans about this many metres, the detail this many: each
## made to divide the cloud pattern's own tile (MapDims.BIOME *
## CloudShadow.STRETCH * SPREAD) a whole number of times, so the drift wraps
## round with no seam.
const SHAPE_SPAN := 2880.0
const DETAIL_SPAN := 360.0

static var _shape: Texture3D
static var _detail: Texture3D
static var _dither: Texture2D
static var _shaders := {}  # a sky's own Shader -> its copy with the clouds
static var _cover_of: Image  # the pattern the cover below was made from
static var _cover: ImageTexture


## Whether the renderer can draw them: Forward+ or Mobile, with their
## half-res sky pass, not the browser's Compatibility renderer.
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
		code = code.substr(0, mode + 12) + "use_half_res_pass, use_quarter_res_pass, " + code.substr(mode + 12)
	else:
		var eol := code.find("\n", code.find("shader_type sky"))
		code = code.substr(0, eol + 1) + "render_mode use_half_res_pass, use_quarter_res_pass;\n" + code.substr(eol + 1)
	var start := code.find("void sky()")
	var body := code.find("{", start) + 1
	var at := code.rfind("COLOR = col;")
	assert(start > 0 and at > body)
	var after := at + "COLOR = col;".length()
	# (a sky shader may not return: the sky's own drawing goes in the else)
	return code.substr(0, start) + SHADER + code.substr(start, body - start) + HALF_RES \
		+ code.substr(body, at - body) + COMPOSITE + code.substr(at, after - at) + "\n\t}" + code.substr(after)


## Sets a sky material's clouds for the light now: `atmo`'s mood (or blend of
## moods, by_mood), its sun or moon, and its sky's colours.
static func apply(m: ShaderMaterial, atmo: Atmosphere, on: bool) -> void:
	m.set_shader_parameter("vc_on", 1.0 if on else 0.0)
	if not on:
		m.set_shader_parameter("flat_clouds", 1.0)
		return
	var n := noise()
	m.set_shader_parameter("vc_shape", n[0])
	m.set_shader_parameter("vc_detail", n[1])
	if _dither == null:
		_dither = load("res://assets/sky/cloud_dither.png")
	m.set_shader_parameter("vc_dither", _dither)
	m.set_shader_parameter("vc_pattern", cover(atmo.biome_img))
	var layer := Vector4.ZERO
	var density := 0.0
	for i in 4:
		layer[i] = _by_mood(atmo, i)
	density = _by_mood(atmo, 4)
	m.set_shader_parameter("vc_layer", layer)
	# over fair-weather cumulus a little of the flat layer stays, far above them:
	# thin streaks of cirrus; under a deck there is no seeing it
	m.set_shader_parameter("flat_clouds", CIRRUS * clampf(1.0 - layer.z * 3.0, 0.0, 1.0))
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
	var lit := sun_col.srgb_to_linear()
	m.set_shader_parameter("vc_light", Vector3(lit.r, lit.g, lit.b) * energy)
	var zen: Color = (d.zenith as Color).srgb_to_linear()
	var hz: Color = (d.horizon as Color).srgb_to_linear()
	# the sky's light on a cloud: the dome above its top, the duller horizon and
	# the ground under its base
	m.set_shader_parameter("vc_amb_top", Vector3(zen.r * 1.4 + hz.r * 0.6, zen.g * 1.4 + hz.g * 0.6, zen.b * 1.4 + hz.b * 0.6) * 0.5 * float(d.ambient) * 1.4)
	m.set_shader_parameter("vc_amb_base", Vector3(hz.r, hz.g, hz.b) * float(d.ambient) * 0.6)
	m.set_shader_parameter("vc_fog", atmo.env.fog_sky_affect if atmo.env and atmo.env.fog_enabled else 0.0)
	m.set_shader_parameter("vc_temporal", 1.0 if _temporal() else 0.0)
	# FL_DEBUG_VC=1..6 draws one term in place of the clouds: the cover, the shape noise and the distance where each
	# ray meets the slab, the pattern's scale, then what shows through and what is scattered
	m.set_shader_parameter("vc_debug", OS.get_environment("FL_DEBUG_VC").to_float())
	m.set_shader_parameter("vc_refine", OS.get_environment("FL_DEBUG_VC_REFINE").to_float() if OS.has_environment("FL_DEBUG_VC_REFINE") else 1.0)
	# FL_DEBUG_VC_K=a,b,c,d,e,f,g,h tries other shape and light constants (vc_shape_k, vc_lit_k)
	if OS.has_environment("FL_DEBUG_VC_K"):
		var k := OS.get_environment("FL_DEBUG_VC_K").split_floats(",")
		if k.size() >= 8:
			m.set_shader_parameter("vc_shape_k", Vector4(k[0], k[1], k[2], k[3]))
			m.set_shader_parameter("vc_lit_k", Vector4(k[4], k[5], k[6], k[7]))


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
uniform sampler2D vc_dither : filter_nearest, repeat_enable;  // blue noise, 64 x 64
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
uniform float vc_fog = 0.0;  // how much of the sky the fog replaces (Environment.fog_sky_affect)
uniform float vc_refine = 1.0;  // whether edges are marched again at full resolution
uniform vec4 vc_shape_k = vec4(0.4, 0.9, 160.0, 0.8);  // cover from, to; warp (m); erosion
uniform vec4 vc_lit_k = vec4(1.25, 0.7, 0.5, 1.0);  // sun; billows' contrast; sky light; density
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

float vc_remap(float v, float lo, float hi) {
	return (v - lo) / max(hi - lo, 1e-4);
}

// how much cloud the pattern puts over a point, 0..1: the cloud shadows' own
// pattern and drift, read where the sun's ray through this column meets the
// ground. A wide ramp, not a cut-out: the pattern says roughly where, and the
// billows of the shape volume draw the cloud's actual edge.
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
	// the same pattern read broadly: stretches of sky with little in them, and
	// others where the cumulus crowd and heap up
	c += (textureLod(vc_pattern, q.yx * cloud_shadow.w * 0.19 + vec2(0.13, 0.57), 0.0).r - 0.5) * 0.22;
	// (eased in: a faint patch of the pattern makes no cloud, not a scrap of one)
	float a = clamp(vc_remap(c, vc_shape_k.x, vc_shape_k.y), 0.0, 1.0);
	return clamp(a * a * (3.0 - 2.0 * a) + vc_layer.z, 0.0, 1.0);
}

// cloud density at p (0..1): `drift` the wind's carry. Schneider's recipe: the
// shape volume under a height profile, cut back by the cover, its edges eaten
// by the detail volume.
// (`mode` 0: the shape alone, for the light's way in; 1: in full; 2: the shape
// with room to spare, for the strides that look for cloud; `step_m`: the
// march's step out here, since what is finer than a step has to be left out of
// the cloud, or it is sampled as grain)
float vc_density_at(vec3 p, vec3 drift, int mode, float step_m) {
	float h = (p.y - vc_layer.x) / vc_layer.y;
	if (h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	vec3 q = p + drift;
	// the air is turbulent: the pattern is read a few hundred metres aside, a
	// different way at every height, so no cloud is its outline stood on end
	vec2 warp = (vec2(textureLod(vc_shape, q.zxy * vc_spans.x * 0.31 + 0.31, 0.0).r, textureLod(vc_shape, q.yzx * vc_spans.x * 0.27 + 0.67, 0.0).r) - 0.5)
		* 2.0 * vc_shape_k.z;
	float a = vc_cover(p.xz + warp);
	if (a <= 0.01) {
		return 0.0;
	}
	// cumulus: a flat base and a dome above it, steep at the cloud's edge and
	// level over its middle; a deck: flat
	float top = mix(0.8, 0.12 + 0.88 * sqrt(a * (2.0 - a)), vc_layer.w);
	// (a deck's base hangs lower where it is thick and lifts where it thins:
	// the swags and brighter gaps of a stratocumulus sky seen from below)
	float lift = (1.0 - vc_layer.w) * (1.0 - a) * 0.45;
	float grad = smoothstep(lift, lift + 0.06, h) * (1.0 - smoothstep(top * 0.6, top, h));
	if (grad <= 0.0) {
		return 0.0;
	}
	float s = textureLod(vc_shape, q * vc_spans.x, 0.0).r;
	// thin and soft at the base, dense and crisp towards the top
	float rise = mix(0.45, 1.0, clamp(h / max(top, 0.05), 0.0, 1.0));
	// (even in the thick of the cover the shape volume has its say, so a
	// cloud's surface is its billows and not the smooth swell of the pattern)
	float need = 1.0 - a * mix(0.95, 0.85, vc_layer.w);
	if (mode == 2) {
		return s * grad > need - vc_shape_k.w * 0.38 - 0.06 ? 1.0 : 0.0;
	}
	if (mode == 0) {
		return clamp(vc_remap(s * grad, need, 1.0) * 2.0, 0.0, 1.0) * rise;
	}
	if (s * grad < need - vc_shape_k.w * 0.38) {
		return 0.0;
	}
	// the detail: it bites the whole surface into small hard billows (the
	// cauliflower of a growing cumulus), and frays the base into wisps. It only
	// ever takes cloud away, so no scraps are left standing off the surface.
	vec3 dq = (q + vec3(warp.x, 0.0, warp.y) * 0.3) * vc_spans.y;
	float dn = textureLod(vc_detail, dq, 0.0).r * 0.75 + textureLod(vc_detail, dq * 2.3 + 0.37, 0.0).r * 0.25;
	dn = mix(dn, 0.5, clamp((step_m - 45.0) / 115.0, 0.0, 1.0));
	float dm = mix(1.0 - dn, dn, clamp(h * 5.0, 0.0, 1.0));
	float base = vc_remap((s - (1.0 - dm) * vc_shape_k.w) * grad, need - vc_shape_k.w * 0.38, 1.0);
	// (out where the shape alone would be clear air, only the peaks of the
	// detail are left: they fade, or they stand round the cloud as specks)
	float fringe = smoothstep(0.1, 0.3, s * grad - need + vc_shape_k.w * 0.38);
	// (a growing top has a hard edge; the base trails off)
	return clamp(base * mix(2.0, clamp(210.0 / step_m, 2.2, 10.0), clamp(h / max(top, 0.05), 0.0, 1.0)), 0.0, 1.0) * rise * fringe;
}

float vc_hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * c, 1.5);  // (x 4 pi: 1 where it scatters evenly)
}

// The clouds along direction d: what they scatter towards the eye (rgb) and
// how much of the sky behind still shows (a).
// (`lean`: the full-res march of a cloud's edge, which wants only the outline:
// how much shows through, and no light worked out at all)
vec4 vol_clouds(vec3 d, vec2 frag, bool cheap, bool lean) {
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
		float v = vc_debug < 1.5 ? vc_cover(pd.xz) : (vc_debug < 2.5 ? textureLod(vc_shape, (pd + vec3(offd.x, 0.0, offd.y)) * vc_spans.x, 0.0).r : (vc_debug < 3.5 ? t0 / 20000.0 : cloud_shadow.w * 4608.0));
		return vec4(vec3(v), 0.0);
	}
	// Long strides through clear air, on the cheap density; at the first cloud a
	// step back and short ones, until the ray has been clear of it a while
	// (Schneider 2015). The short step grows with distance, as the detail shrinks.
	int n = cheap ? 14 : 128;
	float t_end = min(t1, t0 + 22000.0);
	float fine_step = cheap ? (t_end - t0) / 14.0 : clamp(t0 * 0.009, 18.0, 160.0) * (lean ? 1.5 : 1.0);
	float stride = cheap ? fine_step : fine_step * 3.0;
	// Where along its step each ray starts: blue noise, so neighbouring rays
	// start as far apart as can be and the grain left in the picture is fine and
	// even, with no rows or weave in it; moved on every frame when FSR 2 or TAA
	// will average the frames.
	float dither = fract(textureLod(vc_dither, (floor(frag) + 0.5) / 64.0, 0.0).r + vc_eye.w * 0.61803399 * vc_temporal);
	vec3 ro = vec3(vc_eye.x, e, vc_eye.z);
	vec2 off = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
	vec3 drift = vec3(off.x, 0.0, off.y);
	vec3 L = normalize(vc_light_dir);
	float cosl = dot(d, L);
	// forward scatter round the sun (the silver lining) and a little back
	float ph[3];
	float gk = 1.0;
	for (int k = 0; k < 3; k++) {
		ph[k] = mix(vc_hg(cosl, -0.2 * gk), vc_hg(cosl, 0.75 * gk), 0.5);
		gk *= 0.5;
	}
	float curve = (1.0 - mu * mu) / (2.0 * VC_EARTH);
	float light_step = thick * (cheap ? 0.16 : 0.045);
	vec3 S = vec3(0.0);
	float T = 1.0;
	float t = t0 + dither * stride;
	bool inside = cheap;
	int clear = 0;
	for (int i = 0; i < n; i++) {
		if (t > t_end) {
			break;
		}
		vec3 p = ro + d * t;
		p.y = e + t * mu + t * t * curve;
		if (!inside) {
			if (vc_density_at(p, drift, cheap ? 0 : 2, fine_step) > 0.0) {
				inside = true;
				clear = 0;
				t -= stride - fine_step;
			} else {
				t += stride;
			}
			continue;
		}
		float dt = fine_step;
		t += dt;
		float den = vc_density_at(p, drift, cheap ? 0 : 1, fine_step);
		if (den <= 0.002) {
			clear++;
			if (clear > 5 && !cheap) {
				inside = false;
			}
			continue;
		}
		clear = 0;
		float h = (p.y - base) / thick;
		float sigma = den * vc_density * vc_lit_k.w;
		if (lean) {
			T *= exp(-sigma * dt);
			if (T < 0.01) {
				T = 0.0;
				break;
			}
			continue;
		}
		// the sunlight left after its way in through the cloud towards p
		float od = 0.0;
		float ls = light_step;
		float lt = 0.0;
		int nl = cheap ? 3 : 5;
		for (int j = 0; j < nl; j++) {
			lt += ls;
			// (the nearest in full: the billows shade one another)
			od += vc_density_at(p + L * (lt - ls * 0.5), drift, j < 2 && !cheap ? 1 : 0, fine_step) * ls;
			ls *= cheap ? 1.6 : 1.9;
		}
		od *= vc_density * vc_lit_k.w;
		// single scattering and the octaves of light scattered over and over
		float sun = 0.0;
		float ak = 1.0;
		float bk = 1.0;
		for (int k = 0; k < 3; k++) {
			sun += ak * exp(-bk * od) * ph[k];
			ak *= 0.6;
			bk *= 0.5;
		}
		// light gathers in the body of a cloud and leaks from its thin edges and
		// creases: the round billows stand out bright with dark folds between
		// (Schneider 2017's in-scatter probability), more so towards the top
		float gather = 0.05 + pow(den, mix(0.5, 1.6, clamp((h - 0.2) / 0.6, 0.0, 1.0)));
		// (seen against the light; a cloud lit from behind the eye is bright to its skin)
		sun *= mix(1.0, min(gather * 1.6, 1.2), vc_lit_k.y * smoothstep(-0.3, 0.7, cosl));
		// (and little of it finds the very base of a cloud)
		sun *= 0.35 + 0.65 * smoothstep(0.02, 0.22, h);
		// the sky lights the top and sides; little reaches the flat base but
		// what the ground throws back
		float open = exp(-od * 0.5);
		vec3 amb = mix(vc_amb_base, vc_amb_top * (0.35 + 0.65 * open), smoothstep(0.0, 0.7, h));
		vec3 lum = (vc_light * sun * vc_lit_k.x + amb * vc_lit_k.z) * sigma;
		float tr = exp(-sigma * dt);
		S += T * (lum - lum * tr) / max(sigma, 1e-7);
		T *= tr;
		if (T < 0.01) {
			T = 0.0;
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

## The half-res pass: only the clouds (the sky behind is drawn at full res).
const HALF_RES := """
	if (AT_QUARTER_RES_PASS) {
		// (black: what comes back is the fog the engine lays over every pass's
		// output, the half-res one's too; see where the clouds are laid on)
		COLOR = vec3(0.0);
		ALPHA = 1.0;
	} else if (AT_HALF_RES_PASS) {
		vec4 vcq = AT_CUBEMAP_PASS ? vec4(0.0, 0.0, 0.0, 1.0) : vol_clouds(normalize(EYEDIR), FRAGCOORD.xy, false, false);
		COLOR = vcq.rgb;
		ALPHA = vcq.a;
	} else {
"""

## The full-res pass lays the clouds over the sky: the view's from the half-res
## pass, the lighting map's marched coarsely here (it is small).
const COMPOSITE := """if (vc_on > 0.0) {
		vec4 vcf;
		if (AT_CUBEMAP_PASS) {
			vcf = vol_clouds(normalize(EYEDIR), FRAGCOORD.xy, true, false);
		} else {
			vcf = HALF_RES_COLOR;
			// The engine fogs the half-res pass's output as if it were the sky, and
			// then the finished sky again: the clouds, and the clear sky between
			// them, would be fogged twice. The quarter-res pass draws black, so it
			// holds just that fog: taken off, and the share of the clouds' light
			// the fog replaced given back.
			vcf.rgb = max(vcf.rgb - QUARTER_RES_COLOR.rgb, vec3(0.0)) / max(1.0 - vc_fog, 0.05);
			// a cloud's edge, and the thin stuff trailing from it, is where half
			// resolution shows (a soft, stepped outline): there the ray is marched
			// again for this very pixel, for how much cloud it meets. The cloud's
			// colour there stays the half-res pass's, which varies slowly; only the
			// outline is sharp. Clear sky and the solid body of a cloud, most of the
			// picture, keep the half-res answer.
			float edge = min(clamp(vcf.a * (1.0 - vcf.a) * 40.0 - 1.0, 0.0, 1.0) * vc_refine + max(vc_refine - 1.0, 0.0), 1.0);
			if (edge > 0.0) {
				float through = vol_clouds(normalize(EYEDIR), FRAGCOORD.xy, false, true).a;
				vcf = mix(vcf, vec4(vcf.rgb / max(1.0 - vcf.a, 0.02) * (1.0 - through), through), edge);
			}
		}
		col = col * vcf.a + vcf.rgb;
	}
	"""
