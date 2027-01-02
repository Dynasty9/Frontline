shader_type spatial;
// His eye on the target with a weapon right in front of it (CommanderHands):
// whatever he holds goes soft, the back of it most, its muzzle hardly at all.
// A pane over the whole view that reads the picture so far and draws only what
// he holds and a little way past its edges; the world keeps its own sharpness.
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled, fog_disabled;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest, repeat_disable;
uniform float much = 0.0;  // 0 at the hip .. 1 at his eye
uniform float scaled = 0.25;  // what he holds is drawn this much smaller and nearer (CommanderHands.SCALE)
const float SOFT = 0.00105;  // the blur of a thing a metre off, of the view's height
const float MOST = 0.0085;
const float HELD = 1.25;  // nothing he holds is further from his eye (m)
const int TAPS = 24;

void vertex() {
	POSITION = vec4(VERTEX.xy * 2.0, 1.0, 1.0);
}

float off(vec2 uv, mat4 unproject) {
	vec4 v = unproject * vec4(uv * 2.0 - 1.0, textureLod(depth_tex, uv, 0.0).r, 1.0);
	return -v.z / v.w / scaled;
}

float blur(float d) {
	// (out of focus by how much nearer it is than what he's looking at, a long way off)
	return d > HELD ? 0.0 : min(SOFT * (1.0 / max(d, 0.05) - 1.0 / HELD), MOST) * much;
}

void fragment() {
	vec2 shape = vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
	float here = off(SCREEN_UV, INV_PROJECTION_MATRIX);
	float mine = blur(here);
	float reach = MOST * much;
	if (mine <= 0.0) {
		// (most of the view is nowhere near it: felt for first, all round)
		float near = HELD;
		for (int i = 0; i < 6; i++) {
			float a = 1.0471976 * float(i) + 0.3;
			vec2 way = vec2(cos(a), sin(a)) * shape;
			near = min(near, min(off(SCREEN_UV + way * reach, INV_PROJECTION_MATRIX), off(SCREEN_UV + way * reach * 0.45, INV_PROJECTION_MATRIX)));
		}
		if (near >= HELD) {
			discard;
		}
	}
	// (a pixel's own turn of the ring, by no more than from one tap to the next:
	// what's left of the steps is a grain too fine to see)
	float spin = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715)))) * 0.8;
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	float held = 0.0;
	for (int i = 0; i < TAPS; i++) {
		float r = sqrt((float(i) + 0.5) / float(TAPS)) * reach;
		float a = spin + 2.3999632 * float(i);
		vec2 uv = SCREEN_UV + vec2(cos(a), sin(a)) * shape * r;
		float there = blur(off(uv, INV_PROJECTION_MATRIX));
		// (a nearer, softer thing spreads over this one; a sharper one doesn't)
		float w = smoothstep(r - 0.0012, r, there);
		held += there > 0.0 ? w : 0.0;
		if (mine > 0.0 && there == 0.0) {
			w = smoothstep(r - 0.0012, r, mine);  // (what's behind its edge shows through there)
		}
		sum += textureLod(screen_tex, uv, clamp(log2(reach * VIEWPORT_SIZE.y * 0.28), 0.0, 1.6)).rgb * w;
		weight += w;
	}
	if (mine <= 0.0 && held <= 0.0) {
		discard;
	}
	vec3 own = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	ALBEDO = mine > 0.0 || weight < 0.01 ? (sum + own * 0.6) / (weight + 0.6) : sum / weight;
	ALPHA = mine > 0.0 ? 1.0 : clamp(held / float(TAPS) * 1.6, 0.0, 1.0);
}
