shader_type spatial;
render_mode unshaded, blend_premul_alpha, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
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
// How far the tongue's tips burn off into soot (0 a clean wood or grass
// flame; 1 burning fuel and rubber, whose flame turns straight into the
// black smoke above it).
uniform float soot_tips = 0.0;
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
	// (fast enough that the eye follows the flame rolling upward through each
	// tongue, rather than tongues popping in and out where they stand)
	vec2 flow = vec2(rnd * 5.3, rnd * 3.1 + age * (0.8 + rnd * 0.4));
	float bend = texture(noise_tex, vec2(up * 0.38, up * 0.24) + flow).b - 0.5;
	p.x += bend * up * 0.88;
	// (each tongue its own width: some broad sheets, some thin licks)
	float wide = mix(0.8, 1.2, fract(rnd * 7.31));
	float taper = mix(0.88, 0.22, smoothstep(0.15, 1.0, up)) * wide;
	vec2 q = vec2(p.x / taper, (p.y + 0.24) * 0.82);
	// The detail is turbulence, not streaks: noise sampled as wide as it is
	// tall over the stretched quad, its coordinates themselves warped by a
	// second, slower noise, so it billows and curls as it rises instead of
	// running in straight vertical hatching.
	vec2 st = UV * vec2(1.0, 1.0 / stretch);
	vec2 warp = (texture(noise_tex, st * 0.55 + flow * 0.6).rg - 0.5) * 0.32;
	float n = texture(noise_tex, st * 0.85 + warp + flow).r;
	float grain = texture(noise_tex, st * 1.9 + warp * 1.6 + flow * 1.64).b;
	// (it tears up at the top: tips split and pieces break away)
	float tear = smoothstep(0.45, 1.0, up) * (0.5 - texture(noise_tex, st * 1.3 - warp + flow * 1.2).g) * 1.1;
	float edge = length(q) + (0.5 - n) * 0.85 + (0.5 - grain) * 0.30 + tear;
	float body = (1.0 - smoothstep(0.32, 0.94, edge)) * frame;
	// (each tongue swells in and thins out gently, so the flames flow into
	// one another as they rise instead of blinking on and off)
	float fade = smoothstep(0.0, 0.22, age) * (1.0 - smoothstep(0.5, 1.0, age));
	// How hot each part burns: hottest low in the body, where the gas is
	// burning fastest; cooler out at its edges and up towards its tips, and
	// cooler as the tongue ages.
	float hot = clamp((1.0 - edge) * (1.25 - up * 0.85) * (1.0 - age * 0.7) + (grain - 0.5) * 0.4, 0.0, 1.0);
	// yellow-white at the root, through orange, to a dull red at the tips
	vec3 col = mix(vec3(0.32, 0.03, 0.004), vec3(1.35, 0.3, 0.03), smoothstep(0.12, 0.5, hot));
	col = mix(col, vec3(1.9, 0.86, 0.2), smoothstep(0.5, 0.8, hot));
	col = mix(col, vec3(2.3, 1.55, 0.7), smoothstep(0.85, 1.0, hot));
	col *= intensity;
	// Burning fuel's tips go to soot: the coolest of the flame is dark
	// smoke already, and covers what's behind it rather than glowing.
	// Only the very tips: the body of the flame below stays bright.
	float soot = soot_tips * (1.0 - smoothstep(0.04, 0.2, hot)) * smoothstep(0.6, 0.95, up);
	col = mix(col, vec3(0.03, 0.025, 0.02), soot);
	float a = body * fade;
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	// Preserve the thin flame at the lip of a panel. An opaque hull
	// still occludes fragments behind it through the normal depth test.
	a *= smoothstep(0.0, soft_depth, -vp.z / vp.w + VERTEX.z);
	a = clamp(a * COLOR.a * opacity, 0.0, 1.0);
	// Flame is light, not paint: its hot core adds its glow to what's behind
	// it and blooms, covering little of it; only the cooler, sootier outer
	// flame hides what's behind. (Premultiplied: colour carries its own
	// coverage, alpha says how much of the background it blocks.)
	ALBEDO = col * a;
	// (a clean wood or leaf flame's cool red edge is thin glowing gas and
	// hides little; only sooty fuel flame is dark enough to blot out what's
	// behind it, else the edges of a hedge's flames read as black lace)
	float cover = mix(0.38, 0.85, max(soot_tips, soot));
	ALPHA = a * mix(cover, 0.3, smoothstep(0.45, 0.95, hot) * (1.0 - soot));
}
