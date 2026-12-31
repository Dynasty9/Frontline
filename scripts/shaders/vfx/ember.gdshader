shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// A fleck of burning wood, leaf or grass carried up out of a fire: yellow-hot
// as it leaves the flames, cooling through orange to a dull red as it goes,
// guttering and flaring as the air catches it. COLOR.a is how much of it is
// left alight, COLOR.g how hot it still is (FireViews' colour ramps).
uniform float intensity = 5.0;
varying flat float v_flare;
varying flat float v_thin;

void vertex() {
	float own = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	// (each in its own time: some burn steadily, some wink nearly out and catch again)
	float beat = 0.5 + 0.5 * sin(TIME * mix(5.0, 17.0, own) + own * 40.0);
	v_flare = mix(1.0, beat * beat * 1.5, 0.35 + 0.5 * fract(own * 7.7));
	// never thinner than a pixel, or a distant fire's embers crawl and glitter:
	// it is drawn as wide as one, and as much fainter
	float away = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.05);
	float width = length(MODEL_MATRIX[0].xyz) * 0.03;
	float pixel = 2.2 * away / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float grow = max(1.0, pixel * 1.3 / max(width, 0.0001));
	v_thin = 1.0 / (grow * sqrt(grow));
	VERTEX.xy *= vec2(grow, max(1.0, grow * 0.5));
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float body = 1.0 - smoothstep(0.25, 1.0, length(at));
	float heat = clamp(COLOR.g * v_flare, 0.0, 1.0);
	vec3 glow = mix(vec3(0.5, 0.035, 0.004), vec3(1.0, 0.22, 0.03), smoothstep(0.05, 0.5, heat));
	glow = mix(glow, vec3(1.0, 0.55, 0.18), smoothstep(0.55, 1.0, heat));
	ALBEDO = glow * intensity * mix(0.25, 1.0, heat) * body * COLOR.a * v_thin;
	ALPHA = clamp(body * COLOR.a, 0.0, 1.0);
}
