shader_type spatial;
// Crude that has rained down round a burning well (OilFires): a black lake with
// a ragged shore, and the desert stained past it.
render_mode blend_mix, depth_draw_never, cull_back;

uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
instance uniform float seed = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float n = texture(noise_tex, UV * 1.3 + seed).r * 0.6 + texture(noise_tex, UV * 4.1 - seed).r * 0.4;
	float r = length(p) + (n - 0.5) * 0.75;
	float lake = 1.0 - smoothstep(0.42, 0.47, r);
	float stain = 1.0 - smoothstep(0.4, 0.98, r);
	ALBEDO = mix(vec3(0.035, 0.024, 0.015), vec3(0.006, 0.005, 0.0045), lake);
	// (thick crude under a film of dust: a dull sheen, not the sky in a pond)
	ROUGHNESS = mix(0.9, 0.42, lake);
	SPECULAR = mix(0.2, 0.15, lake);
	ALPHA = max(lake * 0.97, stain * 0.8) * (1.0 - smoothstep(0.9, 1.0, length(p)));
}
