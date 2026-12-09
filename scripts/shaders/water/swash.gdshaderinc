
float swash_film(vec2 p, float y, vec3 coast, float time) {
	if (coast.z < 0.5) {
		return 0.0;
	}
	float into = p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + coast.y) + 9.0 * sin(p.y * 0.031 + coast.y * 2.3) + 4.0 * sin(p.y * 0.077 + coast.y * 0.7));
	float run = (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + time * 2.10) / 15.00;
	float s = fract(run);
	// (as high up the sand as the surge stood at its height...)
	float reach = 0.320 * 0.82 * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
	// (...wet from the moment it ran back, dull again before the next)
	return (1.0 - smoothstep(reach - 0.06, reach + 0.02, y - (-0.450))) * smoothstep(0.03, 0.12, s) * (1.0 - smoothstep(0.3, 0.95, s));
}

// the swash's edge, for the rim of froth a wave pushes up the sand ahead of
// it and drags back thinner as it drains: x, how far the sand at p stands
// above the water just now (m; under it, below 0), and y, how much froth
// the wave has left to leave (0 to 1). By the water's own height there
// (surge_at, in the surface's shader), so the rim runs as the wave does and
// not along the surface's facets.
vec2 swash_edge(vec2 p, float y, vec3 coast, float time) {
	if (coast.z < 0.5) {
		return vec2(1.0, 0.0);
	}
	float into = p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + coast.y) + 9.0 * sin(p.y * 0.031 + coast.y * 2.3) + 4.0 * sin(p.y * 0.077 + coast.y * 0.7));
	float run = (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + time * 2.10) / 15.00;
	float s = fract(run);
	float up = 0.320 * swash_rise(s) * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
	// (the froth is the run-up's and the first of the backwash's: by the time
	// the water has drained to pools in the sand's hollows it has burst and
	// gone, or every pool would wear a white ring)
	return vec2(y - (-0.450) - up, (1.0 - smoothstep(0.16, 0.3, s)) * smoothstep(0.012, 0.05, up));
}
