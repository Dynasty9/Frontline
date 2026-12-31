shader_type spatial;
// The glow a burning well throws into the dusty air round it (OilFires).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float veil_from = 80.0;
uniform float veil_span = 700.0;
uniform float glow = 0.2;
instance uniform float seed = 0.0;
instance uniform float hot = 1.0;
instance uniform vec4 way = vec4(0.0);  // (its flame's: oil_flame.gdshader)

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0] * length(MODEL_MATRIX[0].xyz), INV_VIEW_MATRIX[1] * length(MODEL_MATRIX[1].xyz), INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float g = pow(max(1.0 - r, 0.0), 2.6);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float raw = texture(depth_tex, SCREEN_UV).r * 2.0 - 1.0;
#else
	float raw = texture(depth_tex, SCREEN_UV).r;
#endif
	vec4 s = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
	// (what stands in the glow takes only the air in front of it)
	float behind = -s.z / s.w + VERTEX.z;
	g *= smoothstep(-20.0, 40.0, behind);
	float beat = TIME * way.w + seed * 31.0;
	float flick = hot * (1.0 + 1.6 * way.z * (0.6 * sin(beat) + 0.4 * sin(beat * 2.3 + seed * 11.0)));
	flick *= 0.86 + 0.09 * sin(TIME * 7.3 + seed * 9.0) + 0.05 * sin(TIME * 17.1 + seed * 4.0);
	// (the light spreads in the dust as it thins, so it carries further than the flame)
	float through = exp(-max(length(VERTEX) - veil_from, 0.0) / (veil_span * 1.8));
	ALBEDO = vec3(1.0, 0.36, 0.08) * g * glow * flick * through;
}
