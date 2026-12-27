// The marks rounds leave where they strike (GunFx.mark): a pock in a wall
// with the chipped face round it paler than the stone, a hole punched into
// the earth with the soil it threw out darker round it, splintered wood.
// One quad laid flat on the face it struck (the instance's basis: x and y
// across the face, z out of it), drawn lit like the surface under it so it
// sits in the same light by day and by night. Ragged, never a clean circle;
// it fades out over its last third of life (INSTANCE_CUSTOM: born, life,
// seed, how deep the hole reads).
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_disabled, shadows_disabled;

uniform float now = 0.0;

varying vec4 v_c;
varying vec4 v_col;

void vertex() {
	v_c = INSTANCE_CUSTOM;
	v_col = COLOR;
}

void fragment() {
	float age = now - v_c.x;
	if (age < 0.0) {
		discard;
	}
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float a = atan(q.y, q.x);
	float s = v_c.z * 61.0;
	// a ragged edge: a few lobes, a few notches, turned by the seed
	// (and each its own way: how many, how deep, how lopsided)
	float own = fract(s * 0.731);
	float edge = 0.72 + (0.06 + 0.12 * own) * sin(a * 2.0 + s) + 0.09 * sin(a * (3.0 + floor(own * 4.0)) + s * 2.3) + 0.07 * sin(a * 7.0 + s * 1.7);
	float rr = r / edge;
	if (rr > 1.0) {
		discard;
	}
	float hole = smoothstep(0.34, 0.16, rr) * v_c.w;
	// the chipped or thrown-out ring, thinning to nothing at its edge,
	// broken up into flecks towards the outside
	float fleck = fract(sin(dot(floor(q * 9.0), vec2(12.9898, 78.233)) + s) * 43758.5453);
	float rim = smoothstep(1.0, 0.45, rr) * mix(1.0, step(0.35, fleck), smoothstep(0.5, 0.95, rr));
	float fade = 1.0 - smoothstep(v_c.y * 0.65, v_c.y, age);
	ALBEDO = mix(v_col.rgb, vec3(0.02, 0.018, 0.016), hole);
	ROUGHNESS = 0.95;
	ALPHA = clamp(max(hole, rim * v_col.a), 0.0, 1.0) * fade;
}
