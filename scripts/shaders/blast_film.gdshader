shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

// A filmed blast (FilmedBlasts): the clip's own colours, cut out of its
// screen, standing on the burst and lit by the battle's light. It was filmed
// under an even sky, so its colours are what the earth and smoke are, with the
// folds between billows already dark; the sun is laid on from the way each
// billow faces.
uniform sampler2D color_map : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D shape_map : filter_linear_mipmap, repeat_disable; // facing right and up, movement to the next frame
uniform sampler2D bounds_map : filter_nearest, repeat_disable;
uniform sampler2D over_color : source_color, filter_linear_mipmap, repeat_disable; // the same from straight above
uniform sampler2D over_shape : filter_linear_mipmap, repeat_disable;
uniform sampler2D over_bounds : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float age = 0.0;
uniform float duration = 5.0;
uniform float fade_start = 0.45; // how far through its life it starts to thin away
uniform float rate = 24.0; // the film's frames a second, at this blast's size
uniform float span = 14.0; // how wide (m) the film's picture is, on the ground
uniform float over_span = 14.0;
uniform float heading = 0.0;
uniform float mirror = 1.0;
uniform float aspect = 1.0; // how high the picture is against its width
uniform float aloft = 0.0; // bursts round the picture's middle, in the air or on armour
uniform float grounded = 1.0; // its foot is on the ground, to be worn round
uniform float licked = 0.0; // a flame filmed so bright that its tongues are drawn here
uniform float roar = 0.0; // a jet of flame driven out of a hatch, filmed burnt out to white
uniform vec3 vary = vec3(0.0); // where in the noise this one is bent out of its film's shape, and how far
uniform float sparks = 0.0; // its bright pale streaks are burning metal
uniform float lift = 0.0; // how far (m) it is drawn nearer the camera than it is
uniform float buoyant = 0.0; // how far its own heat carries it up, against its height
uniform float swell = 0.0; // how much it goes on opening out after its film has slowed
uniform float drift = 1.0; // how much of the wind takes it
uniform vec2 stretch = vec2(1.0); // no two alike: broader or taller
uniform float opacity = 1.0;
uniform float fire = 0.0; // how much of its orange is flame (a fuel blast; none in thrown earth)
uniform float flash = 1.0; // how bright its white-hot first frames burn
uniform float inner_glow = 0.0; // how brightly the charge lights the earth it throws, for a moment
uniform vec3 tint = vec3(1.0); // the ground's colour, against the film's dark loam (linear)
uniform vec2 top_view = vec2(0.93, 0.995); // how steeply the camera looks down (a sine) as it goes over to the view from above
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
// The fog of war (FogView) is laid over the picture last, by the ground behind
// each pixel: a tall column would be dark up to the horizon and bright above it.
uniform sampler2D sight_tex : hint_default_white, filter_linear, repeat_disable;
uniform float sight_origin = -500.0;
uniform float sight_span = 1000.0;
uniform vec3 sight_shade : source_color = vec3(1.0);
uniform float sight_strength = 0.0;
varying flat vec3 v_shade; // what the fog of war leaves of the light where it stands
varying vec3 v_relative;
varying vec3 v_sun; // the way to the sun, in the film's own frame
varying flat vec2 v_frame; // which frame, and how thin it has gone
varying flat vec2 v_sides; // the middle of the frame's blast and half its width, across the picture
varying flat float v_over;
varying flat float v_down; // how steeply the camera looks down on it
varying vec3 v_air;
varying vec3 v_world;
varying flat vec4 v_top;
varying flat vec3 v_top_col;
#include "res://scripts/game/fx/air_lights.gdshaderinc"
#include "res://scripts/shaders/blast_cover.gdshaderinc"

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

// (PLAIN: the first frames are the film's own, one for one; the
// rest are drawn out over the time its smoke takes to blow away)
const float PLAIN = 30.0;

vec4 frame_box(sampler2D boxes, float frame) {
	vec4 a = texelFetch(boxes, ivec2(int(frame), 0), 0);
	vec4 b = texelFetch(boxes, ivec2(min(int(frame) + 1, 63), 0), 0);
	return vec4(min(a.xy, b.xy), max(a.zw, b.zw));
}

vec3 war_fog(vec2 at) {
	vec2 uv = (at - sight_origin) / sight_span;
	float seen = clamp(uv, 0.0, 1.0) == uv ? textureLod(sight_tex, uv, 0.0).r : 0.0;
	return mix(vec3(1.0), sight_shade, (1.0 - smoothstep(0.1, 0.9, seen)) * sight_strength);
}

void vertex() {
	v_shade = war_fog(MODEL_MATRIX[3].xz);
	float shot = age * rate;
	float frame = shot < PLAIN ? shot : PLAIN + (shot - PLAIN) * (63.0 - PLAIN) / (duration * rate - PLAIN);
	v_frame = vec2(min(frame, 63.0), 1.0 - smoothstep(fade_start, 1.0, age / duration));
	v_over = smoothstep(top_view.x, top_view.y, abs(INV_VIEW_MATRIX[2].y));
	vec4 box = v_over < 1.0 ? frame_box(bounds_map, floor(v_frame.x)) : vec4(1.0, 1.0, 0.0, 0.0);
	v_sides = vec2((box.x + box.z) * 0.5, max((box.z - box.x) * 0.5, 0.02));
	if (v_over > 0.0) {
		vec4 above = frame_box(over_bounds, floor(v_frame.x));
		box = vec4(min(box.xy, above.xy), max(box.zw, above.zw));
	}
	// (and room for what vary bends out past the film's own outline: without it
	// a fireball ended in a straight edge)
	float spare = 0.03 + vary.z * 0.8;
	box = clamp(box + vec4(-spare, -spare, spare, spare), vec4(0.0), vec4(1.0));
	if (mirror < 0.0) box.xz = vec2(1.0 - box.z, 1.0 - box.x);
	UV = mix(box.xy, box.zw, UV);
	// The film stands on the burst, its foot on the ground, and tips back only
	// part of the way to a camera looking down on it, or it would lie along the
	// ground; from right overhead it gives way to the view from above.
	float down = abs(INV_VIEW_MATRIX[2].y);
	v_down = down;
	float steep = smoothstep(0.62, 0.92, down);
	vec3 up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, max(mix(mix(0.45, 0.85, steep), 1.0, v_over), aloft)));
	vec3 right = INV_VIEW_MATRIX[0].xyz;
	vec3 out_dir = normalize(cross(right, up));
	vec2 size = mix(vec2(span, span * aspect) * stretch, vec2(over_span), v_over);
	float foot = mix(1.0, 0.5, max(v_over, aloft));
	float c = cos(heading * max(v_over, aloft));
	float s = sin(heading * max(v_over, aloft));
	vec2 flat_at = vec2(UV.x - 0.5, foot - UV.y) * size;
	flat_at = mat2(vec2(c, s), vec2(-s, c)) * flat_at;
	// (it swells from nothing over its first frames, not switched on full size)
	flat_at *= mix(0.3, 1.0, sqrt(clamp(shot / 4.0, 0.0, 1.0)));
	// (burning fuel is far lighter than air: the ball of it goes on up and
	// spreads for as long as it is seen, drawing its smoke up after it)
	flat_at *= vec2(1.0) + vec2(0.3, 1.0) * buoyant * (1.0 - exp(-max(age - 0.4, 0.0) * 0.55));
	flat_at *= 1.0 + swell * (1.0 - exp(-age * 0.7));
	vec3 at = right * flat_at.x + up * flat_at.y + vec3(0.0, 1.2 * v_over, 0.0);
	// (sunk a little, so what is worn off its foot is under the ground, not over the crater)
	at.y -= span * aspect * 0.045 * (1.0 - v_over) * grounded;
	// (what is seen of a round foot from above is its near side)
	at += normalize(vec3(INV_VIEW_MATRIX[2].x, 0.0, INV_VIEW_MATRIX[2].z) + vec3(1e-5)) * span * 0.1 * down * (1.0 - v_over) * grounded;
	at += INV_VIEW_MATRIX[2].xyz * lift;
	// (its top goes off on the wind while its foot stays over the crater)
	float high = mix(smoothstep(0.0, span * aspect, flat_at.y), 0.5, max(v_over, aloft));
	at += wind * age * smoothstep(0.3, 2.5, age) * (0.1 + 0.6 * high) * drift;
	v_relative = at;
	v_world = MODEL_MATRIX[3].xyz + at;
	MODELVIEW_MATRIX = VIEW_MATRIX;
	VERTEX = v_world;
	mat3 to_film = transpose(mat3(right, up, out_dir));
	v_sun = normalize(to_film * sun_dir);
	v_sun.xy = v_sun.xy * mat2(vec2(c, s), vec2(-s, c));
	v_sun.x *= mirror;
	v_air = vec3(0.0);
	v_top = vec4(0.0, 0.0, 0.0, 1.0);
	v_top_col = vec3(0.0);
	int lights = int(air_light_info.x);
	if (lights > 0) {
		vec3 unused;
		air_light_top(MODEL_MATRIX[3].xyz + up * span * 0.3, lights, v_top, v_top_col);
		vec3 to = v_top.xyz - v_world;
		v_air = max(air_light(v_world, lights, unused) - v_top_col * air_light_falloff(dot(to, to), v_top.w * v_top.w), vec3(0.0)) * air_light_info.w;
		v_top_col *= air_light_info.w;
	}
}

vec2 cell(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.006), vec2(0.994))) / 8.0;
}

// One moment of a film between two of its frames, each carried along the way
// its billows move so they flow rather than fade from one to the other.
void film_at(sampler2D colors, sampler2D shapes, vec2 uv, float frame, out vec4 color, out vec4 shape) {
	float f0 = floor(frame);
	float f1 = min(f0 + 1.0, 63.0);
	float k = frame - f0;
	vec2 move = (texture(shapes, cell(uv, f0)).ba * 2.0 - 1.0) * 0.125;
	move *= step(0.012, max(abs(move.x), abs(move.y)) * 8.0);
	vec2 uv0 = uv - move * k;
	vec2 uv1 = uv + move * (1.0 - k);
	vec4 c0 = texture(colors, cell(uv0, f0));
	vec4 c1 = texture(colors, cell(uv1, f1));
	color.a = mix(c0.a, c1.a, k);
	color.rgb = mix(c0.rgb * c0.a, c1.rgb * c1.a, k) / max(color.a, 0.003);
	shape = texture(shapes, cell(uv0, f0));
}

float grain(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1.0, 0.0), vec2(127.1, 311.7)), dot(i + vec2(0.0, 1.0), vec2(127.1, 311.7)), dot(i + 1.0, vec2(127.1, 311.7)))) * 43758.5453);
	return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y);
}

// Flame by how hot it is, the film's brightness. A young fireball is only a few
// texels of its film across, so close by the licks between them are drawn here,
// streaming up and outwards as it swells.
vec3 flame_color(vec3 film, vec2 uv, float shot) {
	vec2 from = vec2(uv.x - v_sides.x, mix(1.0, 0.5, aloft) - uv.y);
	float out_way = length(from) + 0.02;
	vec2 polar = vec2(atan(from.x, from.y + 0.03) * 7.0, log(out_way) * 5.0 - shot * 0.12);
	polar += (vec2(grain(polar * 1.3 + 7.0), grain(polar * 1.3 + 31.0)) - 0.5) * 0.7;
	float licks = grain(polar * 1.6) * 0.5 + grain(polar * 3.7 + 11.0) * 0.3 + grain(polar * 8.1 + 23.0) * 0.2;
	float heat = dot(film, vec3(0.35, 0.5, 0.15));
	heat = clamp(heat * (0.25 + 1.5 * licks) + (licks - 0.5) * 0.18, 0.0, 1.0);
	vec3 color = mix(vec3(0.12, 0.012, 0.002), vec3(1.5, 0.3, 0.035), smoothstep(0.04, 0.3, heat));
	color = mix(color, vec3(3.0, 1.15, 0.22), smoothstep(0.22, 0.55, heat));
	return mix(color, vec3(4.6, 2.9, 1.2), smoothstep(0.5, 0.95, heat));
}

// What the wind has left of a cloud here, `gone` (0 to 1) of the way through
// its going: it wears away from its own outline inwards, softer and more torn
// all the time, and only then thins out. Thinned all over alike it became a
// flat cut-out of itself with the ground showing through, and the sides of a
// tall column of dust stood as straight as a wall's.
float worn(sampler2D colors, vec2 uv, float gone) {
	vec2 p = uv * vec2(4.5, 3.5) + vec2(1.7 + heading, gone * 1.5);
	vec2 w = vec2(grain(p * 1.1 + 9.0), grain(p * 1.1 + 23.0)) - 0.5;
	float torn = grain(p + w * 1.6) * 0.5 + grain(p * 2.3 + w * 2.0 + 5.0) * 0.3 + grain(p * 5.1 + w * 2.0 + 13.0) * 0.2;
	// (the picture shrunk to a few texels: how much cloud there is round here)
	float inside = textureLod(colors, cell(clamp(uv, vec2(0.06), vec2(0.94)), floor(v_frame.x)), 5.6).a;
	float from = mix(-0.6, 0.45, smoothstep(0.0, 0.75, gone));
	return smoothstep(from, from + mix(0.3, 1.0, gone), inside + (0.5 - smoothstep(0.2, 0.8, torn)) * 0.55);
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(depth), 1.0);
	float separation = -scene.z / scene.w + VERTEX.z;
	float deepest = span * 0.12;
	if (separation <= -deepest) discard;
	vec2 uv = vec2(mirror < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	if (vary.z > 0.0) {
		// (one film, many blasts: each has its own bulges, bent out of the picture
		// slowly enough that its billows keep their shape. Its foot and the
		// picture's edges stay where they are)
		vec2 at = uv * 1.9 + vary.xy;
		vec2 bend = vec2(grain(at), grain(at + 17.0)) - 0.5 + (vec2(grain(at * 2.1 + 5.0), grain(at * 2.1 + 29.0)) - 0.5) * 0.2;
		vec2 room = smoothstep(vec2(0.0), vec2(0.2), min(uv, 1.0 - uv));
		uv += bend * vary.z * room.x * room.y;
	}
	vec4 film;
	vec4 shape;
	if (v_over <= 0.0) {
		film_at(color_map, shape_map, uv, v_frame.x, film, shape);
	} else {
		film_at(over_color, over_shape, uv, v_frame.x, film, shape);
		if (v_over < 1.0) {
			vec4 side;
			vec4 side_shape;
			film_at(color_map, shape_map, uv, v_frame.x, side, side_shape);
			film.rgb = mix(side.rgb * side.a, film.rgb * film.a, v_over);
			film.a = mix(side.a, film.a, v_over);
			film.rgb /= max(film.a, 0.003);
			shape = mix(side_shape, shape, v_over);
		}
	}
	float alpha = film.a;
	// (dust that ran out of the film's own frame ended there, square)
	alpha *= mix(smoothstep(0.0, 0.08, min(uv.x, 1.0 - uv.x)), 1.0, v_over);
	// The film ends in a straight line where its ground began. The foot of a
	// column is round: its near side curves up to the left and the right as
	// steeply as it is looked down on, and it frays into the dust round it.
	float across = min(abs(uv.x - v_sides.x) / v_sides.y, 1.0);
	float round_foot = v_sides.y * max(v_down, 0.3) * (1.0 - sqrt(1.0 - across * across));
	float foot = round_foot + (0.05 * (shape.r - 0.5) + 0.04 * (film.r - 0.3)) / aspect;
	// (the fire of the first moments has no edge at all where it meets the dust)
	float melt = flash * 0.05 * (1.0 - smoothstep(6.0, 14.0, age * rate));
	alpha *= mix(smoothstep(foot - 0.01, foot + (0.05 + 0.08 * v_down) / aspect + melt, 1.0 - uv.y), 1.0, max(v_over, 1.0 - grounded));
	if (sparks > 0.0) {
		// (the film's streaks fly out as evenly as a firework's: torn here into
		// a few uneven sheaves, and gone as soon as the metal is spent, not
		// left hanging as threads of smoke)
		vec2 out_way = uv - vec2(0.5);
		float shot = age * rate;
		float turn = atan(out_way.y, out_way.x) + heading * 9.0;
		float sheaf = grain(vec2(turn * 1.7, heading * 31.0)) * 0.65 + grain(vec2(turn * 6.0, heading * 17.0)) * 0.35;
		float far = length(out_way);
		float kept = smoothstep(0.46, 0.62, sheaf + 0.25 * (0.26 - far)) * (1.0 - smoothstep(7.0, 17.0, shot + far * 12.0));
		float streak = smoothstep(0.0, 0.04, far - mix(0.1, 0.07, smoothstep(6.0, 12.0, shot))) * smoothstep(0.2, 0.32, min(film.r, film.g)) * smoothstep(0.4, 0.2, film.r - film.b);
		alpha *= mix(1.0, kept, streak);
		// (its smoke is a wisp off the plate, not a grey ball sat on it)
		alpha *= mix(0.3, 1.0, max(streak, smoothstep(0.08, 0.25, film.r - film.b)));
	}
	// (well before it fades, but for a jet of flame, which roars to its end)
	float gone = smoothstep(max(fade_start * 1.8 - 0.65, 0.0), 1.0, age / duration);
	if (gone > 0.0) {
		alpha *= v_over < 0.5 ? worn(color_map, uv, gone) : worn(over_color, uv, gone);
	}
	float core = 0.0;
	if (roar > 0.0) {
		// (the picture shrunk: how deep in the flame this is, one at its heart)
		vec4 round_it = textureLod(color_map, cell(uv, floor(v_frame.x)), 4.0);
		core = smoothstep(0.25, 0.95, round_it.a) * smoothstep(0.2, 0.8, dot(film.rgb, vec3(0.4, 0.4, 0.2)));
		// its outline is torn by the rush of it, not cut with a knife
		vec2 rush = vec2(uv.x * 26.0, uv.y * 9.0 + age * 14.0) + vary.xy;
		float torn = grain(rush + (grain(rush * 0.7) - 0.5) * 1.5) * 0.6 + grain(rush * 2.3) * 0.4;
		alpha *= smoothstep(0.0, 0.35, round_it.a * 1.25 - torn * 0.62);
	}
	// (once its ball has climbed, the stem under it, which was filmed standing
	// still, gives way to the column of smoke drawn behind it)
	alpha *= 1.0 - step(0.01, buoyant) * (1.0 - v_over) * 0.9 * smoothstep(33.0, 50.0, v_frame.x) * smoothstep(0.6, 0.85, uv.y);
	if (alpha < 0.004) discard;
	vec3 facing = vec3(shape.rg * 2.0 - 1.0, 0.0);
	// (its outline, a texel or two thin, faces neither way: taken as lit from
	// the side it was a bright thread drawn round black smoke)
	facing.xy *= smoothstep(0.35, 0.95, film.a);
	facing.z = sqrt(max(1.0 - dot(facing.xy, facing.xy), 0.02));
	// (light goes on through a cloud: its far side is dim, never black, and
	// its thin edges glow with a sun behind them)
	float wrap = clamp(dot(facing, v_sun) * 0.6 + 0.4, 0.0, 1.0);
	float through = max(-v_sun.z, 0.0) * (1.0 - alpha) * 0.7;
	// (the clips' deepest folds are pure black, darker than any earth is)
	vec3 stuff = (film.rgb + vec3(0.01, 0.008, 0.006) * (1.0 - fire * 0.6)) * mix(tint, vec3(1.0), fire);
	// (a black cloud's outline was keyed a little of its pale screen, and drew
	// a thread of light over the black smoke of the next)
	stuff *= mix(1.0, mix(0.3, 1.0, smoothstep(0.4, 0.98, film.a)), fire);
	vec3 color = stuff * (sun_col * sun_energy * (0.25 + 1.3 * wrap * wrap + through) + amb_col * amb_energy * (1.5 + 0.5 * facing.y));
	vec3 lights = v_air * 0.7;
	if (v_top_col.r + v_top_col.g + v_top_col.b > 1e-3) {
		vec3 to = v_top.xyz - v_world;
		lights += v_top_col * air_light_falloff(dot(to, to), v_top.w * v_top.w) * (0.35 + 0.65 * facing.z);
	}
	color += stuff * lights;
	// The charge going off lights the earth it throws from inside: the folds
	// nearest it glow a deep orange and it is gone in a third of a second.
	float t = age * rate / 24.0;
	float glow = inner_glow * exp(-t * 9.0);
	if (glow > 0.01) {
		vec3 from = v_relative - vec3(0.0, span * 0.05, 0.0);
		float near = exp(-dot(from, from) / (span * span * 0.012));
		float fold = 0.35 + 2.5 * dot(film.rgb, vec3(0.4));
		float hot = min(glow * near * near * fold * 1.5, 0.8);
		color = mix(color, flame_color(vec3(hot), uv, age * rate), smoothstep(0.04, 0.4, hot));
	}
	// what the film caught as light, not as a thing lit: flame, by its orange,
	// and the white-hot flash of the first frames
	float white = flash * smoothstep(0.55, 0.85, min(film.r, film.g)) * (1.0 - smoothstep(14.0, 20.0, age * rate) * (1.0 - fire));
	// (a fireball's hottest parts were filmed near white, with no orange to
	// know them by. Taken for flame only at their very brightest, they had a
	// dark line round them, like a map's contours)
	white = max(white, licked * smoothstep(0.3, 0.6, min(film.r, film.g)) * smoothstep(0.3, 0.8, film.a));
	float burning = max(fire, flash * (1.0 - smoothstep(14.0, 22.0, age * rate)));
	float flame = max(burning * smoothstep(mix(0.1, 0.02, fire), mix(0.35, 0.22, fire), film.r - film.b), white);
	if (flame > 0.004) {
		vec3 burn = fire > 0.5 ? film.rgb * vec3(1.0, 0.86, 0.6) * mix(1.6, 2.0, smoothstep(0.3, 0.95, film.g)) : flame_color(film.rgb, uv, age * rate);
		// (the first moments were filmed burnt out to white, with a pale rim:
		// a fireball is never brighter than yellow at its heart, orange outside)
		float young = fire * (1.0 - smoothstep(7.0, 15.0, age * rate));
		burn *= mix(vec3(1.0), mix(vec3(0.75, 0.26, 0.045), vec3(0.85, 0.5, 0.17), smoothstep(0.72, 0.98, min(film.r, film.g))), young);
			if (young > 0.0) {
				// (burnt out as it was, there is nothing in it: rolling folds are
				// laid through it, deep orange between them and all round its rim)
				vec2 roll = uv * vec2(34.0, 26.0) + vec2(heading * 3.0, age * 9.0);
				roll += (vec2(grain(roll * 0.6 + 3.0), grain(roll * 0.6 + 19.0)) - 0.5) * 1.1;
				float folds = grain(roll) * 0.42 + grain(roll * 2.3 + 5.0) * 0.33 + grain(roll * 5.1 + 9.0) * 0.25;
				vec3 deep = mix(vec3(0.5, 0.13, 0.02), vec3(1.0), smoothstep(0.3, 0.62, folds));
				burn *= mix(vec3(1.0), deep * mix(vec3(0.5, 0.2, 0.08), vec3(1.0), smoothstep(0.4, 0.95, film.a)), young);
			}
		if (licked > 0.0) {
			// (the licks darken and brighten the film's own fire. Laid over it
			// in a colour of their own, they showed an edge where they began)
			float hot = min(film.r, film.g);
			float licks = dot(flame_color(film.rgb * 0.5, uv, age * rate * 3.0), vec3(0.165, 0.228, 0.02)) / 0.42;
			burn *= mix(1.0, clamp(licks, 0.35, 1.25), licked * smoothstep(0.05, 0.9, hot));
			burn *= mix(vec3(1.0), vec3(1.0, 0.72, 0.38), licked * smoothstep(0.3, 0.9, hot));
		}
		if (roar > 0.0) {
			// (burnt out to white on film: the fire racing up it, deep orange at
			// its edges and between its tongues and yellow only at its heart)
			vec2 rush = vec2((uv.x - 0.5) * 22.0, uv.y * 7.0 + age * 12.0) + vary.yx;
			rush.x += (grain(rush * vec2(0.4, 0.8) + 3.0) - 0.5) * 2.0;
			float tongues = grain(rush) * 0.5 + grain(rush * vec2(2.2, 1.7) + 7.0) * 0.3 + grain(rush * vec2(4.6, 3.1) + 13.0) * 0.2;
			float heat = clamp(core * 0.75 + (tongues - 0.5) * 1.3 + 0.12, 0.0, 1.0);
			vec3 blaze = mix(vec3(0.45, 0.05, 0.006), vec3(1.1, 0.22, 0.02), smoothstep(0.0, 0.4, heat));
			blaze = mix(blaze, vec3(1.7, 0.58, 0.08), smoothstep(0.35, 0.75, heat));
			blaze = mix(blaze, vec3(2.2, 1.15, 0.3), smoothstep(0.78, 1.0, heat));
			burn = blaze * smoothstep(0.0, 0.5, dot(film.rgb, vec3(0.5, 0.4, 0.1)));
		}
		color = mix(color, burn, flame);
	}
	if (sparks > 0.0) {
		// (metal burns from white through yellow to a dull orange as it falls;
		// the film's overexposed streaks only fade to grey)
		float pale = min(film.r, film.g);
		vec3 metal = mix(vec3(1.7, 0.42, 0.06), vec3(4.6, 2.9, 1.3), smoothstep(0.4, 0.95, pale));
		color = mix(color, metal, smoothstep(0.24, 0.42, pale) * smoothstep(0.45, 0.2, film.r - film.b));
	}
	if (depth > 1e-7 && depth < 0.9999999) {
		vec3 behind = (INV_VIEW_MATRIX * vec4(scene.xyz / scene.w, 1.0)).xyz;
		// (the hills past the map's edge are left out of it, as FogView leaves them)
		vec2 past = abs(behind.xz) - vec2(sight_origin + sight_span - 128.0);
		float hill = step(0.0, max(past.x, past.y)) * smoothstep(16.0, 34.0, behind.y - v_world.y + v_relative.y);
		color /= mix(war_fog(behind.xz), vec3(1.0), hill);
	}
	color *= v_shade;
	// (soft against whatever stands in it: the cloud is as deep as it is thick)
	float half_depth = deepest * (0.25 + 0.75 * sqrt(alpha));
	float shown = smoothstep(-half_depth, half_depth, separation) * past_cover(v_relative);
	ALBEDO = color;
	ALPHA = (1.0 - pow(1.0 - min(alpha, 0.996), opacity * max(shown, 0.0))) * smoothstep(0.0, 0.9, v_frame.y);
}
