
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
	// Burnt timber splits into blocks as it shrinks, like the hide of an
	// alligator: black plates with deep cracks between them, broad cracks
	// first and finer ones across the plates. The fire lives on in the cracks,
	// in patches where the draught gets at it; when that's out, the plates'
	// edges are left grey with ash.
	vec3 plates = tri(wp + 1.3, wn, 0.9);
	float broad = 1.0 - smoothstep(0.22, 0.4, b.g);
	float fine = 1.0 - smoothstep(0.2, 0.36, plates.g);
	float crack = max(broad, fine * 0.7);
	float draught = smoothstep(0.5, 0.74, a.b * 0.6 + a.r * 0.4 + 0.12 * sin(TIME * 0.37 + a.g * 12.0));
	vec3 c = vec3(0.012, 0.0105, 0.0095) * (0.6 + 0.9 * plates.r) * (1.0 - 0.75 * crack * veins);
	float ashen = smoothstep(0.5, 0.75, b.b * 0.6 + plates.b * 0.4) * (0.35 + 0.65 * clamp(wn.y, 0.0, 1.0));
	c = mix(c, vec3(0.13, 0.125, 0.117) * (0.6 + 0.7 * plates.r), ashen * 0.6 * (1.0 - glow) * (1.0 - crack));
	ALBEDO = c;
	ROUGHNESS = 0.97;
	SPECULAR = 0.08;
	float flick = 0.55 + 0.45 * sin(TIME * 3.7 + wp.x * 2.3 + wp.z * 1.7 + a.g * 9.0);
	// (hottest down in the crack, a dull red on the lips of it)
	float live = crack * crack * draught;
	vec3 coal = mix(vec3(0.6, 0.035, 0.004), vec3(1.0, 0.24, 0.03), smoothstep(0.3, 0.9, live));
	EMISSION = coal * glow * (live * 1.5 * veins + 0.02) * flick * cover;
	// (soot settles over all of it long before the paint burns off: bright
	// paint left between the blotches looked like a leopard's coat)
	ALPHA = max(cover, smoothstep(0.0, 0.5, amount) * (0.68 + 0.24 * a.b));
}
