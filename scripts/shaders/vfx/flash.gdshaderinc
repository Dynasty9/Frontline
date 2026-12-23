
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform vec3 col : source_color = vec3(1.0, 0.72, 0.38);
uniform float intensity = 7.0;
instance uniform float rot = 0.0;
instance uniform float rays = 1.0;
void vertex() {
	float bs = length(MODEL_MATRIX[0].xyz);
	// (drawn nearer the eye by a third of its size: a burst goes off on the ground, and a
	// sprite stood at its heart had its lower half cut off by the ground along
	// a hard line wherever the ground rose toward the eye. The flash is light,
	// not a thing in the air, so nothing sees it move.)
	vec4 at = MODEL_MATRIX[3] + vec4(normalize(INV_VIEW_MATRIX[2].xyz) * bs * 0.3, 0.0);
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), at);
	float ang = INSTANCE_CUSTOM.x + rot;
	mw = mw * mat4(vec4(cos(ang), -sin(ang), 0.0, 0.0), vec4(sin(ang), cos(ang), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(bs, 0.0, 0.0, 0.0), vec4(0.0, bs, 0.0, 0.0), vec4(0.0, 0.0, bs, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float a = atan(p.y, p.x);
	float star = pow(abs(cos(a * 2.5)), 10.0) * rays;
	float g = exp(-r * r * 10.0) * 1.4 + star * exp(-r * 3.2) * 0.8 + exp(-r * 4.0) * 0.25;
	g *= 1.0 - smoothstep(0.75, 1.0, r);
	vec3 c = mix(col, vec3(1.0, 0.95, 0.85), exp(-r * r * 25.0));
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	float soft = clamp((-vp.z / vp.w + VERTEX.z) / 2.5, 0.0, 1.0);
	ALBEDO = c * intensity * g * COLOR.a * soft;
	ALPHA = clamp(g * COLOR.a * soft, 0.0, 1.0);
}
