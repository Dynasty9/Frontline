shader_type spatial;
// The smoke off a blown oil well (OilFires): one ribbon along the way the wind
// takes it, turned to the camera, its billows drawn and lit here. (Built of
// puffs it took hundreds, one over another, and their edges piled up into a
// stack of cut-outs.)
// VERTEX is the middle of the column there and NORMAL the way it is going.
// UV.x runs across it, 0 to 1; UV.y is how many of its own widths it has come,
// so billows keep their proportions as it spreads. UV2: its half width (m), and
// how far through its life it is.
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;

uniform vec3 veil_col = vec3(0.4, 0.3, 0.2);  // (linear) the dust in the air between
uniform vec3 veil_glow = vec3(0.0);  // and how much brighter toward the sun
uniform float veil_from = 80.0;
uniform float veil_span = 700.0;
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform float fire = 1.0;
instance uniform float seed = 0.0;
instance uniform float pale = 0.0;  // 0: a fierce fire's black, 1: the grey of one nearly out
instance uniform float speed = 9.0;  // how fast it goes (m/s)

const float WIDE = 1.7;  // the ribbon's half width, against the column's own: room for its billows
const float TURN = 5.0;  // seconds a pattern is carried along before it hands over to a fresh one

varying vec3 v_view;
varying vec3 v_side;
varying vec3 v_along;
varying vec2 v_size;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

// Cauliflower: rounded heads with creases between them, 0 to 1. `soft` rounds
// the creases off: sharp in the hot young column, lost as it is drawn out. (Kept
// sharp, they showed as a web of bright cracks wherever the smoke wore thin.)
float billows(vec2 p, float soft) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		float v = noise(p);
		float ridge = v * 2.0 - 1.0;
		s += a * (i == 0 ? v : mix(sqrt(sqrt(ridge * ridge + 0.02)), 0.35 + 0.6 * v, soft));
		p = mat2(vec2(1.5, 1.3), vec2(-1.3, 1.5)) * p + 11.7;
		a *= 0.48;
	}
	return s / 0.92;
}

// The billows at a place in the column: two patterns carried along with it,
// each handing over to the other before it has been drawn out too far.
float rolling(vec2 p, float rate, float soft) {
	float t = TIME / TURN + seed * 7.0;
	float a = fract(t);
	float b = fract(t + 0.5);
	// (the edges lag behind the middle, which rolls them over. Only so far: near
	// a tall fire's foot, where it goes by many widths a second, the whole lag
	// sheared the billows into rows of chevrons)
	float drag = rate * TURN - min(rate * TURN * 0.35, 0.8) * p.x * p.x;
	float na = billows(vec2(p.x * 1.5, p.y * 1.5 - (a - 0.5) * drag * 1.5) + floor(t) * 13.3 + seed * 41.0, soft);
	float nb = billows(vec2(p.x * 1.5, p.y * 1.5 - (b - 0.5) * drag * 1.5) + floor(t + 0.5) * 13.3 + seed * 41.0 + 71.0, soft);
	return mix(na, nb, abs(a - 0.5) * 2.0);
}

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 to = normalize(INV_VIEW_MATRIX[3].xyz - at);
	v_along = NORMAL;
	vec3 side = cross(NORMAL, to);
	v_side = side / max(length(side), 0.05);
	vec3 w = at + v_side * (UV.x - 0.5) * 2.0 * WIDE * UV2.x;
	v_size = UV2;
	v_view = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
	VERTEX = v_view;
}

void fragment() {
	float age = v_size.y;
	vec2 p = vec2((UV.x - 0.5) * 2.0 * WIDE, UV.y);
	// it snakes a little on its way
	p.x += (noise(vec2(UV.y * 0.55 - TIME * 0.06, seed * 19.0)) - 0.5) * 0.7 * smoothstep(0.0, 0.15, age);
	float rate = speed / max(v_size.x, 1.0);
	float soft = clamp(max(smoothstep(0.08, 0.45, age), pale * 0.7), 0.0, 1.0);
	float n = rolling(p, rate, soft);
	// (which way it faces is read off its big billows alone, over a good step:
	// with every crease lit from one side it was a pillar of rock)
	const float NEAR = 0.3;
	float broad = rolling(p, rate, 1.0);
	vec2 slope = vec2(rolling(p + vec2(NEAR, 0.0), rate, 1.0) - broad, rolling(p + vec2(0.0, NEAR), rate, 1.0) - broad) / NEAR;
	// how much smoke the eye looks through: a round column with heads standing out of it
	// (the creases shade it, but are never deep enough to see through)
	float thick = max(n, 0.42);
	float body = 1.0 - p.x * p.x + (thick - 0.55) * mix(1.7, 1.9, age);
	float edge = mix(0.3, 1.25, smoothstep(0.0, 0.8, age));
	float a = smoothstep(0.0, edge, body);
	// and as it goes on it wears through and is lost in the haze
	a *= 1.0 - smoothstep(0.3, 0.9, age + (0.55 - thick) * 0.3);
	a *= smoothstep(1.0, 0.8, abs(UV.x - 0.5) * 2.0) * smoothstep(0.0, 0.012, age);
	if (a < 0.004) {
		discard;
	}
	// the way each head faces: across, along, and toward the camera
	vec3 toward = normalize(cross(v_side, v_along));
	vec3 eye = normalize(-v_view);
	vec3 eye_w = (INV_VIEW_MATRIX * vec4(eye, 0.0)).xyz;
	toward *= sign(dot(toward, eye_w));
	float x = clamp(p.x, -1.0, 1.0);
	vec3 face = normalize(v_side * (x * 0.9 - slope.x * 0.75) + v_along * (-slope.y * 0.75) + toward * (0.35 + sqrt(1.0 - x * x) * 0.6));
	float lit = clamp(dot(face, sun_dir) * 0.65 + 0.35, 0.0, 1.0);
	float crease = smoothstep(0.36, 0.68, n);
	vec3 soot = mix(vec3(0.02, 0.019, 0.018), vec3(0.05, 0.046, 0.041), smoothstep(0.05, 0.8, age));
	soot *= mix(1.0, 3.4, pale);
	vec3 col = soot * (sun_col * sun_energy * lit * lit * 1.5 + amb_col * amb_energy * (0.9 + 1.3 * face.y)) * mix(mix(0.3, 0.7, age), 1.5, crease);
	// the fire under it shows in the creases where it leaves the flame
	col += vec3(1.0, 0.3, 0.05) * fire * (1.0 - pale) * exp(-age * 38.0) * (0.25 + 1.1 * (1.0 - crease));
	// thin smoke with the sun behind it glows
	float back = pow(max(dot(-eye_w, sun_dir), 0.0), 6.0);
	col += sun_col * sun_energy * soot * back * smoothstep(0.35, 1.0, abs(p.x)) * (1.0 - a) * 1.2;
	float through = exp(-max(length(v_view) - veil_from, 0.0) / veil_span);
	float veil_sun = pow(max(dot(-eye_w, sun_dir), 0.0), 8.0);
	ALBEDO = mix(veil_col + veil_glow * veil_sun, col, through);
	ALPHA = min(a, 0.985) * mix(1.0, 0.72, pale);
}
