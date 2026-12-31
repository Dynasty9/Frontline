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
	vec3 color = vec3(0.010, 0.009, 0.008);
	float fire = 0.0;
	float seen = 1.0;
	for (int i = 0; i < 4; i++) {
		float deep = 0.25 + 0.75 * float(i);
		vec2 q = on_wall.xy + ray.xy * deep;
		float up = clamp(q.y / opening.y + 0.5, 0.0, 1.3);
		vec2 at = vec2(q.x * 0.33 + seed + float(i) * 0.37, q.y * 0.17 - TIME * (0.42 - 0.05 * float(i)));
		float broad = texture(noise_tex, at).r;
		float fine = texture(noise_tex, at * 2.7 + broad * 0.2).g;
		// (it reaches for the opening, where the air is: thickest at the top)
		float tongue = smoothstep(0.60 - 0.12 * burn - 0.10 * up, 0.84 - 0.10 * burn, broad * 0.65 + fine * 0.35);
		fire += tongue * seen;
		seen *= 1.0 - tongue * 0.75;
	}
	fire *= burn;
	// its light on the smoke in the room, more of it lower down where it's thin
	float swell = 0.8 + 0.2 * sin(TIME * 5.3 + seed * 40.0) * sin(TIME * 3.1 + seed * 11.0);
	color += vec3(0.42, 0.10, 0.012) * burn * swell * (0.35 + 0.65 * (0.5 - on_wall.y / opening.y));
	color += mix(vec3(1.5, 0.32, 0.03), vec3(2.1, 0.92, 0.17), smoothstep(0.35, 1.3, fire)) * min(fire, 1.1);
	ALBEDO = color;
	// (the smoke comes down from the head of the window as the room fills)
	float level = on_wall.y / opening.y + 0.5 + (texture(noise_tex, vec2(on_wall.x * 0.4 + seed, TIME * 0.05)).r - 0.5) * 0.5;
	ALPHA = max(smoothstep(1.1 - black * 1.6, 1.4 - black * 1.6, level) * 0.98, clamp(fire, 0.0, 1.0));
}
