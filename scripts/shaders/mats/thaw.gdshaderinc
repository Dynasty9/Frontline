
global uniform vec4 snow_thaw_0;  // (Mats.set_melt: the thaws nearest the camera)
global uniform vec4 snow_thaw_1;
global uniform vec4 snow_thaw_2;
global uniform vec4 snow_thaw_3;
global uniform vec4 snow_thaw_4;
global uniform vec4 snow_thaw_5;
global uniform vec4 snow_thaw_6;
global uniform vec4 snow_thaw_7;
float thaw_at(vec4 s, vec2 p, float rag) {
	vec2 d = p - s.xy;
	float dd = dot(d, d);
	if (dd >= s.z * s.z) { return 0.0; }
	float core = floor(s.w);
	float u = max(0.0, sqrt(dd) - core) / max(s.z - core, 0.5);
	return fract(s.w) / 0.99 * (1.0 - smoothstep(0.45, 1.0, u + rag));
}
float surface_thaw(vec2 p, float rag) {
	float m = max(max(thaw_at(snow_thaw_0, p, rag), thaw_at(snow_thaw_1, p, rag)), max(thaw_at(snow_thaw_2, p, rag), thaw_at(snow_thaw_3, p, rag)));
	return max(m, max(max(thaw_at(snow_thaw_4, p, rag), thaw_at(snow_thaw_5, p, rag)), max(thaw_at(snow_thaw_6, p, rag), thaw_at(snow_thaw_7, p, rag))));
}
