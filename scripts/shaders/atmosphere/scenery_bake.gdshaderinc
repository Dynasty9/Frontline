
shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D backdrop_tex : filter_linear, repeat_disable;
uniform sampler2DArray deform_tex : filter_linear, repeat_disable;
uniform float sea_x = 1e9;
uniform float snow_line = 100.0;
uniform vec3 sun_direction = vec3(0.0, 1.0, 0.0);
// TERRAIN_TEXTURE_HELPER
// BACKDROP_HEIGHT
float height_at(vec2 p) {
	if (max(abs(p.x), abs(p.y)) < __MAP_HALF__) {
		return terrain_height(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
	}
	return backdrop(p);
}
void fragment() {
	vec2 p = UV * (__MAP_SIZE__ + 3600.0) - (__MAP_HALF__ + 1800.0);
	float h = height_at(p);
	float occlusion = 0.0;
	float basin = 0.0;
	for (int i = 0; i < 8; i++) {
		float angle = float(i) * 0.78539816;
		vec2 direction = vec2(cos(angle), sin(angle));
		float horizon = 0.0;
		float distance = 16.0;
		for (int j = 0; j < 6; j++) {
			float rise = height_at(p + direction * distance) - h;
			horizon = max(horizon, rise / distance);
			if (j == 0) { basin += rise; }
			distance *= 2.0;
		}
		occlusion += horizon / sqrt(1.0 + horizon * horizon);
	}
	float horizontal = length(sun_direction.xz);
	vec2 toward_sun = sun_direction.xz / max(horizontal, 0.001);
	float sun_slope = sun_direction.y / max(horizontal, 0.001);
	float sun_horizon = 0.0;
	float distance = 12.0;
	for (int i = 0; i < 18; i++) {
		sun_horizon = max(sun_horizon, (height_at(p + toward_sun * distance) - h - 1.5) / distance);
		distance *= 1.38;
	}
	float sunlight = 1.0 - smoothstep(sun_slope - 0.035, sun_slope + 0.035, sun_horizon);
	COLOR = vec4(1.0 - occlusion / 8.0 * 0.75, clamp(0.5 + basin / 128.0, 0.0, 1.0), sunlight, 1.0);
}
