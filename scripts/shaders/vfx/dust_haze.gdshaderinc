
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform float body = 1.0;  // more where the renderer lights it darker

varying float age;
varying float rnd;
varying float soft_depth;
varying float back;

void vertex() {
	// facing the camera, wide and low seen from low down, round from above
	// (where an upright sprite would be squashed into a thin bar)
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 up = INV_VIEW_MATRIX[1].xyz;
	vec3 fwd = INV_VIEW_MATRIX[2].xyz;
	float down = abs(fwd.y);
	float bs = length(MODEL_MATRIX[0].xyz);
	vec2 st = mix(vec2(1.7, 0.85), vec2(1.25, 1.25), smoothstep(0.25, 0.8, down));
	mat4 mw = mat4(vec4(right * bs * st.x, 0.0), vec4(up * bs * st.y, 0.0), vec4(fwd * bs, 0.0), MODEL_MATRIX[3] + vec4(0.0, bs * 0.18, 0.0, 0.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	soft_depth = clamp(bs * 0.45, 0.1, 2.5);
	age = INSTANCE_CUSTOM.y;
	rnd = fract(sin(float(INSTANCE_ID) * 12.9898) * 43758.5453);
	// (light through it towards the camera: the sun behind the dust)
	vec3 lv = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	back = pow(clamp(-lv.z, 0.0, 1.0), 3.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	vec2 o = vec2(rnd * 7.13, rnd * 3.71);
	float drift = age * 0.08;
	// a gentle, slow wobble to the outline, never a hard edge
	float n1 = texture(noise_tex, UV * vec2(0.45, 0.3) + o + vec2(drift, drift * 0.4)).r;
	// fine wisps, drawn out sideways as the air carries them
	float n2 = texture(noise_tex, UV * vec2(0.9, 2.6) + o * 1.7 + vec2(-drift * 1.6, 0.0)).g;
	float r = length(p * vec2(1.0, 1.15)) + (n1 - 0.5) * 0.45;
	float a = 1.0 - smoothstep(0.15, 1.0, r);
	a *= a;
	a *= 0.7 + 0.45 * n2;
	// thicker low down, thinning to the top
	a *= mix(1.0, 0.45, smoothstep(-0.7, 0.9, p.y));
	a *= COLOR.a * body;
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	a *= smoothstep(0.0, soft_depth, -vp.z / vp.w + VERTEX.z);
	// lit through, not round: sky from above, sun soft all over, and a glow
	// in its thin parts where the sun is behind it
	float top = 0.75 + 0.25 * (p.y * 0.5 + 0.5);
	vec3 col = COLOR.rgb * (amb_col * amb_energy * top + sun_col * sun_energy * (0.55 + 0.2 * n1));
	col += COLOR.rgb * sun_col * sun_energy * back * (1.0 - a) * 0.9;
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
