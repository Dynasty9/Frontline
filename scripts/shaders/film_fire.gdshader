shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, skip_vertex_transform;

// A steady fire from footage (FilmedFire): 64 frames that run round, their
// flames' own colours. It isn't shown on sheets, which gave themselves away
// wherever a fire was small or seen from above: each flame is a body of fire
// with a foot on the ground, marched through from the eye. How high it burns
// differs over its foot and from moment to moment, and the film, read through
// rolling air, gives it its curls and tatters. A flame lives a moment, licks up,
// tears and is gone, and the next comes up beside it out of another piece of film.
uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable; // (blue, alpha: movement to the next frame)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler3D air_tex : filter_linear, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float strength = 1.0;
uniform float caught = 1.0; // how far it has taken hold: each flame at its own moment
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
// how much soot is in the flame: 1 burning fuel, whose tips go out dark in
// their own smoke, 0 dry grass and timber, whose thin tips just fade
uniform float sooty = 1.0;
// A fire line creeping out through grass or brush: the flames stand along the
// ragged front that burn.gdshaderinc draws on the ground, found by the same sums.
uniform bool line = false;
uniform vec3 middle = vec3(0.0); // where it was lit
uniform float front = 0.0;
uniform float ground_seed = 0.0;
uniform vec2 drive = vec2(0.0);
// How far (m) what burns would hide a flame standing in its middle: some of
// them stand out on the side towards the viewer, as they do on every side.
uniform float bulk = 0.0;
// What burns, where it is longer than it is broad: which of its own axes is the
// long one (x 0, z 1), and half its breadth, which its flames keep to (0: it is round).
uniform vec2 bed = vec2(0.0);
// How many pixels tall a flame is where every flame of the fire is drawn, and
// where only the FEW that carry its shape are left.
const float ALL = 42.0;
const float FEW = 8.0;
const float FEWEST = 0.3;
const float WIDE = 0.86; // (a frame's width for its height)

varying flat vec4 v_film; // its moment of the film, where its cut of it starts, how wide that is (below 0 mirrored), how torn it is
varying flat vec4 v_size; // half its foot's length and depth (m), how high it stands, and its seed
varying flat vec2 v_axis; // which way its foot lies
varying flat vec3 v_foot;
varying flat float v_near; // 1 where it is big enough on the screen for its finest detail
varying flat float v_steps;
varying vec3 v_world;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#define DDX(v) dFdx(v)
#define DDY(v) dFdy(v)
#else
#define NDC_Z(d) (d)
#define DDX(v) dFdxFine(v)
#define DDY(v) dFdyFine(v)
#endif

float hash(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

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
	float own = INSTANCE_CUSTOM.y;
	// A small flame is gone in a moment and the next comes up beside it, out of
	// another piece of the film. A big one burns on, but never for long the same:
	// it swells and sinks, shifts about and breaks up as its air reaches it.
	bool lick = height < 1.1;
	float beat = TIME / (0.55 + 0.75 * sqrt(height)) * mix(0.8, 1.25, hash(own)) + own;
	float turn = floor(beat);
	float age = fract(beat);
	float next = lick ? 0.0 : smoothstep(0.0, 1.0, age);
	float a = mix(hash(own + turn * 1.37), hash(own + (turn + 1.0) * 1.37), next);
	float b = mix(hash(own + turn * 2.71 + 5.0), hash(own + (turn + 1.0) * 2.71 + 5.0), next);
	float c = mix(hash(own + turn * 3.17 + 9.0), hash(own + (turn + 1.0) * 3.17 + 9.0), next);
	float life = lick ? smoothstep(0.0, 0.3, age) * (1.0 - smoothstep(0.55, 1.0, age)) : 1.0;
	float self = lick ? own + turn : own;
	vec3 foot = MODEL_MATRIX[3].xyz;
	vec2 axis = vec2(cos(own * 5.0 + a), sin(own * 5.0 + a));
	if (bed.y > 0.0) {
		axis = normalize(MODEL_MATRIX[bed.x > 0.5 ? 2 : 0].xz + vec2(1e-4, 0.0));
	}
	if (line) {
		// (its place in the holder is a direction and how steep the ground is that way)
		vec3 way = MODEL_MATRIX[3].xyz - middle;
		vec2 dir = normalize(way.xz);
		vec2 side = vec2(-dir.y, dir.x);
		dir = normalize(dir + side * (a - 0.5) * 0.24);
		vec2 on = normalize(dir + side * 0.1);
		vec2 here = dir * front_at(dir);
		axis = normalize(on * front_at(on) - here + side * 1e-3);
		foot = middle + vec3(here.x, way.y * length(here), here.y);
		foot.xz -= dir * (0.12 + 0.3 * b);
	} else {
		vec3 toward = CAMERA_POSITION_WORLD - foot;
		foot.xz += normalize(toward.xz + vec2(0.001)) * bulk * sqrt(fract(own * 3.13));
		foot.xz += (vec2(a, b) - 0.5) * height * 0.3;
	}
	float grown = smoothstep(0.0, 0.6, caught - 0.4 * fract(own * 7.31));
	float away = max(length(foot - CAMERA_POSITION_WORLD), 0.1);
	float pixels = height * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / away;
	float kept = mix(FEWEST, 1.0, smoothstep(FEW, ALL, pixels));
	v_near = smoothstep(60.0, 260.0, pixels);
	// (those left out sink away as the view draws off, and the rest fill out into their room)
	float drawn = smoothstep(rank - 0.02, rank + 0.12, kept);
	float span = height * mix(0.62, 1.0, strength) * grown * drawn * mix(1.3, 1.0, kept);
	// (no two flames that follow each other are as tall, and now and then one leaps)
	span *= life * mix(0.55, 1.35, c) * (1.0 + 0.6 * smoothstep(0.86, 1.0, b)) * COLOR.a;
	float share = COLOR.g;
	float broad = height * grown * WIDE * share * mix(1.3, 1.0, kept) * mix(0.75, 1.15, a) * 0.62;
	// (it comes up out of one spot and dies back to it: as broad from the first,
	// a young flame was a flat disc)
	broad = lick ? broad * mix(0.3, 1.0, sqrt(life)) : max(broad, height * grown * 0.3 * COLOR.a);
	// (a flame no thicker than a pole can't stand as tall as a tree)
	span = min(span, broad * 3.4);
	v_size = vec4(broad, line ? broad * 0.45 : (bed.y > 0.0 ? min(broad * 0.75, bed.y) : broad * 0.75), max(span, 0.001), self);
	v_axis = axis;
	v_foot = foot;
	v_film = vec4(self * 17.0 + TIME * 24.0 * abs(INSTANCE_CUSTOM.z), mix(0.12, 0.88 - share * 0.76, hash(self + 3.0)), share * 0.76 * sign(INSTANCE_CUSTOM.z), COLOR.b);
	v_steps = mix(4.0, 11.0, smoothstep(20.0, 220.0, pixels));
	// (its box: room to lean over in the wind and to roll about in)
	float room = broad * 1.2 + span * 0.2;
	vec3 at = VERTEX;
	at.xz *= room * 2.0;
	at.y = mix(-0.12 * span, span, at.y + 0.5);
	at += wind * 0.34 * max(at.y, 0.0);
	v_world = foot + at;
	VERTEX = drawn <= 0.001 || span <= 0.02 ? vec3(0.0, 0.0, 1.0) : (VIEW_MATRIX * vec4(v_world, 1.0)).xyz;
}

vec2 cell(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.006), vec2(0.994))) / 8.0;
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - v_foot;
	vec3 ray = v_world - CAMERA_POSITION_WORLD;
	float leave = length(ray);
	ray /= leave;
	float span = v_size.z;
	// The box leans with the wind: straightened up here, so is the eye's line.
	vec2 lean = wind.xz * 0.34;
	eye.xz -= lean * eye.y;
	ray.xz -= lean * ray.y;
	float room = v_size.x * 1.2 + span * 0.2;
	vec3 low = vec3(-room, -0.12 * span, -room);
	vec3 high = vec3(room, span, room);
	vec3 over = 1.0 / (ray + vec3(equal(ray, vec3(0.0))) * 1e-5);
	vec3 near3 = min((low - eye) * over, (high - eye) * over);
	float t = max(max(near3.x, max(near3.y, near3.z)), 0.0);
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(textureLod(depth_tex, SCREEN_UV, 0.0).r), 1.0);
	float solid = length(scene.xyz / scene.w);
	float until = min(leave, solid);
	if (until <= t) {
		discard;
	}
	float stride = (until - t) / v_steps;
	// (four neighbours start a quarter of a step apart, and share what they find below)
	ivec2 corner = ivec2(FRAGCOORD.xy) & ivec2(1);
	t += stride * (corner.y == 0 ? float(corner.x) * 0.5 : 0.75 - float(corner.x) * 0.5);
	vec2 right = normalize(INV_VIEW_MATRIX[0].xz);
	vec2 along = v_axis;
	vec2 cross_way = vec2(-v_axis.y, v_axis.x);
	float rough = 0.5 / max(span, 0.25); // (the rolls of air are as big as the flame)
	float climb = TIME * (0.9 + 0.5 * sqrt(span));
	// how much flame the eye looks through, and where in the film that is, on average
	float deep = 0.0;
	vec3 found = vec3(0.0);
	for (int i = 0; i < int(v_steps) && t < until; i++) {
		vec3 p = eye + ray * t;
		t += stride;
		float up = p.y / span;
		// the air it burns in rolls upward with it, and throws it about more the higher it gets
		vec3 q = vec3(p.x, p.y * 0.5 - climb, p.z) * rough + v_size.w * 0.37;
		float r1 = textureLod(air_tex, q, 0.0).r - 0.5;
		float r2 = textureLod(air_tex, q.zxy + 0.41, 0.0).r - 0.5;
		vec2 off = p.xz + vec2(r1, r2) * (0.15 * v_size.x + clamp(up, 0.0, 1.0) * (0.9 * v_size.x + 0.45 * span));
		// (it draws in as it goes up)
		vec2 at = vec2(dot(off, along), dot(off, cross_way)) / (v_size.xy * (1.0 - (0.4 + 0.45 * v_film.w) * clamp(up, 0.0, 1.0)));
		float far2 = dot(at, at);
		if (far2 >= 1.0) {
			continue;
		}
		// how high it burns just here: tongues, with the fire low between them
		float patchy = textureLod(air_tex, vec3(p.xz * 0.5 / max(min(v_size.x, span * 0.3), 0.1), TIME * 0.16) + v_size.w * 0.13, 0.0).r;
		float tall = mix(0.22, 1.0, smoothstep(0.36, 0.64, patchy)) * sqrt(1.0 - far2 * 0.9);
		float h = up / tall;
		if (h >= 1.0 || h < -0.12) {
			continue;
		}
		float d = smoothstep(1.0, 0.45, far2 + (r1 + r2) * 0.5) * smoothstep(-0.12, 0.1, h) * (1.0 - smoothstep(0.55, 1.0, h + r1 * 0.6));
		deep += d * stride;
		found += vec3(dot(p.xz, right) / (v_size.x * 2.0) + r2 * 0.25, h + r1 * 0.12, up) * d * stride;
	}
	vec4 shared = vec4(found, deep);
	shared += (0.5 - float(corner.x)) * DDX(shared);
	shared += (0.5 - float(corner.y)) * DDY(shared);
	deep = shared.a / max(v_size.y, 0.05);
	if (deep < 0.01) {
		discard;
	}
	found = shared.xyz / shared.a;
	// the film there
	float moment = mod(v_film.x, 64.0);
	float f0 = min(floor(moment), 63.0);
	float f1 = mod(f0 + 1.0, 64.0);
	float k = moment - f0;
	vec2 uv = vec2(v_film.y + abs(v_film.z) * 0.5 + found.x * v_film.z, 0.99 - clamp(found.y, 0.0, 1.0) * 0.78);
	float lod = log2(max(abs(v_film.z) / max(v_size.x * 2.0, 0.01) * 512.0 * leave / (VIEWPORT_SIZE.y * 0.5 * abs(PROJECTION_MATRIX[1][1])), 1.0));
	vec2 move = (textureLod(shape_map, cell(uv, f0), 0.0).ba * 2.0 - 1.0) * 0.125;
	move *= step(0.012, max(abs(move.x), abs(move.y)) * 8.0);
	vec4 c0 = textureLod(color_map, cell(uv - move * k, f0), lod);
	vec4 c1 = textureLod(color_map, cell(uv + move * (1.0 - k), f1), lod);
	float body = mix(c0.a, c1.a, k);
	vec3 film = mix(c0.rgb * c0.a, c1.rgb * c1.a, k) / max(body, 0.003);
	// Thin flame is orange and seen through; where there is depth of it, it is
	// yellow, and white only in the heart of a big one.
	float hot = film.g * mix(0.72, 1.12, smoothstep(0.3, 2.0, deep)) * mix(0.8, 1.1, fract(v_size.w * 0.77));
	vec3 color = film * vec3(1.05, 0.7, 0.42) * mix(0.7, 3.2, smoothstep(0.2, 0.9, hot));
	color.g *= mix(0.5, 1.0, smoothstep(0.15, 0.8, hot));
	// (never a pure red, which no burning fuel is)
	color.g = max(color.g, color.r * 0.24);
	// (clean fuel's cool tips only fade; burning oil's go out dark in their soot)
	float solid_fire = body * mix(mix(0.12, 0.4, sooty), 1.0, smoothstep(0.08, 0.6, hot));
	float through = exp(-deep * solid_fire * 2.6);
	float alpha = (1.0 - through) * smoothstep(0.0, 0.08, strength);
	if (alpha < 0.004) {
		discard;
	}
	ALBEDO = color;
	ALPHA = alpha;
}
