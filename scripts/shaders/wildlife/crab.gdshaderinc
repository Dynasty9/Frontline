
shader_type spatial;
render_mode cull_disabled;

// a shore crab (sRGB): back, belly, legs, dark, pink, white
const vec3 PAL[6] = {
	vec3(0.5, 0.27, 0.17), vec3(0.84, 0.72, 0.56), vec3(0.6, 0.35, 0.21), vec3(0.05, 0.04, 0.04), vec3(0.88, 0.72, 0.58), vec3(0.9, 0.9, 0.88)
};
// how many waves to the metre run along its legs
const float WAVE = 150.0;

// the level of detail this material draws (2 near: the shell's grain)
uniform int detail = 2;

varying vec3 col;
varying vec3 lp;  // where on the body, as modelled (for the shell's grain)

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

void vertex() {
	lp = VERTEX * 90.0;
	// its feet lift one after another as it scuttles
	VERTEX.y += sin(INSTANCE_CUSTOM.r * TAU - VERTEX.z * WAVE) * INSTANCE_CUSTOM.b * UV2.x;
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// (dark above, pale beneath)
	col = part <= 1 ? mix(PAL[1], PAL[0], smoothstep(-0.35, 0.45, NORMAL.y)) : PAL[part];
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(lp) * 0.6 + vnoise(lp * 2.4) * 0.4;
	}
	// (clamped: see the bird shader; a shell has a dull shine)
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2)) * (0.86 + 0.27 * n);
	ROUGHNESS = 0.71;
	SPECULAR = 0.29;
	RIM = 0.28;
	RIM_TINT = 0.6;
}
