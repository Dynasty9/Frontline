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

uniform vec3 box_size = vec3(560.0, 440.0, 560.0); // the box's size in metres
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

uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.88);
uniform float sun_energy = 1.0;
uniform vec3 amb_col : source_color = vec3(0.55, 0.62, 0.72);
uniform float amb_energy = 0.8;
uniform vec3 smoke_col : source_color = vec3(0.56, 0.47, 0.40);
uniform vec3 dust_col : source_color = vec3(0.55, 0.47, 0.37);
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

// metres from ground zero -> [shape distance, temperature, which part: 0 cap, 1 stem, 2 surge]
vec3 shape(vec3 m, out vec3 nq) {
	vec3 q = m - vec3(drift.x, cap_h, drift.z);
	// the cap: a torus round a core that thins as it turns inside out
	float tor = sd_torus(q, ring_R, ring_r, 0.78);
	float core = sd_ellipsoid(q - vec3(0.0, ring_r * 0.18, 0.0), vec3(ring_R + ring_r * 0.7, ring_r * (0.75 + 0.35 * core_k), ring_R + ring_r * 0.7));
	float cap = mix(smin(tor, core + (1.0 - core_k) * ring_r * 0.35, ring_r * 0.45), core, core_k * core_k);
	// the cap rolls round its own tube: up the outside, in over the top, down the middle
	float rad = length(q.xz);
	float ang = atan(q.z, q.x);
	vec2 uv = vec2(rad - ring_R, q.y);
	float c = cos(roll), s = sin(roll);
	uv = vec2(c * uv.x - s * uv.y, s * uv.x + c * uv.y);
	vec3 rolled = vec3(cos(ang) * (ring_R + uv.x), uv.y + cap_h, sin(ang) * (ring_R + uv.x));
	// the stem: drawn in at its waist, flaring into the cap and into its skirt on the ground
	float h01 = clamp(m.y / max(cap_h, 1.0), 0.0, 1.0);
	vec2 sxz = m.xz - drift.xz * h01;
	float rs = stem_r * (0.8 + 0.9 * smoothstep(0.62, 1.0, h01) + 1.6 * (1.0 - smoothstep(0.0, 0.2, h01)));
	float stem = max(length(sxz) - rs, max(-m.y, m.y - cap_h));
	if (stem_r <= 0.0) { stem = 1e5; }
	// the base surge: a low rolling ring of dust, and the dust it leaves inside it
	float surge = min(sd_torus(m - vec3(0.0, surge_r * 0.45, 0.0), surge_R, surge_r, 0.5),
		sd_ellipsoid(m, vec3(surge_R * 0.92, surge_r * 0.9, surge_R * 0.92)));
	if (surge_R <= 0.0) { surge = 1e5; }
	float body = smin(cap, stem, 22.0);
	float part = 0.0;
	if (stem < cap && stem < surge) { part = 1.0; }
	if (surge < body) { part = 2.0; }
	float d = min(body, surge);
	// what's hot: the core of the cap, the bottom of the ring where it's fed
	float t = heat * clamp(1.0 - length(q * vec3(1.0, 1.5, 1.0)) / (ring_R + ring_r * 1.1), 0.0, 1.0);
	nq = part < 0.5 ? rolled : (part < 1.5 ? vec3(sxz.x, m.y - age * 9.0, sxz.y) : m * vec3(1.0, 1.0, 1.0) - normalize(vec3(m.x, 0.0, m.z) + 0.001) * age * 6.0);
	return vec3(d, t, part);
}

float noise_at(vec3 nq, float fine) {
	float n = textureLod(shape_noise, nq * (1.0 / 150.0), 0.0).r;
	// the cauliflower: billows on billows
	n += (textureLod(detail_noise, nq * (1.0 / 42.0), 0.0).r - 0.5) * 0.6 * fine;
	n += (textureLod(detail_noise, nq * (1.0 / 13.0) + vec3(0.37), 0.0).r - 0.5) * 0.3 * fine;
	return n;
}

// density and temperature at m
vec2 sample_at(vec3 m, float fine, out float dist, out float part) {
	vec3 nq;
	vec3 sh = shape(m, nq);
	dist = sh.x;
	part = sh.z;
	float soft = part > 1.5 ? 7.0 : (part > 0.5 ? 10.0 : 14.0 + ring_r * 0.12);
	if (sh.x > soft * 3.0) { return vec2(0.0, 0.0); }
	float n = noise_at(nq, fine);
	float dens = clamp(-sh.x / soft + (n - 0.5) * 3.4 + 0.3, 0.0, 1.0);
	dens = dens * dens * (3.0 - 2.0 * dens);
	dens *= part > 1.5 ? 0.55 : 1.0;
	// the shock front's shell: a thin white skin of condensed air racing out
	if (shell_a > 0.0) {
		float sd = abs(length(m - vec3(0.0, 6.0, 0.0)) - shell_r) - 3.0;
		dens = max(dens, clamp(-sd / 4.0 + (n - 0.5) * 1.5, 0.0, 1.0) * shell_a * step(0.0, m.y));
	}
	return vec2(dens * density, sh.y * smoothstep(0.25, 0.75, n + 0.2));
}

float ign(vec2 p) {
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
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
	float base_step = total / float(steps);
	base_step = max(base_step, 2.0);
	float travelled = base_step * ign(FRAGCOORD.xy);
	vec3 sun_l = normalize(sun_dir);
	vec3 col = vec3(0.0);
	float trans = 1.0;
	for (int i = 0; i < 160; i++) {
		if (i >= steps * 2 || travelled >= total || trans < 0.02) { break; }
		vec3 m = start_m + dir_m * travelled;
		float dist;
		float part;
		vec2 s = sample_at(m, 1.0, dist, part);
		// far outside the cloud: stride over the empty air
		float stride = dist > 40.0 ? max(base_step, dist * 0.6) : base_step;
		if (s.x > 0.002) {
			// the sun through the cloud between
			float shade = 0.0;
			for (int j = 1; j <= 4; j++) {
				if (j > light_steps) { break; }
				float dj;
				float pj;
				shade += sample_at(m + sun_l * (14.0 * float(j * j)), 0.4, dj, pj).x * float(j) * 6.0;
			}
			float sun_t = exp(-shade * 0.6);
			// (and the sky's light, which reaches into a billow only so far)
			float dk;
			float pk;
			float above = sample_at(m + vec3(0.0, 22.0, 0.0), 0.3, dk, pk).x;
			float sky = exp(-above * 1.6);
			// (the powder effect: the edges of billows facing the sun bright, their insides dark)
			float powder = 1.0 - exp(-s.x * 4.0);
			float up = clamp((m.y - cap_h * 0.3) / max(cap_h, 1.0), 0.0, 1.0);
			vec3 albedo = part > 1.5 ? dust_col : mix(smoke_col * 0.5, smoke_col, smoothstep(0.0, 0.6, 1.0 - heat));
			vec3 lit = albedo * (sun_col * sun_energy * sun_t * mix(0.5, 1.5, powder) * 1.15 + amb_col * amb_energy * sky * (0.12 + 0.4 * up));
			// the fireball's light on the underside of its own smoke
			float under = exp(-length(m - vec3(drift.x, cap_h, drift.z)) / (ring_R + ring_r + 40.0));
			lit += albedo * vec3(1.0, 0.42, 0.12) * heat * heat * under * 3.5;
			// and the heat itself
			vec3 glow = blackbody(s.y) * s.y * s.y * glow_gain * (1.0 + 2.5 * heat);
			float a = 1.0 - exp(-s.x * stride * 0.14);
			col += trans * a * (lit + glow);
			trans *= 1.0 - a;
		}
		travelled += stride * (0.85 + 0.3 * ign(FRAGCOORD.xy + float(i) * 7.13));
	}
	float alpha = 1.0 - trans;
	if (alpha < 0.003) { discard; }
	ALBEDO = col / alpha;
	ALPHA = alpha;
}
