
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D color_img;
layout(set = 0, binding = 2) uniform sampler2D src_tex;
layout(set = 0, binding = 3) uniform sampler2D shaft_tex;
layout(set = 0, binding = 4) uniform sampler2D flare_tex;
layout(set = 0, binding = 5) uniform sampler2D base_tex;
layout(set = 0, binding = 6) uniform sampler2D bright_tex;
layout(set = 0, binding = 7, std430) restrict readonly buffer Adapt {
	vec4 state;
} A;
layout(set = 0, binding = 8) uniform sampler2D depth_tex;
layout(set = 0, binding = 9) uniform sampler2D heat_tex;

vec3 squash(vec3 c) {
	return c / (1.0 + c);
}

vec3 unsquash(vec3 t) {
	return t / max(vec3(1.0) - t, vec3(1e-3));
}

vec3 tap(ivec2 p) {
	return squash(clean(texelFetch(src_tex, clamp(p, ivec2(0), ivec2(P.size.xy) - 1), 0).rgb));
}

// contrast-adaptive sharpening: sharpens less where the neighbourhood already has contrast
vec3 cas(ivec2 p, float sharp) {
	vec3 a = tap(p + ivec2(-1, -1));
	vec3 b = tap(p + ivec2(0, -1));
	vec3 c = tap(p + ivec2(1, -1));
	vec3 d = tap(p + ivec2(-1, 0));
	vec3 e = tap(p);
	vec3 f = tap(p + ivec2(1, 0));
	vec3 g = tap(p + ivec2(-1, 1));
	vec3 h = tap(p + ivec2(0, 1));
	vec3 i = tap(p + ivec2(1, 1));
	vec3 mn = min(min(min(d, e), min(f, b)), h);
	mn += min(mn, min(min(a, c), min(g, i)));
	vec3 mx = max(max(max(d, e), max(f, b)), h);
	mx += max(mx, max(max(a, c), max(g, i)));
	vec3 amp = sqrt(clamp(min(mn, 2.0 - mx) / max(mx, vec3(1e-4)), 0.0, 1.0));
	vec3 w = amp * (-1.0 / mix(8.0, 5.0, clamp(sharp, 0.0, 1.0)));
	vec3 r = (b * w + d * w + f * w + h * w + e) / (1.0 + 4.0 * w);
	return unsquash(clamp(r, vec3(0.0), vec3(0.999)));
}

// the pixel and those round it, averaged
vec3 tent(ivec2 p) {
	vec3 sum = tap(p) * 4.0;
	sum += (tap(p + ivec2(-1, 0)) + tap(p + ivec2(1, 0)) + tap(p + ivec2(0, -1)) + tap(p + ivec2(0, 1))) * 2.0;
	sum += tap(p + ivec2(-1, -1)) + tap(p + ivec2(1, -1)) + tap(p + ivec2(-1, 1)) + tap(p + ivec2(1, 1));
	return unsquash(min(sum / 16.0, vec3(0.999)));
}

// How newly this pixel has come into the picture (1 this frame, 0 some frames
// ago) as the camera moves. FSR 2 smooths a pixel over the frames before; what
// has just come in at the picture's edge has none, and thin grass there was
// left as raw specks, near black, down the side the camera moves to.
const float FRESH_FRAMES = 6.0;
const float FRESH_WIDTH = 240.0;  // pixels

float newly_seen(ivec2 p, vec2 uv) {
	float d = max(texelFetch(depth_tex, p, 0).r, 1e-6);
	vec4 v = M.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	vec4 was = M.prev_vp * (M.cam * vec4(v.xyz / v.w, 1.0));
	vec2 moved = uv - (was.xy / max(was.w, 1e-6) * 0.5 + 0.5);
	// (how many frames ago it crossed the edge it came in by)
	vec2 from = mix(vec2(1.0) - uv, uv, step(vec2(0.0), moved));
	vec2 frames = from / max(abs(moved), vec2(1e-6));
	// (a fast pan brings in a wide strip at once: it sharpens slowly inwards.
	// Cut short at 60 pixels, the specks only began again inside it)
	vec2 px = mix(vec2(1e6), from * P.size.xy, step(vec2(1e-6), abs(moved)));
	return (1.0 - smoothstep(1.0, FRESH_FRAMES, min(frames.x, frames.y)))
		* (1.0 - smoothstep(FRESH_WIDTH * 0.15, FRESH_WIDTH, min(px.x, px.y)));
}

// the blurred base brought up to full resolution, weighted towards the
// quarter-resolution texels that look like this pixel
float base_at(vec2 uv, float guide) {
	vec2 st = uv * P.size.zw - 0.5;
	ivec2 i0 = ivec2(floor(st));
	vec2 fr = st - floor(st);
	ivec2 m = ivec2(P.size.zw) - 1;
	float sum = 0.0;
	float ws = 0.0;
	for (int k = 0; k < 4; k++) {
		ivec2 o = ivec2(k & 1, k >> 1);
		ivec2 ic = clamp(i0 + o, ivec2(0), m);
		vec2 wb = mix(vec2(1.0) - fr, fr, vec2(o));
		float d = guide - texelFetch(bright_tex, ic, 0).a;
		float w = wb.x * wb.y * exp(-d * d * 1.4) + 1e-4;
		sum += texelFetch(base_tex, ic, 0).r * w;
		ws += w;
	}
	return sum / ws;
}

float drop_hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

// One drop on the glass at `at` (screen heights), `radius` across, sagging a
// little below its middle (the image's rows run down): keeps the nearest.
void lens_drop(vec2 p, vec2 at, float radius, inout vec4 best) {
	vec2 d = p - at;
	d.y *= d.y > 0.0 ? 0.8 : 1.05;
	float r = length(d) / max(radius, 1e-5);
	// (a hand's breadth from the lens, a drop is itself out of focus: soft-edged)
	float cover = 1.0 - smoothstep(0.62, 1.0, r);
	if (cover > best.z) {
		// the drop shows what's behind it flipped and shrunk, five times over
		best = vec4(-d * 5.0, cover, r);
	}
}

// The drops on the lens at uv: where each shows the scene from (an offset in
// screen heights), how much of one covers the pixel, and how far out on it the
// pixel lies (0 its middle, 1 its rim). Beads in two sizes appear, sit four to
// nine seconds and dry; in lanes down the glass a heavier drop now and then
// runs from top to bottom, wobbling, leaving a few beads in its wake.
vec4 lens_drops(vec2 uv) {
	vec2 p = uv * vec2(P.sun.w, 1.0);
	float t = P.rain.y;
	vec4 best = vec4(0.0, 0.0, 0.0, 1.0);
	for (int layer = 0; layer < 2; layer++) {
		float cell = layer == 0 ? 0.11 : 0.06;
		vec2 shift = float(layer) * vec2(0.37, 0.61);
		vec2 q = p / cell + shift;
		vec2 id = floor(q);
		float h = drop_hash(id + float(layer) * 17.0);
		float life = mix(4.0, 9.0, drop_hash(id.yx + 3.1));
		float cycle = floor(t / life + h);
		float age = t / life + h - cycle;
		if (drop_hash(id * 1.37 + cycle * 0.71) > 1.0 - P.rain.x * (layer == 0 ? 0.1 : 0.03)) {
			float grow = smoothstep(0.0, 0.06, age) * (1.0 - smoothstep(0.75, 1.0, age));
			vec2 at = (id + 0.3 + 0.4 * vec2(drop_hash(id + cycle), drop_hash(id.yx + cycle + 5.3)) - shift) * cell;
			lens_drop(p, at, cell * mix(0.1, 0.24, drop_hash(id + cycle * 1.9)) * grow, best);
		}
	}
	float lane_w = 0.09;
	float lane = floor(p.x / lane_w);
	float h = drop_hash(vec2(lane, 41.0));
	float run = t * mix(0.1, 0.24, drop_hash(vec2(lane, 7.0))) / 1.6 + h;
	float cycle = floor(run);
	if (drop_hash(vec2(lane, cycle + 0.5)) < P.rain.x * 0.12) {
		float y = (run - cycle) * 1.6 - 0.3;
		float wobble = 0.22 * sin(y * 9.0 + h * 6.28) + 0.1 * sin(y * 23.0 + h * 3.1);
		float radius = mix(0.012, 0.02, h);
		lens_drop(p, vec2((lane + 0.5 + wobble) * lane_w, y), radius, best);
		// the beads it leaves behind
		float since = y - p.y;
		if (since > 0.02 && since < 0.3) {
			float slot = floor(p.y / 0.035);
			float sy = (slot + 0.5) * 0.035;
			float sw = 0.22 * sin(sy * 9.0 + h * 6.28) + 0.1 * sin(sy * 23.0 + h * 3.1);
			float keep = step(0.45, drop_hash(vec2(lane, slot + cycle * 13.0)));
			lens_drop(p, vec2((lane + 0.5 + sw) * lane_w, sy), radius * 0.35 * keep * (1.0 - since / 0.3), best);
		}
	}
	best.xy /= vec2(P.sun.w, 1.0);
	return best;
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(P.size.x) || p.y >= int(P.size.y)) {
		return;
	}
	vec2 uv = (vec2(p) + 0.5) / P.size.xy;
	vec4 src = imageLoad(color_img, p);
	vec3 c = src.rgb;
	if (M.info.w > 0.5) {
		c = texelFetch(src_tex, p, 0).rgb;  // the motion-blurred scene
	}
	if (P.film.z > 0.0) {
		c = cas(p, P.film.z);
	}
	if (M.info.w > 0.5) {
		float raw = newly_seen(p, uv);
		if (raw > 0.0) {
			c = mix(c, tent(p), 0.8 * raw);
		}
	}
	if (P.adapt.w > 0.5) {
		// heat haze: what lies behind the hot air is seen through it, bent
		vec4 hz = textureLod(heat_tex, uv, 0.0);
		float d0 = texelFetch(depth_tex, p, 0).r;
		if (hz.b > 0.003 && d0 > 1e-7) {
			float front = hz.a / hz.b;
			// only what lies behind the hot air is bent (and never the sky), the
			// more the farther behind: the walls and floor the fire stands on are
			// in it, not behind it, and bent like rubber
			vec2 off = hz.rg * smoothstep(front, front + 9.0, length(view_at(uv, d0)));
			float len = length(off);
			if (len > 0.03) {
				vec2 suv = uv + off / P.size.xy;
				float ds = texelFetch(depth_tex, clamp(ivec2(suv * P.size.xy), ivec2(0), ivec2(P.size.xy) - 1), 0).r;
				// and neither the sky nor anything in front of the hot air is pulled into it
				if (ds > 1e-7 && length(view_at(suv, ds)) > front - 0.5) {
					c = mix(c, clean(textureLod(src_tex, suv, 0.0).rgb), smoothstep(0.03, 0.3, len));
				}
			}
		}
	}
	if (P.rain.x > 0.0) {
		vec4 drop = lens_drops(uv);
		if (drop.z > 0.0) {
			// out of focus (the glass is a hand's breadth from the lens), darker
			// towards its rim, where light leaves the water at a glancing angle
			vec2 suv = uv + drop.xy;
			vec3 seen = vec3(0.0);
			for (int k = 0; k < 6; k++) {
				vec2 o = vec2(cos(float(k) * 1.047), sin(float(k) * 1.047)) * 5.0 * P.size.y / 1080.0 / P.size.xy;
				seen += clean(textureLod(src_tex, clamp(suv + o, vec2(0.0), vec2(1.0)), 0.0).rgb);
			}
			seen *= (1.0 / 6.0) * (1.0 - 0.55 * smoothstep(0.55, 1.0, drop.w));
			c = mix(c, seen, drop.z);
		}
	}
	float e = P.tone.z;
	float ll = log2(clamp(luma(c) * e, 1e-4, 6e4));
	float stops = 0.0;
	if (P.flags.z > 0.5) {
		float base = base_at(uv, ll);
		float key = A.state.y;
		// lift the shade more than the fire is tamed, and keep a little more local contrast
		float k = base < key ? 0.42 : 0.18;
		stops += clamp((key - base) * k * P.tone.x, -1.5, 2.0);
		stops += clamp((ll - base) * 0.18 * P.tone.x, -0.5, 0.5);
	}
	float eye = 0.0;
	if (P.flags.w > 0.5) {
		// against the scene's own long-term level: a flash dims the frame, then it recovers
		eye = clamp((A.state.y - A.state.x) * 0.5 * P.tone.y, -1.0, 0.8);
		// (in a room they've opened already, and stay so while he's in it)
		eye = eye > 0.0 ? eye * (1.0 - P.rain.w) : eye;
	}
	c *= exp2(stops + eye);
	vec3 add = vec3(0.0);
	if (P.flags.x > 0.5) {
		add += textureLod(shaft_tex, uv, 0.0).rgb;
	}
	if (P.flags.y > 0.5) {
		add += textureLod(flare_tex, uv, 0.0).rgb;
	}
	if (P.film.x > 0.0) {
		// (a texel apart and heaviest in the middle, so that they run together:
		// spread wider, a spark's glow came out as four square spots round it)
		vec2 t = 1.0 / P.size.zw;
		vec3 h = vec3(0.0);
		for (int y = -1; y <= 1; y++) {
			for (int x = -1; x <= 1; x++) {
				float w = (x == 0 ? 0.44 : 0.28) * (y == 0 ? 0.44 : 0.28);
				h += textureLod(bright_tex, uv + vec2(x, y) * t, 0.0).rgb * w;
			}
		}
		add += h * vec3(1.0, 0.3, 0.12) * P.film.x;
	}
	c += add * exp2(eye);
	if (P.film.y > 0.0) {
		// rods see no red and peak in the blue-green: in the dark, colour drains towards a cool grey
		vec3 xyz = mat3(vec3(0.4124, 0.2126, 0.0193), vec3(0.3576, 0.7152, 0.1192), vec3(0.1805, 0.0722, 0.9505)) * max(c, vec3(0.0));
		float v = max(xyz.y * (1.33 * (1.0 + (xyz.y + xyz.z) / max(xyz.x, 1e-6)) - 1.68), 0.0) / 2.573;
		// how much depends on how dark the scene is (the mood sets it: the eye is
		// still on its cones at sunset), and within it on how dark this pixel is
		// against what the eye has adapted to, so fire and flares keep their colour
		float ld = log2(max(xyz.y * e, 1e-6));
		float s = (1.0 - smoothstep(A.state.y - 2.5, A.state.y + 2.5, ld)) * P.film.y;
		c = mix(c, v * vec3(1.05, 0.97, 1.27), s);
	}
	if (P.film.w > 0.5) {
		// debug views: 1 shafts, 2 lens, 3 local exposure (red lifts, blue tames), 4 bright pass,
		// 5 heat haze (blue the hot air, red and green how far it bends, over the scene in grey)
		int view = int(P.film.w + 0.5);
		if (view == 1) {
			c = textureLod(shaft_tex, uv, 0.0).rgb * 4.0;
		} else if (view == 2) {
			c = textureLod(flare_tex, uv, 0.0).rgb * 4.0;
		} else if (view == 3) {
			c = vec3(max(stops, 0.0), 0.05, max(-stops, 0.0)) / e;
		} else if (view == 5) {
			vec4 hz = textureLod(heat_tex, uv, 0.0);
			c = (vec3(luma(src.rgb) * e * 0.25) + vec3(abs(hz.r) * 0.3, abs(hz.g) * 0.3, min(hz.b, 1.0) * 0.8)) / e;
		} else if (view == 4) {
			c = textureLod(bright_tex, uv, 0.0).rgb;
		}
		// (6 and 7, the motion blur's, are drawn by its own pass)
	}
	imageStore(color_img, p, vec4(c, src.a));
}
