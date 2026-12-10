
shader_type spatial;
uniform sampler2D stone_color : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D stone_surface : hint_normal, filter_linear_mipmap_anisotropic;
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 wup;  // the stone's own up, to know its top from its foot
varying vec2 pick;  // (INSTANCE_CUSTOM) this stone's own draws
varying float foot;  // how near the ground this corner is (0 at the soil)
void vertex() {
	VERTEX.y -= 0.25; // The established scatter origin sits slightly above the soil.
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	foot = wpos.y - MODEL_MATRIX[3].y;
	wup = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
	pick = INSTANCE_CUSTOM.rg;
}
void fragment() {
	vec4 photograph = texture(stone_color, UV);
	// One scan, many stones: each of its own grey or buff, the top weathered
	// paler or grown green with moss, the foot stained with the earth it sits in.
	vec3 rock = photograph.rgb;
	float grey = dot(rock, vec3(0.3, 0.55, 0.15));
	rock = mix(rock, vec3(grey) * mix(vec3(1.06, 1.0, 0.9), vec3(0.95, 0.98, 1.03), pick.x), 0.55);
	rock *= 0.75 + 0.5 * pick.y;
	float top = clamp(normalize(wup).y, 0.0, 1.0);
	float moss = smoothstep(0.55, 0.95, top) * smoothstep(0.35, 0.8, fract(pick.x * 5.3));
	rock = mix(rock, vec3(0.06, 0.08, 0.025) * (0.8 + 0.5 * grey * 4.0), moss * 0.6);
	rock = mix(rock, vec3(0.085, 0.065, 0.045), (1.0 - smoothstep(-0.2, 0.06, foot)) * 0.6);
	ALBEDO = rock;
	vec4 detail = texture(stone_surface, UV);
	NORMAL_MAP = vec3(detail.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = clamp(detail.a, 0.65, 1.0);
	AO = detail.b;
	AO_LIGHT_AFFECT = 0.5;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
