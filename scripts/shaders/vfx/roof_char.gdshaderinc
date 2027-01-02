
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float amount = 0.0;
uniform float glow = 0.0;
uniform float eaves = 0.0;
uniform float ridge = 1.0;
uniform vec4 vents[4];
varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 big = texture(noise_tex, wp.xz * 0.21).rgb;
	vec3 fine = texture(noise_tex, wp.xz * 1.7 + 0.37).rgb;
	float up = clamp((wp.y - eaves) / max(ridge - eaves, 0.2), 0.0, 1.0);
	// (the slopes only: gables, chimneys and the walls under it keep the ordinary soot)
	float slope = smoothstep(0.2, 0.45, wn.y);
	// soot through the tiles, in streaks up the slope (stretched along the fall line)
	float streak = texture(noise_tex, vec2(wp.x * 1.3 + wp.z * 0.2, wp.y * 0.35 + wp.z * 1.3) * 0.5).g;
	float soot = amount * (0.25 + 0.75 * up) * (0.45 + 0.55 * big.r) * (0.7 + 0.6 * streak);
	float hole = 0.0;
	float rim = 0.0;
	for (int i = 0; i < 4; i++) {
		vec4 v = vents[i];
		if (v.w < 0.01) {
			continue;
		}
		vec2 d = wp.xz - v.xz;
		// (torn, not round: a few lobes where the battens gave way)
		float a = atan(d.y, d.x);
		float lobes = texture(noise_tex, vec2(cos(a), sin(a)) * 0.22 + v.xz * 0.05).r;
		float r = length(d) / v.w * (0.7 + 0.6 * lobes) + (fine.g - 0.5) * 0.25;
		hole = max(hole, 1.0 - smoothstep(0.9, 1.0, r));
		rim = max(rim, smoothstep(0.82, 0.97, r) * (1.0 - smoothstep(1.0, 1.18, r)));
		// blackened above it, up the slope, by the flames and smoke pouring out of it
		float above = clamp((wp.y - v.y) * 1.2 + 0.4, 0.0, 1.0);
		soot = max(soot, (1.0 - smoothstep(1.0, 1.8 + 1.6 * above, r)) * (0.75 + 0.2 * fine.r));
	}
	hole *= slope;
	// (a batten end alight here and there, the rest black: glowing all the way
	// round, the hole wore a string of beads)
	float lit = smoothstep(0.5, 0.72, texture(noise_tex, wp.xz * 0.47 + vec2(0.13, TIME * 0.012)).g);
	rim *= slope;
	soot *= mix(0.45, 1.0, slope);
	vec3 c = vec3(0.022, 0.02, 0.018) * (0.8 + 0.4 * fine.b);
	ALBEDO = mix(c, vec3(0.006, 0.005, 0.004), hole);
	ROUGHNESS = 0.96;
	SPECULAR = 0.06;
	float flick = 0.55 + 0.45 * sin(TIME * 3.9 + wp.x * 2.9 + wp.z * 2.1 + fine.r * 7.0);
	// (in the hole: the dark of the loft, the odd coal of a fallen rafter;
	// round it the charred batten ends, a dull red)
	float coals = smoothstep(0.62, 0.85, texture(noise_tex, wp.xz * 0.6 + 0.81).r) * (0.5 + 0.5 * flick);
	EMISSION = vec3(0.9, 0.17, 0.025) * glow * (hole * (0.02 + coals * 0.8) + rim * lit * (0.25 + 0.3 * flick));
	ALPHA = clamp(max(max(soot * 0.85, hole), rim), 0.0, 1.0);
}
