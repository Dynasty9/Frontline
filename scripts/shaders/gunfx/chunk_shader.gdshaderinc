
shader_type spatial;
render_mode cull_back, skip_vertex_transform;
uniform float now = 0.0;
varying float v_metal;

vec3 at_time(vec3 o, vec3 v0, float k, float t, float flutter, float seed) {
	vec3 vt = vec3(0.0, -9.8 / k, 0.0);
	vec3 p = o + vt * t + (v0 - vt) * ((1.0 - exp(-k * t)) / k);
	// a leaf side-slips and see-saws as it falls
	p.xz += vec2(sin(t * 5.3 + seed * 40.0), cos(t * 4.1 + seed * 23.0)) * flutter * min(t * 2.0, 1.0);
	return p;
}

mat3 axis_angle(vec3 ax, float a) {
	float c = cos(a);
	float s = sin(a);
	float t = 1.0 - c;
	return mat3(vec3(t * ax.x * ax.x + c, t * ax.x * ax.y + s * ax.z, t * ax.x * ax.z - s * ax.y),
		vec3(t * ax.x * ax.y - s * ax.z, t * ax.y * ax.y + c, t * ax.y * ax.z + s * ax.x),
		vec3(t * ax.x * ax.z + s * ax.y, t * ax.y * ax.z - s * ax.x, t * ax.z * ax.z + c));
}

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // -, spin, drag
	vec3 ext = MODEL_MATRIX[2].xyz;  // its size
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z;
	float fy = INSTANCE_CUSTOM.w;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	vec3 nrm = vec3(0.0, 1.0, 0.0);
	v_metal = COLOR.a;
	if (age >= 0.0 && age < life) {
		float k = max(prm.z, 0.05);
		float flutter = prm.z > 2.0 ? 0.05 * prm.z : 0.0;
		float rest = min(min(ext.x, ext.y), ext.z) * 0.5;
		float tl = age;
		vec3 p = at_time(o, v0, k, age, flutter, seed);
		if (p.y < fy + rest) {
			// down: find when it landed, and leave it lying there
			float lo = 0.0;
			float hi = age;
			for (int i = 0; i < 9; i++) {
				float m = 0.5 * (lo + hi);
				if (at_time(o, v0, k, m, flutter, seed).y < fy + rest) {
					hi = m;
				} else {
					lo = m;
				}
			}
			tl = hi;
			p = at_time(o, v0, k, tl, flutter, seed);
			p.y = fy + rest;
		}
		vec3 ax = normalize(fract(sin(vec3(seed * 127.1, seed * 311.7, seed * 74.7)) * 43758.5453) - 0.5 + 1e-3);
		mat3 R = axis_angle(ax, seed * 6.2831 + prm.y * tl);
		float shrink = 1.0 - smoothstep(0.85, 1.0, age / life);
		wp = p + R * (VERTEX * ext * shrink);
		nrm = R * normalize(NORMAL / max(ext, vec3(1e-4)));
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(mat3(VIEW_MATRIX) * nrm);
}

void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = mix(0.95, 0.45, v_metal);
	METALLIC = v_metal * 0.6;
}
