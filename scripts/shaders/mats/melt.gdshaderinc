
uniform vec4 melt_spots[24];  // x, z, reach, its core (whole metres) + melt * 0.99 (SnowMelt)
uniform int melt_n = 0;
float snow_melted(vec2 p, float rag) {
	float m = 0.0;
	for (int i = 0; i < melt_n; i++) {
		vec4 s = melt_spots[i];
		vec2 d = p - s.xy;
		float dd = dot(d, d);
		if (dd < s.z * s.z) {
			// (bare across the fire's own core and out from it, slush to its reach)
			float core = floor(s.w);
			float u = max(0.0, sqrt(dd) - core) / max(s.z - core, 0.5);
			m = max(m, fract(s.w) / 0.99 * (1.0 - smoothstep(0.45, 1.0, u + rag)));
		}
	}
	return m;
}
