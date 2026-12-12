shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D parts : hint_screen_texture, repeat_disable, filter_linear;
uniform vec4 main_gun;
uniform vec4 secondary;
uniform vec4 tubes;
uniform vec4 light_aa;
uniform float weight = 1.25;

float coverage(vec3 c) {
	return max(c.r,max(c.g,c.b));
}

void fragment() {
	vec3 mid = texture(parts,SCREEN_UV).rgb;
	vec3 nearest = mid;
	float peak = coverage(mid);
	float low = peak;
	float seam = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * PI / 4.0;
		vec2 uv = SCREEN_UV + vec2(sin(a),cos(a)) * SCREEN_PIXEL_SIZE * weight;
		vec3 other = texture(parts,uv).rgb;
		float level = coverage(other);
		if (level > peak) {
			nearest = other;
			peak = level;
		}
		low = min(low,level);
		seam = max(seam,coverage(abs(mid - other)));
	}
	// The separate depth pass encodes main, secondary, tubes and AA
	// as red, green, blue and cyan. The selected mount is white.
	vec3 code = nearest / max(peak,0.001);
	bool selected = min(code.r,min(code.g,code.b)) > 0.6;
	vec3 ink = code.r > 0.5 ? main_gun.rgb :
		(code.g < 0.5 ? tubes.rgb : (code.b < 0.5 ? secondary.rgb : light_aa.rgb));
	float edge = max(peak - low,seam);
	float fill = selected ? 0.32 : 0.075;
	COLOR = vec4(selected ? mix(main_gun.rgb,vec3(1.0),0.42) : ink,
		max(edge,coverage(mid)*fill));
}
