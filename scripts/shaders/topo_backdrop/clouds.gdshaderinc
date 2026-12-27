
shader_type canvas_item;

// Keep the five passes, but give the driver a uniform loop bound. Expanding
// the noise calculation five times can stall the first draw on Mesa.
uniform int octaves = 5;

uniform float aspect = 1.7778;
uniform float clock = 0.0;
uniform vec2 lean = vec2(0.0);
uniform float pan = 0.0;
uniform float strength = 0.0;

// an integer hash (pcg2d): a sine hash rounds differently for the same corner
// seen from two cells at these coordinates, and the clouds would come out in blocks
float hash(vec2 p) {
	uvec2 v = uvec2(ivec2(p));
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	return float(v.x) * (1.0 / 4294967295.0);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < octaves; i++) {
		s += a * vnoise(p);
		p = p * 2.03 + vec2(17.1, 9.3);
		a *= 0.5;
	}
	return s;
}

// how much cloud there is at c (cloud space), its shape slowly turning over
float cover(vec2 c, float t) {
	float w = fbm(c * 0.45 + vec2(t * 0.012, 0.0));
	return fbm(c + vec2(w * 0.9, w * 0.4));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	// faster than the ground as the view pans (they're nearer), plus a little wind
	vec2 c = ((p - lean * 1.8) + vec2(clock * (pan * 2.4 + 0.006), clock * 0.0025)) * 1.6;
	float cloud = smoothstep(0.45, 0.7, cover(c, clock));
	float shadow = smoothstep(0.44, 0.71, cover(c - vec2(0.1, 0.065), clock));
	float a_cloud = cloud * 0.085 * strength;
	float a_shadow = shadow * 0.4 * strength;
	float a = a_cloud + a_shadow * (1.0 - a_cloud);
	COLOR = vec4(vec3(0.74, 0.79, 0.84) * a_cloud / max(a, 1e-4), a);
}
