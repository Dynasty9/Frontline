
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform float intensity = 7.0;
uniform bool grit = false;  // solid grains, not glowing sparks (drawn blend_mix)
uniform vec3 light = vec3(1.0);
varying vec4 v_col;
varying float v_k;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // streak (seconds of its path it smears over), width, drag
	vec3 gf = MODEL_MATRIX[2].xyz;   // gravity, the ground it dies on
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_k = 0.0;
	if (age >= 0.0 && age < life) {
		float k = max(prm.z, 0.05);
		vec3 vt = vec3(0.0, -gf.x / k, 0.0);
		float e = exp(-k * age);
		vec3 p = o + vt * age + (v0 - vt) * ((1.0 - e) / k);
		vec3 v = vt + (v0 - vt) * e;
		if (p.y > gf.y) {
			float sp = length(v);
			vec3 dir = sp > 1e-3 ? v / sp : vec3(0.0, 1.0, 0.0);
			float len = max(sp * prm.x, prm.y * 2.0);
			vec3 a = p - dir * len * UV.y;
			vec3 side = cross(dir, a - cam);
			float sl = length(side);
			side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
			float depth = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-(VIEW_MATRIX * vec4(a, 1.0)).z, 0.1);
			float px = depth * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
			// (a spark is a point of light: it stays bright a pixel or two across
			// from the battle camera, where a grain of dirt only dims)
			float w = max(prm.y, px * (grit ? 0.7 : 0.8));
			float u = age / life;
			v_k = clamp(prm.y / w, grit ? 0.3 : 0.75, 1.0) * (grit ? 1.0 - smoothstep(0.7, 1.0, u) : 1.0 - u * u);
			wp = a + side * (UV.x - 0.5) * w * 2.0;
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float x = UV.x * 2.0 - 1.0;
	if (grit) {
		ALBEDO = v_col.rgb * light;
		ALPHA = clamp((1.0 - smoothstep(0.3, 1.0, abs(x))) * v_col.a * min(v_k * 1.6, 1.0) * (1.0 - UV.y * 0.6), 0.0, 1.0);
	} else {
		// (round at its head and drawn out to a point behind: square at both ends,
		// one close to the camera was a glowing bar)
		float head = smoothstep(0.0, 0.1, UV.y);
		float slim = max(sqrt(head * (2.0 - head)) * (1.0 - UV.y * 0.85), 0.04);
		float core = exp(-x * x * 5.0 / (slim * slim)) * smoothstep(0.0, 0.05, UV.y);
		// (a spark cools as it flies: yellow-white at its head while it is
		// new, orange, then a dull red as it goes out)
		vec3 c = mix(vec3(1.0, 0.2, 0.04), v_col.rgb, smoothstep(0.05, 0.6, v_k));
		c = mix(c, vec3(1.0, 0.92, 0.75), (1.0 - UV.y) * 0.35 * v_k * v_k);
		ALBEDO = c * core * (1.0 - UV.y * 0.7) * v_k * intensity * v_col.a;
		ALPHA = 1.0;
	}
}
