shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

// A steady fire from footage (FilmedFire): 64 frames that run round, their
// flames' own colours, on sheets that stand up and turn to the camera. Each
// sheet shows a window of its own cut out of the film, a broad blaze or one
// thin tongue of it, so no two of them, and no two fires, are the same.
uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable; // (blue, alpha: movement to the next frame)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float strength = 1.0;
uniform float caught = 1.0; // how far it has taken hold: each sheet at its own moment
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
// how much soot is in the flame: 1 burning fuel, whose tips go out dark in
// their own smoke, 0 dry grass and timber, whose thin tips just fade
uniform float sooty = 1.0;
// A fire line creeping out through grass or brush: the sheets stand along the
// ragged front that burn.gdshaderinc draws on the ground, found by the same sums.
uniform bool line = false;
uniform vec3 middle = vec3(0.0); // where it was lit
uniform float front = 0.0;
uniform float ground_seed = 0.0;
uniform vec2 drive = vec2(0.0);
// How far (m) what burns would hide a flame standing in its middle: some of
// them stand out on the side towards the viewer, as they do on every side.
uniform float bulk = 0.0;
// How many pixels tall a flame is where every sheet of the fire is drawn, and
// where only the FEW that carry its shape are left.
const float ALL = 42.0;
const float FEW = 8.0;
const float FEWEST = 0.3;
const float WIDE = 0.86; // (a frame's width for its height)

varying flat float v_moment;
varying flat float v_span;
varying flat float v_near; // 1 where it is big enough on the screen for its finest detail
varying flat vec2 v_window; // where its cut of the film starts, and how wide it is
varying flat float v_torn;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

// How far out the front has got in this direction (burn.gdshaderinc's own reckoning).
float front_at(vec2 dir) {
	float rag = textureLod(noise_tex, dir * 0.16 + vec2(ground_seed, ground_seed * 0.7), 1.0).r - 0.5;
	float surge = textureLod(noise_tex, dir * 0.13 + vec2(front * 0.09 + ground_seed * 1.7, ground_seed * 0.3), 2.0).g - 0.5;
	float out_to = front * clamp(1.0 + dot(dir, drive) + rag * 0.45 + surge * 0.5, 0.45, 1.3);
	vec2 at = dir * out_to + vec2(ground_seed * 3.1, ground_seed * 1.3);
	float fray = (textureLod(noise_tex, at * 0.17, 0.0).r - 0.5) * 1.2 + (textureLod(noise_tex, at * 0.38, 0.0).r - 0.5) + (textureLod(noise_tex, at * 1.1, 0.0).g - 0.5) * 0.5;
	return max(out_to - fray * (0.35 + front * 0.12), 0.05);
}

void vertex() {
	// INSTANCE_CUSTOM: its height (m), its moment of the film, how fast it runs
	// (below 0 mirrored), and its rank: the lowest are drawn from furthest off
	float rank = INSTANCE_CUSTOM.w;
	float height = INSTANCE_CUSTOM.x;
	vec3 foot = MODEL_MATRIX[3].xyz;
	if (line) {
		// (its place in the holder is a direction and how steep the ground is that way)
		vec3 way = MODEL_MATRIX[3].xyz - middle;
		float out_to = front_at(normalize(way.xz)) - 0.12 + (rank - 0.5) * 0.3;
		foot = middle + way * out_to;
	} else {
		vec3 toward = CAMERA_POSITION_WORLD - foot;
		foot.xz += normalize(toward.xz + vec2(0.001)) * bulk * sqrt(fract(INSTANCE_CUSTOM.y * 3.13));
	}
	float grown = smoothstep(0.0, 0.6, caught - 0.4 * fract(INSTANCE_CUSTOM.y * 7.31));
	float away = max(length((VIEW_MATRIX * vec4(foot, 1.0)).xyz), 0.1);
	float pixels = height * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / away;
	float kept = mix(FEWEST, 1.0, smoothstep(FEW, ALL, pixels));
	v_near = smoothstep(260.0, 700.0, pixels);
	// (those left out sink away as the view draws off, and the rest fill out into their room)
	float drawn = smoothstep(rank - 0.02, rank + 0.12, kept);
	float span = height * mix(0.62, 1.0, strength) * grown * drawn * mix(1.3, 1.0, kept);
	v_span = max(span, 0.001);
	v_moment = INSTANCE_CUSTOM.y + TIME * 24.0 * abs(INSTANCE_CUSTOM.z);
	v_window = COLOR.rg;
	v_torn = COLOR.b;
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	// (looked down on, it tips back, more the steeper the view: flat on, all
	// that showed of a hull's flames was a strip)
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, 0.45 + 0.25 * smoothstep(0.5, 0.95, INV_VIEW_MATRIX[2].y)));
	vec2 at = vec2((UV.x - 0.5) * sign(INSTANCE_CUSTOM.z) * WIDE * COLOR.g, 1.0 - UV.y) * span;
	at.y *= mix(0.7, 1.2, strength) * COLOR.a;
	vec3 p = foot + right * at.x + up * (at.y - span * (line ? 0.05 : 0.13));
	p += wind * 0.27 * at.y * at.y / max(span, 0.1);
	// (the whole fire surges and sways together, slowly, as the air is drawn into it)
	float sway = sin(TIME * 1.7 + foot.x * 0.6) + 0.6 * sin(TIME * 2.9 + foot.z * 0.8);
	p.xz += normalize(wind.xz + vec2(0.001)) * sway * 0.045 * at.y;
	// (one that isn't drawn has no size at all: it costs no pixels)
	VERTEX = drawn <= 0.001 || span <= 0.001 ? vec3(0.0, 0.0, 1.0) : (VIEW_MATRIX * vec4(p, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(1.0);
}

vec2 cell(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.006), vec2(0.994))) / 8.0;
}

void fragment() {
	vec2 film_uv = vec2(v_window.x + UV.x * v_window.y, UV.y);
	float moment = mod(v_moment, 64.0);
	float f0 = min(floor(moment), 63.0);
	float f1 = mod(f0 + 1.0, 64.0);
	float k = moment - f0;
	// (the film's grain gives out close to: the flame's edges are drawn on
	// finer there by a little rolling noise, carried up with it)
	vec2 curl = vec2(0.0);
	if (v_near > 0.0) {
		vec2 st = vec2(UV.x * v_window.y, UV.y) * v_span;
		vec2 rise = vec2(v_window.x * 9.0, TIME * 1.5 + v_window.x * 5.0);
		curl = textureLod(noise_tex, st * 0.9 + rise * 0.6, 0.0).rb - 0.5;
		curl += (textureLod(noise_tex, st * 2.3 + rise * 1.4, 0.0).br - 0.5) * 0.5;
		film_uv += curl * 0.016 * v_near / max(v_span, 1.0);
	}
	vec2 move = (textureLod(shape_map, cell(film_uv, f0), 0.0).ba * 2.0 - 1.0) * 0.125;
	move *= step(0.012, max(abs(move.x), abs(move.y)) * 8.0);
	// (the frames' own mip levels: cut from one sheet, their edges would be read from the smallest)
	vec2 across = dFdx(film_uv) / 8.0;
	vec2 down = dFdy(film_uv) / 8.0;
	vec4 c0 = textureGrad(color_map, cell(film_uv - move * k, f0), across, down);
	vec4 c1 = textureGrad(color_map, cell(film_uv + move * (1.0 - k), f1), across, down);
	float alpha = mix(c0.a, c1.a, k);
	vec3 film = mix(c0.rgb * c0.a, c1.rgb * c1.a, k) / max(alpha, 0.003);
	// (it was filmed as a wide bed of fire with upright ends: here each cut
	// of it gathers from a ragged round foot, and a thin tongue draws in to a
	// point, its sides eaten into where the flame is coolest)
	float side = abs(UV.x - 0.5) * 2.0;
	float height = 1.0 - UV.y;
	float cool = film.g - 0.45;
	float reach = mix(0.62, 0.42, v_torn) + 0.5 * smoothstep(0.0, 0.3, height) + cool * mix(0.5, 0.9, v_torn);
	reach -= v_torn * 0.75 * smoothstep(0.3, 1.0, height);
	alpha *= 1.0 - smoothstep(reach - 0.35, reach, side);
	alpha *= 1.0 - smoothstep(0.86, 0.98, side);
	// (its foot in tatters: a clean one looked cut out and stood on the steel)
	alpha *= smoothstep(0.02, 0.24, height + cool * 0.34);
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(depth), 1.0);
	alpha *= smoothstep(0.0, v_span * 0.1, VERTEX.z - scene.z / scene.w);
	if (alpha < 0.004) discard;
	// (its dark red tips are flame going out in its own soot)
	float hot = film.g + (curl.x + curl.y) * 0.16 * v_near;
	vec3 color = film * vec3(1.05, 0.86, 0.55) * mix(0.9, 3.0, smoothstep(0.15, 0.85, hot));
	color.g *= mix(0.5, 1.0, smoothstep(0.15, 0.75, hot));
	// (never a pure red, which no burning fuel is: it showed as a row of
	// paper flames. The tips go thin and orange instead)
	color.g = max(color.g, color.r * 0.27);
	alpha *= mix(mix(0.12, 0.35, sooty), 1.0, smoothstep(0.05, mix(0.55, 0.4, sooty), hot));
	ALBEDO = color;
	ALPHA = alpha * smoothstep(0.0, 0.08, strength);
}
