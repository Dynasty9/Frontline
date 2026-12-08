
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform float intensity = 2.4;
uniform float stretch = 1.4;  // how much taller than wide a tongue stands
uniform float opacity = 1.0;
instance uniform float seed = 0.0;
varying float age;
varying float rnd;
varying float soft_depth;

void vertex() {
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float bs = length(MODEL_MATRIX[0].xyz);
	soft_depth = clamp(bs * 0.28, 0.025, 0.6);
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(bs, 0.0, 0.0, 0.0), vec4(0.0, bs * stretch, 0.0, 0.0), vec4(0.0, 0.0, bs, 0.0), vec4(0.0, bs * 0.3, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	age = INSTANCE_CUSTOM.y;
	rnd = fract(sin(float(INSTANCE_ID) * 12.9898 + seed * 78.233) * 43758.5453);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	// (nothing may reach the quad's edges, however it wavers)
	float frame = (1.0 - smoothstep(0.7, 0.98, abs(p.x))) * (1.0 - smoothstep(0.75, 0.98, abs(p.y)));
	float up = p.y * 0.5 + 0.5;
	// Noise travels from the base towards the tip. The particle's age
	// anchors the flow to its own motion as the wind carries it away.
	vec2 flow = vec2(rnd * 5.3, rnd * 3.1 + age * (0.45 + rnd * 0.35));
	float bend = texture(noise_tex, vec2(up * 0.38, up * 0.24) + flow).b - 0.5;
	p.x += bend * up * 0.88;
	float taper = mix(0.88, 0.24, smoothstep(0.18, 1.0, up));
	vec2 q = vec2(p.x / taper, (p.y + 0.24) * 0.82);
	float n = texture(noise_tex, UV * vec2(0.78, 0.38) + flow).r;
	float grain = texture(noise_tex, UV * vec2(1.48, 0.76) + flow * 1.64).b;
	float edge = length(q) + (0.5 - n) * 0.85 + (0.5 - grain) * 0.30;
	float body = (1.0 - smoothstep(0.32, 0.94, edge)) * frame;
	float fade = smoothstep(0.0, 0.10, age) * (1.0 - smoothstep(0.52, 1.0, age));
	float hot = clamp((1.0 - edge) * (1.0 - age * 0.8) + (grain - 0.5) * 0.44, 0.0, 1.0);
	vec3 col = mix(vec3(0.43, 0.046, 0.006), vec3(1.55, 0.38, 0.035), smoothstep(0.16, 0.66, hot));
	col = mix(col, vec3(2.45, 1.14, 0.27), smoothstep(0.65, 0.93, hot));
	float a = body * fade;
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	// Preserve the thin flame at the lip of a panel. An opaque hull
	// still occludes fragments behind it through the normal depth test.
	a *= smoothstep(0.0, soft_depth, -vp.z / vp.w + VERTEX.z);
	ALBEDO = col * intensity;
	ALPHA = clamp(a * COLOR.a * opacity, 0.0, 1.0);
}
