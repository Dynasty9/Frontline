
shader_type canvas_item;

// Keep the five passes, but give the driver a uniform loop bound. Expanding
// the noise calculation five times can stall the first draw on Mesa.
uniform int octaves = 5;

uniform float aspect = 1.7778;
uniform float clock = 0.0;
// the intro's wave: where it starts (fraction of the screen) and how long ago
// (negative: not yet; everything it hasn't reached is still the boot splash)
uniform vec2 wake_at = vec2(0.5);
uniform float wake_t = 1000.0;
uniform vec2 lean = vec2(0.0);  // how far the sheet has slid after the cursor (screen heights)
uniform vec3 taps[4];  // recent clicks: x, y (fraction of the screen), seconds since
uniform float shade = 0.0;  // darkening down the left, under a column of text
uniform float scan = 0.0;  // the loading screen's survey sweep
uniform vec2 survey = vec2(0.0);  // the menu's survey: its band's leading edge across the screen (screen heights from the centre) and how strongly it shows
uniform vec2 cam = vec2(0.0);  // where the view is over the sheet (screen heights): it pans slowly to the right
uniform float zoom = 1.0;  // closing in on the ground (the loading screen)
uniform vec3 quiet = vec3(0.5, 0.5, 0.0);  // a calm patch behind a title: centre (fraction of the screen), strength
uniform float grain = 1.0;
uniform vec3 keys[6];  // the theme's colours the contours turn through
uniform float see_through = 0.0;  // over a battle: a dark veil the lines stand out of
// the heights lettered on the index contours, which break the line under them:
// centre (screen heights from the centre) and the cos and sin of the angle;
// then half the figure's length (screen heights) and how far it's shown
uniform vec4 gaps[12];
uniform vec2 gap_size[12];

// the ground's shape and drift (TopoSurvey's, which works it out again to letter it)
const float SCALE = {SCALE};
const float LEVELS = {LEVELS};
const float ROUGH = {ROUGH};
const int CREASED = {CREASED};
const float CREASE = {CREASE};
const float CREEP = {CREEP};
const vec2 WARP = {WARP};
const vec2 DRIFT = {DRIFT};
const vec2 TILT = {TILT};
const float GRID = 6.0;  // grid squares per screen height
const vec3 BG = vec3(0.031, 0.039, 0.043);
const vec3 SLEEP_LINE = vec3(0.105, 0.115, 0.115);

// the lattice's gradients from an integer hash (pcg2d), so the CPU can repeat
// them exactly
vec2 hash2(vec2 p) {
	uvec2 v = uvec2(ivec2(p));
	v = v * 1664525u + 1013904223u;
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	v.x += v.y * 1664525u;
	v.y += v.x * 1664525u;
	v = v ^ (v >> 16u);
	return vec2(v) * (2.0 / 4294967295.0) - 1.0;
}

float hash1(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

// gradient noise with a quintic fade, so contour lines bend without kinks
float gnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
	float a = dot(hash2(i), f);
	float b = dot(hash2(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0));
	float c = dot(hash2(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0));
	float d = dot(hash2(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float s = 0.5 * gnoise(p);
	p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(1.7, 9.2);
	s += 0.25 * gnoise(p);
	p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(8.3, 2.8);
	s += 0.125 * gnoise(p);
	return s;
}

float fbm5(vec2 p) {
	float s = 0.0;
	float a = 0.5;
	for (int i = 0; i < octaves; i++) {
		float n = gnoise(p);
		if (i < CREASED) {
			n = mix(n, sqrt(n * n + 0.002) - 0.22, CREASE);  // a valley cut along the fold
		}
		s += a * n;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + vec2(3.1, 7.7);
		a *= ROUGH;
	}
	return s;
}

// the ground: folded by two slow warps, so hills drift, merge and part over
// minutes rather than seconds, on land that climbs gently across the sheet
float ground(vec2 q, float t) {
	vec2 w = vec2(fbm3(q * 0.6 + vec2(0.0, t * WARP.x)), fbm3(q * 0.6 + vec2(5.2, 1.3) - vec2(t * WARP.y, 0.0)));
	return fbm5(q + w * 1.1 + t * DRIFT) + dot(q, TILT);
}

// a slow wheel of colours (each one held a while, then eased into the next)
vec3 wheel(float x) {
	x = fract(x) * 6.0;
	vec3 c = keys[0];
	c = mix(c, keys[1], smoothstep(0.0, 1.0, x));
	c = mix(c, keys[2], smoothstep(1.0, 2.0, x));
	c = mix(c, keys[3], smoothstep(2.0, 3.0, x));
	c = mix(c, keys[4], smoothstep(3.0, 4.0, x));
	c = mix(c, keys[5], smoothstep(4.0, 5.0, x));
	c = mix(c, keys[0], smoothstep(5.0, 6.0, x));
	return c;
}

void fragment() {
	vec2 uv = UV;
	vec2 p = (uv - 0.5) * vec2(aspect, 1.0);  // screen heights from the centre
	float px = 1.0 / max(1080.0 * fwidth(uv.y), 1e-4);  // one 1080p pixel, in real pixels
	// the whole sheet, grid and all, slides a little after the cursor (the
	// vignette and the shading for the text stay put: they belong to the screen)
	vec2 m = p - lean;  // where on the screen's sheet this pixel is
	float t = clock;
	// the menu's survey: now and then a band of interference races across the
	// screen, the map in it torn into rows shifted sideways
	float sdx = p.x - survey.x;
	float band = survey.y * (sdx <= 0.0 ? exp(sdx / 0.05) : exp(-sdx / 0.006));
	float tf = floor(t * 24.0);  // the interference changes 24 times a second
	float row = floor(p.y * 180.0);  // in rows 6 px high at 1080p
	float jit = (hash1(vec2(row, tf)) - 0.5) * step(0.4, hash1(vec2(row * 1.7, tf + 3.0)));
	// where on the whole sheet: the view pans across it, the loading screen zooms
	vec2 g = (m + vec2(jit * 0.04 * band, 0.0)) / zoom + cam;
	float h = ground(g * SCALE, t);
	// a click sends a thin ring out across the sheet, gone in a second or so,
	// that lights the lines it crosses a little and moves none of them
	float flash = 0.0;
	for (int i = 0; i < 4; i++) {
		float age = taps[i].z;
		if (age < 1.6) {
			float r = length(p - (taps[i].xy - 0.5) * vec2(aspect, 1.0));
			float fade = exp(-age * 2.6) * smoothstep(0.0, 0.05, age);
			flash += fade * exp(-abs(r - age * 0.45) * 45.0);
		}
	}

	// the intro's wave: behind its front the map is awake
	vec2 wp = (wake_at - 0.5) * vec2(aspect, 1.0);
	float rad = length(p - wp);
	float front = wake_t < 0.0 ? -1.0 : 2.4 * (1.0 - exp(-wake_t * 0.8));
	float awake = smoothstep(front + 0.02, front - 0.22, rad);
	float wf = wake_t < 0.0 ? 0.0 : exp(-abs(rad - front) * 16.0) * exp(-wake_t * 0.8);

	// contour lines: crisp at any size, fine, and every fifth one a heavier index
	// contour; the levels creep, so lines slide down the slopes (a level a minute)
	float lv = h * LEVELS + t * CREEP;
	float fw = max(length(vec2(dFdx(lv), dFdy(lv))), 1e-5);
	float fd = abs(fract(lv + 0.5) - 0.5);
	float dpx = fd / fw;  // pixels to the nearest line
	float idx = step(mod(floor(lv + 0.5), 5.0), 0.5);
	float halfw = mix(0.5, 0.85, idx) * px;
	float crowd = smoothstep(0.5, 0.16, fw * px);  // lines packed tighter than a few pixels blur into mush
	float line = clamp(halfw + 0.5 - dpx, 0.0, 1.0) * crowd;
	// a tight halo, and light pooling wider where the ground is gentle (measured
	// in levels, not pixels, so it's smooth and meets itself between two lines)
	float glow = exp(-dpx / (2.6 * px)) * crowd + exp(-fd * 10.0) * 0.45;
	// the figures break the line under them, as on a printed sheet
	float onepx = fwidth(p.y);
	float gap = 0.0;
	for (int i = 0; i < 12; i++) {
		if (gap_size[i].y > 0.0) {
			vec2 d = p - gaps[i].xy;
			vec2 l = vec2(dot(d, gaps[i].zw), dot(d, vec2(-gaps[i].w, gaps[i].z)));
			vec2 e = abs(l) - vec2(gap_size[i].x, 0.0055);
			gap = max(gap, gap_size[i].y * clamp(0.5 - max(e.x, e.y) / onepx, 0.0, 1.0));
		}
	}
	line *= 1.0 - gap;
	glow *= 1.0 - gap;

	// the loading screen's survey: a beam sweeping across, lighting what it passes
	float sx = fract(t * 0.14) * (aspect + 0.8) - 0.4;
	float dx = uv.x * aspect - sx;
	float sweep = scan * (exp(-abs(dx) * 40.0) * 1.6 + (dx < 0.0 ? exp(dx * 4.0) * 0.6 : 0.0));
	float pass = band * awake * 1.4;  // the lines light up in the band

	// colour: the wheel turns over three minutes, spread across the map along a
	// direction that slowly turns, and shifted with height. Awake, the lines are
	// the splash's grey with a tint of it, a little brighter: a backdrop, never
	// the thing you look at.
	vec2 dir = vec2(cos(t * 0.008), sin(t * 0.008));
	vec3 lc = wheel(t / 180.0 + dot(m, dir) * 0.16 + h * 0.1);
	vec3 awake_line = SLEEP_LINE * 0.6 + lc * mix(0.135, 0.2, idx);
	vec3 col_line = mix(SLEEP_LINE * mix(0.95, 1.2, idx), awake_line, awake);
	float lift = 1.0 + 2.6 * wf + 0.7 * flash + sweep + pass;
	float li = lift;
	float gi = awake * mix(0.06, 0.14, idx) * lift;

	// between the lines: faint terraces, higher ground a touch lighter
	float terrace = (floor(lv) - t * CREEP) / LEVELS;
	vec3 col = BG + lc * awake * (0.004 + 0.01 * smoothstep(-0.5, 0.55, terrace) + 0.05 * wf + 0.008 * flash);
	col += BG * (1.0 - awake) * 0.5 * (1.0 - smoothstep(0.0, 0.9, length(p)));  // the splash's soft centre
	col += col_line * (line * li + glow * gi);
	col += lc * scan * (0.09 * exp(-abs(dx) * 140.0) + 0.025 * exp(-abs(dx) * 18.0));
	// the band's bright leading edge, static in it, rows dropping out, and the
	// lines in it split toward cyan and magenta row by row
	float front_line = clamp(1.0 - abs(sdx) / onepx, 0.0, 1.0) * survey.y;
	float speck = step(0.985, hash1(floor(FRAGCOORD.xy * 0.5) + tf * 17.0)) * band;
	float drop = step(0.88, hash1(vec2(row * 3.1, tf + 7.0))) * band;
	vec3 fringe = mod(row, 2.0) < 1.0 ? vec3(0.55, 1.0, 1.0) : vec3(1.0, 0.6, 0.95);
	col = mix(col, col * fringe, 0.45 * band * awake);
	col *= 1.0 - 0.55 * drop * awake;
	col += mix(lc, vec3(1.0), 0.5) * awake * (0.16 * front_line + 0.03 * band + 0.12 * speck);

	// the map grid, with a cross at each corner (it's drawn on the sheet: it pans with it)
	vec2 gq = g * GRID;
	vec2 gfw = max(fwidth(gq), vec2(1e-5));
	vec2 gd = abs(fract(gq + 0.5) - 0.5) / gfw;
	float gline = clamp(0.5 * px + 0.5 - min(gd.x, gd.y), 0.0, 1.0);
	float arm = 7.0 * px;
	float cross = clamp(0.6 * px + 0.5 - min(gd.x, gd.y), 0.0, 1.0) * step(max(gd.x, gd.y), arm);
	// and a ruler round the margins: a tick every tenth of a square, longer at
	// the half and longest where a grid line meets the edge
	vec2 tq = g * GRID * 10.0;
	vec2 td = abs(fract(tq + 0.5) - 0.5) / max(fwidth(tq), vec2(1e-5));
	vec2 tn = floor(tq + 0.5);
	vec2 tlen = vec2(mod(tn.x, 10.0) < 0.5 ? 10.0 : (mod(tn.x, 5.0) < 0.5 ? 6.0 : 3.0),
		mod(tn.y, 10.0) < 0.5 ? 10.0 : (mod(tn.y, 5.0) < 0.5 ? 6.0 : 3.0)) * px;
	vec2 edge = min(uv, 1.0 - uv) / max(fwidth(uv), vec2(1e-6));  // real pixels in from the sides, and from the top and bottom
	float tick = clamp(0.5 * px + 0.5 - td.x, 0.0, 1.0) * step(edge.y, tlen.x) + clamp(0.5 * px + 0.5 - td.y, 0.0, 1.0) * step(edge.x, tlen.y);
	vec3 gcol = mix(vec3(0.6, 0.62, 0.6), mix(lc, vec3(1.0), 0.5), awake * 0.3);
	col += gcol * (gline * 0.04 + cross * mix(0.07, 0.09, awake) + min(tick, 1.0) * 0.14);

	// a vignette, the column of text's shade, and a little grain against banding
	vec2 vu = uv - 0.5;
	col *= 1.0 - 0.9 * dot(vu, vu);
	float sx2 = clamp(uv.x * aspect / 0.75, 0.0, 1.0);
	float dark = sx2 < 0.55 ? mix(0.82, 0.5, sx2 / 0.55) : mix(0.5, 0.0, (sx2 - 0.55) / 0.45);
	col *= 1.0 - dark * shade;
	vec2 dq = (p - (quiet.xy - 0.5) * vec2(aspect, 1.0)) / vec2(0.6, 0.27);
	col *= 1.0 - quiet.z * awake * exp(-dot(dq, dq));
	col += (hash1(FRAGCOORD.xy + fract(t * 7.31) * 113.0) - 0.5) * 0.014 * grain;
	// see-through, the dark ground lets a battle show through it and the lines don't
	float ink = clamp((col.r + col.g + col.b - BG.r - BG.g - BG.b) * 2.2, 0.0, 1.0);
	COLOR = vec4(min(col, vec3(1.0)), mix(1.0, clamp(see_through + ink, 0.0, 1.0), step(0.001, see_through)));
}
