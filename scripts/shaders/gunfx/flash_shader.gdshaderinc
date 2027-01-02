
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform float intensity = 5.0;
varying vec4 v_col;
varying float v_k;
varying float v_seed;
varying float v_kind;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 axis = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // radius (a flame: its width), -, 0 a burst / 1 a flame
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_seed = INSTANCE_CUSTOM.z;
	v_kind = prm.z;
	v_k = 0.0;
	if (age >= 0.0 && age <= life) {
		float u = age / max(life, 1e-4);
		v_k = pow(1.0 - u, 1.3);
		if (prm.z < 0.5) {
			float a = v_seed * 6.2831;
			// a flash is so bright it still twinkles a few pixels wide from far
			// off, however small it really is
			float px = length(o - cam) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
			float rad = max(prm.x, px * 1.5);
			v_k *= mix(1.0, clamp(prm.x / rad, 0.0, 1.0), 0.5);
			vec2 q = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0 * rad * (0.85 + 0.35 * u);
			q = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
			// drawn a little towards the camera, so the gun doesn't cut through it
			vec3 tc = normalize(cam - o);
			wp = o + tc * min(rad * 0.5, 0.3) + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
		} else {
			float len = length(axis);
			vec3 dir = axis / max(len, 1e-4);
			float grow = 0.65 + 0.35 * min(u * 3.0, 1.0);
			vec3 p = o + dir * UV.y * len * grow;
			vec3 side = cross(dir, p - cam);
			float sl = length(side);
			side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
			wp = p + side * (UV.x - 0.5) * prm.x;
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	float g;
	vec3 c;
	if (v_kind < 0.5) {
		// the burst: a white-hot point in a ragged ball of orange gas
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float ang = atan(p.y, p.x);
		float n = texture(noise_tex, vec2(ang * 0.159 + v_seed * 3.0, r * 0.25 + v_seed * 7.0)).r;
		float rr = r * (0.75 + 0.6 * n);
		g = exp(-r * r * 36.0) * 2.0 + exp(-rr * rr * 5.0) * 0.55;
		g *= 1.0 - smoothstep(0.7, 1.0, r);
		c = mix(v_col.rgb, vec3(1.0, 0.92, 0.74), exp(-r * r * 28.0));
	} else {
		// the flame: a narrow jet at the muzzle blooming into a ragged lick of
		// fire a little way out, torn away at the tip
		float x = UV.x * 2.0 - 1.0;
		float v = UV.y;
		float n = texture(noise_tex, vec2(UV.x * 0.35 + v_seed * 5.1, v * 0.5 + v_seed * 2.3)).r;
		float n2 = texture(noise_tex, vec2(UV.x * 0.9 + v_seed * 1.7, v * 1.6 - v_seed * 4.0)).g;
		float prof = mix(0.3, 1.0, smoothstep(0.0, 0.4, v)) * sqrt(1.0 - smoothstep(0.45, 1.0, v));
		float edge = prof * (0.5 + 0.8 * n);
		float d = abs(x) + (n2 - 0.5) * 0.45 * v;
		float body = 1.0 - smoothstep(edge * 0.25, edge, d);
		float core = (1.0 - smoothstep(0.0, edge * 0.4, d)) * (1.0 - smoothstep(0.05, 0.5, v));
		g = body * (0.4 + 0.6 * (1.0 - v)) * (0.6 + 0.7 * n) + core * 1.3;
		// (gone before the sides and the foot of what it's drawn on: many at once,
		// as a minigun's, burned out into a white box)
		g *= (1.0 - smoothstep(0.55, 0.95, abs(x))) * smoothstep(0.0, 0.1, v);
		c = mix(v_col.rgb * vec3(1.0, 0.85, 0.75), vec3(1.0, 0.92, 0.75), clamp(core, 0.0, 1.0));
	}
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	float soft = clamp((-vp.z / vp.w + VERTEX.z) / 0.2, 0.0, 1.0);
	ALBEDO = c * g * v_k * intensity * v_col.a * soft;
	ALPHA = 1.0;
}
