
shader_type spatial;
render_mode cull_disabled;

// rat, hare, river fish (a perch), dolphin, sea fish (a mackerel), crab (sRGB): back, belly, fins and tail (a crab's legs), dark, pink, white
const vec3 PAL[36] = {
	vec3(0.4, 0.34, 0.28), vec3(0.6, 0.55, 0.49), vec3(0.4, 0.33, 0.28), vec3(0.06, 0.05, 0.05), vec3(0.68, 0.5, 0.47), vec3(0.85, 0.83, 0.8),
	vec3(0.52, 0.41, 0.28), vec3(0.82, 0.77, 0.68), vec3(0.5, 0.4, 0.28), vec3(0.08, 0.07, 0.06), vec3(0.62, 0.46, 0.4), vec3(0.95, 0.95, 0.93),
	vec3(0.38, 0.44, 0.26), vec3(0.82, 0.78, 0.6), vec3(0.78, 0.42, 0.22), vec3(0.06, 0.06, 0.05), vec3(0.78, 0.62, 0.3), vec3(0.85, 0.85, 0.82),
	vec3(0.24, 0.27, 0.31), vec3(0.74, 0.76, 0.78), vec3(0.21, 0.23, 0.27), vec3(0.06, 0.06, 0.07), vec3(0.62, 0.62, 0.64), vec3(0.9, 0.9, 0.9),
	vec3(0.22, 0.42, 0.42), vec3(0.88, 0.9, 0.9), vec3(0.42, 0.48, 0.5), vec3(0.06, 0.06, 0.07), vec3(0.6, 0.6, 0.62), vec3(0.9, 0.9, 0.9),
	vec3(0.5, 0.27, 0.17), vec3(0.84, 0.72, 0.56), vec3(0.6, 0.35, 0.21), vec3(0.05, 0.04, 0.04), vec3(0.88, 0.72, 0.58), vec3(0.9, 0.9, 0.88)
};
// how many waves to the metre run down each one's body
const float WAVE[6] = {28.0, 8.0, 15.0, 2.6, 15.0, 150.0};

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

varying vec3 col;
varying float wet;
varying vec3 lp;  // where on the body, as modelled (for fur and scales)
varying vec3 mp;  // (the same, unscaled and unbent: for a fish's markings)
varying float up;  // how far the surface faces up, on the body as modelled
varying float fin;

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
	int sp = clamp(int(INSTANCE_CUSTOM.g * 8.0 + 0.5), 0, 5);
	bool crab = sp == 5;
	lp = VERTEX * (sp >= 2 ? (sp == 3 ? 6.0 : 90.0) : 70.0);
	mp = VERTEX;
	up = NORMAL.y;
	float bend = sin(INSTANCE_CUSTOM.r * TAU - VERTEX.z * WAVE[sp]) * INSTANCE_CUSTOM.b * UV2.x;
	if (INSTANCE_CUSTOM.a > 0.5) {
		VERTEX.y += bend;
	} else {
		VERTEX.x += bend;
	}
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// countershaded, as nearly every animal is: dark above, pale beneath, the
	// two blending round the flanks (a fish's line sits a little higher)
	if (part <= 1) {
		col = mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(sp >= 2 ? -0.35 : -0.6, sp >= 2 ? 0.45 : 0.3, NORMAL.y));
	} else {
		col = PAL[sp * 6 + part];
	}
	// (a crab's shell has a dull shine: neither fur nor fish)
	wet = crab ? 0.3 : (sp >= 2 ? (sp == 3 ? 0.6 : 1.0) : 0.0);
	// (a fish's fins and eyes aren't silvered like its sides; the code for a
	// perch's or a mackerel's markings rides in the fourth place)
	fin = sp >= 2 && !crab && part >= 2 ? 1.0 : 0.0;
	wet += sp == 4 ? 2.0 : (sp == 2 ? 1.0 : 0.0);
}

void fragment() {
	// (a fin is a single sheet, seen from either side: it faces the eye
	// whichever way its triangle happens to wind)
	if (fin > 0.5 ? dot(NORMAL, VIEW) < 0.0 : !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// fur has a grain, a fish's scales a fine glint; a dolphin's skin is smooth
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(lp) * 0.6 + vnoise(lp * 2.4) * 0.4;
	}
	float w = clamp(wet, 0.0, 1.0);
	float fish = wet > 2.5 ? 2.0 : (wet > 1.5 ? 1.0 : 0.0);  // 1 a perch, 2 a mackerel
	vec3 c = col;
	float silver = 0.0;
	if (detail < 1 && fin < 0.5) {
		silver = fish > 0.5 ? 0.35 : 0.0;  // (far off: plain colours, no markings)
	} else if (fish > 0.5 && fin < 0.5) {
		// above the belly, the markings: a perch's dark bars down the flanks, a
		// mackerel's wavy black stripes across its back; a line along each side,
		// and the gill cover's edge
		float flank = smoothstep(-0.55, 0.1, up);
		float mark = 0.0;
		if (fish < 1.5) {
			float bars = smoothstep(0.45, 0.85, sin((mp.z + 0.06) * 165.0 + mp.y * 20.0) * 0.5 + 0.5);
			mark = bars * flank * smoothstep(-0.11, -0.07, mp.z) * smoothstep(0.1, 0.06, mp.z) * 0.75;
		} else {
			float wave = sin((mp.z + sin(mp.y * 260.0) * 0.006) * 330.0);
			mark = smoothstep(0.55, 0.9, wave) * smoothstep(0.15, 0.55, up) * smoothstep(-0.12, -0.08, mp.z) * 0.85;
		}
		mark = max(mark, (1.0 - smoothstep(0.0, 0.0018, abs(mp.y - 0.012 + mp.z * 0.06))) * smoothstep(-0.6, -0.2, up) * smoothstep(0.1, 0.05, mp.z) * 0.35);
		mark = max(mark, (1.0 - smoothstep(0.0, 0.003, abs(mp.z + 0.108 - mp.y * 0.25))) * 0.4);
		// the mouth, a dark cut back from the snout
		mark = max(mark, (1.0 - smoothstep(0.0, 0.0016, abs(mp.y + 0.0045))) * (1.0 - smoothstep(-0.158, -0.148, mp.z)) * 0.8);
		c = mix(c, PAL[int(fish) == 1 ? 15 : 27], mark);
		// the scales: silver under the colour, brightest on the belly
		silver = mix(0.55, 0.25, smoothstep(-0.4, 0.5, up)) * (1.0 - mark);
	} else if (fish > 0.5 && mp.x * mp.x < 0.0001) {
		// the fins down the middle: a perch's dorsals are grey-green (the first
		// with a black spot at its back), only the fins below bright orange, the
		// tail between; each fin's rays show as fine lines
		if (fish < 1.5 && mp.y > 0.04 && mp.z < 0.1) {
			c = mix(PAL[12], PAL[15], 0.35 + 0.5 * (1.0 - smoothstep(0.0, 0.012, length(mp.yz - vec2(0.068, -0.005)))));
		} else if (mp.z > 0.11) {
			c = mix(c, PAL[fish < 1.5 ? 12 : 24], 0.4);
		}
		if (detail >= 1) {
			float ray = mp.z > 0.11 ? atan(mp.y, mp.z - 0.11) * 70.0 : mp.z * 900.0;
			c *= 0.86 + 0.14 * sin(ray);
		}
	}
	if (wet > 0.5 && wet < 0.7 && fin < 0.5) {
		// a bottlenose: a dark cape along the back, a paler grey down the flanks
		// sweeping up behind the flipper, the belly palest
		float cape = smoothstep(0.35, 0.6, up + 0.18 * sin(mp.z * 2.6 + 0.6));
		c = mix(mix(PAL[19], PAL[18], 0.55), PAL[18] * 0.8, cape);
		c = mix(PAL[19], c, smoothstep(-0.75, -0.35, up));
	}
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2)) * mix(0.82 + 0.34 * n, 0.94 + 0.12 * n, w);  // (clamped: see the bird shader)
	// fur is matte and catches the light at the edge; a fish is silvered, a dolphin wet
	ROUGHNESS = fish > 0.5 ? mix(0.3 + 0.15 * n, 0.55, fin) : mix(0.9, 0.28, w);
	SPECULAR = mix(0.18, 0.55, w);
	METALLIC = fish > 0.5 ? silver * (1.0 - fin) : 0.0;
	RIM = fish > 0.5 ? 0.25 * (1.0 - fin) : 0.4 * (1.0 - w);
	RIM_TINT = 0.6;
}
