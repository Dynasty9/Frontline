
shader_type canvas_item;
render_mode blend_add, unshaded;

global uniform float water_time;
uniform sampler2D foam_tex : filter_linear_mipmap, repeat_enable;

varying float age;
varying float kind;
varying float across;
varying float lat;  // metres off her track (the wash) or off the arm's crest
varying float hb;
varying float vel;
varying float spd;
varying vec2 wp;

void vertex() {
	age = water_time - UV.y;
	across = UV.x;
	kind = CUSTOM0.z;
	hb = CUSTOM0.w;
	vel = CUSTOM1.x;
	spd = CUSTOM1.y;
	float a = max(age, 0.0);
	if (abs(kind) < 0.5) {
		// the wash spreads only slowly from the stern's width; the waves that
		// follow her fill the whole V between the arms
		lat = across * (hb * (0.92 + 0.40 * sqrt(a)) + 0.07 * vel * sqrt(a) + a * vel * 0.22);
		VERTEX += CUSTOM0.xy * lat;
	} else {
		// the bow wave runs out at the Kelvin angle (19.5 degrees) and broadens
		lat = across * (0.8 + 0.3 * a + hb * 0.35);
		VERTEX += CUSTOM0.xy * (kind * (hb * 0.32 + a * vel * 0.34) + lat);
	}
	wp = VERTEX;
}

void fragment() {
	if (age < -0.5 || age > 16.0) {
		discard;
	}
	float a = max(age, 0.0);
	// (a big hull moves more water)
	float size = clamp(hb / 1.5, 0.5, 1.7);
	float h;
	float amt;
	float aer = 0.0;
	if (abs(kind) < 0.5) {
		// the wash: white water churned up astern in streaks, breaking up as
		// it spreads, the water under it full of air long after the white has gone
		float wash = max(hb * (0.92 + 0.40 * sqrt(a)) + 0.07 * vel * sqrt(a), 0.01);
		float l = texture(foam_tex, wp / 2.6).r * 0.6 + texture(foam_tex, wp / 1.05).r * 0.4;
		// (never a ruled band: it wanders and frays as the eddies in it carry it about)
		float fray = (texture(foam_tex, wp / 170.0).r - 0.5) * 2.0;
		float x = abs(lat + fray * wash * 0.5 * min(a * 0.5, 1.0)) / (wash * (1.0 + fray * 0.5 * min(a * 0.4, 1.0))) + (l - 0.5) * 0.3 * min(a, 1.0);
		float core = 1.0 - smoothstep(0.38 + (l - 0.5) * 0.45, 1.0, x);
		float streak = texture(foam_tex, vec2(lat / wash * 0.45 + hb * 0.1, age * 0.05)).r;
		// (what's left of it lies in long streaks down her track, clear water between)
		amt = sqrt(spd) * (0.95 * exp(-age / 1.3) + 0.55 * exp(-age / 3.2) * smoothstep(0.42, 0.75, streak)) * core;
		aer = sqrt(spd) * 0.5 * exp(-age / 3.2) * (1.0 - smoothstep(0.1, 1.0, x)) * smoothstep(0.0, 0.4, a) * mix(0.55, 1.0, l);
		// the waves that follow her: their crests square across her track (bent
		// back toward the arms), as far apart as a wave must be to keep her
		// speed - 2 pi v^2 / g - so they stand still beside her as she goes
		float wedge = wash + a * vel * 0.22;
		float xw = abs(lat) / wedge;
		h = (0.07 + 0.22 * spd) * size * cos(9.81 * a / max(vel, 1.5) + 1.3 * xw * xw) * (1.0 - smoothstep(0.45, 1.0, xw)) * exp(-a / 5.5) * smoothstep(0.0, 0.8, a);
		// (the screw's boil right astern, heaped and broken)
		h += (l - 0.5) * 0.22 * size * sqrt(spd) * core * exp(-a / 1.2);
	} else {
		// the bow wave: a crest thrown off each bow with a trough either side of
		// it, white close aboard if she's going hard, smoothing out as it runs
		// (the bow parts the water at a point: the crest grows over her first
		// half-beam of travel)
		float entry = smoothstep(0.0, max(0.5, hb), a * vel);
		float ridge = 1.0 - smoothstep(0.0, 0.3, abs(across));
		// (it breaks only here and there along its length, and not for long: an
		// arm of the wake is a wave, with white on it where it topples)
		float broke = smoothstep(0.3, 0.75, texture(foam_tex, wp / 55.0 + vec2(hb, kind) * 0.37).r);
		amt = (0.18 + 0.68 * sqrt(spd)) * (exp(-age / 0.8) * mix(0.55, 1.0, broke) + 0.4 * exp(-age / 2.2) * broke) * ridge * entry;
		float u2 = 1.0 - across * across;
		// (and no crest is one height all along: it heaps and sags as it runs)
		float heap = texture(foam_tex, wp / 38.0 + vec2(kind, hb) * 0.53).r;
		h = (0.06 + 0.22 * spd) * size * cos(across * 7.854) * u2 * u2 * exp(-a / 6.0) * entry * mix(0.45, 1.25, smoothstep(0.25, 0.75, heap));
	}
	// (the oldest of it dies away rather than ending at a line)
	float end = 1.0 - smoothstep(11.0, 16.0, age);
	COLOR = vec4(vec3(h, amt, aer) * end, 1.0);
}
