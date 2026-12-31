
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.0;
uniform float glow = 0.0;
uniform float veins = 1.0;  // embers in the cracks of burnt timber; steel has none
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

vec3 tri(vec3 p, vec3 n, float s) {
	vec3 w = abs(n);
	w /= (w.x + w.y + w.z + 1e-4);
	return texture(noise_tex, p.zy * s).rgb * w.x + texture(noise_tex, p.xz * s).rgb * w.y + texture(noise_tex, p.xy * s).rgb * w.z;
}

void fragment() {
	vec3 a = tri(wp, wn, 0.09);
	vec3 b = tri(wp + 3.7, wn, 0.55);
	float m = a.r * 0.6 + b.r * 0.4;
	float t = 1.0 - amount * 1.35;
	float cover = smoothstep(t, t + 0.2, m + 0.08);
	// (thin veins, and only here and there: as blotches they were flat yellow
	// flecks stuck all over a burning hull)
	float crack = (1.0 - smoothstep(0.0, 0.03, abs(b.g - 0.4))) * smoothstep(0.45, 0.65, a.b);
	vec3 c = vec3(0.007, 0.006, 0.005) * (0.7 + 0.6 * a.b);
	c = mix(c, vec3(0.045, 0.043, 0.04), smoothstep(0.62, 0.85, b.b) * 0.45 * (1.0 - glow));
	ALBEDO = c;
	ROUGHNESS = 0.97;
	SPECULAR = 0.08;
	float flick = 0.55 + 0.45 * sin(TIME * 3.7 + wp.x * 2.3 + wp.z * 1.7 + a.g * 9.0);
	EMISSION = vec3(1.0, 0.3, 0.04) * glow * (crack * 3.0 * veins + 0.05) * flick * cover;
	// (soot settles over all of it long before the paint burns off: bright
	// paint left between the blotches looked like a leopard's coat)
	ALPHA = max(cover, smoothstep(0.0, 0.5, amount) * (0.68 + 0.24 * a.b));
}
