shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// Ash coming down round the fires near the camera (AshFall). Nothing here
// remembers anything: a flake's place is worked out afresh from the time, on a
// path that repeats through a box of air carried along with the camera, so it
// costs no simulation and is falling already wherever the view goes. A flake
// is drawn only where one of the `fires` would have dropped it.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 box = vec3(20.0, 8.0, 20.0);
uniform vec3 middle; // the box's, near the camera
uniform vec4 fires[6]; // where, and how far its ash carries
uniform float share[6]; // how thick it falls there
uniform int count = 0;
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
uniform vec3 light = vec3(0.6); // what the sun and the sky put on it (Vfx.fragment_light)
uniform float fire_light = 1.0;
varying flat vec3 v_lit;
varying flat float v_alight;
varying flat float v_cut;
varying float v_fade;

vec3 dice(float n) {
	return fract(sin(vec3(n * 12.9898, n * 78.233, n * 37.719) + 1.7) * vec3(43758.5453, 22578.1459, 19642.3490));
}

void vertex() {
	float n = float(INSTANCE_ID);
	vec3 a = dice(n + 1.0);
	vec3 b = dice(n + 417.0);
	float fall = mix(0.28, 0.75, a.x);
	vec3 p = a * box + TIME * (wind * mix(0.5, 0.95, b.y) + vec3(0.0, -fall, 0.0));
	// (light as paper, it slides from side to side as it comes down)
	float t = TIME * mix(0.9, 2.2, b.x) + b.z * 30.0;
	p += vec3(sin(t), 0.25 * sin(t * 2.0), cos(t * 0.83)) * mix(0.1, 0.45, b.z);
	p = middle + mod(p - middle, box) - box * 0.5;
	float near = 0.0;
	vec3 lit = light;
	for (int i = 0; i < count; i++) {
		// (it goes up on the heat and comes down round the fire, most of it downwind)
		vec3 from = p - fires[i].xyz - wind * fires[i].w * 0.6;
		float away = length(from * vec3(1.0, 0.45, 1.0)) / fires[i].w;
		near = max(near, share[i] * (1.0 - smoothstep(0.25, 1.0, away)));
		vec3 to = p - fires[i].xyz;
		lit += vec3(1.0, 0.42, 0.12) * fire_light * 2.2 / (2.0 + dot(to, to) * 0.35);
	}
	v_lit = lit;
	float away = distance(p, INV_VIEW_MATRIX[3].xyz);
	vec3 edge = abs(p - middle) / (box * 0.5);
	v_fade = (1.0 - smoothstep(0.75, 1.0, max(edge.x, max(edge.y, edge.z)))) * smoothstep(0.25, 0.7, away);
	// most of it is fine; now and then a whole curl of burnt paper or leaf
	float size = mix(0.009, 0.034, b.x * b.x * b.x) * (fract(n * 0.137) > 0.93 ? 1.7 : 1.0);
	float pixel = 2.2 * away / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float grow = max(1.0, pixel * 0.9 / size);
	v_fade /= grow * grow;
	v_cut = b.y;
	// (a few still have a live edge, close in)
	v_alight = step(0.86, b.z) * smoothstep(0.35, 0.8, near);
	float turn = TIME * mix(1.0, 4.0, b.y) + b.x * 6.28;
	vec3 axis = normalize(b - 0.5 + vec3(0.001));
	vec3 side = normalize(cross(axis, vec3(0.3, 1.0, 0.2)));
	vec3 other = cross(axis, side);
	vec3 across = side * cos(turn) + other * sin(turn);
	vec2 at = (UV - 0.5) * size * grow;
	p += across * at.x + axis * at.y * 1.4;
	bool falls = near > fract(n * 0.6180339) && v_fade > 0.02;
	VERTEX = falls ? (VIEW_MATRIX * vec4(p, 1.0)).xyz : vec3(0.0, 0.0, 1.0);
	MODELVIEW_MATRIX = mat4(1.0);
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float torn = textureLod(noise_tex, UV * 0.35 + v_cut * 7.0, 0.0).r - 0.5;
	float shape = length(at) + torn * 1.5;
	float body = 1.0 - smoothstep(0.62, 0.8, shape);
	// (pale where it burnt through, still black at the heart of some)
	vec3 grey = mix(vec3(0.05), vec3(0.5, 0.49, 0.47), smoothstep(-0.2, 0.25, torn + (v_cut - 0.35)));
	float rim = smoothstep(0.35, 0.65, shape) * v_alight * (0.6 + 0.4 * sin(TIME * 9.0 + v_cut * 50.0));
	ALBEDO = grey * v_lit + vec3(3.0, 0.7, 0.08) * rim;
	ALPHA = body * v_fade * 0.9;
}
