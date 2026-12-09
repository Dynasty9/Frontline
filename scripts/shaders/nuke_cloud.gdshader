// A nuclear burst's cloud (NukeFx): the fireball, the stem, the rolling cap
// and the dust thrown out along the ground, all the same billowing stuff. It
// starts white-hot and cools through orange and dull red to dirty smoke as
// `heat` falls from 1 to 0. Unshaded, no depth reads, so the browser's
// renderer draws it as Forward+ does; the light comes from which way each bit
// of it faces (the top of a billow lit, its underside in shadow).
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back, shadows_disabled;

uniform float heat = 1.0;  // 1 white-hot .. 0 cold smoke
uniform float alpha = 1.0;
uniform float t = 0.0;  // seconds since the burst, for the churning
uniform float roll = 1.0;  // how fast it churns (and which way: the cap rolls up its outside)
uniform float scale = 2.5;  // how fine its billows are
uniform vec3 smoke : source_color = vec3(0.36, 0.32, 0.29);

varying vec3 opos;
varying vec3 wn;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	float a = 0.5;
	float s = 0.0;
	for (int i = 0; i < 4; i++) {
		s += a * vnoise(p);
		p *= 2.03;
		a *= 0.5;
	}
	return s;
}

void vertex() {
	opos = VERTEX;
	// the billows stand out of the surface
	float n = fbm(VERTEX * scale + vec3(0.0, -t * 0.25 * roll, t * 0.07));
	VERTEX += NORMAL * (n - 0.5) * 0.45;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float n = fbm(opos * scale * 1.4 + vec3(0.0, -t * 0.4 * roll, t * 0.1));
	float up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	vec3 hot = mix(vec3(0.9, 0.18, 0.03), vec3(1.0, 0.92, 0.75), clamp(heat * 1.5 - 0.45 + n * 0.35, 0.0, 1.0));
	vec3 cold = smoke * (0.45 + 0.75 * up) * (0.75 + 0.5 * n);
	// it cools from the outside in: the folds go dark first
	float h = clamp(heat * 1.7 - (1.0 - n) * 0.7, 0.0, 1.0);
	ALBEDO = mix(cold, hot * (1.0 + 3.0 * heat), h);
	// a soft edge where the surface turns away, ragged with the billows
	float face = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALPHA = alpha * clamp(face * 1.8 - 0.1, 0.0, 1.0) * clamp(0.35 + n * 1.1, 0.0, 1.0);
}
