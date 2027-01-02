shader_type spatial;
// The smoke off something burning (SmokeColumn): one body of smoke, marched
// through from the eye, not a stack of puffs. It climbs off the fire on its own
// heat, is bent over by the wind and broadens as it takes in air, and its
// billows go up with it, so it keeps its shape from every side and shades
// itself. Its box is laid out here, along the wind, whichever way what burns
// is turned.
render_mode unshaded, blend_mix, cull_front, depth_draw_never, depth_test_disabled, shadows_disabled, skip_vertex_transform;

uniform sampler3D noise_tex : repeat_enable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform float filmed = 0.0; // 1 while a film has the picture
uniform float browned = 1.0; // how brown the sky shows through it thin: less under a pale sky
uniform vec3 wind = vec3(0.92, 0.0, 0.38);
// The way it goes: x how high it stands, y how broad it leaves the fire, z how
// much it broadens for each metre up, w how far the wind has it over at its top
instance uniform vec4 form = vec4(26.0, 1.0, 0.2, 18.0);
// what is up of it (m from the fire): x its foot, once the fire is out, y its
// head, while it is still climbing, z how far it has climbed since it was lit,
// w the way it pours out of a window before it climbs (radians + 10; 0: it isn't in one)
instance uniform vec4 reach = vec4(0.0, 100.0, 0.0, 0.0);
instance uniform vec4 young = vec4(0.03, 0.03, 0.03, 1.0); // (linear) as it leaves the fire; a: how thick
instance uniform vec4 old = vec4(0.1, 0.1, 0.1, 1.0); // as it thins; a: how much is left up there
instance uniform vec3 local_light = vec3(0.0); // the flames under it
instance uniform float seed = 0.0;
varying vec3 v_world;
varying flat vec3 v_eye; // the eye, in the column's own frame
varying flat vec3 v_sun;
varying flat vec2 v_out; // how far out of its window it comes, in the column's frame
varying flat vec4 v_lamp; // the strongest flash or lamp by it, and how far it reaches
varying flat vec3 v_lamp_col;
varying flat vec2 v_steps; // how fine and how many
varying flat float v_soft; // how much softer its outline is for being small in the picture
varying flat float v_near; // 1 near enough to see each billow's shading, 0 far off
#include "res://scripts/game/fx/air_lights.gdshaderinc"

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#define DDX(v) dFdx(v)
#define DDY(v) dFdy(v)
#else
#define NDC_Z(d) (d)
#define DDX(v) dFdxFine(v)
#define DDY(v) dFdyFine(v)
#endif

// The column's frame: x down the wind, y up, z across it, from the fire.
vec3 inward(vec3 w) {
	return vec3(dot(w.xz, wind.xz), w.y, dot(w.xz, vec2(-wind.z, wind.x))) / vec3(length(wind.xz), 1.0, length(wind.xz));
}

vec3 outward(vec3 p) {
	vec2 a = normalize(wind.xz);
	return vec3(p.x * a.x - p.z * a.y, p.y, p.x * a.y + p.z * a.x);
}

// (narrower at its foot out of a window, and in a mission's films, which look
// at it from close by)
float girth(float h) {
	float foot = mix(reach.w > 0.0 ? 0.5 : 0.75, 0.5, filmed);
	return form.y * mix(foot, 1.0, smoothstep(0.0, form.y * mix(1.5, 2.0, filmed), h)) + form.z * h;
}

// where its middle is at a height: bent over by the wind, and snaking a little
vec2 middle(float h) {
	float u = h / form.x;
	float turn = (h - reach.z) * 0.16 + seed * 40.0;
	return v_out * smoothstep(-0.1, 0.9, h) + vec2(form.w * u * sqrt(u) + (sin(turn) + 0.5 * sin(turn * 2.3 + 1.7)) * h * 0.035,
		(sin(turn * 0.83 + 2.0) + 0.5 * sin(turn * 1.9)) * h * 0.045);
}

// Where in the noise a place `off` from its middle is: the billows go up with
// the smoke, its middle faster than its sides, which roll over and under.
// (Turned against the noise's own grain, or its rows show.)
vec3 inside(vec2 off, float h, float r, float far2) {
	vec3 q = vec3(off.x, h - reach.z + 0.2 * r * far2, off.y) + seed * 57.0;
	return vec3(0.8 * q.x + 0.6 * q.y, 0.8 * q.y - 0.6 * q.x, q.z + 0.3 * q.y);
}

// The great billows. As it broadens they give way to ones twice the size (k).
float billows(vec3 q, float k) {
	float a = textureLod(noise_tex, q, 0.0).r;
	float b = textureLod(noise_tex, q * 0.5, 0.0).r;
	return (mix(a, b, k) - 0.5) / sqrt(k * k + (1.0 - k) * (1.0 - k));
}

// The small ones on them, rounded heads with creases between, as smoke boils
// off a fire.
float heads(vec3 q, float k) {
	float c = textureLod(noise_tex, q * 2.7 + 0.31, 0.0).r;
	float d = textureLod(noise_tex, q * 1.35 + 0.31, 0.0).r;
	return (abs(mix(c, d, k) - 0.5) * 3.0 - 0.3) * 0.5;
}

// how solid it is by how far from its middle, in radii, squared
float girdle(float far2) {
	return 0.98 - far2 * (1.12 + 0.4 * far2);
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	v_out = reach.w > 0.0 ? inward(vec3(cos(reach.w - 10.0), 0.0, sin(reach.w - 10.0)) * 0.76).xz : vec2(0.0);
	float top = min(form.x, reach.y);
	// A box pulled over the way the smoke leans, narrow at its foot: upright, more
	// than half of what it covered was clear sky, searched for nothing. (The
	// smoke hangs a little under the straight line from foot to head.)
	float spare = top * 0.09;
	float foot = girth(0.0) * 1.4 + spare * 0.5 + 0.3 + length(v_out);
	float head = girth(top) * 1.4 + spare + length(v_out);
	float over = form.w * (top / form.x) * sqrt(top / form.x);
	float up = VERTEX.y + 0.5;
	float side = VERTEX.x * 2.0;
	vec3 p = vec3(over * up + side * mix(foot, head, up), mix(-0.3, top, up), VERTEX.z * 2.0 * mix(foot, head, up));
	p.x -= side < 0.0 ? over * 0.16 : 0.0;
	v_world = origin + outward(p);
	VERTEX = (VIEW_MATRIX * vec4(v_world, 1.0)).xyz;
	v_eye = inward(INV_VIEW_MATRIX[3].xyz - origin);
	v_sun = normalize(inward(sun_dir));
	float away = length(v_eye - vec3(form.w * 0.3, form.x * 0.4, 0.0));
	// how many pixels it is from its middle to its side
	float pixels = girth(top * 0.4) * abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y * 0.5 / max(away, 1.0);
	v_soft = min(25.0 / pixels, 0.6);
	v_steps = vec2(mix(0.6, 0.44, smoothstep(20.0, 90.0, pixels)), mix(24.0, 34.0, smoothstep(20.0, 90.0, pixels)));
	// (filling the picture, each step showed as a contour line across the smoke)
	v_steps = mix(v_steps, vec2(0.25, 60.0), smoothstep(140.0, 420.0, pixels));
	// (and a whole step through black smoke takes most of what is behind it, so a
	// wisp at its edge was all there or not at all, by whether a step fell in it.
	// A film looks at it long enough to see the torn outlines that made, and has
	// the time to look closer than play does.)
	v_steps = mix(v_steps, vec2(0.1, 200.0), filmed * smoothstep(50.0, 110.0, pixels));
	v_near = smoothstep(150.0, 90.0, away);
	v_lamp = vec4(0.0, 0.0, 0.0, 1.0);
	v_lamp_col = vec3(0.0);
	int lights = int(air_light_info.x);
	if (lights > 0) {
		air_light_top(origin + outward(vec3(form.w * 0.1, form.x * 0.25, 0.0)), lights, v_lamp, v_lamp_col);
		v_lamp.xyz = inward(v_lamp.xyz - origin);
		v_lamp_col *= air_light_info.w;
	}
}

void fragment() {
	vec3 eye = v_eye;
	vec3 end = inward(v_world - (INV_VIEW_MATRIX[3].xyz - outward(v_eye)));
	vec3 ray = end - eye;
	float leave = length(ray);
	ray /= leave;
	// from where the eye's line comes into the box, to the first solid thing in it
	float top = min(form.x, reach.y);
	float wide = girth(top) * 1.4;
	vec3 low = vec3(-form.y * 1.6 - top * 0.09, -0.3, -wide - top * 0.09) - vec3(abs(v_out.x), 0.0, abs(v_out.y));
	vec3 high = vec3(middle(top).x + wide + top * 0.09, top, wide + top * 0.09 + abs(v_out.y));
	vec3 over = 1.0 / (ray + vec3(equal(ray, vec3(0.0))) * 1e-5);
	vec3 near3 = min((low - eye) * over, (high - eye) * over);
	float t = max(max(near3.x, max(near3.y, near3.z)), 0.0);
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(textureLod(depth_tex, SCREEN_UV, 0.0).r), 1.0);
	float solid = length(scene.xyz / scene.w);
	float until = min(leave, solid);
	// Four neighbours share the work: each starts a quarter of a step on from the
	// last, and what they find is averaged below. That is as smooth as steps a
	// quarter as long, for the price of the long ones. (So none of them may be
	// dropped before then.)
	ivec2 corner = ivec2(FRAGCOORD.xy) & ivec2(1);
	float turn = corner.y == 0 ? float(corner.x) * 0.5 : 0.75 - float(corner.x) * 0.5;
	int count = int(v_steps.y);
	float through = 1.0;
	vec3 color = vec3(0.0);
	float ahead = max(dot(ray, v_sun), 0.0);
	// (thin smoke with the sun behind it glows; it throws light on ahead)
	float glare = 0.85 + 1.6 * pow(ahead, 6.0);
	bool started = false;
	float short = 0.0; // and how far on from there this one is
	float before = 0.0; // how thick it was a step nearer the eye
	float went = 0.0; // and how long that step was
	for (int i = 0; i < count && t < until; i++) {
		vec3 p = eye + ray * t;
		float h = max(p.y, 0.0);
		float r = girth(h);
		vec2 off = p.xz - middle(h);
		float gap = length(off) - r * 1.35;
		if (gap > 0.0) {
			// outside it: straight on to where it could begin
			short = max(gap * 0.75, r * 0.15);
			t += short;
			continue;
		}
		// (short steps right in front of the eye, where a whole one covers half the
		// picture and its ends showed as lines across the smoke)
		float stride = min(r * v_steps.x, 0.35 + t * 0.14);
		// (what is left to see behind so much smoke needs less care)
		stride *= mix(1.6, 1.0, through);
		if (!started) {
			started = true;
			// (back to where the line came in: started from wherever the last leap
			// landed, the leaps showed as rings across the smoke)
			// (and found closely, by halves: a guess from the two ends of the leap was
			// out by more where the leap was long, and the smoke showed a hard edge
			// wherever one line took a leap more than its neighbour)
			float out_at = t - short;
			float in_at = t;
			for (int s = 0; s < 5 && short > 0.0; s++) {
				float half_way = (out_at + in_at) * 0.5;
				vec3 q = eye + ray * half_way;
				float up = max(q.y, 0.0);
				if (length(q.xz - middle(up)) > girth(up) * 1.35) {
					out_at = half_way;
				} else {
					in_at = half_way;
				}
			}
			t = in_at + stride * turn;
			p = eye + ray * t;
			h = max(p.y, 0.0);
			r = girth(h);
			off = p.xz - middle(h);
		}
		float u = min(h / form.x, 1.0);
		float far2 = dot(off, off) / (r * r);
		float size = log2(max(r, 0.2));
		float k = fract(size);
		float grain = exp2(-floor(size)) * 0.2;
		// young smoke is solid to its edge; further up the air gets into it
		float torn = mix(3.1, 4.4, u);
		// (its head as it first climbs, and its foot when the fire is out)
		float cut = u * u * 1.15 + smoothstep(0.7, 1.0, u) * 2.6 + smoothstep(reach.y - r * 1.6, reach.y, h) * 3.5
			+ (1.0 - smoothstep(reach.x, reach.x + r * 1.6, h)) * 3.5 * step(0.01, reach.x);
		// (soft on a small column: each four pixels come out alike, and a hard
		// outline showed them as a comb once the picture is sharpened)
		float edge = mix(0.3, 0.95, u) + v_soft;
		vec3 q = inside(off, h, r, far2) * grain;
		// how deep this is under the skin of its great billows (below 0: out in
		// the small ones)
		float deep = girdle(far2) + billows(q, k) * torn - cut;
		float body = deep;
		// (the small ones cost as much again, and only show near its skin)
		if (body > -0.5 * torn && body < edge + 0.15 * torn) {
			body += heads(q, k) * torn;
		}
		// (what is still flame isn't smoke yet, and nothing of it reaches the end
		// of what is searched, which would cut it off)
		// (it comes off the middle of its fire first, and raggedly: beginning at one
		// height all across, it hung over the fire with a flat underside, which
		// shows in a film's close shots)
		float risen = h - form.y * (0.35 * far2 * (1.0 - smoothstep(0.0, form.y * 4.0, h)) + 0.35 * billows(q, k));
		float begun = mix(smoothstep(form.y * 0.1, form.y * 1.3 + 0.4, h), smoothstep(0.0, form.y * 0.7 + 0.2, risen), filmed);
		float d = smoothstep(0.0, edge, body) * smoothstep(1.82, 1.1, far2) * begun;
		if (d > 0.01) {
			// (the same soot in more and more air)
			float thick = young.a * mix(1.0, old.a, sqrt(u)) * 5.0 / r;
			// (the mean of this step and the last: where black smoke begins between
			// two of them, whole steps came out as grain along its outline)
			float gone = 1.0 - exp(-0.5 * (d + before) * thick * went);
			// The sun through what lies between: the body of it, then the billow
			// this is in, which gives each a lit side and a dark one. Only what the
			// eye still sees well is worth that second look; for the rest, how deep
			// it is does (a crease is deep and dark, a head stands out).
			// (sideways to the sun is measured from its middle, which leans)
			vec3 on = vec3(v_sun.x - v_sun.y * 1.5 * form.w / form.x * sqrt(u), v_sun.y, v_sun.z) * r;
			float under = smoothstep(-1.1, 1.2, deep);
			float beside = under;
			float seen = smoothstep(0.25, 0.6, through) * v_near;
			if (seen > 0.0) {
				vec2 o = off + on.xz * 0.15;
				float f = dot(o, o) / (r * r);
				vec3 n = inside(o, h + on.y * 0.15, r, f) * grain;
				float b = girdle(f) + (billows(n, k) + heads(n, k)) * torn - cut;
				beside = mix(under, smoothstep(0.0, edge, b), seen);
			}
			vec2 o = off + on.xz * 0.5;
			float f = dot(o, o) / (r * r);
			float b = girdle(f) + billows(inside(o, h + on.y * 0.5, r, f) * grain, k) * torn - cut;
			float shade = smoothstep(0.0, edge, b) * 0.68 + beside * 0.32;
			float depth = shade * min(thick * r, 3.2);
			float sun = max(exp(-depth), 0.3 * exp(-depth * 0.25));
			// the sky, from above and round it, less the deeper in
			float sky = mix(0.28, 1.0, clamp(far2 * 0.55 + (1.0 - under) * 0.2 + (1.0 - beside) * 0.22, 0.0, 1.0));
			vec3 stuff = mix(young.rgb, old.rgb, smoothstep(0.0, 0.85, u));
			vec3 light = stuff * (sun_col * sun_energy * sun * glare * 4.2 + amb_col * amb_energy * sky * 1.25);
			// the fire lights the foot of it, brightest in the folds between billows
			float lit = exp(-p.y / (form.y * 0.8 + 0.4));
			light += local_light * lit * (0.08 + 0.5 * under) * mix(0.35, 1.0, stuff.r * 3.0);
			vec3 lamp = v_lamp.xyz - p;
			light += (stuff + 0.02) * v_lamp_col * air_light_falloff(dot(lamp, lamp), v_lamp.w * v_lamp.w) * (0.4 + 0.6 * sky);
			color += through * gone * light;
			through *= 1.0 - gone;
			if (through < 0.03) {
				break;
			}
		}
		before = d;
		// (the last ends on what is solid)
		went = min(stride, max(until - t - 0.002, 0.001));
		t += went;
	}
	// (the misty air before it is as deep as the smoke's middle is far. Left to its
	// box, whose far side it is drawn on, the fire's glow in that air broke off in
	// a level line where one side of the box met the next)
	float mist = length(eye.xz);
	for (int i = 0; i < 3; i++) {
		float h = clamp(eye.y + ray.y * mist, 0.0, top);
		vec2 m = middle(h);
		mist = max(dot(vec3(m.x, h, m.y) - eye, ray), 0.5);
	}
	LIGHT_VERTEX = normalize(VERTEX) * min(mist, solid);
	// (taken as solid from there on, and up to it by degrees: cut to nothing at once,
	// the last of a bright sky behind it went out along a hard line)
	through = max(through - 0.03, 0.0) / 0.97;
	vec4 found = vec4(color, 1.0 - through);
	found += (0.5 - float(corner.x)) * DDX(found);
	found += (0.5 - float(corner.y)) * DDY(found);
	float alpha = clamp(found.a, 0.0, 1.0);
	if (alpha < 0.004) {
		discard;
	}
	// (soot spread thin scatters the light it is in: drawn as black as the thick
	// of it, it only dimmed the sky behind to a deep blue. Told by all the eye
	// looks through, or the thin billows in front of it stood out as pale spots.)
	float thin = 1.0 - alpha;
	// (And it holds back blue light more than red: what sky shows through it is
	// brown, not navy. The ground behind it has no blue to hold back.)
	float sky_behind = smoothstep(-0.12, 0.12, ray.y);
	ALBEDO = max(found.rgb, vec3(0.0)) / alpha + thin * (
		mix(vec3(0.045, 0.04, 0.034), vec3(0.055, 0.043, 0.03), sky_behind) * sun_col * sun_energy
		+ mix(vec3(0.075, 0.066, 0.056), mix(vec3(0.16, 0.14, 0.11), vec3(0.48, 0.3, 0.1), browned), sky_behind) * amb_col * amb_energy);
	ALPHA = alpha;
}
