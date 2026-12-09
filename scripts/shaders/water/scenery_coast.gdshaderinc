
uniform float scenery_coast_phase = 0.0;
float scenery_shore(vec2 p, float shore_mean) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	float bays = 85.0 * sin(p.y * 0.0043 + shore_mean * 0.003) + 32.0 * sin(p.y * 0.0127);
	float s = scenery_coast_phase;
	float shoreline = shore_mean + 22.0 * sin(p.y * 0.0105 + s) + 9.0 * sin(p.y * 0.031 + s * 2.3) + 4.0 * sin(p.y * 0.077 + s * 0.7);
	return shoreline + bays * smoothstep(20.0, 260.0, edge);
}
// Coastal battlefields continue through a broken water channel into distant islands.
float scenery_buffer_into(vec2 p, float shore_mean) {
	float edge = max(abs(p.x), abs(p.y)) - __MAP_HALF__;
	if (shore_mean > 10000.0 || edge <= 0.0) { return -10000.0; }
	float rounded_edge = length(max(abs(p) - vec2(__MAP_HALF__ - 250.0), vec2(0.0))) - 250.0;
	float bank = 300.0 + 80.0 * sin(p.x * 0.006 + p.y * 0.003) + 60.0 * sin(p.y * 0.009 - p.x * 0.002);
	float islands = 780.0 + 90.0 * sin(p.x * 0.003 + 0.7) + 60.0 * sin(p.y * 0.004);
	return max(min(rounded_edge - bank, islands - rounded_edge), edge - 1650.0);
}
// Match the playable coast's beach, wading shelf and seabed at the join.
float scenery_sea_bed(float into) {
	if (into <= 0.0) { return mix(-0.38, 0.0, clamp(-into / 14.0, 0.0, 1.0)); }
	if (into < 9.0) { return mix(-0.5, -1.05, into / 9.0); }
	return mix(-1.05, -3.2, clamp((into - 9.0) / 8.0, 0.0, 1.0));
}
vec4 scenery_sea_mask(vec2 p, float shore_mean) {
	if (shore_mean > 10000.0) { return vec4(0.0); }
	float into = max(p.x - scenery_shore(p, shore_mean), scenery_buffer_into(p, shore_mean));
	if (into < -14.0) { return vec4(0.0); }
	return vec4(clamp((-0.45 - scenery_sea_bed(into)) / 3.0, 0.0, 1.0), clamp(1.0 + into / 14.0, 0.0, 1.0), 1.0, step(0.0, into));
}
