shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// A steady fire from footage (FilmedFire): 64 frames that run round, their
// flames' own colours, on sheets that stand up and turn to the camera.
uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable; // (blue, alpha: movement to the next frame)
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float strength = 1.0;
uniform float caught = 1.0; // how far it has taken hold: each sheet at its own moment
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
varying flat float v_moment;
varying flat float v_span;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

void vertex() {
	float grown = smoothstep(0.0, 0.6, caught - 0.4 * fract(INSTANCE_CUSTOM.y * 7.31));
	float span = INSTANCE_CUSTOM.x * mix(0.45, 1.0, strength) * max(grown, 0.001);
	v_span = span;
	v_moment = INSTANCE_CUSTOM.y + TIME * 24.0 * INSTANCE_CUSTOM.w;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	// (looked down on, it tips back a little, as a blast does)
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45));
	vec2 at = vec2((UV.x - 0.5) * INSTANCE_CUSTOM.z, 1.0 - UV.y) * span;
	at.y *= mix(0.55, 1.15, strength);
	vec3 p = MODEL_MATRIX[3].xyz + right * at.x + up * (at.y - span * 0.05);
	p += wind * 0.35 * at.y * at.y / max(span, 0.1);
	VERTEX = (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

vec2 cell(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.006), vec2(0.994))) / 8.0;
}

void fragment() {
	float moment = mod(v_moment, 64.0);
	float f0 = min(floor(moment), 63.0);
	float f1 = mod(f0 + 1.0, 64.0);
	float k = moment - f0;
	vec2 move = (textureLod(shape_map, cell(UV, f0), 0.0).ba * 2.0 - 1.0) * 0.125;
	move *= step(0.012, max(abs(move.x), abs(move.y)) * 8.0);
	vec4 c0 = texture(color_map, cell(UV - move * k, f0));
	vec4 c1 = texture(color_map, cell(UV + move * (1.0 - k), f1));
	float alpha = mix(c0.a, c1.a, k);
	vec3 film = mix(c0.rgb * c0.a, c1.rgb * c1.a, k) / max(alpha, 0.003);
	// (it was filmed as a wide bed of fire with upright ends: here it gathers
	// from a ragged round foot)
	float side = abs(UV.x - 0.5) / 0.42;
	float height = 1.0 - UV.y;
	float reach = 0.55 + 0.6 * smoothstep(0.0, 0.35, height) + (film.g - 0.45) * 0.5;
	alpha *= 1.0 - smoothstep(reach - 0.35, reach, side);
	alpha *= smoothstep(0.02, 0.16, height + (film.g - 0.4) * 0.12);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(depth), 1.0);
	alpha *= smoothstep(0.0, v_span * 0.1, VERTEX.z - scene.z / scene.w);
	if (alpha < 0.004) discard;
	// (its dark red tips are flame going out in its own soot)
	vec3 color = film * vec3(1.05, 0.86, 0.55) * mix(0.9, 3.0, smoothstep(0.15, 0.85, film.g));
	color.g *= mix(0.5, 1.0, smoothstep(0.15, 0.75, film.g));
	// (never a pure red, which no burning fuel is: it showed as a row of
	// paper flames. The tips go thin and orange instead)
	color.g = max(color.g, color.r * 0.27);
	alpha *= mix(0.35, 1.0, smoothstep(0.05, 0.4, film.g));
	ALBEDO = color;
	ALPHA = alpha * smoothstep(0.0, 0.08, strength);
}
