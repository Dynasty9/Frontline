class_name CloudShadow
extends RefCounted
## Shadows of the clouds drifting over the battle. A cloud between the sun and
## the ground takes much of the sunlight and none of the skylight, so a patch
## of shade crosses the field: on the ground, and on everything standing on it.
## A tank that drove into the shade and stayed lit would give itself away from
## above, so every surface reads the same pattern at its own world position:
## the `cloud_noise` and `cloud_shadow` global shader uniforms (project.godot),
## which the atmosphere sets for the battle and keeps moving with the wind
## (set_sky, tick).
##
## A shader takes part through two marks in its source: `// CLOUD_SHADOW`
## among its uniforms, and `// CLOUD_FRAGMENT <share>` as the last line of its
## fragment(), where <share> is the share of sunlight that gets through
## (usually `cloud_sun(world_position)`). The ground and the shaders with
## lighting of their own (OWN_LIGHT) call cloud_sun() in their light().
##
## Only direct sunlight is cut. A custom light() can do that, but it replaces
## the engine's lighting altogether, so for the shaders that had none the
## engine's own light model is redone below (CLOUD_LIGHT). The browser lights
## per vertex, where no light() runs: there the cloud dims the albedo and
## hands the skylight back through AO, which reaches only the ambient once
## AO_LIGHT_AFFECT is 0 (CLOUD_VERTEX_LIT). All of it is the Cloud shadows
## setting's; with it off, only the ground darkens, and the grass and bushes
## the cheap way (FOLD). None of it touches the simulation: it's light,
## nothing else.

## Flags for shader(): what the shader's fragment writes, which the light model
## has to take into account.
const CLEARCOAT := 1  # writes CLEARCOAT (vehicle paint's lacquer)
const BACKLIGHT := 2  # writes BACKLIGHT (leaves, grass: light through them)
const NO_SPECULAR := 4  # render_mode specular_disabled
const OWN_LIGHT := 8  # has a light() of its own, which calls cloud_sun()
## With the setting off, still darkened, by folding the share into the albedo:
## most of a meadow's light is the sun's, so near enough, and it costs nothing
const FOLD := 16
## Takes its skylight and bounce from the light probes as well (LightProbes.inject).
const PROBES := 32
## The same, worked out once a vertex rather than a pixel (LightProbes.inject_vertex):
## grass, ferns and undergrowth, drawn many times over, a blade at a time.
const PROBES_VERTEX := 64
## PROBES_VERTEX, read off GrassLight's maps round the camera (grass only).
const PROBES_MAP := 128
## PROBES, worked out once a vertex with the vertex's facing and handed to the
## pixels (LightProbes.VERTEX_N_USE): the ground, whose grid is finer than the probes.
const PROBES_GROUND := 256
## PROBES in two halves: the reads once a vertex, the facing's share once a
## pixel (LightProbes.inject_split): the ground.
const PROBES_SPLIT := 512

## Cumulus shadows span a few hundred metres: the biome noise's features are
## about 83 texels across, stretched over 4.5 texture widths to ~370 m.
const STRETCH := 4.5
## How fast the clouds drift with the wind, in metres a second.
const SPEED := 6.5

static var _shaders: Array = []  # [WeakRef to a Shader, its source, flags], one for each make()
static var _on := false  # what the shaders were last coded for
static var _offset := Vector2.ZERO
static var _strength := 0.0
static var _scale := 1.0 / (1024.0 * STRETCH)  # pattern widths a metre (set_sky)
static var _spread := 1.0  # how much wider than STRETCH the pattern is spread (set_spread)


## Whether surfaces other than the ground take the shadows (Settings > Graphics).
static func wanted() -> bool:
	return bool(Settings.get_v("cloud_shadows"))


## Per-vertex lighting (the browser build), where no light() function runs.
static func vertex_lit() -> bool:
	return bool(ProjectSettings.get_setting_with_override("rendering/shading/overrides/force_vertex_shading"))


## A shader whose source carries the marks, recoded whenever the setting changes.
static func make(src: String, flags := 0) -> Shader:
	refresh()  # (the setting may have changed since the last ones were made, in the menu)
	var sh := Shader.new()
	sh.code = shader(src, flags, _on)
	_shaders.append([weakref(sh), src, flags])
	return sh


## The source with its marks filled in.
static func shader(src: String, flags := 0, on := false) -> String:
	if flags & PROBES:
		src = LightProbes.inject(src)
	elif flags & PROBES_VERTEX:
		src = LightProbes.inject_vertex(src, flags & PROBES_MAP != 0)
	elif flags & PROBES_SPLIT:
		src = LightProbes.inject_split(src)
	elif flags & PROBES_GROUND:
		src = LightProbes.inject_vertex(src, false, true)
	var lit := vertex_lit()
	var head := ""
	if on:
		head = "#define CLOUD_ON\n#define CLOUD_VERTEX_LIT\n" if lit else "#define CLOUD_ON\n#define CLOUD_LIGHT\n"
	var own_light := flags & OWN_LIGHT != 0
	var fold := not on and flags & FOLD != 0
	if on or own_light or fold:
		head += PATTERN
	var tail := ""
	if fold:
		tail = FOLDED
	elif on and lit:
		tail = DIM
	elif on and own_light:
		# (its light() takes the contact shadows from this: ContactShadowFx)
		head += "varying float contact_k;\n"
		tail = "contact_k = contact_sun(SCREEN_UV, -VERTEX.z);\n"
	elif on and not own_light:
		head += "varying float cloud_k;\n"
		# leaves and blades let the light through and are thinner than the
		# depth buffer can tell, so a ray from one blade finds the next and the
		# whole tuft goes dark: they take no contact shadows (the ground under
		# them still does)
		if flags & BACKLIGHT:
			tail = "cloud_k = __SHARE__;\n"
		else:
			tail = "cloud_k = (__SHARE__) * contact_sun(SCREEN_UV, -VERTEX.z);\n"
		if flags & NO_SPECULAR == 0:
			head += "varying float cloud_specular;\n"
			tail += "cloud_specular = SPECULAR;\n"
		if flags & CLEARCOAT:
			head += "#define CLOUD_CLEARCOAT\nvarying vec3 cloud_geo;\nvarying vec2 cloud_coat;\n"
			tail += "cloud_geo = normalize(NORMAL);\ncloud_coat = vec2(CLEARCOAT, CLEARCOAT_ROUGHNESS);\n"
		if flags & BACKLIGHT:
			head += "#define CLOUD_BACKLIGHT\n"
		if flags & NO_SPECULAR:
			head += "#define CLOUD_NO_SPECULAR\n"
		head += LIGHT
	var out := src.replace("// CLOUD_SHADOW", head)
	var at := out.find("// CLOUD_FRAGMENT ")
	while at >= 0:
		var eol := out.find("\n", at)
		var share := out.substr(at + 18, eol - at - 18).strip_edges()
		out = out.substr(0, at) + tail.replace("__SHARE__", share) + out.substr(eol)
		at = out.find("// CLOUD_FRAGMENT ", at + 1)
	return out


## Recodes every shader made here for the setting, if it changed.
static func refresh() -> void:
	var on := wanted()
	if on == _on:
		return
	_on = on
	var alive: Array = []
	for e: Variant in _shaders:
		var sh: Shader = (e[0] as WeakRef).get_ref()
		if sh:
			sh.code = shader(String(e[1]), int(e[2]), on)
			alive.append(e)
	_shaders = alive


## The battle's cloud pattern (the biome noise, `MapDims.BIOME` texels across)
## and how much sunlight its clouds take (0 for none).
static func set_sky(pattern: Texture2D, strength: float) -> void:
	if pattern:
		RenderingServer.global_shader_parameter_set("cloud_noise", pattern)
	_scale = 1.0 / (float(MapDims.BIOME) * STRETCH * _spread)
	_offset = Vector2.ZERO
	set_strength(strength)


## Spreads the pattern wider (1: as it was). Seen from below as clouds with
## depth (VolumetricClouds), clouds a few hundred metres across are a sky of
## cotton wool: there the clouds, and so their shadows, are a kilometre or so.
static func set_spread(spread: float) -> void:
	if is_equal_approx(spread, _spread):
		return
	_spread = spread
	_scale = 1.0 / (float(MapDims.BIOME) * STRETCH * _spread)
	set_strength(_strength)


static func set_strength(strength: float) -> void:
	_strength = strength
	RenderingServer.global_shader_parameter_set("cloud_shadow", Vector4(strength, _offset.x, _offset.y, _scale))


## Where the sun is (the light the clouds stand in front of), and how much the
## engine widens its light for the size of its disc (which it does only while
## the sun throws soft shadows): the `cloud_sun_disc` global, for the light
## model below.
static func set_sun(sun: DirectionalLight3D) -> void:
	var size := 0.0
	if sun.shadow_enabled and sun.shadow_blur > 0.0:
		size = 1.0 - cos(deg_to_rad(sun.light_angular_distance))
	var to_sun := sun.global_transform.basis.z.normalized()
	RenderingServer.global_shader_parameter_set("cloud_sun_disc", Vector4(to_sun.x, to_sun.y, to_sun.z, size))


## Moves the clouds on downwind, the way the smoke goes (Fires.WIND).
static func tick(dt: float) -> void:
	var wind := Vector2(Fires.WIND.x, Fires.WIND.z).normalized()
	# the pattern is read at position * scale + offset, so it travels against the offset
	_offset = (_offset - wind * SPEED * _scale * dt).posmod(1.0)
	RenderingServer.global_shader_parameter_set("cloud_shadow", Vector4(_strength, _offset.x, _offset.y, _scale))


## The pattern and cloud_sun(): the share of sunlight that gets through at a
## world position. The noise is filtered linearly with no mipmaps, so it reads
## the same in a vertex, fragment or light function. The smoke's shade rides
## along (SmokeShadow): cloud_sun() is both, cloud_only() the clouds' alone.
## cloud_is_sun(): whether a light() is lighting with the battle's sun, the one
## light the clouds stand in front of (not the rim light opposite, the sky's
## fill, nor the Field Manual's studio lights, opened mid-battle).
const PATTERN := """
#define CLOUD_PATTERN
global uniform sampler2D cloud_noise : filter_linear, repeat_enable;
global uniform vec4 cloud_shadow;  // how much the clouds take, the drift (x, z), the pattern's scale
global uniform vec4 cloud_sun_disc;  // toward the sun (world), how much its disc widens its light

bool cloud_is_sun(vec3 light, mat4 view) {
	return dot(light, normalize((view * vec4(cloud_sun_disc.xyz, 0.0)).xyz)) > 0.9999;
}

float cloud_only(vec3 p) {
	if (cloud_shadow.x <= 0.0) {
		return 1.0;
	}
	float c = textureLod(cloud_noise, p.xz * cloud_shadow.w + cloud_shadow.yz, 0.0).r;
	return 1.0 - cloud_shadow.x * smoothstep(0.45, 0.75, c);
}
""" + SmokeShadow.PATTERN + """
// (and the smoke's: SmokeShadow)
float cloud_sun(vec3 p) {
	return cloud_only(p) * smoke_sun(p);
}

// The contact shadows' share of the sun at this pixel (ContactShadowFx), for
// a surface at this distance from the camera: one drawn in front of what the
// image was worked out for (glass, smoke, water) takes none of it. They're
// Forward+'s alone, so Compatibility doesn't declare the image: it would take
// one of the 16 textures a shader has there (ShaderBudget).
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
global uniform sampler2D contact_shadow : filter_nearest, repeat_disable;
#endif
global uniform vec4 contact_shadow_on;  // whether the image is there (x)

float contact_sun(vec2 uv, float dist) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return 1.0;
#else
	if (contact_shadow_on.x <= 0.0) {
		return 1.0;
	}
	vec2 m = textureLod(contact_shadow, uv, 0.0).rg;
	return abs(m.g - dist) < 0.02 * dist + 0.06 ? m.r : 1.0;
#endif
}
"""

## FOLD, with the setting off: the shade folded into the albedo, a little
## lighter since the skylight goes down with it (in linear light, as DIM).
const FOLDED := """{
	float cloud_f = mix(1.0, __SHARE__, 0.8);
	ALBEDO *= OUTPUT_IS_SRGB ? pow(cloud_f, 1.0 / 2.2) : cloud_f;
}
"""

## Per-vertex lighting: the light has already been worked out at the vertices
## by the time fragment() runs, and is multiplied by the albedo afterwards, as
## the skylight is (and by AO). So the albedo goes down by the share and AO up
## by as much, and AO stops reaching the direct light, taking over what it did
## there (Compatibility never lets AO reach direct light). Compatibility
## linearises the albedo after fragment() (it's sRGB there), hence the power.
const DIM := """{
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float cloud_d = max(__SHARE__, 0.05);
#else
	float cloud_d = max((__SHARE__) * mix(1.0, AO, AO_LIGHT_AFFECT), 0.05);
#endif
	ALBEDO *= OUTPUT_IS_SRGB ? pow(cloud_d, 1.0 / 2.2) : cloud_d;
	AO /= cloud_d;
	AO_LIGHT_AFFECT = 0.0;
}
"""

## The engine's light model, as Godot 4.7 computes it (light_compute in its
## scene shaders): Lambert diffuse (its default), Schlick-GGX specular with
## multiple-scatter energy compensation, a clearcoat lobe, light through thin
## leaves, the sun's disc widening its highlights. Only the battle's sun is
## scaled by the cloud (cloud_is_sun). The engine's compensation reads a
## lookup table shaders can't reach, so it's approximated (Lazarov 2013, as
## Compatibility does its reflections); for anything but polished metal it's
## within a few percent of 1 either way. A fire's light is a point here
## (light() isn't told its size), which shows only in a sharp highlight.
## Drawn both ways, a test scene of every kind of surface came out within 5 of
## 255 at any pixel and 0.05 on average.
static var LIGHT: String = preload("res://scripts/shaders/cloud_shadow/light.gdshaderinc").code
