class_name NearLight
extends RefCounted
## How light falls on what he holds: his arms, his weapon, a grenade, a strap.
## The sun and the lamps are the engine's. The light out of the sky and off the
## ground is worked out here, from the sky's own colours and the light probes'
## share of it (and their bounce), as for the walls and the ground round him:
## so a rifle is shaded in a room and lifts as he steps out. The engine's own
## light from all round can't be had for one thing alone: with bounced light on
## (SDFGI) everything takes it from cells metres across, those by a house wall
## are all but black, and a rifle carried out of a door went black with them.
## What a StandardMaterial3D did, and the probes. Its openings are dark in the
## sun as well (it throws no shadow on itself, this near the lens): that share
## goes on its colour, since AO also carries the probes' share of the sky,
## which is none of the sun's business.
const SHADER := """
shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D metallic_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 ao_from = vec4(1.0, 0.0, 0.0, 0.0);
uniform vec4 roughness_from = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 metallic_from = vec4(0.0, 0.0, 1.0, 0.0);
uniform float ao_in_sun = 0.0;
uniform float roughness = 1.0;
uniform float metallic = 0.0;
uniform float specular = 0.5;
uniform bool painted = false;  // its colour is on its corners
// CLOUD_SHADOW

void fragment() {
	float ao = dot(texture(ao_tex, UV), ao_from);
	float sun = mix(1.0, ao, ao_in_sun);
	ALBEDO = albedo.rgb * texture(albedo_tex, UV).rgb * (painted ? COLOR.rgb : vec3(1.0)) * sun;
	NORMAL_MAP = texture(normal_tex, UV).rgb;
	AO = ao / max(sun, 0.01);
	// (never a mirror: a worn edge that near the lens catches a low sun like a lit strip)
	ROUGHNESS = max(roughness * dot(texture(roughness_tex, UV), roughness_from), 0.34);
	METALLIC = metallic * dot(texture(metallic_tex, UV), metallic_from);
	SPECULAR = specular;
	// CLOUD_FRAGMENT (the probes' terms)
}
"""
## The light from all round, for a shader the probes are in: its uniforms, and
## what goes at the end of its fragment() in place of the engine's own.
const ROUND_HEAD := """
uniform vec3 near_zenith = vec3(0.3, 0.4, 0.55);  // (linear, at the ambient's strength: NearLight.tick)
uniform vec3 near_horizon = vec3(0.5, 0.5, 0.5);
uniform vec3 near_ground = vec3(0.1, 0.1, 0.07);
// what comes from the half of the world round d, a mirror's worth of it at wide = 0
vec3 near_round(vec3 d, float wide) {
	vec3 up = mix(near_horizon, near_zenith, smoothstep(0.0, 0.9, d.y));
	float w = mix(0.06, 1.0, wide);
	return mix(near_ground, up, smoothstep(-w, w, d.y));
}
"""
const ROUND_USE := """
	{
		vec3 near_t = NORMAL_MAP * 2.0 - 1.0;
		vec3 near_n = normalize(TANGENT * near_t.x + BINORMAL * near_t.y + NORMAL * sqrt(max(1.0 - dot(near_t.xy, near_t.xy), 0.0)));
		vec3 near_r = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, near_n), 0.0)).xyz;
		float near_v = max(dot(near_n, VIEW), 0.0);
		vec3 near_f0 = mix(vec3(0.16 * SPECULAR * SPECULAR), ALBEDO, METALLIC);
		// (Karis 2014: what a rough surface throws back of an even sky)
		vec4 near_k = ROUGHNESS * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
		float near_a = min(near_k.x * near_k.x, exp2(-9.28 * near_v)) * near_k.x + near_k.y;
		vec2 near_ab = vec2(-1.04, 1.04) * near_a + near_k.zw;
		vec3 near_e = ALBEDO * (1.0 - METALLIC) * near_round((INV_VIEW_MATRIX * vec4(near_n, 0.0)).xyz, 1.0);
		near_e += mix(1.0, 0.55, probe_room) * near_round(near_r, ROUGHNESS) * (near_f0 * near_ab.x + near_ab.y);
		// (the probes' share of the sky is a wall's, flat and a metre off; what's
		// in his hands turns every way and his eyes are on it, so it loses less:
		// by a wall a third of the light and not two thirds, in a room most of
		// it, and what it mirrors there is the room's walls, not the sky)
		float near_k_sky = pow(max(probe_fill, 0.05), mix(0.35, 1.0, probe_room)) * 1.15;
		// (and it's come off plaster and floorboards, not down from a blue sky)
		near_e *= mix(vec3(1.0), vec3(1.12, 0.98, 0.78), probe_room);
		EMISSION += near_e * AO * near_k_sky / max(probe_fill, 0.05);
		AO = 0.0;
		AO_LIGHT_AFFECT = 0.0;
	}
"""
## The light the sky sends down and in from the side in each mood, as the engine
## has it (RenderingServer.sky_bake_panorama, its irradiance, at strength 1):
## under the volumetric clouds, then under the painted sky's flat ones. Measured,
## since asking for it while the battle runs stops the graphics card.
const SKY := {
	"day": [Color(0.495, 0.529, 0.596), Color(0.495, 0.517, 0.545), Color(0.458, 0.523, 0.693), Color(0.343, 0.400, 0.505)],
	"golden": [Color(0.549, 0.465, 0.415), Color(0.551, 0.466, 0.390), Color(0.546, 0.470, 0.449), Color(0.500, 0.408, 0.341)],
	"dawn": [Color(0.539, 0.352, 0.308), Color(0.457, 0.319, 0.278), Color(0.467, 0.378, 0.403), Color(0.444, 0.338, 0.328)],
	"dusk": [Color(0.408, 0.250, 0.251), Color(0.390, 0.250, 0.234), Color(0.280, 0.224, 0.296), Color(0.271, 0.189, 0.227)],
	"overcast": [Color(0.247, 0.264, 0.283), Color(0.240, 0.254, 0.268), Color(0.591, 0.614, 0.644), Color(0.410, 0.427, 0.446)],
	"night": [Color(0.023, 0.033, 0.077), Color(0.023, 0.028, 0.049), Color(0.030, 0.041, 0.086), Color(0.027, 0.032, 0.053)],
	"rain": [Color(0.103, 0.118, 0.137), Color(0.101, 0.114, 0.127), Color(0.400, 0.421, 0.447), Color(0.249, 0.264, 0.281)],
	"rain_dusk": [Color(0.054, 0.062, 0.081), Color(0.054, 0.062, 0.080), Color(0.054, 0.062, 0.081), Color(0.054, 0.062, 0.080)],
	"rain_night": [Color(0.008, 0.009, 0.013), Color(0.008, 0.009, 0.013), Color(0.008, 0.009, 0.013), Color(0.008, 0.009, 0.013)],
	"hazy": [Color(1.087, 0.939, 0.763), Color(0.738, 0.666, 0.563), Color(0.551, 0.542, 0.524), Color(0.462, 0.442, 0.399)],
	"snow": [Color(0.283, 0.312, 0.361), Color(0.272, 0.296, 0.337), Color(0.581, 0.616, 0.677), Color(0.430, 0.459, 0.506)],
	"sandstorm": [Color(0.235, 0.174, 0.108), Color(0.239, 0.177, 0.110), Color(0.331, 0.267, 0.199), Color(0.291, 0.227, 0.158)],
	"sand_dusk": [Color(0.087, 0.050, 0.035), Color(0.098, 0.056, 0.038), Color(0.184, 0.142, 0.125), Color(0.150, 0.105, 0.085)],
}
## How much of the light the ground throws back up: grass and earth.
const GROUND := Color(0.13, 0.13, 0.08)
const CHANNEL: Array[Vector4] = [Vector4(1, 0, 0, 0), Vector4(0, 1, 0, 0), Vector4(0, 0, 1, 0), Vector4(0, 0, 0, 1), Vector4(0.3333, 0.3333, 0.3333, 0)]

static var _shader: Shader
static var _round := PackedVector3Array()  # overhead, along the horizon, off the ground
static var _also: Array[ShaderMaterial] = []
static var _twins: Dictionary[StandardMaterial3D, ShaderMaterial] = {}


## Lights everything under `root` so, and stops it casting a shadow: it's drawn
## where his eyes are, not where his shadow's own rifle is. What's see-through
## or glows is left as it was.
static func take(root: Node) -> void:
	for n in root.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if LightProbes.level() == 0 or mi.mesh == null:
			continue
		if mi.material_override != null:
			var over := twin(mi.material_override)
			if over != null:
				mi.material_override = over
		else:
			for i in mi.mesh.get_surface_count():
				var t := twin(mi.get_active_material(i))
				if t != null:
					mi.set_surface_override_material(i, t)


## `m` as a shader that reads the probes (one for each material, shared as it
## was), or null if it's see-through, glows or isn't a plain material.
static func twin(m: Material) -> ShaderMaterial:
	var sm := m as StandardMaterial3D
	if sm == null or sm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or sm.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL \
			or sm.emission_enabled or sm.detail_enabled or sm.cull_mode != BaseMaterial3D.CULL_BACK:
		return null
	if _twins.has(sm):
		return _twins[sm]
	if _shader == null:
		_shader = Shader.new()
		_shader.code = lit(SHADER)
	var t := ShaderMaterial.new()
	t.shader = _shader
	t.set_shader_parameter("albedo", sm.albedo_color)
	t.set_shader_parameter("painted", sm.vertex_color_use_as_albedo)
	t.set_shader_parameter("roughness", sm.roughness)
	t.set_shader_parameter("metallic", sm.metallic)
	t.set_shader_parameter("specular", sm.metallic_specular)
	t.set_shader_parameter("albedo_tex", sm.albedo_texture)
	t.set_shader_parameter("roughness_tex", sm.roughness_texture)
	t.set_shader_parameter("roughness_from", CHANNEL[sm.roughness_texture_channel])
	t.set_shader_parameter("metallic_tex", sm.metallic_texture)
	t.set_shader_parameter("metallic_from", CHANNEL[sm.metallic_texture_channel])
	if sm.normal_enabled:
		t.set_shader_parameter("normal_tex", sm.normal_texture)
	if sm.ao_enabled:
		t.set_shader_parameter("ao_tex", sm.ao_texture)
		t.set_shader_parameter("ao_from", CHANNEL[sm.ao_texture_channel])
		t.set_shader_parameter("ao_in_sun", sm.ao_light_affect)
	_twins[sm] = t
	_light(t)
	return t


## A shader's source with the probes and the light from all round put in.
static func lit(src: String) -> String:
	var out := LightProbes.inject(src.replace("// CLOUD_SHADOW", ROUND_HEAD + "// CLOUD_SHADOW"))
	var at := out.find("// CLOUD_FRAGMENT")
	return out.insert(out.find("\n", at), ROUND_USE)


## The sky as it is now: `weights` of the moods it's made of (Atmosphere), at
## the ambient light's strength, under volumetric clouds or not. `sun`: the
## sun's light on flat ground, to come back up off it.
static func tick(weights: Dictionary, strength: float, clouds: bool, sun: Color) -> void:
	var up := Color(0, 0, 0)
	var side := Color(0, 0, 0)
	for mood: String in weights:
		var from: Array = SKY.get(mood, SKY.day)
		var share := float(weights[mood]) * strength
		up += (from[0 if clouds else 2] as Color) * share
		side += (from[1 if clouds else 3] as Color) * share
	var round_him := PackedVector3Array()
	for c: Color in [up, side, GROUND * (up + sun)]:
		round_him.append(Vector3(c.r, c.g, c.b))
	if round_him == _round:
		return
	_round = round_him
	for t: ShaderMaterial in _twins.values():
		_light(t)
	for m in _also:
		_light(m)


static func _light(m: ShaderMaterial) -> void:
	if _round.size() == 3:
		m.set_shader_parameter("near_zenith", _round[0])
		m.set_shader_parameter("near_horizon", _round[1])
		m.set_shader_parameter("near_ground", _round[2])


## Keeps a material with a shader of its own (lit()) up with the sky.
static func follow(m: ShaderMaterial) -> void:
	_also.append(m)
	_light(m)
