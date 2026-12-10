
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform float water_level = -0.45;
global uniform float window_glow;  // (how dark it is: as the falling rain's, the splashes show only where lit)
// TERRAIN_TEXTURE_HELPER
varying float visibility;
void vertex() {
	vec3 center = MODEL_MATRIX[3].xyz;
	float height = terrain_height(deform_tex, (center.xz + __MAP_HALF__) / __MAP_SIZE__);
	center.y += max(water_level, height) + 0.05;
	// (and none right at the lens, where a splash would be a blot)
	visibility = (1.0 - smoothstep(40.0, 120.0, distance(CAMERA_POSITION_WORLD, center))) * smoothstep(2.0, 5.0, distance(CAMERA_POSITION_WORLD, center))
		* (1.0 - step(__MAP_HALF__, max(abs(center.x), abs(center.z))));
	vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], vec4(center, 1.0));
	VERTEX *= scale;
}
void fragment() {
	// a crown of spray: a low, wide fan thrown up off the surface, thinning
	// toward its top, not a round blob
	vec2 c = UV * 2.0 - 1.0;
	float fan = (1.0 - smoothstep(0.0, 1.0, abs(c.x) / max(0.15, 1.0 - c.y * 0.4))) * smoothstep(-1.0, -0.2, -c.y) * (1.0 - smoothstep(0.2, 1.0, -c.y));
	float day = 1.0 - clamp(window_glow, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	// (by day's grey light a splash shows pale against the ground; once the
	// lamps are on it's dark enough that only the lit ones show at all)
	EMISSION = vec3(0.65, 0.72, 0.78) * day * (1.0 - smoothstep(0.25, 0.6, window_glow));
	ALPHA = fan * mix(0.35, 0.26, day) * visibility;
}
void light() {
	float behind = max(dot(LIGHT, -VIEW), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (0.05 + 1.2 * pow(behind, 4.0)) * (1.0 - clamp(1.0 - window_glow, 0.0, 1.0) * 0.9);
}
