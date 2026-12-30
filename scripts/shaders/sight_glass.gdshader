shader_type spatial;
// The coated glass of a holographic sight, a hand's breadth from the eye: clear
// straight through, a cool film of the sky on it seen aslant, amber at the edge
// where the coating thins.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

void fragment() {
	float aslant = pow(1.0 - abs(dot(normalize(VIEW), NORMAL)), 3.0);
	vec2 off = abs(UV - 0.5) * 2.0;
	float rim = smoothstep(0.72, 1.0, max(off.x, off.y));
	ALBEDO = mix(vec3(0.05, 0.09, 0.12), vec3(0.16, 0.09, 0.03), rim);
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ROUGHNESS = 0.06;
	ALPHA = clamp(0.045 + 0.5 * aslant + 0.10 * rim, 0.0, 0.6);
}
