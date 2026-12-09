
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, skip_vertex_transform;

global uniform float water_time;
uniform sampler2D water_mask : hint_default_transparent, filter_linear, repeat_disable;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float sea_x = 1e9;
uniform vec2 sea = vec2(0.85, 0.6);
uniform vec3 coast = vec3(0.0);
instance uniform vec4 fp = vec4(0.0, 1.0, 0.0, 0.0);

varying vec3 wp;

__WAVES__

vec4 wmask(vec2 p) {
	if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
		return scenery_sea_mask(p, sea_x);
	}
	return textureLod(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 m = wmask(wp.xz);
	wp.y = __LEVEL__ + gerst_h(wp.xz, water_time) * m.b * smoothstep(0.06, 0.55, m.r) * offshore(wp.xz) + 0.02;
	vec3 w = wp + normalize(CAMERA_POSITION_WORLD - wp) * 0.2;
	VERTEX = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	if (wmask(wp.xz).a < 0.5) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float u = clamp((water_time - fp.x) / fp.y, 0.0, 1.0);
	float wob = texture(detail_tex, q * 0.3 + fp.w).r - 0.5;
	// a dark film spreading over the water, smoothing it, rainbowed where it's thin
	float rs = r / mix(0.3, 1.0, sqrt(u));
	float edge = 1.0 - smoothstep(0.45, 1.0, rs + wob * 0.6);
	float thin = texture(detail_tex, wp.xz / 16.0 + fp.w).r;
	vec3 film = mix(vec3(0.5), 0.5 + 0.5 * cos(6.2832 * (thin * 1.3 + rs * 0.4 + vec3(0.0, 0.33, 0.67))), 0.55);
	ALBEDO = vec3(0.018, 0.014, 0.01);
	EMISSION = film * 0.05 * smoothstep(0.3, 0.85, rs + wob * 0.4) + vec3(0.006, 0.005, 0.004);
	ALPHA = edge * 0.82 * (1.0 - u * u * u) * smoothstep(0.0, 0.02, u);
	ROUGHNESS = 0.05;
	SPECULAR = 0.6;
}
