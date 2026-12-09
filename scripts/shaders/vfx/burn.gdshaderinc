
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
	// or worse, and a frayed edge from patchy grass, not spokes from the middle)
	float rag = texture(noise_tex, dir * 0.4 + vec2(seed, seed * 0.7)).r - 0.5;
	float f = front * (1.0 + rag * 0.45);
	float fray = texture(noise_tex, wp * 0.38).r - 0.5 + (texture(noise_tex, wp * 1.1).g - 0.5) * 0.5;
	d += fray * (0.35 + front * 0.12);
	float n = texture(noise_tex, wp * 0.21).r;
	float g = texture(noise_tex, wp * 0.9 + vec2(0.0, TIME * 0.05)).b;
	float ash = texture(noise_tex, wp * 0.55).g;
	// burnt: black, grey ash where it burnt out, browner scorched grass at the edge
	float burnt = 1.0 - smoothstep(f - 0.2, f + 0.08, d);
	vec3 col = mix(vec3(0.008, 0.007, 0.006), vec3(0.07, 0.068, 0.065), smoothstep(0.55, 0.8, ash) * smoothstep(0.6, 1.6, f - d));
	col = mix(col, vec3(0.06, 0.045, 0.025), smoothstep(f - 0.6, f, d) * 0.6);
	// the fire line: a dull broken glow at the foot of the flames, not a tube;
	// with no flames over it, a band of embers half a metre and more deep,
	// hottest at its leading edge where the grass is just going up
	float depth = 0.28 + 0.22 * bed;
	float line = smoothstep(f - depth, f - 0.1, d) * (1.0 - smoothstep(f - 0.08, f + 0.04, d));
	float lead = smoothstep(f - 0.3, f - 0.05, d);
	float broken = smoothstep(0.35, 0.65, texture(noise_tex, wp * 0.5 + vec2(TIME * 0.02, seed)).b);
	// (embers breathe as the air over them stirs, slow and patchy, where
	// flames flicker fast; a fast flicker on embers reads as glitter)
	float breath = texture(noise_tex, wp * 0.7 + vec2(TIME * 0.11, -TIME * 0.07)).r;
	float flick = mix(0.6 + 0.4 * sin(TIME * 7.0 + dot(wp, vec2(2.3, 1.7)) + g * 8.0), smoothstep(0.25, 0.75, breath) * 1.4, bed);
	// embers behind it, dying out the further the front has gone on: grass
	// is ash in moments, the stems and dead wood of brush glow on far longer
	float speck = smoothstep(0.76 - 0.14 * fuel - 0.08 * bed, 0.88 - 0.1 * fuel, g) * (1.0 - smoothstep(0.2, 0.8 + 2.4 * fuel + 0.8 * bed, f - d));
	// (the line counts for more in light grass, where the flames are small)
	// Inside the ring the ground isn't dead yet: thicker clumps and the
	// roots of tussocks smoulder on as hotspots, a dull red glow a hand or
	// two across with a brighter heart, and the ash between is pocked with
	// coals. Both cool the further the front has moved on (slower in brush,
	// whose stems and dead wood hold the heat) but a few hold on to the end.
	// Two more noise reads a pixel: no particles, no lights.
	float behind = max(f - d, 0.0);
	float cool = mix(0.3, 1.0, 1.0 - smoothstep(0.4, 2.5 + 4.0 * fuel, behind)) * burnt * (1.0 - line);
	float blob = texture(noise_tex, wp * 0.33 + vec2(seed * 0.37, 5.1)).g;
	float grain = texture(noise_tex, wp * 2.3 + vec2(1.7, seed)).r;
	float spot = smoothstep(0.62, 0.8, blob) * (0.45 + 0.9 * smoothstep(0.45, 0.8, grain));
	float coal = smoothstep(0.83 - 0.06 * fuel, 0.92, grain) * (0.25 + 0.75 * smoothstep(0.4, 0.65, blob));
	float pulse = 0.55 + 0.6 * smoothstep(0.2, 0.8, breath);
	vec3 inner = (vec3(0.75, 0.1, 0.015) * spot * 0.55 + vec3(1.0, 0.28, 0.05) * coal * 0.35) * pulse * cool;
	// (deep red in the cooling embers behind, orange where it's catching)
	vec3 hot = mix(vec3(0.85, 0.12, 0.02), vec3(1.0, 0.34, 0.06), mix(1.0, lead, bed));
	vec3 glow = hot * (line * broken * (0.55 - 0.2 * fuel + 0.35 * bed) * flick + speck * (0.3 + 0.25 * bed) * flick + inner) * heat;
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.05;
	EMISSION = glow * step(0.001, front);
	ALPHA = burnt * 0.95 * step(0.001, front);
}
