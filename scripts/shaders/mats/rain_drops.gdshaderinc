
global uniform vec4 rain_fx;  // x rings, y crowns, z rivulets and the denser rain (Effects High), w the rain's clock (s); Atmosphere._rain_fx_tick
float rain_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

// One layer of rings: the water's slope (dh/dx, dh/dz) at p, in metres. A drop
// lands in each 55 cm cell every period (most of them: some miss), and its ring
// runs out at a capillary wave's pace, a packet of crests 6 cm apart, dying
// away as it spreads: 10 to 21 cm and as strong as the drop was big.
vec2 rain_ring_layer(vec2 p, float t, float salt) {
	// (a drop's ring runs out a few centimetres and is gone in a fraction of
	// a second, the next one somewhere else: small, quick and many, never a
	// pattern of the same circles)
	vec2 q = p / 0.36;
	vec2 cell = floor(q);
	float phase = rain_hash(cell + salt);
	float cycle = floor(t + phase);
	float age = t + phase - cycle;
	vec2 at = vec2(rain_hash(cell + cycle * 0.37 + salt), rain_hash(cell.yx + cycle * 0.61 + 7.7));
	vec2 d = (q - cell - 0.3 - 0.4 * at) * 0.36;
	float r = length(d);
	float big = mix(0.45, 1.2, pow(rain_hash(cell.yx * 1.3 + cycle * 0.83 + salt), 1.6));
	float x = r - age * 0.11 * big;
	float fade = pow(1.0 - age, 3.0) * big * step(0.35, rain_hash(cell * 1.7 + cycle + salt));
	float env = exp(-x * x * 494.0) * fade;  // (a Gaussian packet 4.5 cm wide)
	float slope = 0.0045 * env * (104.7 * cos(104.7 * x) - 988.0 * x * sin(104.7 * x));
	return d / max(r, 0.0001) * slope;
}

// The rings at p on standing water (`amount` 0..1: how much of it), faded as
// they shrink under the pixel (`footprint`, the metres it spans).
vec2 rain_rings(vec2 p, float footprint, float amount) {
	float keep = amount * rain_fx.x * (1.0 - smoothstep(0.012, 0.03, footprint));
	if (keep <= 0.0) { return vec2(0.0); }
	float t = rain_fx.w * 2.1;
	// further layers are turned against the first, so no grid lines up
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 s = rain_ring_layer(p, t, 0.0);
	s += rain_ring_layer(turn * p + 0.29, t * 1.13 + 0.5, 11.0) * turn;
	if (rain_fx.z > 0.0) {
		s += rain_ring_layer(turn * turn * p + 0.71, t * 0.91 + 0.25, 23.0) * turn * turn * rain_fx.z;
	}
	return s * keep;
}

// How much of the rings' roughening stands in for the rings themselves, where
// they're too fine to draw (0..1).
float rain_far(float footprint) { return rain_fx.x * smoothstep(0.012, 0.03, footprint); }

// Drops striking an upturned face at p: a crown of spray bursting out to two
// or three centimetres and gone in a few hundredths of a second (0..1). Below
// a pixel a crown is spread over the pixel and dimmed to match, then fades out
// altogether.
float rain_crowns(vec2 p, float footprint, float amount) {
	float keep = amount * rain_fx.y * (1.0 - smoothstep(0.025, 0.05, footprint));
	if (keep <= 0.0) { return 0.0; }
	float t = rain_fx.w * 2.0;
	vec2 q = p / 0.14;
	vec2 cell = floor(q);
	float phase = rain_hash(cell);
	float cycle = floor(t + phase);
	float age = (t + phase - cycle) / 0.15;
	float live = step(mix(0.6, 0.45, rain_fx.z), rain_hash(cell * 1.3 + cycle * 2.9)) * step(age, 1.0);
	vec2 at = vec2(rain_hash(cell + cycle * 0.37), rain_hash(cell.yx + cycle * 0.61 + 7.7));
	float r = length((q - cell - 0.25 - 0.5 * at) * 0.14);
	float size = mix(0.008, 0.03, sqrt(age)) * mix(0.7, 1.2, rain_hash(cell.yx + cycle));
	float spread = max(size, footprint * 0.7);
	// (the spray thins from the middle out as the crown opens)
	float crown = (1.0 - smoothstep(spread * 0.5, spread, r)) * mix(1.0, smoothstep(spread * 0.2, spread * 0.75, r), age);
	return crown * live * (1.0 - age * 0.5) * keep * size * size / (spread * spread);
}

// Water running down a wall or a hull's side (u across it, y up it, metres):
// here and there a rivulet 2 to 5 cm wide (one 20 cm lane in five, about one
// a metre), a bead running down it every two metres or so at its own slow
// pace with a wet trail behind it. Returns how much water runs here (x) and
// how much of it is a bead's swollen head (y: its top bulges out to the sky).
vec2 rain_rivulets(float u, float y, float footprint) {
	float keep = rain_fx.z * (1.0 - smoothstep(0.02, 0.05, footprint));
	if (keep <= 0.0) { return vec2(0.0); }
	float lane = u * 5.0;
	float id = floor(lane);
	float across = abs(fract(lane) - 0.5) * 2.0;
	float width = mix(0.1, 0.25, rain_hash(vec2(id, 3.1)));
	float channel = 1.0 - smoothstep(width * 0.5, width, across);
	float bead = fract(y * 0.5 + rain_fx.w * mix(0.12, 0.3, rain_hash(vec2(id, 9.7))) + rain_hash(vec2(id, 1.3)) * 9.0);
	float trail = smoothstep(0.0, 0.02, bead) * (1.0 - smoothstep(0.02, 0.25, bead));
	float head = smoothstep(0.0, 0.006, bead) * (1.0 - smoothstep(0.012, 0.024, bead));
	float run = channel * step(0.8, rain_hash(vec2(id, 5.5))) * keep;
	return vec2(run * mix(0.12, 1.0, trail), run * head);
}
