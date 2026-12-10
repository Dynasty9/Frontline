
shader_type spatial;
uniform sampler2D leaf_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform float wind = 0.03;
render_mode specular_disabled, cull_disabled;
varying float plant_height;
varying float rnd;
varying float stand;
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
#include "res://scripts/game/structures/trench_vegetation.gdshaderinc"
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform sampler2DArray scar : filter_linear, repeat_disable;
global uniform float snow_cover;
// (snow) where it lies on this bush: not where a fire or an engine has thawed
// it (SnowMelt) or a blast has burnt the ground (the scar map, as the grass)
varying float lies;
varying float thawed;
// TERRAIN_TEXTURE_HELPER
// CLOUD_SHADOW
#ifdef CLOUD_PATTERN
varying float cloud_v;
#endif
void vertex() {
	VERTEX.y += 0.65;
	vec4 marks = terrain_texel(scar, (MODEL_MATRIX[3].xz + __MAP_HALF__) / __MAP_SIZE__);
	thawed = marks.g;
	lies = snow_cover * (1.0 - thawed) * (1.0 - marks.r);
	// (shelled ground turned right over keeps no bush: BattleScars)
	VERTEX *= 1.0 - smoothstep(0.7, 0.9, marks.b);
#ifdef CLOUD_PATTERN
	cloud_v = cloud_sun(MODEL_MATRIX[3].xyz);
#endif
	if (trench_disturbed(trench_mask, (MODEL_MATRIX[3].xz + __MAP_HALF__) / __MAP_SIZE__, 0.85 / __MAP_SIZE__) > 0.1) {
		VERTEX *= 0.0;
	}
	float gd = terrain_height(deform_tex, (MODEL_MATRIX[3].xz + __MAP_HALF__) / __MAP_SIZE__);
	if (gd - terrain_geology(deform_tex, (MODEL_MATRIX[3].xz + __MAP_HALF__) / __MAP_SIZE__) < -0.12) {
		VERTEX *= 0.0;  // blown away
	}
	float plant_y = VERTEX.y;
	VERTEX.y += gd / max(0.05, length(MODEL_MATRIX[1].xyz));
	rnd = INSTANCE_CUSTOM.r;
	vec3 o = MODEL_MATRIX[3].xyz;
	stand = clamp(0.5 + 0.9 * (sin(o.x * 0.031 + sin(o.z * 0.023) * 2.0) * 0.5 + sin(o.z * 0.043 - o.x * 0.017) * 0.5), 0.0, 1.0);
	float t = TIME * 1.3 + o.x * 0.3;
	VERTEX.x += sin(t) * wind * plant_y;
	plant_height = plant_y;
}
void fragment() {
	vec4 photograph = texture(leaf_texture, UV);
	ALPHA = photograph.a;
	ALPHA_SCISSOR_THRESHOLD = 0.25;
	if (OUTPUT_IS_SRGB) {
		photograph.rgb = mix(photograph.rgb / 12.92, pow((photograph.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), photograph.rgb));
	}
	float up = smoothstep(0.0, 1.1, plant_height);
	vec3 col = photograph.rgb * mix(vec3(0.7, 0.85, 0.7), vec3(1.0, 0.9, 0.65), rnd) * mix(0.65, 1.0, up);
	// (and the bushes of one patch of ground a shade of their own: a
	// hawthorn thicket darker, broom on a dry bank yellower)
	col *= mix(vec3(0.82, 0.92, 0.86), vec3(1.15, 1.05, 0.75), stand) * (0.85 + 0.3 * fract(rnd * 3.1));
	// snow caps the top of a bush in lumps on the leaves that face the sky,
	// one bush more than the next; beside a fire it melts off, leaving the
	// twigs dark and wet
	if (snow_cover > 0.0) {
		// (most of them have dropped their leaves or browned: in winter a
		// thicket is a brown-grey tangle, a few evergreen among them)
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.0, 0.82, 0.6), snow_cover * step(0.3, fract(rnd * 3.7)) * 0.75);
		float facing = abs((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y);
		float lit = dot(photograph.rgb, vec3(0.2126, 0.7152, 0.0722)) * 6.0;
		float snowed = smoothstep(0.0, 0.18, up * 0.9 + facing * 0.5 + (lit - 0.5) * 0.6 + (fract(rnd * 7.13) - 0.5) * 0.5 - 0.9 - (1.0 - lies) * 1.4);
		col *= 1.0 - thawed * snow_cover * 0.3;  // (wet with the melt)
		col = mix(col, vec3(0.74, 0.77, 0.82), snowed * 0.9);
	}
	if (OUTPUT_IS_SRGB) {
		col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col));
	}
	ALBEDO = col;
	ROUGHNESS = 0.95;
	AO = 0.6 + 0.4 * up;
	AO_LIGHT_AFFECT = 0.5;
	// Keep the engine's two-sided normal, with both leaf faces receiving skylight.
	vec3 leaf_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	leaf_normal.y = abs(leaf_normal.y);
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(leaf_normal, vec3(0.0, 1.0, 0.0), 0.45), 0.0)).xyz);
	BACKLIGHT = vec3(0.08, 0.1, 0.035);
	// CLOUD_FRAGMENT cloud_v
}
