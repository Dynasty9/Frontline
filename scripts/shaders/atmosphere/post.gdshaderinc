
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float vignette = 0.32;
uniform float grain = 0.022;
uniform float fringe = 0.0012;
uniform vec3 tint = vec3(1.0);
uniform vec3 tone_lo = vec3(1.0);  // the time of day's split tone: the shade's colour
uniform vec3 tone_hi = vec3(1.0);  // and the light's
void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float r = length(c);
	vec3 col;
	col.r = texture(screen_tex, uv + c * fringe * r * 2.0).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - c * fringe * r * 2.0).b;
	col *= tint;
	float lum = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col *= mix(tone_lo, tone_hi, smoothstep(0.06, 0.7, lum));
	col *= 1.0 - vignette * smoothstep(0.35, 0.95, r);
	float n = fract(sin(dot(uv * vec2(1931.0, 1087.0) + fract(TIME * 7.13) * 91.7, vec2(12.9898, 78.233))) * 43758.5453);
	col += (n - 0.5) * grain;
	COLOR = vec4(col, 1.0);
}
