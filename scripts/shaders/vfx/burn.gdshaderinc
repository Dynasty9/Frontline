
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float front = 0.0;  // the fire front's radius
uniform float heat = 1.0;  // dies away as the fire burns out
uniform float seed = 0.0;
uniform float fuel = 0.5;  // how much there was to burn (Fires.fuel_at)
// 1: no flames stand over the front (open grass, Vfx.ground_fire), so the
// front itself is the fire: a deeper band of glowing embers along it
uniform float bed = 0.0;
// which way it runs fastest and how much faster: downwind and uphill (Vfx.ground_fire)
uniform vec2 drive = vec2(0.0);
// 1: spilt fuel burning as a pool (Vfx.ground_fire): the whole wet surface
// burns at once, a low sheet of flame light over it, not coals and embers
uniform float pool = 0.0;
// 1: sodden ground (GroundFires.sodden): dead grass scorched off wet mud,
// smoking, with hardly a coal alight in it
uniform float sodden = 0.0;
varying vec2 lp;

void vertex() {
	lp = VERTEX.xz;
}

void fragment() {
	float d = length(lp);
	// direction round the fire, sampled without a seam
	vec2 dir = lp / max(d, 1e-3);
	vec2 wp = lp + vec2(seed * 3.1, seed * 1.3);
	// (ragged: a few broad bulges and bays where the grass carried it better
	// or worse, and a frayed edge from patchy grass, not spokes from the middle:
	// a small ring of the noise, its fine grain left out, since detail read by
	// direction alone is drawn out into rays)
	float rag = textureLod(noise_tex, dir * 0.16 + vec2(seed, seed * 0.7), 1.0).r - 0.5;
	// Nor does it creep out at one pace: it runs ahead downwind and uphill and
	// backs slowly into the wind, and along the front it surges where the grass
	// stands thick and dry and stalls where it's thin, green or trodden, a
	// different stretch as it goes on (sampled further along with the front)
	float surge = textureLod(noise_tex, dir * 0.13 + vec2(front * 0.09 + seed * 1.7, seed * 0.3), 2.0).g - 0.5;
	float pace = clamp(1.0 + dot(dir, drive) + rag * 0.45 + surge * 0.5, 0.45, 1.3);
	float f = front * pace;
	// (the bays and frays go by the place on the ground, patches a few metres
	// across down to a hand; GroundFires.burn_reach is how far out they take it)
	float fray = (texture(noise_tex, wp * 0.17).r - 0.5) * 1.2 + (texture(noise_tex, wp * 0.38).r - 0.5) + (texture(noise_tex, wp * 1.1).g - 0.5) * 0.5;
	d += fray * (0.35 + front * 0.12);
	float n = texture(noise_tex, wp * 0.21).r;
	float g = texture(noise_tex, wp * 0.9 + vec2(0.0, TIME * 0.05)).b;
	float ash = texture(noise_tex, wp * 0.55).g;
	// burnt: black stubble where the fire has just been; further in it has
	// burnt right out, and the ash of it lies pale grey in drifts between
	// patches of bare char, crumbled fine, with stalks standing black in it
	float burnt = 1.0 - smoothstep(f - 0.2, f + 0.08, d);
	vec2 crumbs = mix(texture(noise_tex, wp * 2.9 + 0.31).rb, texture(noise_tex, wp * 9.7 + 0.13).gr, 0.55);
	float stalks = texture(noise_tex, wp * 6.7 + 0.77).b;
	float spent = smoothstep(0.25, 1.6, f - d) * (1.0 - pool);
	float drifted = smoothstep(0.46, 0.74, n * 0.5 + ash * 0.4 + (crumbs.x - 0.5) * 0.9 + 0.05) * spent;
	vec3 col = vec3(0.009, 0.008, 0.007) * (0.6 + 0.9 * crumbs.y);
	vec3 ash_col = mix(vec3(0.035, 0.034, 0.031), vec3(0.115, 0.114, 0.108), smoothstep(0.38, 0.62, crumbs.x * 0.6 + crumbs.y * 0.4));
	col = mix(col, ash_col, drifted * (0.45 + 0.55 * smoothstep(0.38, 0.5, stalks)));
	col = mix(col, vec3(0.06, 0.045, 0.025), smoothstep(f - 0.6, f, d) * 0.6);
	// (straw that fell over and never caught lies about on the black)
	float straw = smoothstep(0.66, 0.74, texture(noise_tex, wp * vec2(5.3, 1.4) + seed).g) * smoothstep(0.5, 0.62, n + (crumbs.y - 0.5) * 0.4);
	col = mix(col, vec3(0.085, 0.06, 0.03) * (0.6 + 0.8 * crumbs.x), straw * 0.55 * spent);
	// (the grass just ahead of the front is singed brown before it goes up:
	// without it the frayed edge let the pale ground show through, lit bright
	// by the fire, a cream band where the hottest line should be)
	float singe = (1.0 - smoothstep(f - 0.1, f + 0.5 + 0.5 * fray + 0.3 * ash, d)) * 0.8;
	col = mix(col, vec3(0.04, 0.028, 0.016), smoothstep(f - 0.1, f + 0.1, d));
	// the fire line: a dull broken glow at the foot of the flames, not a tube;
	// with no flames over it, a band of embers half a metre and more deep,
	// hottest at its leading edge where the grass is just going up
	float depth = 0.28 + 0.22 * bed;
	float line = smoothstep(f - depth, f - 0.1, d) * (1.0 - smoothstep(f - 0.08 - 0.07 * bed, f + 0.04 + 0.12 * bed, d));
	float lead = smoothstep(f - 0.3, f - 0.05, d);
	float brk = texture(noise_tex, wp * 0.5 + vec2(TIME * 0.02, seed)).b;
	// (smouldering, the line dims and brightens along its length rather than
	// breaking into hard spots, which read as a print laid on the ground)
	// (and only stretches of it glow: between them the grass has gone out to
	// smoking black, so the front is a broken chain, not a ring)
	float stretch = smoothstep(0.48, 0.62, texture(noise_tex, wp * 0.22 + vec2(seed * 0.53, 8.7)).g);
	float broken = mix(smoothstep(0.35, 0.65, brk), (0.1 + 0.9 * smoothstep(0.25, 0.75, brk)) * (0.04 + 0.96 * stretch), bed);
	// (embers breathe as the air over them stirs, slow and patchy, where
	// flames flicker fast; a fast flicker on embers reads as glitter)
	float breath = texture(noise_tex, wp * 0.7 + vec2(TIME * 0.11, -TIME * 0.07)).r;
	float flick = mix(0.6 + 0.4 * sin(TIME * 7.0 + dot(wp, vec2(2.3, 1.7)) + g * 8.0), 0.45 + 0.55 * smoothstep(0.25, 0.75, breath), bed);
	// embers behind it, dying out the further the front has gone on: grass
	// is ash in moments, the stems and dead wood of brush glow on far longer
	float speck = smoothstep(0.76 - 0.14 * fuel - 0.08 * bed, 0.88 - 0.1 * fuel, g) * (1.0 - smoothstep(0.2, 0.8 + 2.4 * fuel + 0.8 * bed, f - d)) * (1.0 - smoothstep(f - 0.02, f + 0.15, d));
	// (the line counts for more in light grass, where the flames are small)
	// Inside the ring the ground isn't dead yet: thicker clumps and the
	// roots of tussocks smoulder on as hotspots, a dull red glow a hand or
	// two across with a brighter heart, and the ash between is pocked with
	// coals. Both cool the further the front has moved on (slower in brush,
	// whose stems and dead wood hold the heat) but a few hold on to the end.
	// Two more noise reads a pixel: no particles, no lights.
	float behind = max(f - d, 0.0);
	float cool = mix(0.3, 1.0, 1.0 - smoothstep(0.4, 2.5 + 4.0 * fuel, behind)) * burnt * (1.0 - line);
	// (in drifts, not a pattern: whole stretches burnt clean to ash, others
	// where the grass grew thick bright with embers; each hotspot ragged, a
	// dull red rim round an orange heart, no two the same size)
	float blob = texture(noise_tex, wp * 0.2 + vec2(seed * 0.37, 5.1)).g;
	float grain = texture(noise_tex, wp * 2.3 + vec2(1.7, seed)).r;
	float drift = smoothstep(0.55, 0.78, texture(noise_tex, wp * 0.09 + vec2(seed * 0.21, 2.3)).b);
	float rag_b = blob + (grain - 0.5) * 0.3;
	// (seen as many small coals under crumbled ash, never one smooth glowing patch)
	float crumbled = smoothstep(0.46, 0.66, crumbs.x * 0.5 + grain * 0.5);
	float spot = smoothstep(0.56, 0.82, rag_b) * drift * crumbled;
	float heart = smoothstep(0.7, 0.88, rag_b) * drift * crumbled;
	float coal = smoothstep(0.82 - 0.06 * fuel, 0.93, grain);
	// (most of the coals lie in the band just behind the front, where the
	// grass went up last)
	coal *= (0.35 + 0.65 * (1.0 - smoothstep(0.3, 1.6 + 2.0 * fuel, behind))) * (0.15 + 0.85 * max(drift, stretch * (1.0 - smoothstep(0.3, 1.2, behind)))) + 0.4 * heart;
	float pulse = 0.55 + 0.6 * smoothstep(0.2, 0.8, breath);
	// (a hotspot swells and dulls slowly on its own, out of step with the next)
	float swell = 0.45 + 0.9 * smoothstep(0.3, 0.75, texture(noise_tex, wp * 0.15 + vec2(TIME * 0.035, seed - TIME * 0.025)).r);
	vec3 inner = (1.0 - 0.75 * drifted) * ((vec3(0.6, 0.07, 0.01) * spot * 0.5 + vec3(1.0, 0.3, 0.05) * heart * 0.4) * swell + vec3(1.0, 0.28, 0.05) * coal * 0.3 * pulse) * cool;
	// (deep red in the cooling embers behind, orange where it's catching)
	vec3 hot = mix(vec3(0.8, 0.1, 0.015), mix(vec3(1.0, 0.34, 0.06), vec3(1.0, 0.19, 0.025), bed), mix(1.0, lead, bed));
	vec3 glow = hot * (line * broken * (0.55 - 0.2 * fuel + 0.1 * bed) * flick + speck * (0.3 + 0.1 * bed) * flick + inner) * heat;
	// A burning pool shows almost none of its liquid: a dark, wet, sooty
	// surface with the fire standing on it, lit from above in dim, broken
	// red-orange patches that wander as the flames over them roll, densest
	// in the middle where the fuel lies deepest and fading out to soot well
	// inside the burnt ground, with no edge of its own.
	float wander = texture(noise_tex, wp * 0.32 + vec2(TIME * 0.07, -TIME * 0.05)).r;
	float patch = smoothstep(0.42, 0.78, wander + (breath - 0.5) * 0.35 + (grain - 0.5) * 0.25);
	float middle = 1.0 - smoothstep(0.15, 0.7, d / max(f, 0.01));
	float sheet = patch * middle * (0.5 + 0.5 * swell) * burnt;
	glow = mix(glow, vec3(0.5, 0.11, 0.015) * sheet * heat, pool);
	float damp = sodden * (1.0 - pool);
	glow *= 1.0 - 0.9 * damp;
	col = mix(col, vec3(0.024, 0.018, 0.012) * (0.6 + 0.8 * grain), damp * 0.85);
	// (lit as the ground it lies on: with no way up of its own, the sun missed it)
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	EMISSION = glow * step(0.001, front);
	// (blotched, the mud showing through where the grass was too wet to go)
	ALPHA = max(burnt * 0.95, singe) * mix(1.0, 0.25 + 0.6 * smoothstep(0.3, 0.65, n), damp) * step(0.001, front);
}
