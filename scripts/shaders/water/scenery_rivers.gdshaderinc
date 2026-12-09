
uniform vec4 river_tips[8]; // boundary position, half-width, outward heading
float scenery_river_into(vec2 p) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	if (edge < 0.0 || edge > 150.0 || river_tips[0].z <= 0.0) { return -10000.0; }
	float into = -10000.0;
	for (int i = 0; i < 8; i++) {
		vec4 tip = river_tips[i];
		if (tip.z <= 0.0) { break; }
		vec2 q = p - tip.xy;
		vec2 d = vec2(cos(tip.w), sin(tip.w));
		float t = clamp(dot(q, d), 0.0, 110.0);
		vec2 bend = vec2(-d.y, d.x) * sin(t * 0.035) * 12.0 * smoothstep(0.0, 20.0, t);
		float width = mix(tip.z, 18.0, smoothstep(25.0, 110.0, t));
		into = max(into, width - length(q - d * t - bend));
	}
	return into + (sin(p.x * 0.19 + p.y * 0.13) * 1.3 + sin(p.x * 0.07 - p.y * 0.17) * 1.5) * smoothstep(4.0, 24.0, edge);
}
// Match WaterMap.Raster's bank, wading shelf and riverbed at the boundary.
float scenery_river_bed(float into) {
	if (into <= 0.0) { return mix(-0.38, 0.0, clamp(-into / 5.0, 0.0, 1.0)); }
	if (into < 3.0) { return mix(-0.5, -1.05, into / 3.0); }
	return mix(-1.05, -2.3, clamp((into - 3.0) / 8.0, 0.0, 1.0));
}
vec4 scenery_river_mask(vec2 p) {
	float into = scenery_river_into(p);
	return vec4(clamp((-0.45 - scenery_river_bed(into)) / 3.0, 0.0, 1.0), clamp(1.0 + into / 5.0, 0.0, 1.0), 0.0, step(0.0, into));
}
