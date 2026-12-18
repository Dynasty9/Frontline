
const float LOWLAND_SPAN = 200.0;  // (BackdropCountry.LOWLAND_SPAN)
// Crags, ribs and gullies too fine for the 9 m backdrop bake: ridged value noise
// (a sine-free hash, steady at these coordinates on every GPU), scenery only.
float crag_hash(vec2 c) {
	vec3 q = fract(vec3(c.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}
float crag_value(vec2 p) {
	vec2 c = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(crag_hash(c), crag_hash(c + vec2(1.0, 0.0)), u.x),
		mix(crag_hash(c + vec2(0.0, 1.0)), crag_hash(c + vec2(1.0, 1.0)), u.x), u.y);
}
float scenery_crags(vec2 p) {
	float sum = 0.0;
	float weight = 0.5;
	vec2 q = p / 140.0;
	for (int octave = 0; octave < 4; octave++) {
		float ridge = 1.0 - abs(crag_value(q) * 2.0 - 1.0);
		sum += ridge * ridge * weight;
		q = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * q + vec2(17.3, 9.1);
		weight *= 0.5;
	}
	return sum - 0.33;  // (about zero on average: the massif keeps its height)
}

float backdrop(vec2 p) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	float shore = scenery_shore(p, sea_x);
	float coast = 1.0 - smoothstep(shore - 90.0, shore, p.x);
	vec2 uv = (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0);
	float hills;
	if (snow_line >= 9999.0) {
		// Lowland country round a level field (BackdropCountry.lowland_image).
		hills = textureLod(backdrop_tex, uv, 0.0).r * LOWLAND_SPAN;
	} else {
		float mountain = textureLod(backdrop_tex, uv, 0.0).r;
		hills = pow(smoothstep(0.18, 0.88, mountain), 2.2) * 440.0;
		// Tall massifs belong behind the water and foothills, leaving the near valley open.
		hills *= 1.0 + 1.1 * smoothstep(600.0, 1100.0, edge);
		// The survey's broad ridges break into crags in proportion to the massif.
		hills *= 1.0 + scenery_crags(p) * 0.12;
		// Saddles notch the high ridges, so a massif shows several tops rather than one
		// cone (they only cut down: the scenery stays within its height bounds).
		hills *= 1.0 - 0.08 * smoothstep(0.35, 0.75, crag_value(p / 380.0 + 5.1)) * smoothstep(250.0, 700.0, hills);
		hills *= smoothstep(8.0, 900.0, edge);
	}
	float land = hills * coast * (1.0 - smoothstep(1450.0, 1800.0, edge));
	if (p.x > shore - 14.0) { land = min(land, scenery_sea_bed(p.x - shore)); }
	float channel = scenery_buffer_into(p, sea_x);
	land = mix(land, min(land, -4.0), smoothstep(-180.0, 180.0, channel) * smoothstep(0.0, 120.0, edge));
	float into = scenery_river_into(p);
	return mix(land, min(land, scenery_river_bed(into)), smoothstep(-5.0, 0.0, into));
}
// Woods grow from just above the water to the treeline. They climb the gullies,
// where soil and water gather, higher and steeper than the bare spurs between, so
// their upper edge branches with the drainage instead of tracing one contour.
float forest_habitat(vec2 p, float height, float gradient) {
	float treeline = max(150.0, snow_line * 1.5);
	vec2 uv = (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0);
	float gully = smoothstep(0.08, 0.55, textureLod(backdrop_tex, uv, 0.0).g);
	float steep = mix(0.45, 1.2, gully);
	float line = treeline - 45.0 + gully * 40.0;
	// (lowland fields lie barely above the water, and their hedges grow right down to it)
	float above_water = snow_line >= 9999.0 ? smoothstep(-0.5, 0.2, height) : smoothstep(0.5, 2.5, height);
	return above_water * (1.0 - smoothstep(line, line + 23.0, height))
		* (1.0 - smoothstep(steep, steep + 0.4, gradient))
		* (1.0 - smoothstep(scenery_shore(p, sea_x) - 60.0, scenery_shore(p, sea_x) - 40.0, p.x));
}

