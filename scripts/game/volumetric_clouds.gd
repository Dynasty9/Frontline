class_name VolumetricClouds
extends RefCounted
## Clouds with depth (Settings > Lighting & Look > Volumetric clouds): cumulus
## heaped up out of the battle's cloud pattern, their sunlit tops bright, their
## bases dark, a silver rim round the ones in front of the sun, and the low sun
## of golden hour and dusk colouring them; under rain a dark, ragged deck. One
## sky holds several kinds: heaped cumulus, the odd one towering, sheets of
## stratocumulus in another quarter, and far above them a mackerel field of
## altocumulus and streaks of cirrus (HIGH).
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
## The march is what clouds cost, and it is not done for the view: it is done
## for a map of the whole sky (CloudDome), a strip of it a frame, and the sky
## shader only reads that map, turned for where the eye and the wind have got
## to since it was drawn (SKY). About half a millisecond a frame with the sky in view,
## under 0.1 with none, at any screen size. Within the march: long strides
## through clear air and short steps in cloud, and a dithered start along each
## ray hiding the steps. The sky's reading goes into the painted and the
## physical sky alike (inject); nothing is drawn in the browser (supported()).

## The slab of low cloud by mood: [base (m: the level the rising air condenses
## at, low in the damp of dawn and rain, highest late in a dry afternoon),
## thickness (m), fill (how much of the sky is cloud whatever the pattern says:
## a deck), cumulus (1: heaped, tallest where thickest; 0: sheets. The sun's
## heat makes cumulus, so they peak in the afternoon, flatten into
## stratocumulus towards dusk and are gone by night), density (per metre at
## full), variety (how far the kind of cloud changes across the sky, from
## sheets of stratocumulus in one quarter to heaped cumulus in another), towers
## (how far the odd cumulus breaks through the lid the rest stop under, and so
## how low that lid lies in the slab), streets (how far the cumulus line up
## along the wind)].
const LAYERS := {
	"day": [1300.0, 1250.0, 0.0, 0.85, 0.07, 0.5, 0.85, 0.7],
	"golden": [1500.0, 1000.0, 0.0, 0.72, 0.07, 0.6, 0.5, 0.5],
	"dawn": [900.0, 650.0, 0.0, 0.15, 0.06, 0.2, 0.0, 0.0],
	"dusk": [1600.0, 750.0, 0.0, 0.42, 0.06, 0.7, 0.2, 0.2],
	"hazy": [1700.0, 600.0, 0.05, 0.6, 0.03, 0.3, 0.0, 0.3],
	"night": [1400.0, 800.0, 0.0, 0.2, 0.04, 0.45, 0.0, 0.0],
	"overcast": [1000.0, 1300.0, 0.52, 0.3, 0.03, 0.3, 0.0, 0.0],
	"rain": [800.0, 1500.0, 0.45, 0.35, 0.035, 0.3, 0.0, 0.0],
	"rain_dusk": [800.0, 1500.0, 0.45, 0.35, 0.035, 0.3, 0.0, 0.0],
	"rain_night": [800.0, 1500.0, 0.45, 0.35, 0.035, 0.3, 0.0, 0.0],
	"snow": [900.0, 1400.0, 0.56, 0.25, 0.03, 0.3, 0.0, 0.0],
}
## The flat layers far above them by mood: [cirrus (how much of the sky its
## streaks of ice take, at 9 km, once well into the coming weather), middle
## cloud (the same for altocumulus, at 4.5 km), sheet (0: the middle cloud is a
## field of small puffs, a mackerel sky; 1: one grey sheet, altostratus, as
## over a deck of rain cloud), veil (a thin even haze of cirrostratus under the
## streaks), front (how far into the coming weather the battle is, vc_system:
## a fine day has it far off, upwind and low in the sky; rain is under it)].
const HIGH := {
	"day": [0.55, 0.5, 0.0, 0.0, 0.2],
	"golden": [0.6, 0.6, 0.1, 0.0, 0.25],
	"dawn": [0.55, 0.6, 0.2, 0.05, 0.3],
	"dusk": [0.65, 0.7, 0.15, 0.0, 0.35],
	"hazy": [0.5, 0.4, 0.5, 0.3, 0.6],
	"night": [0.35, 0.5, 0.2, 0.0, 0.25],
	"overcast": [0.0, 0.85, 1.0, 0.0, 2.0],
	"rain": [0.0, 0.95, 1.0, 0.0, 2.0],
	"rain_dusk": [0.0, 0.95, 1.0, 0.0, 2.0],
	"rain_night": [0.0, 0.95, 1.0, 0.0, 2.0],
	"snow": [0.0, 0.9, 1.0, 0.0, 2.0],
}
## Over how many metres upwind the coming weather runs its whole order, from
## clear air to the grey sheet (vc_system).
const FRONT_SPAN := 30000.0
## How far apart the streets of cumulus stand (m), and how far a cloud's top
## is carried downwind of its base (m, over the whole slab).
const STREETS := 3200.0
const LEAN := 260.0
## The heights of the two (m), and how wide a tile of each's pattern is spread
## (m: made to divide the low cloud's tile, so the drift wraps with no seam).
const CIRRUS_AT := 9000.0
const ALTO_AT := 4500.0
const CIRRUS_SPAN := 16000.0
const ALTO_SPAN := 8000.0
## How strongly the sun lights the cloud, as against the sky's light, by mood:
## under a deck the sunlight that reaches the cloud is already the deck's.
const SUN_GAIN := {"overcast": 0.6, "rain": 0.45, "rain_dusk": 0.45, "snow": 0.55, "night": 0.3, "rain_night": 0.3}
## How much wider the cloud pattern (and so the shadows) is spread while these
## clouds are drawn (CloudShadow.set_spread).
const SPREAD := 3.5
## How strongly the sun lights the high layers by mood: the night's is the moon.
const HIGH_GAIN := {"night": 0.5, "rain_night": 0.2, "overcast": 0.45, "rain": 0.3, "rain_dusk": 0.3, "snow": 0.45}
## Where in the slab, from its base up, the clouds are taken to lie when the
## sky reads the dome from somewhere the eye has moved on to (SKY).
const REF := 0.3
## The shape volume spans about this many metres, the detail this many: each
## made to divide the cloud pattern's own tile (MapDims.BIOME *
## CloudShadow.STRETCH * SPREAD) a whole number of times, so the drift wraps
## round with no seam.
const SHAPE_SPAN := 2880.0
const DETAIL_SPAN := 360.0

static var _shape: Texture3D
static var _detail: Texture3D
static var _dither: Texture2D
static var _high: ImageTexture
static var _dome_shader: Shader
static var _shaders := {}  # a sky's own Shader -> its copy with the clouds
static var _cover_of: Image  # the pattern the cover below was made from
static var _cover: ImageTexture


## Whether the renderer can draw them: Forward+ or Mobile, not the browser's
## Compatibility renderer, which keeps the painted clouds.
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
	var start := code.find("void sky()")
	var at := code.rfind("COLOR = col;")
	assert(start > 0 and at > start)
	return code.substr(0, start) + COMMON + SKY + code.substr(start, at - start) + COMPOSITE + code.substr(at)


## The shader the dome is drawn with (CloudDome): the march.
static func dome_shader() -> Shader:
	if _dome_shader == null:
		_dome_shader = Shader.new()
		_dome_shader.code = "shader_type canvas_item;\nrender_mode blend_disabled, unshaded;\n" + COMMON + SHADER + DOME
	return _dome_shader


## Sets a sky material to show the clouds `dome` holds, or none.
static func apply(m: ShaderMaterial, atmo: Atmosphere, dome: CloudDome) -> void:
	m.set_shader_parameter("vc_on", 1.0 if dome else 0.0)
	if dome == null:
		m.set_shader_parameter("flat_clouds", 1.0)
		return
	m.set_shader_parameter("vc_dome", dome.get_texture())
	var base := _by_mood(atmo, 0)
	m.set_shader_parameter("vc_ref", Vector2(base + _by_mood(atmo, 1) * REF * (1.0 - 0.45 * _by_mood(atmo, 6)), base))
	# the sky's own flat layer gives way to the layers drawn here
	m.set_shader_parameter("flat_clouds", 0.0)
	if _high == null:
		var img := (load("res://assets/sky/cloud_high.png") as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		img.generate_mipmaps()
		_high = ImageTexture.create_from_image(img)
	m.set_shader_parameter("vc_high", _high)
	var high := Vector4.ZERO
	for i in 4:
		high[i] = _by_mood(atmo, i, HIGH)
	m.set_shader_parameter("vc_high_k", high)
	m.set_shader_parameter("vc_front", _by_mood(atmo, 4, HIGH))
	m.set_shader_parameter("vc_wind", Vector2(Fires.WIND.x, Fires.WIND.z).normalized())
	var tile := float(MapDims.BIOME) * CloudShadow.STRETCH * SPREAD
	m.set_shader_parameter("vc_high_spans", Vector2(maxf(roundf(tile / CIRRUS_SPAN), 1.0), maxf(roundf(tile / ALTO_SPAN), 1.0)) / tile)
	var to_sun := _to_sun(atmo)
	m.set_shader_parameter("vc_sun", to_sun)
	var d: Dictionary = atmo._d
	var lit := (d.sun as Color).srgb_to_linear()
	# up there the sun is above every deck, and still shining when it has left
	# the ground: the high cloud is the brightest thing in a sunset
	var low_sun := 1.0 - smoothstep(0.04, 0.4, to_sun.y)
	m.set_shader_parameter("vc_high_sun", Vector3(lit.r, lit.g, lit.b) * float(d.energy) * atmo.by_mood(HIGH_GAIN, 1.0) * (1.0 + 1.2 * low_sun))
	var zen: Color = (d.zenith as Color).srgb_to_linear()
	var hz: Color = (d.horizon as Color).srgb_to_linear()
	m.set_shader_parameter("vc_high_amb", Vector3(zen.r + hz.r, zen.g + hz.g, zen.b + hz.b) * 0.5 * float(d.ambient))


## What the march is given for the light now: `atmo`'s mood (or blend of moods,
## by_mood), its sun or moon, and its sky's colours.
static func params(atmo: Atmosphere) -> Dictionary:
	var p := {}
	var n := noise()
	p.vc_shape = n[0]
	p.vc_detail = n[1]
	if _dither == null:
		_dither = load("res://assets/sky/cloud_dither.png")
	p.vc_dither = _dither
	p.vc_pattern = cover(atmo.biome_img)
	var layer := Vector4.ZERO
	for i in 4:
		layer[i] = _by_mood(atmo, i)
	p.vc_layer = layer
	p.vc_density = _by_mood(atmo, 4)
	p.vc_kind = Vector2(_by_mood(atmo, 5), _by_mood(atmo, 6))
	p.vc_air = Vector4(_by_mood(atmo, 7), LEAN, _by_mood(atmo, 4, HIGH), 0.0)
	p.vc_wind = Vector2(Fires.WIND.x, Fires.WIND.z).normalized()
	var tile := float(MapDims.BIOME) * CloudShadow.STRETCH * SPREAD
	p.vc_spans = Vector2(maxf(roundf(tile / SHAPE_SPAN), 1.0), maxf(roundf(tile / DETAIL_SPAN), 1.0)) / tile
	var to_sun := _to_sun(atmo)
	p.vc_light_dir = to_sun
	# the column of cloud over the patch of ground it shades: the pattern is
	# read where the sun's ray through the slab's middle comes down
	var mid := layer.x + layer.y * 0.4
	p.vc_shift = Vector2(to_sun.x, to_sun.z) / maxf(to_sun.y, 0.12) * mid
	var d: Dictionary = atmo._d
	var sun_col: Color = d.sun
	var energy := float(d.energy) * atmo.by_mood(SUN_GAIN, 1.0)
	var lit := sun_col.srgb_to_linear()
	p.vc_light = Vector3(lit.r, lit.g, lit.b) * energy
	var zen: Color = (d.zenith as Color).srgb_to_linear()
	var hz: Color = (d.horizon as Color).srgb_to_linear()
	# the sky's light on a cloud: the dome above its top, the duller horizon and
	# the ground under its base
	p.vc_amb_top = Vector3(zen.r * 1.4 + hz.r * 0.6, zen.g * 1.4 + hz.g * 0.6, zen.b * 1.4 + hz.b * 0.6) * 0.5 * float(d.ambient) * 1.4
	p.vc_amb_base = Vector3(hz.r, hz.g, hz.b) * float(d.ambient) * 0.6
	# FL_DEBUG_VC=1..6 draws one term in place of the clouds: the cover, the shape noise and the distance where each
	# ray meets the slab, the pattern's scale, then what shows through and what is scattered
	p.vc_debug = OS.get_environment("FL_DEBUG_VC").to_float()
	# FL_DEBUG_VC_K=a,b,c,d,e,f,g,h tries other shape and light constants (vc_shape_k, vc_lit_k)
	if OS.has_environment("FL_DEBUG_VC_K"):
		var k := OS.get_environment("FL_DEBUG_VC_K").split_floats(",")
		if k.size() >= 8:
			p.vc_shape_k = Vector4(k[0], k[1], k[2], k[3])
			p.vc_lit_k = Vector4(k[4], k[5], k[6], k[7])
	return p


static func _to_sun(atmo: Atmosphere) -> Vector3:
	if atmo.sun == null:
		return Vector3.UP
	return (atmo.sun.global_transform.basis if atmo.sun.is_inside_tree() else atmo.sun.basis).z.normalized()


## FL_DEBUG_VC_ONLY=cumulus|sheet|cirrus|veil|alto|altostratus draws one
## kind of cloud alone over the whole sky, whatever the mood: [LAYERS entries,
## HIGH entries] to put in the mood's place, by index.
const ONLY := {
	"cumulus": [{2: 0.0, 3: 1.0, 5: 0.0, 6: 0.85}, {0: 0.0, 1: 0.0, 3: 0.0, 4: 0.0}],
	"sheet": [{2: 0.0, 3: 0.0, 5: 0.0, 6: 0.5, 7: 0.0}, {0: 0.0, 1: 0.0, 3: 0.0, 4: 0.0}],
	"cirrus": [{2: -1.0}, {0: 0.6, 1: 0.0, 3: 0.0, 4: 0.4}],
	"veil": [{2: -1.0}, {0: 0.6, 1: 0.0, 3: 0.3, 4: 1.0}],
	"alto": [{2: -1.0}, {0: 0.0, 1: 0.7, 2: 0.0, 4: 0.75}],
	"altostratus": [{2: -1.0}, {0: 0.0, 1: 0.9, 2: 1.0, 4: 2.0}],
}


static func _by_mood(atmo: Atmosphere, i: int, table: Dictionary = LAYERS) -> float:
	if OS.has_environment("FL_DEBUG_VC_ONLY"):
		var only: Array = ONLY.get(OS.get_environment("FL_DEBUG_VC_ONLY"), [{}, {}])
		var put: Dictionary = only[1 if table == HIGH else 0]
		if put.has(i):
			return float(put[i])
	var v := 0.0
	var w := atmo.weights if not atmo.weights.is_empty() else {atmo.mood: 1.0}
	for k in w:
		v += float(w[k]) * float((table.get(k, table.golden) as Array)[i])
	return v


## The eye, for the sky's reading of the dome (a global, so moving the camera
## doesn't make the sky's lighting be worked out again every frame).
static func set_eye(pos: Vector3) -> void:
	RenderingServer.global_shader_parameter_set("vc_eye", Vector4(pos.x, pos.y, pos.z, 0.0))


## What the march and the sky's reading of it share: the round earth, and the
## dome's map. The dome is the sky above the eye unfolded onto a square (half an
## octahedron: the zenith at the middle, the horizon round the edge, every part
## of the sky given much the same share of it), and reaches a little under the
## horizon, for an eye on a hill.
const COMMON := """
const float VC_EARTH = 6360000.0;
const float VC_SIZE = %d.0;
const float VC_UNDER = 0.03;

// how far along a ray from height e (rising mu) to height h above a round earth
float vc_shell(float e, float mu, float h) {
	float b = (VC_EARTH + e) * mu;
	float c = (h - e) * (2.0 * VC_EARTH + h + e);
	float s = sqrt(max(b * b + c, 0.0));
	return c / max(b + s, 1e-3);  // (-b + s, without the cancellation)
}

// Weather comes as a system, not as a scatter of layers: warm air riding up a
// shallow wedge of cold, so its cloud arrives in order, highest first. Streaks
// of cirrus far ahead, then a veil of cirrostratus whitening the sky, then
// altocumulus and the grey sheet of altostratus, each lower and thicker than
// the last, and the rain cloud behind them all. This is how far into that
// order the sky over a point is (0: clear air ahead of it; 1: under the grey
// sheet): `front` over the battle, and further in upwind, where it comes from.
// (The real wedge takes hundreds of kilometres over it; this one a few tens,
// so that one sky shows the order.)
const float VC_FRONT = %.1f;
const float VC_STREETS = %.1f;
float vc_system(vec2 xz, vec2 wind, float front) {
	return front - dot(xz, wind) / VC_FRONT;
}
""" % [CloudDome.SIZE, FRONT_SPAN, STREETS]

const SHADER := """
// --- volumetric clouds (VolumetricClouds) ---
uniform sampler3D vc_shape : filter_linear, repeat_enable;
uniform sampler3D vc_detail : filter_linear, repeat_enable;
uniform sampler2D vc_pattern : filter_linear, repeat_enable;  // the cloud shadows' pattern, softened (cover())
uniform sampler2D vc_dither : filter_nearest, repeat_enable;  // blue noise, 64 x 64
uniform vec4 vc_layer = vec4(1400.0, 1500.0, 0.0, 1.0);  // base, thickness (m), fill, cumulus
uniform float vc_density = 0.04;
uniform vec2 vc_kind = vec2(0.0);  // variety, towers
uniform vec4 vc_air = vec4(0.0);  // streets; how far a cloud's top leans downwind (m); how far into the coming weather (vc_system)
uniform vec2 vc_wind = vec2(1.0, 0.0);  // the way the wind blows
uniform vec3 vc_light_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 vc_light = vec3(2.0);
uniform vec3 vc_amb_top = vec3(0.4);
uniform vec3 vc_amb_base = vec3(0.2);
uniform vec2 vc_shift = vec2(0.0);
uniform float vc_debug = 0.0;
uniform vec4 vc_shape_k = vec4(0.4, 0.9, 160.0, 0.8);  // cover from, to; warp (m); erosion
uniform vec4 vc_lit_k = vec4(1.25, 0.7, 0.5, 1.0);  // sun; billows' contrast; sky light; density
uniform vec2 vc_spans = vec2(0.000434, 0.00347);  // the shape and detail volumes a metre
uniform vec4 vc_eye;  // the eye this drawing of the dome is from
uniform vec4 cloud_shadow;  // the drift it is at (CloudShadow's own global, as it stood: strength, drift, scale)

float vc_remap(float v, float lo, float hi) {
	return (v - lo) / max(hi - lo, 1e-4);
}

// The weather over a point. x: how much cloud the pattern puts there, 0..1: the
// cloud shadows' own pattern and drift, read where the sun's ray through this
// column meets the ground. A wide ramp, not a cut-out: the pattern says roughly
// where, and the billows of the shape volume draw the cloud's actual edge.
// y: the kind of cloud, from a flat sheet (0) to heaped cumulus (1). z: how
// much of the slab's height the cloud here may stand to.
vec3 vc_weather(vec2 xz) {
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
	float broad = textureLod(vc_pattern, q.yx * cloud_shadow.w * 0.19 + vec2(0.13, 0.57), 0.0).r;
	c += (broad - 0.5) * 0.22;
	// One sky holds more than one kind of cloud. Read broader still, the
	// pattern says which: some quarters of the sky are sheets of stratocumulus,
	// flat and spread wide, others heaped cumulus standing apart.
	float kn = smoothstep(0.38, 0.62, textureLod(vc_pattern, q * cloud_shadow.w * 0.083 + vec2(0.71, 0.29), 0.0).r);
	// Cumulus is the sun's work: thermals off warm ground. Towards the weather
	// coming on, under its thickening shield of high cloud, the ground is in
	// shade: fewer of them there, and flatter.
	float shade = smoothstep(0.55, 1.0, vc_system(xz, vc_wind, vc_air.z)) * (1.0 - smoothstep(0.0, 0.3, vc_layer.z));
	float kind = clamp(vc_layer.w + (kn - 0.5) * 2.0 * vc_kind.x - 0.4 * shade, 0.0, 1.0);
	// In a wind the thermals line up in rolls along it, and the cumulus stand in
	// streets over the rising side of each, some three kilometres apart (twice
	// or more the depth of the air they stir), with clear lanes between. (They
	// lie along the wind, so the drift carries each street down its own length.)
	c += sin(dot(q, vec2(-vc_wind.y, vc_wind.x)) * (6.2832 / VC_STREETS) + broad * 5.0) * 0.09 * vc_air.x * kind - 0.15 * shade;
	// and among the cumulus the odd one towers (congestus), the rest keeping
	// to the lower part of the slab
	float tower = smoothstep(0.54, 0.7, textureLod(vc_pattern, q.yx * cloud_shadow.w * 0.23 + vec2(0.37, 0.11), 0.0).r) * kind;
	float stand = 1.0 - 0.45 * vc_kind.y * (1.0 - tower);
	// (a sheet is cloud that has spread out under the lid: it takes most of its
	// stretch of sky, with gaps, where cumulus take a quarter of theirs)
	c += (1.0 - smoothstep(0.47, 0.53, kind)) * 0.3 + tower * vc_kind.y * 0.08;
	// (a sheet ends in clear air: there is a lane of sky between it and the
	// cumulus beyond, not one kind of cloud turning into the other)
	c -= 0.5 * (1.0 - smoothstep(0.03, 0.13, abs(kind - 0.5)));
	// (eased in: a faint patch of the pattern makes no cloud, not a scrap of one)
	float a = clamp(vc_remap(c, vc_shape_k.x, vc_shape_k.y), 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	// (and a cumulus too small to hold together against the dry air round it is
	// gone in a minute: the sky between the clouds is clean, not full of crumbs)
	a = max(a - 0.1 * kind, 0.0) / (1.0 - 0.1 * kind);
	return vec3(clamp(a + vc_layer.z, 0.0, 1.0), kind, stand);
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
	// (and the wind is stronger aloft: a cloud's top is carried on ahead of its base)
	vec3 wx = vc_weather(p.xz + warp - vc_wind * (h * vc_air.y));
	float a = wx.x;
	if (a <= 0.01) {
		return 0.0;
	}
	// Every cumulus starts at the one level where the rising air cools to its dew
	// point: flat bases all at the slab's floor, and a dome above, steep at the
	// cloud's edge and level over its middle. Most stop at the lid of warmer air
	// over the day's stirred layer (wx.z); a tower is one that broke through.
	float top_cu = (0.12 + 0.88 * sqrt(a * (2.0 - a))) * wx.z;
	float g_cu = smoothstep(0.0, 0.06, h) * (1.0 - smoothstep(top_cu * 0.6, top_cu, h)) * smoothstep(0.47, 0.53, wx.y);
	// Stratocumulus is what gathers under that lid: a sheet a few hundred metres
	// thick with its top at the lid, well above the cumulus bases. (Its base hangs lower where it is
	// thick and lifts where it thins: the swags and brighter gaps seen from
	// below.) A deck of rain cloud has no such lid and fills the slab.
	float deck = smoothstep(0.0, 0.3, vc_layer.z);
	// (the lid is one level over the whole sky, whatever towers break through it)
	float lid = 1.0 - 0.45 * vc_kind.y;
	float sc_top = mix(0.95, 0.8, deck) * lid;
	float sc_base = mix(0.5 + 0.2 * (1.0 - a), (1.0 - a) * 0.45, deck) * lid;
	float g_sc = smoothstep(sc_base, sc_base + mix(0.14, 0.06, deck), h) * (1.0 - smoothstep(mix(sc_base, sc_top, 0.5), sc_top, h)) * (1.0 - smoothstep(0.47, 0.53, wx.y));
	float grad = max(g_cu, g_sc);
	if (grad <= 0.0) {
		return 0.0;
	}
	// (which of the two this is a part of: its own floor and top)
	float lo = g_cu >= g_sc ? 0.0 : sc_base;
	float top = g_cu >= g_sc ? top_cu : sc_top;
	float up = clamp((h - lo) / max(top - lo, 0.05), 0.0, 1.0);
	float s = textureLod(vc_shape, q * vc_spans.x, 0.0).r;
	// thin and soft at the base, dense and crisp towards the top
	float rise = mix(0.45, 1.0, up);
	// (even in the thick of the cover the shape volume has its say, so a
	// cloud's surface is its billows and not the smooth swell of the pattern)
	float need = 1.0 - a * mix(0.95, 0.85, wx.y);
	// (a sheet is never one slab: the air under the lid turns over in cells a
	// kilometre or so across, cloud where it rises and a crack of light where it
	// sinks, so however much cloud the pattern asks for the shape volume still
	// parts it into rounded masses)
	if (g_sc > g_cu) {
		need = max(need, 0.4);
	}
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
	float dm = mix(1.0 - dn, dn, clamp((h - lo) * 5.0, 0.0, 1.0));
	float base = vc_remap((s - (1.0 - dm) * vc_shape_k.w) * grad, need - vc_shape_k.w * 0.38, 1.0);
	// (out where the shape alone would be clear air, only the peaks of the
	// detail are left: they fade, or they stand round the cloud as specks)
	float fringe = smoothstep(0.1, 0.3, s * grad - need + vc_shape_k.w * 0.38);
	// (a growing top has a hard edge; the base trails off)
	return clamp(base * mix(2.0, clamp(210.0 / step_m, 2.2, 10.0), up), 0.0, 1.0) * rise * fringe;
}

float vc_hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * c, 1.5);  // (x 4 pi: 1 where it scatters evenly)
}

// The clouds along direction d: what they scatter towards the eye (rgb) and
// how much of the sky behind still shows (a).
vec4 vol_clouds(vec3 d, vec2 frag) {
	if (d.y < -0.012) {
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
		float v = vc_debug < 1.5 ? vc_weather(pd.xz).x : (vc_debug < 2.5 ? textureLod(vc_shape, (pd + vec3(offd.x, 0.0, offd.y)) * vc_spans.x, 0.0).r : (vc_debug < 3.5 ? t0 / 20000.0 : cloud_shadow.w * 4608.0));
		return vec4(vec3(v), 0.0);
	}
	// Long strides through clear air, on the cheap density; at the first cloud a
	// step back and short ones, until the ray has been clear of it a while
	// (Schneider 2015). The short step grows with distance, as the detail shrinks.
	int n = 128;
	float t_end = min(t1, t0 + 22000.0);
	float fine_step = clamp(t0 * 0.009, 18.0, 160.0);
	float stride = fine_step * 3.0;
	// Where along its step each ray starts: blue noise, so neighbouring rays
	// start as far apart as can be and the grain left in the picture is fine and
	// even, with no rows or weave in it.
	float dither = textureLod(vc_dither, (floor(frag) + 0.5) / 64.0, 0.0).r;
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
	float light_step = thick * 0.045;
	vec3 S = vec3(0.0);
	float T = 1.0;
	float t = t0 + dither * stride;
	bool inside = false;
	int clear = 0;
	for (int i = 0; i < n; i++) {
		if (t > t_end) {
			break;
		}
		vec3 p = ro + d * t;
		p.y = e + t * mu + t * t * curve;
		if (!inside) {
			if (vc_density_at(p, drift, 2, fine_step) > 0.0) {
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
		float den = vc_density_at(p, drift, 1, fine_step);
		if (den <= 0.002) {
			clear++;
			if (clear > 5) {
				inside = false;
			}
			continue;
		}
		clear = 0;
		float h = (p.y - base) / thick;
		float sigma = den * vc_density * vc_lit_k.w;
		// the sunlight left after its way in through the cloud towards p
		float od = 0.0;
		float ls = light_step;
		float lt = 0.0;
		for (int j = 0; j < 5; j++) {
			lt += ls;
			// (the nearest in full: the billows shade one another)
			od += vc_density_at(p + L * (lt - ls * 0.5), drift, j < 2 ? 1 : 0, fine_step) * ls;
			ls *= 1.9;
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

## The dome's drawing: each texel its direction, marched.
const DOME := """
void fragment() {
	vec2 px = FRAGCOORD.xy;
	vec2 uv = vec2(px.x, px.y - floor(px.y / VC_SIZE) * VC_SIZE) / VC_SIZE;
	vec2 o = uv * 2.0 - 1.0;
	vec2 f = vec2(o.x + o.y, o.x - o.y) * 0.5;
	vec3 w = normalize(vec3(f.x, 1.0 - abs(f.x) - abs(f.y), f.y));
	vec3 d = w * (VC_UNDER * w.y + sqrt(VC_UNDER * VC_UNDER * (w.y * w.y - 1.0) + 1.0)) - vec3(0.0, VC_UNDER, 0.0);
	COLOR = vol_clouds(d, px);
}
"""

## The sky's reading of the dome. The dome was drawn a moment ago, from where
## the eye was then and with the wind's carry of then: each ray of the view is
## followed to where it meets the clouds (taken to lie on one level, a little
## above their base), and the dome is read in the direction that spot lay in
## when it was drawn. So the clouds slide past a moving eye and drift on the
## wind every frame, though they are drawn afresh only every so often.
const SKY := """
// --- volumetric clouds (VolumetricClouds) ---
uniform sampler2D vc_dome : filter_linear, repeat_disable;
uniform float vc_on = 0.0;
uniform vec2 vc_ref = vec2(1600.0, 1400.0);  // the level the clouds are taken to lie on between drawings; their base
uniform sampler2D vc_high : filter_linear_mipmap, repeat_enable;  // r: cirrus; g: altocumulus; b: where either lies
uniform vec4 vc_high_k = vec4(0.0);  // how much cirrus, how much middle cloud, how far that is one sheet, the veil
uniform vec2 vc_high_spans = vec2(0.0000625, 0.000125);  // their patterns a metre
uniform float vc_front = 0.0;  // how far into the coming weather the battle is (vc_system)
uniform vec2 vc_wind = vec2(1.0, 0.0);  // the way the wind blows
uniform vec3 vc_sun = vec3(0.0, 1.0, 0.0);
uniform vec3 vc_high_sun = vec3(2.0);
uniform vec3 vc_high_amb = vec3(0.4);
global uniform vec4 cloud_shadow;  // (CloudShadow: strength, drift, scale)
global uniform vec4 vc_eye;  // the camera
global uniform vec4 vc_dome_from;  // the eye the dome was drawn from; which half of the map holds it
global uniform vec4 vc_dome_wind;  // the drift it was drawn at

// The clouds along direction d: what they scatter towards the eye (rgb) and
// how much of the sky behind still shows (a).
vec4 vc_clouds(vec3 d) {
	if (vc_on <= 0.0 || d.y < -0.012 || vc_dome_wind.w < 0.5) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float e = min(vc_eye.y, vc_ref.y - 30.0);
	float t = vc_shell(e, d.y, vc_ref.x);
	// (the drift wraps round the pattern's tile: the short way)
	vec2 blown = cloud_shadow.yz - vc_dome_wind.xy;
	blown = (blown - round(blown)) / max(cloud_shadow.w, 1e-6);
	vec3 rel;
	rel.xz = vc_eye.xz + d.xz * t + blown - vc_dome_from.xz;
	rel.y = vc_ref.x - min(vc_dome_from.y, vc_ref.y - 30.0) - dot(rel.xz, rel.xz) / (2.0 * VC_EARTH);
	vec3 w = normalize(rel);
	w = normalize(vec3(w.x, w.y + VC_UNDER, w.z));
	if (w.y <= 0.0) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	vec2 f = w.xz / (abs(w.x) + w.y + abs(w.z));
	vec2 uv = clamp(vec2(f.x + f.y, f.x - f.y) * 0.5 + 0.5, vec2(0.5 / VC_SIZE), vec2(1.0 - 0.5 / VC_SIZE));
	return textureLod(vc_dome, vec2(uv.x, (uv.y + vc_dome_from.w) * 0.5), 0.0);
}

// The layers far above the low cloud, laid on the sky `col` along direction d:
// thin and flat at the distance they are seen from, so each is one reading of
// a pattern where the ray meets its level, lit as a thin cloud is. They are
// the van of the weather coming on (vc_system) and lie in its order: upwind
// the sky fills, downwind it is clear. Cirrus, ice at 9 km: bright streaks all
// drawn out one way by the wind up there (it veers from the wind on the
// ground), brightest round the sun, the last cloud lit at dusk, and thickening
// upwind into a white veil. Under it and further in, altocumulus at 4.5 km,
// seen from below: each puff's thin rim lets the sun through and its middle
// is grey; further in still they close into altostratus, one grey sheet, the
// same that shows behind the breaks in a deck of rain cloud.
vec3 vc_high_clouds(vec3 col, vec3 d) {
	if (d.y <= 0.004) {
		return col;
	}
	vec2 drift = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
	float cosl = dot(d, normalize(vc_sun));
	float glow = pow(max(cosl, 0.0), 6.0);
	if (vc_high_k.x > 0.0) {
		float t = vc_shell(vc_eye.y, d.y, %.1f);
		vec2 at = vc_eye.xz + d.xz * t;
		float sys = vc_system(at, vc_wind, vc_front);
		// (whole multiples of the pattern, so the drift wraps with no jump)
		vec2 x = ((at + drift) * vc_high_spans.x).yx;
		float amount = vc_high_k.x * (0.12 + 0.88 * smoothstep(0.1, 0.6, sys));
		float lie = smoothstep(1.0 - amount - 0.1, 1.0 - amount + 0.35, texture(vc_high, x + 0.67).b);
		// (ice falling from each cloud's head is drawn out by the wind into
		// fibres far longer than they are wide: the same streaks read much
		// finer across than along, so a streak is a sheaf of threads)
		float body = texture(vc_high, x).r;
		float fib = texture(vc_high, x * vec2(5.0, 1.0) + 0.37).r * 0.6 + texture(vc_high, x * vec2(11.0, 2.0) + 0.71).r * 0.4;
		float den = lie * (body * 0.4 + fib * (0.25 + 1.6 * body));
		float veil = vc_high_k.w + 0.45 * smoothstep(0.45, 0.95, sys);
		den = den * 0.85 + veil * (0.22 + 0.2 * lie + 0.2 * fib);
		float fade = exp(-t / 90000.0) * smoothstep(0.004, 0.09, d.y);
		vec3 lit = vc_high_sun * (0.5 + 1.0 * glow) + vc_high_amb * 0.7;
		col = mix(col, lit, clamp(den, 0.0, 0.9) * fade);
	}
	if (vc_high_k.y > 0.0) {
		float t = vc_shell(vc_eye.y, d.y, %.1f);
		vec2 at = vc_eye.xz + d.xz * t;
		float sys = vc_system(at, vc_wind, vc_front);
		vec2 x = (at + drift) * vc_high_spans.y;
		float amount = vc_high_k.y * smoothstep(0.35, 0.8, sys);
		float sheet = max(vc_high_k.z, smoothstep(0.8, 1.15, sys));
		float puff = texture(vc_high, x).g;
		// (some stretches of the field are of finer cells than others: none is
		// wider than a few fingers held at arm's length, which is what tells
		// altocumulus from the stratocumulus below it)
		float fine = texture(vc_high, x * 2.0 + 0.53).g;
		float broad = texture(vc_high, x * 0.5 + 0.31).b;
		puff = mix(puff, fine, smoothstep(0.35, 0.65, texture(vc_high, x.yx * 0.5 + 0.77).b) * 0.55);
		// (the layer is rippled by the wind shearing over it: the cells stand in ranks)
		puff += 0.1 * sin(6.2832 * (x.x * 9.0 + broad * 1.5)) * (1.0 - sheet);
		// (the field ends where its cells do, not along a smooth line)
		float lie = smoothstep(1.0 - amount - 0.14, 1.0 - amount + 0.22, broad + (puff - 0.5) * 0.22 * (1.0 - sheet)) * smoothstep(0.0, 0.08, amount);
		// (a sheet has no holes: it only thins)
		lie = mix(lie, 1.0, sheet * 0.75) * smoothstep(0.0, 0.08, amount);
		// (altostratus has no puffs: an even sheet, faintly streaked, thick enough to be grey)
		// (a sheet is thicker in some stretches than others, and so darker there)
		float even = 0.4 + 0.95 * broad + 0.3 * texture(vc_high, x.yx * 0.5 + 0.11).r;
		// (between the cells is clear sky, even where they crowd; each is thin and
		// soft at its edge and thick in its middle)
		float edge = 0.42 - 0.14 * lie;
		float cell = smoothstep(edge, edge + 0.3, puff);
		float den = lie * mix(cell * (0.18 + 1.9 * max(puff - edge - 0.08, 0.0)), even, sheet);
		// (the side of a puff towards the sun is the brighter)
		float side = puff - texture(vc_high, x + normalize(vc_sun.xz + vec2(1e-4)) * 0.012).g;
		float fade = exp(-t / 50000.0) * smoothstep(0.004, 0.07, d.y);
		// (seen from below a cell is lit through its thin rim and grey in its thick
		// middle; a sheet is grey all over, with the sun a bright blur in it)
		float through = exp(-den * mix(3.2, 1.6, sheet));
		float sun_blur = pow(max(cosl, 0.0), 48.0) * 2.5 * sheet * through;
		vec3 lit = vc_high_sun * (0.16 + 0.84 * through) * (0.8 + 0.6 * side * (1.0 - sheet) + 0.5 * glow + sun_blur) * mix(1.0, 0.75, sheet) + vc_high_amb * mix(0.6, 0.55, sheet);
		col = mix(col, lit, (1.0 - exp(-den * mix(4.5, 3.6, sheet))) * fade);
	}
	return col;
}
""" % [CIRRUS_AT, ALTO_AT]

## The clouds laid over the finished sky: the high layers, then the low.
const COMPOSITE := """if (vc_on > 0.0) {
		vec3 vcd = normalize(EYEDIR);
		col = vc_high_clouds(col, vcd);
		vec4 vcf = vc_clouds(vcd);
		col = col * vcf.a + vcf.rgb;
	}
	"""
