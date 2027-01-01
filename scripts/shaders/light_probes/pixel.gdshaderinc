
global uniform sampler2D probe_atlas : filter_linear, repeat_disable;
global uniform vec4 probe_grid;  // map half-size, probe spacing, quality (0 off, 1 low, 2 high), specular occlusion off (debug)
global uniform vec4 probe_mix;  // how far the sky is shut out, how much bounce comes back, debug view, wall test
global uniform sampler2DArray probe_voxels : filter_nearest, repeat_disable;
global uniform vec4 probe_ref;  // the light the bounce was kept relative to, now, and the sun's height (LightProbes._light_now)
// (Compatibility does without the footprints: a texture fewer of the 16 a
// shader has there, which the ground needs; ShaderBudget)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
global uniform sampler2D probe_occ : filter_linear, repeat_disable;  // vehicles' and men's footprints round the camera
#endif
global uniform vec4 probe_occ_rect;  // its centre (x, z), 1 / its span, on
// (in person) the two nearest houses' rooms, each its middle and half its width
// and depth, then the cosine and sine of its turn, its floor and its eaves
global uniform vec4 probe_room_a;
global uniform vec4 probe_room_a_at;
global uniform vec4 probe_room_b;
global uniform vec4 probe_room_b_at;
// the share of sky this pixel sees, for light() (CloudShadow.LIGHT, the ground's own):
// the cool fill light opposite the sun stands for skylight too, so it's shut out
// with it; and somewhere shut in all round, a room, the sun is cut to PROBE_ROOM_SUN.
// A room is seen with its roof lifted off to show the men in it, and with the roof
// went its shadow: this gives a room back its indoors, without hiding the men.
// Wall feet and narrow streets see far more sky than a room and keep their sun.
#define PROBE_LIGHT
#define PROBE_ROOM_SUN 0.4
#define PROBE_MIN_SKY 0.3
// ...and more once the sun is low (from about 27 degrees, all of it below 9):
// it no longer reaches a room's floor to bounce, and at the floor alone the room
// would go black at dusk where the eye sees it dim
#define PROBE_MIN_SKY_DIM 0.5
#define PROBE_LOCAL __LOCAL__
#define PROBE_OCC_HEIGHT __OCC_HEIGHT__
const float PROBE_DIP_R = 3.0;  // how far round a pixel the ground is looked at for a hollow, metres
const float PROBE_DIP_K = 0.9;
// the light through leaves, (0.35, 0.55, 0.2) scaled to the brightness of grey
const vec3 PROBE_CANOPY = vec3(0.35, 0.55, 0.2) / 0.484;
const float PROBE_CANOPY_K = 1.5;
varying float probe_fill;
varying float probe_room;  // how surely this is indoors: the probes see little sky in any direction
float probe_sun() {
	return mix(1.0, PROBE_ROOM_SUN, probe_room);
}

const float PROBE_W1[160] = float[160](16.35525, 0.10844, 28.88235, -2.50913, -8.36765, -7.18285, 8.20931, -0.02737, 1.27300, -0.04152, 0.93147, -1.06860, 1.24206, 1.01093, 2.06359, 1.01021, 0.19069, 0.20271, 0.55991, 0.09771, 1.07381, -5.36421, 59.69660, -2.93629, 2.39840, -8.19777, 2.23443, 0.53418, -4.64796, -0.09692, 0.77911, -0.09140, -4.15199, 1.99062, -0.44229, 1.91695, -0.51150, 0.15265, -0.76393, 0.11769, -5.92241, -13.67315, -9.21620, -2.94765, 1.11997, 2.49735, 0.01493, 8.74274, 0.22183, -0.30535, 2.99622, 1.70974, -31.26694, 0.24131, -0.87645, 0.54767, -1.02470, -0.25322, 2.81158, 0.09491, -4.82721, -5.84184, 1.20522, 3.77991, 1.01497, -2.06145, 4.68222, -0.55579, 0.32749, 0.20654, -1.52604, 2.51795, 20.27398, 6.82618, -0.70514, -0.25224, 5.22872, -0.01829, -3.61851, 0.10440, 5.80822, -7.76106, 5.02818, -1.01288, -1.03239, -1.40084, 5.76114, -0.81005, -2.01921, 0.36415, 2.43261, -1.59774, 19.59061, -4.98993, 1.13411, -0.04590, 8.29156, 0.43931, 3.09562, 0.23350, 0.20121, 11.80478, -13.29959, -1.19729, 1.57075, -2.57847, -4.15368, 0.63121, 1.03794, -0.23792, 0.37964, -0.78130, -20.54515, -0.27646, 0.55419, -0.54864, 2.49967, -0.37236, 3.93901, -0.00392, -4.26408, -2.72323, -3.84717, -9.54619, 2.36277, 3.62349, 4.12894, 0.07387, 0.06237, 0.12890, -1.07686, -6.03024, -5.12329, 10.08467, 2.00806, -2.55980, -1.52165, -0.44789, 1.27632, 0.19301, 4.15344, 4.21593, -4.08457, -4.10686, 2.01011, -1.26974, 1.40246, 0.04337, 0.08968, -0.07673, 1.10335, 0.42318, -14.94356, 14.34088, -2.67636, -2.63678, -0.27415, -0.10558, 1.16046, 0.34143);
const float PROBE_B1[16] = float[16](-9.64967, -1.20780, -0.05285, 0.17979, -0.54329, -2.44557, 3.51397, 0.69315, -2.42715, -5.27203, 1.43680, -0.01863, 0.66606, 3.16735, -2.25713, 0.69506);
const float PROBE_W2[16] = float[16](3.01186, 2.44531, 0.89847, 2.15907, -0.22687, 1.06772, -1.07449, -1.21392, -0.59297, 0.63017, -0.65081, -1.31305, -0.77455, 0.91361, 1.42401, -0.68120);
const float PROBE_B2 = 0.39591;

vec4 probe_read(vec2 col, float layer, float block) {
	vec2 c = clamp(col, vec2(0.5), vec2(511.5));
	return textureLod(probe_atlas, vec2(layer * 512.0 + c.x, block * 512.0 + c.y) / vec2(4096.0, 1536.0), 0.0);
}

// the height a column of probes stands on (the ground, craters and trenches in)
float probe_height(vec2 col) {
	vec4 bh = probe_read(col, 0.0, 2.0);
	return (bh.r * 65280.0 + bh.g * 255.0) * 0.05 - 200.0;
}

// the share of sky a surface facing n sees, from the probes round it (High)
float probe_decode(float m0, vec3 m1, vec3 n, vec3 fr) {
	float x[10] = float[10](m0, m1.x, m1.y, m1.z, n.x, n.y, n.z, fr.x, fr.y, fr.z);
	float o = PROBE_B2;
	for (int j = 0; j < 16; j++) {
		float s = PROBE_B1[j];
		for (int i = 0; i < 10; i++) {
			s += PROBE_W1[j * 10 + i] * x[i];
		}
		o += PROBE_W2[j] * tanh(s);
	}
	return 1.0 / (1.0 + exp(-o));
}

// is the cube at q solid (a wall, a roof; not leaves)? base: the ground the probes stand on
bool probe_solid(vec3 q, float base) {
	float vs = probe_grid.y * 0.5;
	float rel = (q.y - base) / vs;
	vec2 v = (q.xz + probe_grid.x) / vs;
	if (rel < 0.0 || rel >= 16.0 || v.x < 0.0 || v.y < 0.0 || v.x >= 1024.0 || v.y >= 1024.0) {
		return false;
	}
	ivec2 iv = ivec2(v);
	ivec2 t = iv / ivec2(64);
	ivec2 l = iv - t * 64;
	return texelFetch(probe_voxels, ivec3(l.x, (int(rel) << 6) + l.y, t.y * 16 + t.x), 0).r > 0.5;
}

// Light leaks: the probes are 2 m apart and a wall is a cube thick, so a pixel
// on a floor beside a wall sits between a probe in the room and one outside it,
// and blending the two lets the sky in along the foot of the wall indoors (and
// darkens the foot of it outside). So before it blends, a pixel looks for a
// wall halfway to the probes on either side of it, each way (six cube reads):
// a probe with a wall between them it leaves out, and leans on the one on its
// own side. (Unity's probe volumes test the probes' validity; DDGI keeps a
// depth map in each probe and weighs them by it: Majercik et al. 2019. A cube
// read halfway does the same job here for a fraction of the cost.)
vec2 probe_side(vec2 col, vec3 p, float base, float ps, out float t_lo, out float t_hi) {
	vec2 lo = floor(col - 0.5);
	vec2 f = col - 0.5 - lo;
	vec2 w0 = (lo + 0.5) * ps - probe_grid.x;  // where the lower probes stand
	vec2 w1 = w0 + ps;
	bool x0 = probe_solid(vec3(mix(p.x, w0.x, 0.5), p.y, p.z), base);
	bool x1 = probe_solid(vec3(mix(p.x, w1.x, 0.5), p.y, p.z), base);
	bool z0 = probe_solid(vec3(p.x, p.y, mix(p.z, w0.y, 0.5)), base);
	bool z1 = probe_solid(vec3(p.x, p.y, mix(p.z, w1.y, 0.5)), base);
	f.x = x0 && !x1 ? 1.0 : (x1 && !x0 ? 0.0 : f.x);
	f.y = z0 && !z1 ? 1.0 : (z1 && !z0 ? 0.0 : f.y);
	// and up and down: a roof between a pixel and the probes over it (or a floor under it)
	t_lo = float(probe_solid(vec3(p.x, mix(p.y, base + (floor((p.y - base) / ps - 0.5) + 0.5) * ps, 0.5), p.z), base));
	t_hi = float(probe_solid(vec3(p.x, mix(p.y, base + (floor((p.y - base) / ps - 0.5) + 1.5) * ps, 0.5), p.z), base));
	return lo + 0.5 + f;
}

// Seen from inside, the cube test above shows: its answer changes at a cube's
// face, a hard line over a ceiling. So what's inside a house's walls is lit from
// the probes well inside them and no others: nothing leaks in, and nothing steps.
// wp: the point; p: where its light would be read; the answer: where it is.
vec3 probe_indoors(vec3 wp, vec3 p, vec4 room, vec4 at) {
	if (room.z <= 0.0) {
		return p;
	}
	vec2 q = wp.xz - room.xy;
	vec2 l = vec2(at.x * q.x - at.y * q.y, at.y * q.x + at.x * q.y);
	vec2 over = abs(l) - room.zw;
	// (the walls stand 0.2 m either side of their line: their outsides are left be)
	float w = 1.0 - smoothstep(-0.1, 0.15, max(over.x, over.y));
	w *= smoothstep(at.z - 0.4, at.z - 0.2, wp.y) * (1.0 - smoothstep(at.w, at.w + 0.1, wp.y));
	// (2.2: a pixel's four probes are up to 2 m off)
	vec2 most = max(room.zw - 2.2, vec2(0.0));
	l = clamp(l, -most, most);
	vec3 inside = vec3(room.x + at.x * l.x + at.y * l.y, at.z + 1.0, room.y - at.y * l.x + at.x * l.y);
	return mix(p, inside, w);
}

// m0: the share of the whole sky the probes round here see, whichever way the
// surface faces. A room sees a few percent of it; a wall foot, a roof top or a
// narrow street about half, so this tells indoors apart where the facing can't
vec4 probe_light(vec3 wp, vec3 wn, out float m0, out vec4 sh, out vec3 lb_raw, out float leaf) {
	float ps = probe_grid.y;
	vec3 p = wp + wn * ps * 0.6;
	p = probe_indoors(wp, p, probe_room_a, probe_room_a_at);
	p = probe_indoors(wp, p, probe_room_b, probe_room_b_at);
	vec2 col = (p.xz + probe_grid.x) / ps;
	vec4 bh = probe_read(col, 0.0, 2.0);
	float base = (bh.r * 65280.0 + bh.g * 255.0) * 0.05 - 200.0;
	float lf = (p.y - base) / ps - 0.5;
	vec2 edge = abs(p.xz) / probe_grid.x;
	float fade = (1.0 - smoothstep(6.5, 8.0, lf)) * (1.0 - smoothstep(0.97, 1.0, max(edge.x, edge.y)));
	float seen;
	vec3 lb = vec3(0.0);
	vec3 ll;
	leaf = 0.0;
	if (probe_grid.z > 1.5) {
		float l0 = clamp(floor(lf), 0.0, 6.0);
		float t = clamp(lf - l0, 0.0, 1.0);
		if (probe_mix.w > 0.5) {
			float t_lo;
			float t_hi;
			col = probe_side(col, p, base, ps, t_lo, t_hi);
			t = t_lo > t_hi ? 1.0 : (t_hi > t_lo ? 0.0 : t);
		}
		vec4 a = mix(probe_read(col, l0, 0.0), probe_read(col, l0 + 1.0, 0.0), t);
		vec4 b4 = mix(probe_read(col, l0, 1.0), probe_read(col, l0 + 1.0, 1.0), t);
		vec3 b = b4.rgb;
		lb = b * b * 4.0 * probe_ref.rgb;
		leaf = b4.a * fade * probe_mix.x;
		float l1 = min(l0, 5.0);
		vec3 lc = mix(probe_read(col, l1 + 1.0, 2.0).rgb, probe_read(col, l1 + 2.0, 2.0).rgb, clamp(lf - l1, 0.0, 1.0));
		ll = lc * lc * 8.0;
		seen = probe_decode(a.a, a.rgb * 2.0 - 1.0, wn, vec3(fract(col.x - 0.5), t, fract(col.y - 0.5)));
		// a hollow narrower than the probes can see (a shell crater's bowl, a ditch):
		// the ground PROBE_DIP_R round sits above this column's, and shuts out the
		// sky low down. A bowl a metre deep and six across loses about a quarter at
		// its floor (a little more than its rim's horizon alone would take, so it
		// reads as a hollow from the camera); its sides less; a mound nothing.
		{
			float dr = PROBE_DIP_R / ps;
			vec4 h4 = vec4(probe_height(col + vec2(dr, 0.0)), probe_height(col - vec2(dr, 0.0)), probe_height(col + vec2(0.0, dr)), probe_height(col - vec2(0.0, dr)));
			float dip = dot(h4, vec4(0.25)) - base;
			// (squared past the lip, so the floor of the bowl reads darker than its sides)
			float dk = clamp(dip / PROBE_DIP_R * PROBE_DIP_K, 0.0, 0.35);
			seen *= 1.0 - dk * smoothstep(0.0, 0.25, dk);
		}
		m0 = mix(1.0, a.a, fade);
		sh = vec4(a.rgb * 2.0 - 1.0, a.a);
	} else {
		vec4 a = probe_read(col, clamp(floor(lf + 0.5), 0.0, 7.0), 0.0);
		vec3 lc = probe_read(col, clamp(floor(lf + 0.5), 0.0, 6.0) + 1.0, 2.0).rgb;
		ll = lc * lc * 8.0;
		seen = clamp(a.a + 2.0 * dot(a.rgb * 2.0 - 1.0, wn), 0.0, 1.0);
		m0 = mix(1.0, a.a, fade);
		sh = vec4(a.rgb * 2.0 - 1.0, a.a);
	}
	sh = mix(vec4(0.0, 0.0, 0.0, 1.0), sh, fade * probe_mix.x);
	lb_raw = lb;
	float k = fade * probe_mix.x;
	// never darker than PROBE_MIN_SKY of the skylight: a corner of a room is dark,
	// not black, and a man's surroundings stay readable however shut in he is
	// (the fires' glow comes in on top, from all round: it's light thrown about off
	// everything near them)
	// the vehicles and men round it: a soft pool of shade under each, fading
	// out up their sides (the deck of a hull, a man's head see the sky)
	float occ = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec2 ouv = (wp.xz - probe_occ_rect.xy) * probe_occ_rect.z + 0.5;
	if (probe_occ_rect.w > 0.5 && all(greaterThan(ouv, vec2(0.0))) && all(lessThan(ouv, vec2(1.0)))) {
		float o = textureLod(probe_occ, ouv, 0.0).r;
		vec2 oe = abs(ouv - 0.5) * 2.0;
		float of = (1.0 - smoothstep(0.0, PROBE_OCC_HEIGHT, wp.y - base - 0.1)) * (1.0 - smoothstep(0.85, 1.0, max(oe.x, oe.y)));
		occ = mix(1.0, o, of * probe_mix.x);
	}
#endif
	float floor_sky = mix(PROBE_MIN_SKY_DIM, PROBE_MIN_SKY, smoothstep(0.15, 0.45, probe_ref.w));
	return vec4(mix(1.0, max(seen, floor_sky), k) * occ, (lb * (1.0 - seen) * probe_mix.y + ll * PROBE_LOCAL) * fade * occ);
}

// probe_light in two halves (CloudShadow.PROBES_SPLIT, the ground): what
// depends only on where a point is (the probes' reads, the wall and hollow
// tests, the pools of shade round vehicles) once a vertex of the ground's
// grid, which is finer than the probes; what depends on which way the
// surface faces (the network's share of sky) once a pixel, with the pixel's
// own facing, so a crevice or a stone's side is shaded as before.
// v0: the probes' sky (m1 packed, m0); v1: the bounce, the hollow's share
// kept; v2: the local lights' glow, the fade; v3: the vehicles' shade, the
// floor of the sky, the canopy, where between the probes' levels.
void probe_parts(vec3 wp, vec3 wn, out vec4 v0, out vec4 v1, out vec4 v2, out vec4 v3) {
	float ps = probe_grid.y;
	vec3 p = wp + wn * ps * 0.6;
	vec2 col = (p.xz + probe_grid.x) / ps;
	vec4 bh = probe_read(col, 0.0, 2.0);
	float base = (bh.r * 65280.0 + bh.g * 255.0) * 0.05 - 200.0;
	float lf = (p.y - base) / ps - 0.5;
	vec2 edge = abs(p.xz) / probe_grid.x;
	float fade = (1.0 - smoothstep(6.5, 8.0, lf)) * (1.0 - smoothstep(0.97, 1.0, max(edge.x, edge.y)));
	vec3 lb = vec3(0.0);
	float leaf = 0.0;
	float dipk = 1.0;
	float t = 0.0;
	vec4 a;
	vec3 ll;
	if (probe_grid.z > 1.5) {
		float l0 = clamp(floor(lf), 0.0, 6.0);
		t = clamp(lf - l0, 0.0, 1.0);
		if (probe_mix.w > 0.5) {
			float t_lo;
			float t_hi;
			col = probe_side(col, p, base, ps, t_lo, t_hi);
			t = t_lo > t_hi ? 1.0 : (t_hi > t_lo ? 0.0 : t);
		}
		a = mix(probe_read(col, l0, 0.0), probe_read(col, l0 + 1.0, 0.0), t);
		vec4 b4 = mix(probe_read(col, l0, 1.0), probe_read(col, l0 + 1.0, 1.0), t);
		lb = b4.rgb * b4.rgb * 4.0 * probe_ref.rgb;
		leaf = b4.a * fade * probe_mix.x;
		float l1 = min(l0, 5.0);
		vec3 lc = mix(probe_read(col, l1 + 1.0, 2.0).rgb, probe_read(col, l1 + 2.0, 2.0).rgb, clamp(lf - l1, 0.0, 1.0));
		ll = lc * lc * 8.0;
		float dr = PROBE_DIP_R / ps;
		vec4 h4 = vec4(probe_height(col + vec2(dr, 0.0)), probe_height(col - vec2(dr, 0.0)), probe_height(col + vec2(0.0, dr)), probe_height(col - vec2(0.0, dr)));
		float dk = clamp((dot(h4, vec4(0.25)) - base) / PROBE_DIP_R * PROBE_DIP_K, 0.0, 0.35);
		dipk = 1.0 - dk * smoothstep(0.0, 0.25, dk);
	} else {
		a = probe_read(col, clamp(floor(lf + 0.5), 0.0, 7.0), 0.0);
		vec3 lc = probe_read(col, clamp(floor(lf + 0.5), 0.0, 6.0) + 1.0, 2.0).rgb;
		ll = lc * lc * 8.0;
	}
	float occ = 1.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	vec2 ouv = (wp.xz - probe_occ_rect.xy) * probe_occ_rect.z + 0.5;
	if (probe_occ_rect.w > 0.5 && all(greaterThan(ouv, vec2(0.0))) && all(lessThan(ouv, vec2(1.0)))) {
		float o = textureLod(probe_occ, ouv, 0.0).r;
		vec2 oe = abs(ouv - 0.5) * 2.0;
		float of = (1.0 - smoothstep(0.0, PROBE_OCC_HEIGHT, wp.y - base - 0.1)) * (1.0 - smoothstep(0.85, 1.0, max(oe.x, oe.y)));
		occ = mix(1.0, o, of * probe_mix.x);
	}
#endif
	v0 = a;
	v1 = vec4(lb, dipk);
	v2 = vec4(ll, fade);
	v3 = vec4(occ, mix(PROBE_MIN_SKY_DIM, PROBE_MIN_SKY, smoothstep(0.15, 0.45, probe_ref.w)), leaf, t);
}

// the second half, a pixel: probe_light's answer from probe_parts' (interpolated)
vec4 probe_finish(vec3 wp, vec3 wn, vec4 v0, vec4 v1, vec4 v2, vec4 v3, out float m0, out vec4 sh, out float leaf) {
	float ps = probe_grid.y;
	vec3 m1 = v0.rgb * 2.0 - 1.0;
	float fade = v2.a;
	float seen;
	if (probe_grid.z > 1.5) {
		vec2 col = (wp.xz + wn.xz * ps * 0.6 + probe_grid.x) / ps;
		seen = probe_decode(v0.a, m1, wn, vec3(fract(col.x - 0.5), v3.w, fract(col.y - 0.5))) * v1.a;
	} else {
		seen = clamp(v0.a + 2.0 * dot(m1, wn), 0.0, 1.0);
	}
	m0 = mix(1.0, v0.a, fade);
	sh = mix(vec4(0.0, 0.0, 0.0, 1.0), vec4(m1, v0.a), fade * probe_mix.x);
	leaf = v3.z;
	float k = fade * probe_mix.x;
	float occ = v3.x;
	return vec4(mix(1.0, max(seen, v3.y), k) * occ, (v1.rgb * (1.0 - seen) * probe_mix.y + v2.rgb * PROBE_LOCAL) * fade * occ);
}

// Light under a wood comes through the leaves, and a leaf passes on the green it
// reflects (about its albedo squared) and drinks the red and blue. The skylight
// the probes take away (1 - fill) is grey; the part of it the crowns took comes
// back as a tint, of the same brightness, so a wood's shade is greener as well
// as darker. It's laid on the albedo, since the ambient is one grey factor here;
// in a crown's shade the sun is shadowed anyway, so it's the shade that tints.
vec3 probe_canopy(float fill, float leaf) {
	return mix(vec3(1.0), PROBE_CANOPY, clamp(leaf * (1.0 - fill) * PROBE_CANOPY_K, 0.0, 1.0));
}
