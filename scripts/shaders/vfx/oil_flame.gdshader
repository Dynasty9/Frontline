shader_type spatial;
// A blown oil well on fire (OilFires), on one upright card turned to the
// camera: a jet too fast to burn where it leaves the pipe, opening into a
// column of fire that rolls and tears into tongues at its top. UV.y runs up it
// from the pipe, 0 to 1.
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 veil_col = vec3(0.4, 0.3, 0.2);  // (linear) the dust in the air between
uniform vec3 veil_glow = vec3(0.0);  // and how much brighter toward the sun
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform float veil_from = 80.0;
uniform float veil_span = 700.0;
uniform float heat = 1.0;
instance uniform float seed = 0.0;
instance uniform float tall = 30.0;  // metres
instance uniform float hot = 1.0;  // how fiercely it burns: under 1 it is redder and sootier
instance uniform vec4 way = vec4(0.0);  // which way it is blown out of the pipe (x, z, of its height), how far it surges, how fast
instance uniform float pooled = 0.0;  // 1: crude burning where it lies, broad at its foot, not a jet
varying vec3 v_view;
varying float v_girth;  // how broad it is for its height, 1 for a common one

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float billows(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		s += a * noise(p);
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 7.3;
		a *= 0.5;
	}
	return s / 0.9375;
}

void vertex() {
	// (upright, turned about its own height to face the camera)
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = INV_VIEW_MATRIX[3].xyz - at;
	vec3 side = normalize(vec3(to.z, 0.0, -to.x) + vec3(1e-5, 0.0, 0.0));
	// the well blows and slackens, each at its own pace
	float beat = TIME * way.w + seed * 31.0;
	float surge = 1.0 + way.z * (0.6 * sin(beat) + 0.4 * sin(beat * 2.3 + seed * 11.0));
	vec2 size = vec2(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz));
	v_girth = size.x / max(size.y * 0.8, 0.1);
	vec3 w = at + side * VERTEX.x * size.x * mix(1.0, surge, 0.5) + vec3(0.0, VERTEX.y * size.y * surge, 0.0);
	// (thrown out sideways, then turned up by its own heat)
	w += vec3(way.x, 0.0, way.y) * VERTEX.y * (1.6 - 0.8 * VERTEX.y) * size.y;
	// the wind has it, more the higher it gets
	float up = 1.0 - UV.y;
	w += vec3(0.92, 0.0, 0.38) * up * up * tall * 0.2;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(w, 1.0)).xyz;
	v_view = (VIEW_MATRIX * vec4(w, 1.0)).xyz;
}

void fragment() {
	float y = 1.0 - UV.y;
	float x = (UV.x - 0.5) * 2.0;
	float t = TIME * (26.0 / max(tall, 8.0)) * mix(0.75, 1.3, hash(vec2(seed * 53.0, 3.0))) + seed * 17.0;
	// the fire rolls upward, faster in the jet, and drags its own edges about
	// (a pool of it burns in many narrow tongues side by side)
	vec2 p = vec2(x * mix(1.5 * v_girth, 4.2, pooled) + seed * 5.0, y * mix(2.6, 1.7, pooled) - t * mix(1.25, 0.35, pooled));
	vec2 warp = vec2(billows(p * 1.1 + vec2(3.1, 0.0)), billows(p * 1.1 + vec2(0.0, 8.7))) - 0.5;
	float n = billows(p * 1.8 + warp * 1.7);
	float fine = billows(p * 4.6 + warp * 2.6 + vec2(0.0, -t * 0.5));
	float sway = (noise(vec2(t * 0.45, y * 1.4 + seed)) - 0.5) * 0.45 * y + warp.x * 0.32 * smoothstep(0.05, 0.5, y);
	float wide = mix(0.045, 0.52, smoothstep(0.0, 0.42, y)) * (1.0 - 0.45 * smoothstep(0.6, 1.0, y));
	wide = mix(wide, 0.8 * sqrt(max(1.0 - y, 0.0)), pooled);
	float body = 1.0 - abs(x + sway) / max(wide, 0.02);
	// the higher, the more it tears
	float tear = mix(mix(0.12, 0.6, pooled), 1.35, smoothstep(0.05, 0.95, y));
	float d = body + (n - 0.52) * 2.1 * tear + (fine - 0.5) * 0.7 * tear - smoothstep(0.55, 1.0, y) * 0.9;
	d *= smoothstep(0.0, 0.03, y);
	// (and its near shore is ragged, not ruled along the ground)
	d -= pooled * (1.0 - smoothstep(0.0, 0.3, y)) * (0.35 + 1.5 * noise(vec2(x * 7.0 + seed * 9.0, t * 0.3)));
	float a = smoothstep(0.0, 0.3, d) * smoothstep(1.0, 0.93, abs(x)) * smoothstep(1.0, 0.94, y);
	if (a < 0.004) {
		discard;
	}
	// hot in the heart and low down, deep orange at the edges, sooty red where
	// it tears off
	float h = clamp(d * 0.75 + (0.55 - y) * 0.45 + (fine - 0.5) * 1.1 + (n - 0.5) * 0.5 + (hot - 1.0) * 0.55, 0.0, 1.0);
	vec3 c = mix(vec3(0.42, 0.035, 0.003), vec3(2.2, 0.42, 0.03), smoothstep(0.0, 0.45, h));
	c = mix(c, vec3(5.5, 2.0, 0.28), smoothstep(0.55, 1.15, h));
	c *= heat;
	float through = exp(-max(length(v_view) - veil_from, 0.0) / veil_span);
	float veil_sun = pow(max(dot(normalize(v_view), normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz)), 0.0), 8.0);
	ALBEDO = mix(veil_col + veil_glow * veil_sun, c, through) * a;
	ALPHA = a * mix(1.0, 0.9, y);
}
