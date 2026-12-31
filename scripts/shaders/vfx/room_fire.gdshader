shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded, shadows_disabled;

// A window with the room behind it burning (WindowBlaze): the curtains, the
// furniture and the glass go black in the smoke, and deep in it the fire rolls
// up the walls and along under the ceiling. The eye's line is followed in
// through the opening, so the fire stands in the room and not on the pane.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 opening = vec2(1.3, 1.0); // (m)
uniform float burn = 0.0; // how hard it burns, 0 to 1
uniform float black = 0.0; // how far the smoke has filled it: it stays when the fire is out
uniform float seed = 0.0;
varying vec3 on_wall;
varying vec3 into;

void vertex() {
	on_wall = VERTEX;
	into = VERTEX - (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
}

void fragment() {
	vec3 ray = into / max(-into.z, 0.05);
	float swell = 0.8 + 0.2 * sin(TIME * 5.3 + seed * 40.0) * sin(TIME * 3.1 + seed * 11.0);
	vec3 color = vec3(0.0);
	float seen = 1.0;
	float fire = 0.0;
	// (from the opening back to the far wall: tongues standing in the room,
	// and between them smoke, lit from below, that hides more the deeper it is)
	for (int i = 0; i < 5; i++) {
		float n = float(i);
		float deep = 0.15 + n * n * 0.16 + n * 0.12;
		vec2 q = on_wall.xy + ray.xy * deep;
		float up = clamp((q.y + opening.y * 0.5 + deep * 0.2) / (opening.y + deep * 0.4), 0.0, 1.0);
		vec2 at = vec2(q.x * 0.55 + seed * 7.0 + n * 0.37, q.y * 0.22 - TIME * (0.5 - 0.05 * n));
		float broad = texture(noise_tex, at * 0.5).r;
		float fine = texture(noise_tex, at * 1.7 + broad * 0.15).g;
		float body = broad * 0.62 + fine * 0.38;
		float sill = mix(0.69, 0.56, burn) + 0.1 * up;
		float tongue = smoothstep(sill, sill + 0.14, body) * burn;
		float heart = smoothstep(sill + 0.08, sill + 0.26, body);
		vec3 flame = mix(vec3(0.85, 0.16, 0.012), vec3(2.4, 1.0, 0.17), heart);
		color += flame * tongue * seen;
		fire = max(fire, tongue);
		seen *= 1.0 - tongue * 0.8;
		float smoke = 0.3 + 0.3 * up;
		color += (vec3(0.010, 0.009, 0.008) + vec3(0.30, 0.055, 0.006) * burn * swell * (1.0 - up) * (0.4 + broad)) * smoke * seen;
		seen *= 1.0 - smoke;
	}
	color += vec3(0.008, 0.007, 0.006) * seen;
	// (darker into its corners: the opening has a depth)
	vec2 edge = opening * 0.5 - abs(on_wall.xy);
	color *= mix(0.45, 1.0, smoothstep(0.0, 0.22, min(edge.x, edge.y)));
	ALBEDO = color;
	// (the smoke comes down from the head of the window as the room fills)
	float level = on_wall.y / opening.y + 0.5 + (texture(noise_tex, vec2(on_wall.x * 0.4 + seed, TIME * 0.05)).r - 0.5) * 0.5;
	ALPHA = max(smoothstep(1.1 - black * 1.6, 1.4 - black * 1.6, level) * 0.98, fire);
}
