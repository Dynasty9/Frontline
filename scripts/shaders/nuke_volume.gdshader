// A nuclear burst's cloud (NukeFx), ray-marched through a box: the fireball,
// then the mushroom - the rolling torus of the cap, the stem it sucks up
// after it, the base surge of dust driven out over the ground - and the shock
// front's condensation shell in the first second. One volume, its shape a
// handful of signed distances eroded by the sky's own cloud noise, lit by the
// sun (with its shadow through itself), the sky, and its own heat: a white-hot
// ball cooling through orange to the dull red that glows on under the cap for
// a quarter of a minute, then smoke. NukeFx sets the shape for each moment.
shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled;

uniform sampler3D shape_noise : repeat_enable, filter_linear_mipmap;
uniform sampler3D detail_noise : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene_depth : hint_depth_texture, repeat_disable, filter_nearest;

uniform vec3 box_size = vec3(780.0, 440.0, 780.0); // the box's size in metres
uniform float box_lift = 215.0; // how far its middle stands over ground zero
uniform int steps = 72;
uniform int light_steps = 3;
uniform float age = 0.0;

// the shape at this moment (NukeFx._shape)
uniform float cap_h = 40.0; // the cap's middle over ground zero
uniform float ring_R = 20.0; // the torus: radius of its ring
uniform float ring_r = 30.0; // and of its tube
uniform float core_k = 1.0; // 1: still a ball of fire, 0: a ring round a hollow middle
uniform float stem_r = 0.0;
uniform float surge_R = 0.0;
uniform float surge_r = 8.0;
uniform float shell_r = 0.0; // the shock front's condensation shell (0 none)
uniform float shell_a = 0.0;
uniform float roll = 0.0; // how far the cap has rolled round its tube (rad)
uniform float heat = 1.0; // 1 white-hot .. 0 cold
uniform float density = 1.0;
uniform vec3 drift = vec3(0.0); // where the wind has carried its top (m)
// the condensation the blast leaves in the air: a collar round the stem where
// the cooled air rises through a damp layer, and a smooth cap of ice over the
// top of the cloud for a few seconds (the pileus)
uniform float collar_h = 120.0;
uniform float collar_R = 90.0;
uniform float collar_a = 0.0;
uniform float pileus_a = 0.0;
// the shock wave running out over the ground ahead of the dust, kicking it up
uniform float shock_R = 0.0;
uniform float shock_a = 0.0;
uniform float surge_in = 1.0; // the dust left inside the surge's ring, settling
uniform float surge_out = 1.0; // and the ring itself, thinning as it spreads
// the air round the fireball glowing violet for its first second or two: the
// burst's gamma rays ionising it (on film of the tests, a purple halo)
uniform float ion = 0.0;
// fallout: the heavier dust coming back down out of the cloud, carried
// downwind as it falls - a grey curtain trailing from the cap to the ground
uniform float fall_a = 0.0;
uniform vec3 fall_dir = vec3(1.0, 0.0, 0.0);
// the poisoned ground (Nuke.FALLOUT_R): a low sickly glow hanging over the fallout
// that's come down on it, how a game shows what can't be seen
uniform float hot_R = 85.0;
uniform float hot_a = 0.0;
uniform float hot_glow = 0.0;

uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.88);
uniform float sun_energy = 1.0;
uniform vec3 amb_col : source_color = vec3(0.55, 0.62, 0.72);
uniform float amb_energy = 0.8;
uniform vec3 smoke_col : source_color = vec3(0.52, 0.44, 0.38);
uniform vec3 dust_col : source_color = vec3(0.53, 0.42, 0.31);
const vec3 CONDENSED = vec3(0.92, 0.92, 0.94);
uniform float glow_gain = 9.0;

varying vec3 local_position;
varying vec3 local_camera;
varying mat4 view_to_local;

float smin(float a, float b, float k) {
	float h = clamp(0.5 + 0.5 * (b - a) / k, 0.0, 1.0);
	return mix(b, a, h) - k * h * (1.0 - h);
}

float sd_torus(vec3 q, float R, float r, float squash) {
	vec2 t = vec2(length(q.xz) - R, q.y / squash);
	return length(t) - r;
}

float sd_ellipsoid(vec3 q, vec3 r) {
	float k0 = length(q / r);
	return (k0 - 1.0) * min(r.x, min(r.y, r.z));
}

// metres from ground zero -> [shape distance, temperature, which part: 0 cap,
// 1 stem, 2 surge, 3 condensation, 4 the shock's dust], and how much of a
// part 3 or 4 there is (pa)
vec3 shape(vec3 m, out vec3 nq, out float pa) {
	vec3 q = m - vec3(drift.x, cap_h, drift.z);
	// the cap: a torus round a core that thins as it turns inside out - the
	// ring rolled under its dome, its lip hanging below where the stem comes in
	float tor = sd_torus(q + vec3(0.0, ring_r * 0.12, 0.0), ring_R, ring_r, 0.7);
	float core = sd_ellipsoid(q - vec3(0.0, ring_r * 0.32, 0.0), vec3(ring_R + ring_r * 0.75, ring_r * (0.62 + 0.45 * core_k), ring_R + ring_r * 0.75));
	float cap = mix(smin(tor, core + (1.0 - core_k) * ring_r * 0.35, ring_r * 0.45), core, core_k * core_k);
	// the stem: drawn in at its waist, flaring into the cap and into its skirt on the ground
	float h01 = clamp(m.y / max(cap_h, 1.0), 0.0, 1.0);
	vec2 sxz = m.xz - drift.xz * h01;
	float rs = stem_r * (0.68 + 1.5 * smoothstep(0.55, 1.0, h01) * smoothstep(0.55, 1.0, h01) + 1.0 * (1.0 - smoothstep(0.0, 0.2, h01)));
	// (it stops over the dust lying on the ground, which runs on beneath it: down
	// to the ground, it stood there in a disc with a rim like a plate's)
	float stem = max(length(sxz) - rs, max(surge_r * 0.7 - m.y, m.y - cap_h));
	if (stem_r <= 0.0) { stem = 1e5; }
	// the base surge: a low rolling ring of dust, and the dust it leaves inside it
	float s_ring = sd_torus(m - vec3(0.0, surge_r * 0.45, 0.0), surge_R, surge_r, 0.7);
	float s_in = sd_ellipsoid(m, vec3(surge_R * 0.9, surge_r * 0.55, surge_R * 0.9));
	float surge = min(s_ring, s_in);
	if (surge_R <= 0.0) { surge = 1e5; }
	float body = smin(cap, stem, 22.0);
	float part = 0.0;
	if (stem < cap && stem < surge) { part = 1.0; }
	if (surge < body) { part = 2.0; }
	float d = min(body, surge);
	pa = part > 1.5 ? (s_in < s_ring ? surge_in : surge_out) : 1.0;
	// the condensation: the collar a flat ring round the stem, the ice cap a
	// thin smooth shell over the top of the cloud
	if (collar_a > 0.0) {
		vec3 cq = m - vec3(drift.x * 0.5, collar_h, drift.z * 0.5);
		float collar = sd_torus(cq, collar_R, 16.0, 0.3);
		if (collar < d) { d = collar; part = 3.0; pa = collar_a; }
	}
	if (pileus_a > 0.0) {
		vec3 pq = q - vec3(0.0, ring_r * 0.25, 0.0);
		vec3 pr = vec3(ring_R + ring_r * 1.15, ring_r * 1.25 + 12.0, ring_R + ring_r * 1.15);
		float pileus = max(abs(sd_ellipsoid(pq, pr)) - 2.5, ring_r * 0.35 - pq.y);
		if (pileus < d) { d = pileus; part = 3.0; pa = pileus_a; }
	}
	// the shock: a low wall of dust thrown up where it is passing
	if (shock_a > 0.0) {
		float sk = sd_torus(m - vec3(0.0, 4.0, 0.0), shock_R, 9.0, 0.6);
		if (sk < d) { d = sk; part = 4.0; pa = shock_a; }
	}
	if (fall_a > 0.0) {
		float yb = cap_h - ring_r * 0.5;
		float k = clamp(1.0 - m.y / max(yb, 1.0), 0.0, 1.0);  // 0 under the cap, 1 at the ground
		vec2 fq = m.xz - drift.xz - fall_dir.xz * (ring_R * 0.5 + k * 150.0);
		float fall = max(length(fq) - (ring_R * 0.8 + k * 45.0), max(-m.y, m.y - yb));
		if (fall < d) { d = fall; part = 5.0; pa = fall_a; }
	}
	if (hot_a > 0.0) {
		float hg = max(length(m.xz) - hot_R, abs(m.y - 2.0) - 2.0);
		// (over the settled dust of the surge, too: by now it's the glow that shows)
		if (hg < d || (hg < 0.0 && part > 1.5 && part < 2.5)) { d = hg; part = 6.0; pa = hot_a * (1.0 - smoothstep(0.45, 1.0, length(m.xz) / hot_R)); }
	}
	// what's hot: the core of the cap, the bottom of the ring where it's fed
	float t = heat * clamp(1.0 - length(q * vec3(1.0, 1.5, 1.0)) / (ring_R + ring_r * 1.1), 0.0, 1.0);
	nq = part < 0.5 ? q : (part < 1.5 ? vec3(sxz.x, m.y - age * 9.0, sxz.y) : m * vec3(1.0, 1.0, 1.0) - normalize(vec3(m.x, 0.0, m.z) + 0.001) * age * 6.0);
	// (fallout falls in streaks: its pattern stretched up and down, sliding down)
	if (part > 4.5) { nq = vec3(m.x * 1.8, m.y * 0.12 + age * 2.2, m.z * 1.8); }
	if (part > 5.5) { nq = vec3(m.x * 3.0 + age * 1.1, m.y * 1.5 - age * 0.6, m.z * 3.0 + age * 0.4); }
	if (part > 2.5) { t = 0.0; }
	return vec3(d, t, part);
}

// The cap rolls round its own tube: up the outside, in over the top, down
// the middle. Its pattern is turned with it, but only near the tube - turned
// whole, the top of the cap came round onto the axis, where a step round
// the ring moves the pattern nowhere, and it smeared out round the cap in
// stripes - and only so far at a time: two copies a half-turn of the cycle
// apart, each turned on from rest and faded out before it turns too far
// (the way flowing water is drawn), so the roll can go on for ever.
const float ROLL_CYCLE = 1.1;

vec3 rolled(vec3 q, float a) {
	float rad = length(q.xz);
	float ang = atan(q.z, q.x);
	vec2 uv = vec2(rad - ring_R, q.y);
	a *= 1.0 - smoothstep(0.55, 0.95, length(uv) / max(ring_R, 1.0));
	float c = cos(a), s = sin(a);
	uv = vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
	return vec3(cos(ang) * (ring_R + uv.x), uv.y, sin(ang) * (ring_R + uv.x));
}

// the big lumps of it: 0..1 round 0.5
float noise_at(vec3 nq) {
	return textureLod(shape_noise, nq * (1.0 / 160.0), 0.0).r * 0.65 + textureLod(shape_noise, nq * (1.0 / 70.0) + vec3(0.41), 0.0).r * 0.35;
}

// the cauliflower on them: billows on billows, eaten out of the edges
float detail_at(vec3 nq) {
	float d = textureLod(detail_noise, nq * (1.0 / 46.0), 0.0).r * 0.5;
	d += textureLod(detail_noise, nq * (1.0 / 21.0) + vec3(0.37), 0.0).r * 0.32;
	return d + textureLod(detail_noise, nq.zxy * (1.0 / 8.7) + vec3(0.71), 0.0).r * 0.18;
}

// density and temperature at m
vec2 sample_at(vec3 m, float fine, out float dist, out float part) {
	vec3 nq;
	float pa;
	vec3 sh = shape(m, nq, pa);
	dist = sh.x;
	part = sh.z;
	float soft = part > 5.5 ? 4.0 : part > 4.5 ? 18.0 : part > 3.5 ? 4.0 : (part > 2.5 ? 5.0 : (part > 1.5 ? 6.0 : (part > 0.5 ? 14.0 : 8.0 + ring_r * 0.06)));
	if (sh.x > soft * 3.0) { return vec2(0.0, 0.0); }
	float n;
	float w = 1.0;
	vec3 nq2 = nq;
	if (part < 0.5) {
		float ph = roll / ROLL_CYCLE;
		float a1 = fract(ph);
		w = 1.0 - abs(2.0 * a1 - 1.0);
		vec3 q = nq;
		nq = rolled(q, a1 * ROLL_CYCLE) + vec3(floor(ph) * 37.3);
		nq2 = rolled(q, fract(ph + 0.5) * ROLL_CYCLE) + vec3(floor(ph + 0.5) * 53.9 + 11.0);
		// (a light sample takes the stronger of the two alone)
		if (fine <= 0.0 && w < 0.5) { nq = nq2; }
	}
	// (the condensation is a thin layer: its lumps are smaller)
	n = noise_at(part > 2.5 && part < 3.5 ? nq * 3.2 : nq);
	// (two patterns averaged are greyer than either: stretched back out to the
	// contrast of one, or the cap went soft halfway through each cycle)
	float spread = inversesqrt(w * w + (1.0 - w) * (1.0 - w));
	if (part < 0.5 && fine > 0.0) { n = 0.5 + (mix(noise_at(nq2), n, w) - 0.5) * spread; }
	// (the dust of the surge is torn about far more than the cap)
	float base = clamp(-sh.x / soft + (n - 0.5) * (part > 2.5 && part < 3.5 ? 5.0 : (part > 1.5 ? 4.4 : 3.0)) + (part > 2.5 && part < 3.5 ? -0.1 : (part > 1.5 ? 0.1 : 0.45)), 0.0, 1.0);
	// (the foot of the stem is torn and thins out into the dust it stands in)
	float foot = part > 0.5 && part < 1.5 ? 1.0 - smoothstep(10.0, 55.0, m.y) : 0.0;
	base = clamp(base + foot * ((n - 0.5) * 5.0 - 0.25 - 0.9 * clamp(1.0 + sh.x / (stem_r * 1.2), 0.0, 1.0)), 0.0, 1.0);
	float dens = base;
	if (fine > 0.0 && base > 0.0 && base < 1.0) {
		// (eroded only where it's thin: the edges break into billows, the heart stays solid)
		float dt = detail_at(nq);
		if (part < 0.5) { dt = 0.5 + (mix(detail_at(nq2), dt, w) - 0.5) * spread; }
		// (the stem's dust is drawn up smooth; the cap and the surge boil)
		float e = dt * (part > 0.5 && part < 1.5 ? 0.45 : 0.85) * fine;
		dens = clamp((base - e) / max(1.0 - e, 0.05) * 1.25, 0.0, 1.0);
	}
	dens = dens * dens * (3.0 - 2.0 * dens);
	dens *= part > 5.5 ? 0.025 * pa : part > 4.5 ? 0.05 * pa : part > 3.5 ? 0.5 * pa : (part > 2.5 ? 0.12 * pa : (part > 1.5 ? 0.42 * pa : 1.0));
	dens *= mix(1.0, 0.06, foot);
	// the shock front's shell: a thin white skin of condensed air racing out
	if (shell_a > 0.0) {
		float sd = abs(length(m - vec3(0.0, 6.0, 0.0)) - shell_r) - 3.0;
		dens = max(dens, clamp(-sd / 4.0 + (n - 0.5) * 1.5, 0.0, 1.0) * shell_a * step(0.0, m.y));
	}
	return vec2(dens * (part > 5.5 ? 1.0 : density), sh.y * smoothstep(0.25, 0.75, n + 0.2));
}

// the jitter that hides the steps: plain white noise (the usual gradient
// noise drew diagonal hatching over the cloud with no temporal filter to hide it)
float ign(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 blackbody(float t) {
	vec3 c = mix(vec3(0.55, 0.06, 0.01), vec3(1.0, 0.32, 0.05), smoothstep(0.05, 0.35, t));
	c = mix(c, vec3(1.0, 0.7, 0.32), smoothstep(0.35, 0.7, t));
	return mix(c, vec3(1.0, 0.96, 0.88), smoothstep(0.7, 0.95, t));
}

void vertex() {
	local_position = VERTEX;
	local_camera = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	view_to_local = inverse(MODELVIEW_MATRIX);
}

void fragment() {
	// into the box from the eye, or from the eye itself when it's inside
	vec3 ray = normalize(local_position - local_camera);
	vec3 inv = 1.0 / (mix(vec3(-1.0), vec3(1.0), greaterThanEqual(ray, vec3(0.0))) * max(abs(ray), vec3(1e-5)));
	vec3 t0 = (vec3(-0.5) - local_camera) * inv;
	vec3 t1 = (vec3(0.5) - local_camera) * inv;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_in = max(0.0, max(tmin.x, max(tmin.y, tmin.z)));
	float t_out = min(tmax.x, min(tmax.y, tmax.z));
	// stop at whatever is in front of it: the ground, a house
	float depth = textureLod(scene_depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 ndc = vec3(SCREEN_UV, depth) * 2.0 - 1.0;
#else
	vec3 ndc = vec3(SCREEN_UV * 2.0 - 1.0, depth);
#endif
	vec4 surface = view_to_local * INV_PROJECTION_MATRIX * vec4(ndc, 1.0);
	if (abs(surface.w) > 1e-5) {
		t_out = min(t_out, dot(surface.xyz / surface.w - local_camera, ray));
	}
	if (t_out <= t_in) { discard; }
	// marched in metres
	vec3 ray_m = ray * box_size;
	float len_scale = length(ray_m);
	vec3 dir_m = ray_m / len_scale;
	vec3 start_m = (local_camera + ray * t_in) * box_size + vec3(0.0, box_lift, 0.0);
	float total = (t_out - t_in) * len_scale;
	float base_step = clamp(total / float(steps), 1.6, 3.5);
	float jitter = ign(FRAGCOORD.xy);
	float travelled = base_step * jitter;
	bool striding = false;
	vec3 sun_l = normalize(sun_dir);
	// the violet halo: how close the ray comes to the fireball, and how much air it crosses there
	vec3 halo = vec3(0.0);
	if (ion > 0.0) {
		vec3 oc = start_m - vec3(0.0, cap_h, 0.0);
		float tc = clamp(-dot(oc, dir_m), 0.0, total);
		float hr = ring_R + ring_r;
		float dmin = length(oc + dir_m * tc);
		halo = vec3(0.5, 0.36, 1.0) * ion * exp(-max(0.0, dmin - hr * 0.8) / (hr * 0.7)) * 2.0;
	}
	vec3 col = vec3(0.0);
	float trans = 1.0;
	for (int i = 0; i < 480; i++) {
		if (i >= steps * 6 || travelled >= total || trans < 0.02) { break; }
		vec3 m = start_m + dir_m * travelled;
		float dist;
		float part;
		vec2 s = sample_at(m, 1.0, dist, part);
		// far outside the cloud: stride over the empty air
		// (every stride brings neighbouring rays nearer the same depth: jittered
		// afresh as they reach the cloud, or its thin dust shows the steps as lines)
		bool far = dist > 40.0;
		if (striding && !far) {
			striding = false;
			travelled += base_step * jitter;
			continue;
		}
		striding = far;
		float stride = far ? max(base_step, dist * 0.6) : base_step;
		if (s.x > 0.002) {
			// the sun through the cloud between
			float shade = 0.0;
			float prev = 0.0;
			for (int j = 1; j <= 4; j++) {
				if (j > light_steps) { break; }
				float dj;
				float pj;
				float o = 12.0 * float(j * j);
				shade += sample_at(m + sun_l * o, 0.0, dj, pj).x * (o - prev) * 0.2;
				prev = o;
			}
			// (and what is scattered on through it: shade is never black in a real cloud)
			float sun_t = exp(-shade) * 0.82 + exp(-shade * 0.2) * 0.18;
			// (and the sky's light, which reaches into a billow only so far)
			float dk;
			float pk;
			float above = sample_at(m + vec3(0.0, 22.0, 0.0), 0.0, dk, pk).x;
			float sky = exp(-above * 1.6);
			// (the powder effect: the edges of billows facing the sun bright, their insides dark)
			float powder = 1.0 - exp(-s.x * 4.0);
			float up = clamp((m.y - cap_h * 0.3) / max(cap_h, 1.0), 0.0, 1.0);
			vec3 albedo = mix(smoke_col * 0.5, smoke_col * 1.15, smoothstep(0.0, 0.6, 1.0 - heat));
			// (the stem is the dust and earth it draws up, sootier as it climbs)
			if (part > 0.5) { albedo = mix(dust_col * 0.95, smoke_col * 0.7, smoothstep(0.1, 0.9, m.y / max(cap_h, 1.0))); }
			if (part > 1.5) { albedo = dust_col * (0.65 + 0.5 * smoothstep(0.2, 0.8, noise_at(m * 0.5))) * (0.75 + 0.35 * clamp(m.y / (surge_r * 1.5), 0.0, 1.0)); }
			if (part > 2.5 && part < 3.5) { albedo = CONDENSED; }
			if (part > 4.5) { albedo = vec3(0.34, 0.31, 0.28); }
			if (part > 5.5) { albedo = vec3(0.04, 0.06, 0.03); }
			vec3 lit = albedo * (sun_col * sun_energy * sun_t * mix(0.5, 1.5, powder) * 1.5 + amb_col * amb_energy * (0.25 + 0.75 * sky) * (0.35 + 0.45 * up));
			// the fireball's light on the underside of its own smoke
			float under = exp(-length(m - vec3(drift.x, cap_h, drift.z)) / (ring_R + ring_r + 40.0));
			lit += albedo * vec3(1.0, 0.42, 0.12) * heat * heat * under * 3.5;
			// and the heat itself
			vec3 glow = blackbody(s.y) * s.y * s.y * glow_gain * (1.0 + 2.5 * heat);
			// (the fallout and the ground it's settled on glowing a sickly green)
			if (part > 5.5) { glow += vec3(0.3, 1.0, 0.12) * hot_glow * min(s.x * 40.0, 1.0) * 9.0; }
			else if (part > 4.5) { glow += vec3(0.42, 1.0, 0.22) * hot_glow * 0.12 * min(s.x * 22.0, 1.0); }
			float a = 1.0 - exp(-s.x * stride * 0.14);
			col += trans * a * (lit + glow);
			trans *= 1.0 - a;
		}
		travelled += stride;
	}
	// (the halo is in the air round the fireball, seen through whatever cloud is in front)
	col += halo * trans;
	float alpha = 1.0 - trans * (1.0 - clamp(dot(halo, vec3(0.1)), 0.0, 0.4));
	if (alpha < 0.003) { discard; }
	ALBEDO = col / alpha;
	ALPHA = alpha;
}
