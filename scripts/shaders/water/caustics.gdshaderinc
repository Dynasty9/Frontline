
vec2 caustic_hash(vec2 c) {
	return fract(sin(vec2(dot(c, vec2(127.1, 311.7)), dot(c, vec2(269.5, 183.3)))) * 43758.5453);
}

float caustic_net(vec2 x, float t, float soft) {
	float px = length(fwidth(x));
	if (px >= 0.6) { return 0.0; }  // the net has faded below a pixel
	vec2 n = floor(x);
	vec2 f = fract(x);
	float f1 = 8.0;
	float f2 = 8.0;
	float f3 = 8.0;
	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			// (a centre anywhere in its cell, wandering about it: no rows or columns)
			vec2 h = caustic_hash(n + g);
			vec2 o = 0.5 + 0.5 * sin(t * (0.6 + 0.8 * h.yx) + 6.2831 * h);
			vec2 offset = g + o - f;
			float d = dot(offset, offset);
			if (d < f1) {
				f3 = f2;
				f2 = f1;
				f1 = d;
			} else if (d < f2) {
				f3 = f2;
				f2 = d;
			} else if (d < f3) {
				f3 = d;
			}
		}
	}
	// Only the nearest three cells need their actual distances.
	f1 = sqrt(f1);
	f2 = sqrt(f2);
	f3 = sqrt(f3);
	// Widen subpixel lines and fade the net before it sparkles.
	float w = max(mix(0.05, 0.14, soft), px * 1.2);
	float line = 1.0 - smoothstep(0.0, w, f2 - f1);
	float node = 1.0 - smoothstep(0.0, w * 3.0, f3 - f1);
	return (line * line * 0.85 + node * node * 2.2) * mix(1.0, 0.45, soft) * (1.0 - smoothstep(0.25, 0.6, px));
}

// the light at p (m): two nets of cells about 0.6 and 0.45 m across,
// scrolling different ways, where both are bright the light comes together
// brightest (the min), the rest of each net fainter; `split` shifts it for a
// colour's own fringe
float caustic_light(vec2 p, float soft, float split) {
	// warped by the slow swell of the chop at two scales, so no line runs straight
	vec2 warp = texture(chop_tex, p / 23.0 + vec2(water_time * 0.008, -water_time * 0.006)).xy - 0.5;
	warp += (texture(chop_tex, p / 7.3 - vec2(water_time * 0.011, water_time * 0.007)).xy - 0.5) * 0.5;
	vec2 q = p + warp * 1.1 + split;
	// the two nets turned against each other (37 and -21 degrees) at scales
	// that never line up
	vec2 qa = mat2(vec2(0.7986, 0.6018), vec2(-0.6018, 0.7986)) * q;
	vec2 qb = mat2(vec2(0.9336, -0.3584), vec2(0.3584, 0.9336)) * q;
	float a = caustic_net(qa / 0.6 + vec2(water_time * 0.05, water_time * 0.02), water_time * 0.5, soft);
	float b = caustic_net(qb / 0.437 - vec2(water_time * 0.03, -water_time * 0.045) + 3.1, water_time * 0.6 + 1.0, soft);
	return min(a, b) * 1.6 + (a + b) * 0.3;
}
