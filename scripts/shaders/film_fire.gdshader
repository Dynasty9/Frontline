shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_front, shadows_disabled, skip_vertex_transform;

// A steady fire from footage (FilmedFire): 64 frames that run round, their
// flames' own colours. One flat sheet to a flame gave itself away wherever a
// fire was small or seen from above, so each is a body of fire with a round foot:
// up to three slices of it stand one behind another, each another piece of the film at
// another moment, and pass across each other as the eye moves. The film is only
// ever shown straight: bent through noise, big flames went to marbled paper.
// A small flame lives a moment, licks up, tears and is gone, and the next
// comes up beside it out of another piece of film.
uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable; // (blue, alpha: movement to the next frame)
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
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

varying flat vec4 v_film; // its moment of the film, 1 for a small lick of flame, how wide a piece of the film it is (below 0 mirrored), how torn it is
varying flat vec4 v_size; // half its foot's length and depth (m), how high it stands, and its seed
varying flat vec2 v_axis; // which way its foot lies
varying flat vec3 v_foot;
varying flat float v_near; // 1 where it is big enough on the screen for its finest detail
varying flat int v_slices;
varying flat vec2 v_way; // from its foot towards the eye, along the ground
varying flat vec2 v_lean; // how far the slices lie back from an eye above them (sine, cosine)
varying vec3 v_world;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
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
	bool runs = lick && COLOR.a < 0.75; // the low fire along a line of burning grass
	float beat = TIME / (0.55 + 0.75 * sqrt(height)) * mix(0.8, 1.25, hash(own)) + own;
	float turn = floor(beat);
	float age = fract(beat);
	float next = lick ? 0.0 : smoothstep(0.0, 1.0, age);
	float a = mix(hash(own + turn * 1.37), hash(own + (turn + 1.0) * 1.37), next);
	float b = mix(hash(own + turn * 2.71 + 5.0), hash(own + (turn + 1.0) * 2.71 + 5.0), next);
	float c = mix(hash(own + turn * 3.17 + 9.0), hash(own + (turn + 1.0) * 3.17 + 9.0), next);
	float life = lick ? smoothstep(0.0, 0.25, age) * (1.0 - smoothstep(runs ? 0.8 : 0.65, 1.0, age)) : 1.0;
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
	// (the low fire is seen as the line it makes, so it is kept up from twice as far)
	float kept = mix(FEWEST, 1.0, smoothstep(FEW, ALL, runs ? pixels * 2.0 : pixels));
	v_near = smoothstep(60.0, 260.0, pixels);
	// (those left out sink away as the view draws off, and the rest fill out into their room)
	float drawn = smoothstep(rank - 0.02, rank + 0.12, kept);
	float span = height * mix(0.62, 1.0, strength) * grown * drawn * mix(1.3, 1.0, kept);
	// (no two flames that follow each other are as tall, and now and then one leaps)
	span *= life * mix(0.55, 1.35, c) * (1.0 + 0.6 * smoothstep(0.86, 1.0, b)) * COLOR.a;
	float share = COLOR.g;
	// (a lick is a tongue or two out of the film, not a whole blaze shrunk down)
	// (and the low fire that runs along between them is a wide piece of it)
	float piece = runs ? 1.0 : (lick ? mix(0.45, 0.85, hash(self + 7.0)) : 1.0);
	float broad = piece * height * grown * WIDE * share * mix(1.3, 1.0, kept) * mix(0.75, 1.15, a) * 0.44;
	// (it comes up out of one spot and dies back to it: as broad from the first,
	// a young flame was a flat disc)
	broad = lick ? broad * mix(0.3, 1.0, sqrt(life)) : max(broad, height * grown * 0.3 * COLOR.a);
	// (nor does one lie down: sunk low, it is as much narrower)
	broad = min(broad, max(span * 0.45, 0.03));
	// (a flame no thicker than a pole can't stand as tall as a tree. A lick is
	// as tall as it is and filled out to it: held to its width, grass fires all but went out)
	broad = lick ? max(broad, span * (runs ? 0.65 : 0.24)) : broad;
	span = min(span, broad * 5.0);
	v_size = vec4(broad, line ? broad * 0.45 : (bed.y > 0.0 ? min(broad * 0.75, bed.y) : broad * 0.75), max(span, 0.001), self);
	v_axis = axis;
	v_foot = foot;
	v_film = vec4(self * 17.0 + TIME * 24.0 * abs(INSTANCE_CUSTOM.z), lick ? 1.0 : 0.0, share * piece * 0.76 * sign(INSTANCE_CUSTOM.z), lick ? 0.9 : COLOR.b);
	v_slices = drawn < 0.999 || pixels < 26.0 ? 1 : (pixels < 90.0 ? 2 : 3);
	vec3 up_to = CAMERA_POSITION_WORLD - foot;
	v_way = normalize(up_to.xz + vec2(1e-4, 0.0));
	float back = atan(up_to.y, length(up_to.xz)) * 0.45;
	v_lean = vec2(sin(back), cos(back));
	// (its box: room for the slices, which lie back a little)
	float room = max(broad, v_size.y) * 1.25 + span * (0.12 + abs(v_lean.x));
	vec3 at = VERTEX;
	at.xz *= room * 2.0;
	at.y = mix(-0.12 * span, span * 1.02, at.y + 0.5);
	at += wind * 0.34 * max(at.y, 0.0);
	v_world = foot + at;
	VERTEX = drawn <= 0.001 || span <= 0.02 ? vec3(0.0, 0.0, 1.0) : (VIEW_MATRIX * vec4(v_world, 1.0)).xyz;
}

vec2 cell(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.006), vec2(0.994))) / 8.0;
}

// One slice's flame at `at` (across it -1 to 1, and up it 0 to 1): its colour, and how much of it there is.
vec4 slice_at(vec2 at, float n, float narrow, float lod, vec2 curl) {
	float own = v_size.w + n * 5.3;
	float wide = abs(v_film.z) * narrow;
	float flip = hash(own + 1.7) < 0.5 ? 1.0 : -1.0;
	float from = mix(0.05 + wide * 0.5, 0.95 - wide * 0.5, hash(own + 3.0));
	// (the film's foot is a carpet of fire: a flame is cut from above it, where the tongues are)
	float sole = mix(0.2, 0.26, v_film.y);
	vec2 uv = vec2(from + at.x * wide * 0.5 * flip * sign(v_film.z), 0.99 - mix(sole, 0.86, at.y)) + curl;
	float moment = mod(v_film.x + n * 21.0, 64.0);
	float f0 = min(floor(moment), 63.0);
	float f1 = mod(f0 + 1.0, 64.0);
	float k = moment - f0;
	vec2 move = (textureLod(shape_map, cell(uv, f0), 0.0).ba * 2.0 - 1.0) * 0.125;
	move *= step(0.012, max(abs(move.x), abs(move.y)) * 8.0);
	vec4 c0 = textureLod(color_map, cell(uv - move * k, f0), lod);
	vec4 c1 = textureLod(color_map, cell(uv + move * (1.0 - k), f1), lod);
	float alpha = mix(c0.a, c1.a, k);
	vec3 film = mix(c0.rgb * c0.a, c1.rgb * c1.a, k) / max(alpha, 0.003);
	// (it was filmed as a wide bed of fire with upright ends: here each piece
	// gathers from a ragged round foot, and a thin tongue draws in to a point,
	// its sides eaten into where the flame is coolest)
	float side = abs(at.x);
	float cool = film.g - 0.45;
	float torn = mix(1.0, v_film.w, smoothstep(0.5, 1.0, narrow));
	float reach = mix(0.66, 0.5, torn) + 0.42 * smoothstep(0.0, 0.3, at.y) + cool * mix(0.5, 0.9, torn);
	reach -= torn * 0.7 * smoothstep(0.25, 1.0, at.y);
	alpha *= 1.0 - smoothstep(reach - 0.35, reach, side);
	alpha *= 1.0 - smoothstep(0.82, 0.98, side);
	alpha *= 1.0 - smoothstep(0.86, 1.0, at.y);
	alpha *= smoothstep(0.0, 0.2, at.y + cool * 0.3);
	float hot = film.g + (curl.x + curl.y) * 8.0;
	vec3 color = film * vec3(1.05, 0.82, 0.5) * mix(0.7, 2.3, smoothstep(0.3, 1.0, hot));
	color.g *= mix(0.45, 1.0, smoothstep(0.2, 0.85, hot));
	// (never a pure red, which no burning fuel is. The tips go thin and orange instead)
	color.g = max(color.g, color.r * 0.27);
	// (clean fuel's cool tips only fade; burning oil's go out dark in their soot)
	alpha *= mix(mix(0.12, 0.35, sooty), 1.0, smoothstep(0.05, mix(0.55, 0.4, sooty), hot));
	// (a little flame is thin enough to see through, and orange)
	color = mix(color, color * vec3(0.95, 0.74, 0.5), v_film.y * smoothstep(0.1, 0.8, at.y));
	alpha *= mix(1.0, mix(0.9, 0.55, at.y), v_film.y);
	return vec4(color, alpha);
}

void fragment() {
	vec3 eye = CAMERA_POSITION_WORLD - v_foot;
	vec3 ray = v_world - CAMERA_POSITION_WORLD;
	ray /= length(ray);
	// Everything leans with the wind: straightened up here, so is the eye's line.
	vec2 lean = wind.xz * 0.34;
	eye.xz -= lean * eye.y;
	ray.xz -= lean * ray.y;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(textureLod(depth_tex, SCREEN_UV, 0.0).r), 1.0);
	float solid = length(scene.xyz / scene.w);
	float span = v_size.z;
	vec2 right = vec2(-v_way.y, v_way.x);
	// (how broad and how deep it lies as seen from here)
	float turned = abs(dot(right, v_axis));
	float broad = mix(v_size.y, v_size.x, turned);
	float deep = mix(v_size.x, v_size.y, turned);
	vec3 face = vec3(v_way.x * v_lean.y, v_lean.x, v_way.y * v_lean.y);
	float head_on = dot(ray, face);
	float texel = abs(v_film.z) * 512.0 / max(broad * 2.0, 0.01) / (VIEWPORT_SIZE.y * 0.5 * abs(PROJECTION_MATRIX[1][1]));
	vec3 color = vec3(0.0);
	float through = 1.0;
	float where = 0.0; // how far off what is seen of it is
	for (int i = 0; i < v_slices; i++) {
		// (nearest first; the middle one alone where only one is drawn)
		float n = float(i);
		float own = v_size.w + n * 5.3;
		float place = v_slices == 1 ? 0.0 : 1.0 - 2.0 * n / float(v_slices - 1);
		float t = (place * deep * 0.6 * v_lean.y - dot(eye, face)) / head_on;
		if (t <= 0.0 || t >= solid) {
			continue;
		}
		vec3 p = eye + ray * t;
		// (the middle one is the blaze, those before and behind it a tongue or two
		// beside it: as broad as it, they filled every gap in it with flame)
		float size = mix(1.0, mix(0.45, 1.05, hash(own + 11.0)), abs(place));
		float narrow = mix(1.0, mix(0.35, 0.6, hash(own + 17.0)), abs(place));
		float high = p.y / v_lean.y / (span * size);
		if (high <= 0.0 || high >= 1.0) {
			continue;
		}
		float over = dot(p.xz, right) - (hash(own + 13.0) - 0.5) * broad * 0.8 * abs(place);
		// (its top sways as the air rolls past, all of a piece)
		over += (textureLod(noise_tex, vec2(own * 0.31, high * 0.1 - TIME * 0.2 / sqrt(max(span, 0.2))), 4.0).r - 0.5) * high * span * 0.3;
		vec2 at = vec2(over / (broad * narrow), high);
		if (abs(at.x) >= 1.0) {
			continue;
		}
		// (close to, the film's grain gives out: its edges are drawn on finer by a little noise carried up with it)
		vec2 curl = vec2(0.0);
		if (v_near > 0.0) {
			vec2 st = vec2(over, p.y);
			vec2 rise = vec2(own * 3.0, own - TIME * 1.6);
			curl = textureLod(noise_tex, st * 0.9 + rise * 0.6, 0.0).rb - 0.5;
			curl += (textureLod(noise_tex, st * 2.3 + rise * 1.4, 0.0).br - 0.5) * 0.5;
			curl *= 0.012 * v_near / max(span, 1.0);
		}
		vec4 flame = slice_at(at, n, narrow, log2(max(texel * t, 1.0)), curl);
		// (its foot is in tatters too: cut off level, it hung before a window like a cloth)
		float hem = 0.01 + 0.13 * textureLod(noise_tex, vec2(over / max(broad, 0.05) * 0.21 + own, TIME * 0.23), 1.0).r;
		hem *= 1.0 - 0.7 * v_film.y; // (but a lick in the grass stands on the ground)
		flame.a *= smoothstep(hem - 0.02, hem + 0.05, high);
		flame.a *= smoothstep(0.0, span * 0.1, solid - t);
		color += flame.rgb * flame.a * through;
		where += flame.a * through * t;
		through *= 1.0 - flame.a;
	}
	float alpha = 1.0 - through;
	if (alpha < 0.004) {
		discard;
	}
	// (the misty air before it reaches to the flame, not to the far side of its box)
	LIGHT_VERTEX = normalize(VERTEX) * where / alpha;
	ALBEDO = color / alpha;
	ALPHA = alpha * smoothstep(0.0, 0.08, strength);
}
