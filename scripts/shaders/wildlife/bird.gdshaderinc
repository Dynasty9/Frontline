
shader_type spatial;
render_mode cull_disabled;

// each species' colours (as picked: sRGB): back, belly, wing, wing tip and tail, head, bill and feet.
// Sparrow, starling, crow, gull, buzzard, bat, mallard drake and duck, pigeon, sanderling,
// golden eagle, white-tailed eagle, common crane, grey heron, great blue heron, bald eagle
const vec3 PAL[96] = {
	vec3(0.47, 0.34, 0.22), vec3(0.72, 0.66, 0.56), vec3(0.44, 0.31, 0.2), vec3(0.22, 0.17, 0.13), vec3(0.42, 0.38, 0.35), vec3(0.3, 0.26, 0.22),
	vec3(0.1, 0.11, 0.1), vec3(0.16, 0.15, 0.14), vec3(0.13, 0.13, 0.12), vec3(0.08, 0.08, 0.08), vec3(0.09, 0.12, 0.1), vec3(0.78, 0.64, 0.22),
	vec3(0.07, 0.07, 0.08), vec3(0.09, 0.09, 0.1), vec3(0.08, 0.08, 0.09), vec3(0.05, 0.05, 0.06), vec3(0.07, 0.07, 0.08), vec3(0.05, 0.05, 0.05),
	vec3(0.66, 0.69, 0.72), vec3(0.93, 0.94, 0.95), vec3(0.64, 0.67, 0.71), vec3(0.1, 0.1, 0.11), vec3(0.94, 0.95, 0.96), vec3(0.88, 0.72, 0.22),
	vec3(0.38, 0.26, 0.16), vec3(0.66, 0.56, 0.44), vec3(0.36, 0.25, 0.16), vec3(0.14, 0.11, 0.09), vec3(0.44, 0.33, 0.22), vec3(0.22, 0.2, 0.16),
	vec3(0.17, 0.13, 0.11), vec3(0.21, 0.17, 0.14), vec3(0.12, 0.1, 0.09), vec3(0.09, 0.07, 0.06), vec3(0.16, 0.13, 0.11), vec3(0.1, 0.08, 0.07),
	vec3(0.52, 0.48, 0.42), vec3(0.76, 0.75, 0.71), vec3(0.47, 0.44, 0.4), vec3(0.24, 0.22, 0.2), vec3(0.06, 0.32, 0.16), vec3(0.88, 0.76, 0.22),
	vec3(0.36, 0.28, 0.2), vec3(0.45, 0.37, 0.28), vec3(0.33, 0.26, 0.19), vec3(0.22, 0.18, 0.14), vec3(0.38, 0.31, 0.23), vec3(0.5, 0.35, 0.18),
	vec3(0.52, 0.54, 0.6), vec3(0.58, 0.59, 0.64), vec3(0.6, 0.62, 0.67), vec3(0.22, 0.23, 0.27), vec3(0.4, 0.46, 0.46), vec3(0.72, 0.42, 0.42),
	vec3(0.66, 0.65, 0.62), vec3(0.95, 0.95, 0.94), vec3(0.58, 0.57, 0.54), vec3(0.14, 0.13, 0.13), vec3(0.8, 0.79, 0.77), vec3(0.07, 0.07, 0.07),
	vec3(0.3, 0.21, 0.13), vec3(0.25, 0.17, 0.1), vec3(0.29, 0.2, 0.12), vec3(0.1, 0.08, 0.06), vec3(0.46, 0.34, 0.18), vec3(0.86, 0.72, 0.26),
	vec3(0.4, 0.32, 0.22), vec3(0.33, 0.25, 0.17), vec3(0.36, 0.28, 0.19), vec3(0.11, 0.09, 0.07), vec3(0.62, 0.55, 0.42), vec3(0.9, 0.8, 0.32),
	vec3(0.4, 0.41, 0.43), vec3(0.45, 0.46, 0.47), vec3(0.37, 0.38, 0.4), vec3(0.08, 0.08, 0.09), vec3(0.07, 0.07, 0.07), vec3(0.3, 0.29, 0.27),
	vec3(0.33, 0.355, 0.395), vec3(0.6, 0.6, 0.59), vec3(0.25, 0.275, 0.31), vec3(0.08, 0.08, 0.1), vec3(0.62, 0.62, 0.605), vec3(0.45, 0.385, 0.25),
	vec3(0.3, 0.36, 0.46), vec3(0.42, 0.42, 0.46), vec3(0.28, 0.34, 0.44), vec3(0.09, 0.1, 0.14), vec3(0.56, 0.52, 0.5), vec3(0.74, 0.58, 0.24),
	vec3(0.35, 0.24, 0.15), vec3(0.3, 0.2, 0.12), vec3(0.33, 0.22, 0.135), vec3(0.15, 0.11, 0.075), vec3(0.95, 0.94, 0.9), vec3(0.96, 0.75, 0.2)
};
// where a wader's neck leaves its body (WildlifeModels.NECK_HERON, NECK_CRANE: y, z)
const vec2 NECK_HERON = vec2(0.73, -0.13);
const vec2 NECK_CRANE = vec2(0.9, -0.17);
// how high a wader's wings join its body (what they beat about)
const float WING_HERON = 0.725;
const float WING_CRANE = 0.894;

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

// a bird with its plumage painted on (PaintedBirds; part 7): its kind's skins,
// which of them each species wears (-1: none, the palette's plain colours), the
// height of its shoulders, and how far its body tips forward to fly level
uniform sampler2DArray skins : source_color, filter_linear_mipmap, repeat_disable;
uniform int skin_of[16];
uniform float shoulder = 0.0;
uniform float level_out = 0.0;

varying vec3 col;
varying vec3 lp;  // where on the bird, as modelled (for the feathers' grain)
varying vec3 mp;  // (the same, unscaled and unfolded: for a drake's markings)
varying float pt;  // the part
varying float spf;  // the species
varying vec3 skin;  // a painted bird: where on its picture, and which (below 0: not painted)
varying float mnz;  // (which way the surface faced, as modelled: forward or back)

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 0.0)), hash(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash(i + vec3(0.0, 0.0, 1.0)), hash(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash(i + vec3(0.0, 1.0, 1.0)), hash(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

void vertex() {
	lp = VERTEX * 60.0 / max(length(MODEL_MATRIX[0].xyz), 0.01);
	mp = VERTEX;
	mnz = NORMAL.z;
	int species = clamp(int(INSTANCE_CUSTOM.g * 16.0 + 0.5), 0, 15);
	float aloft = 1.0 - INSTANCE_CUSTOM.b;
	bool painted = UV2.y > 0.8;
	skin = vec3(UV, painted ? float(skin_of[species]) : -1.0);
	if (species >= 12 && species <= 14) {
		// a wader: in the air its long legs trail straight out behind (UV y the
		// hip's height); a heron draws its neck back onto its shoulders, a crane
		// stretches its own out ahead (UV x how far along the neck)
		if (UV2.x > 0.1 && UV2.x < 0.5) {
			float below = UV.y - VERTEX.y;
			VERTEX.y += below * 0.85 * aloft;
			VERTEX.z += below * 0.95 * aloft;
		} else if (UV2.x < 0.1 && UV.x > 0.0) {
			vec2 base = species == 12 ? NECK_CRANE : NECK_HERON;
			vec2 rel = vec2(VERTEX.y, VERTEX.z) - base;
			vec2 flown;
			if (species == 12) {
				float th = 1.2;
				flown = vec2(rel.x * cos(th) + rel.y * sin(th), -rel.x * sin(th) + rel.y * cos(th));
				vec2 nyz = vec2(NORMAL.y, NORMAL.z);
				vec2 nflown = vec2(nyz.x * cos(th) + nyz.y * sin(th), -nyz.x * sin(th) + nyz.y * cos(th));
				NORMAL.yz = mix(nyz, nflown, aloft);
			} else {
				flown = vec2(rel.x * 0.3 - UV.x * 0.03, rel.y * 0.5 + rel.x * 0.2);
			}
			vec2 at = base + mix(rel, flown, aloft);
			VERTEX.y = at.x;
			VERTEX.z = at.y;
		}
	} else if (painted) {
		// (level and legs up as soon as it leaves the ground, and still so in the
		// moments a small bird bounds along with its wings shut)
		float up = min(aloft * 8.0, 1.0);
		VERTEX.y += UV2.x * up - shoulder;
		float c = cos(level_out * up);
		float s = sin(level_out * up);
		VERTEX.yz = vec2(VERTEX.y * c + VERTEX.z * s, VERTEX.z * c - VERTEX.y * s);
		NORMAL.yz = vec2(NORMAL.y * c + NORMAL.z * s, NORMAL.z * c - NORMAL.y * s);
		VERTEX.y += shoulder;
	} else if (UV2.x < 0.5) {
		// the legs: stood on, on the ground; drawn up into the feathers in the air
		VERTEX.y += UV.y * aloft;
	}
	if (UV2.x > 0.5) {
		// folded, the wings lie back along the body (UV.x: how far out from the
		// shoulder), tucked down against the flanks with the long feathers over
		// the tail; spread, they beat about its long axis
		float fold = INSTANCE_CUSTOM.b;
		float out_ = UV.x * (fold + INSTANCE_CUSTOM.a * 0.45 * (1.0 - fold));
		VERTEX.x -= sign(VERTEX.x) * out_ * 0.93;
		VERTEX.z = VERTEX.z * (1.0 - 0.45 * fold) + out_ * 0.32;
		VERTEX.y -= out_ * 0.05 * fold;
		float a = (INSTANCE_CUSTOM.r * 2.0 - 1.0) * 1.05 * (1.0 - fold);
		// (a wing isn't a board: the hand sweeps further than the arm, so it bends
		// through the beat; a big bird's long wing beats through less of a circle)
		float th = a * (0.6 + 0.6 * min(UV.x, 0.5)) / max(1.0, UV.x * 1.6) * sign(VERTEX.x);
		float c = cos(th);
		float s = sin(th);
		// (about the shoulder: a wader's stands high above its feet)
		float pivot = species == 12 ? WING_CRANE : (species == 13 || species == 14 ? WING_HERON : shoulder);
		VERTEX.y -= pivot;
		VERTEX.xy = vec2(VERTEX.x * c - VERTEX.y * s, VERTEX.x * s + VERTEX.y * c);
		if (UV2.x < 0.9) {
			VERTEX *= 1.0 - fold;  // (a painted bird has its shut wings painted on)
		}
		VERTEX.y += pivot;
		NORMAL.xy = vec2(NORMAL.x * c - NORMAL.y * s, NORMAL.x * s + NORMAL.y * c);
	}
	int sp = species;  // (Wildlife.BIRD_ROWS a row)
	int part = painted ? 0 : clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// (the back shades into the breast round the sides, not at a line)
	col = part <= 1 && UV2.x < 0.5 ? mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.5, 0.35, NORMAL.y)) : PAL[sp * 6 + part];
	pt = painted ? 7.0 : float(part);
	spf = float(sp);
}

void fragment() {
	// the normal as modelled (the engine turns a back face's round); a wing or a
	// tail is a single sheet, seen from either side, so it faces the eye
	// whichever way its triangle winds
	bool sheet = pt > 1.5 && pt < 3.5;
	if (sheet ? dot(NORMAL, VIEW) < 0.0 : !FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	vec3 c = col;
	if (detail >= 1 && spf > 5.5 && spf < 6.5) {
		// a mallard drake: the white collar under the green head, the chestnut
		// breast, the black curl over his tail and the blue patch on each wing
		if (pt > 3.5 && pt < 4.5) {
			c = mix(c, vec3(0.92), 1.0 - smoothstep(0.004, 0.008, abs(mp.y - 0.142)));
			c = mix(c, vec3(0.4, 0.22, 0.13), smoothstep(0.138, 0.132, mp.y));
		} else if (pt < 1.5) {
			c = mix(c, vec3(0.42, 0.24, 0.14), smoothstep(-0.07, -0.11, mp.z) * smoothstep(0.03, 0.07, mp.y));
			c = mix(c, vec3(0.05, 0.05, 0.06), smoothstep(0.12, 0.15, mp.z) * smoothstep(0.08, 0.1, mp.y));
		} else if (pt > 1.5 && pt < 2.5) {
			float patch = smoothstep(0.015, 0.03, mp.z) * smoothstep(0.1, 0.13, abs(mp.x)) * smoothstep(0.3, 0.26, abs(mp.x));
			c = mix(c, vec3(0.16, 0.2, 0.58), patch);
		}
	}
	if (detail >= 1 && spf > 10.5 && spf < 11.5 && pt > 2.5 && pt < 3.5 && abs(mp.x) < 0.1) {
		c = vec3(0.93, 0.92, 0.88);  // a white-tailed eagle's tail
	}
	if (spf > 14.5) {
		// a bald eagle: the white of its head runs down the neck onto its
		// shoulders, and its whole fan of a tail is white (at every distance:
		// it's what tells one from far off, white at both ends of a dark bird)
		if (pt < 1.5) {
			c = mix(c, PAL[15 * 6 + 4], smoothstep(-0.19, -0.23, mp.z));
		} else if (pt > 2.5 && pt < 3.5 && abs(mp.x) < 0.35 && mp.z > 0.15) {
			c = vec3(0.94, 0.93, 0.89);
		}
	}
	if (spf > 11.5 && spf < 14.5 && pt > 1.5 && pt < 3.5 && abs(mp.x) > 0.1) {
		// a crane's flight feathers are black, the long secondaries along the
		// trailing edge and the primaries at the tip; a heron's primaries too
		float trail = smoothstep(0.0, 0.08, mp.z) * smoothstep(0.25, 0.4, abs(mp.x));
		float tip = smoothstep(0.62, 0.8, abs(mp.x));
		c = mix(c, vec3(0.07, 0.07, 0.08), spf < 12.5 ? max(trail, tip) : tip * 0.85);
	}
	if (detail >= 1 && spf > 11.5 && spf < 14.5 && pt > 3.5 && pt < 4.5) {
		if (spf < 12.5) {
			// a crane: the white stripe from behind the eye down the back of its
			// black neck, and the red skin on its crown
			float rise = mp.y - NECK_CRANE.x;
			float back = mp.z - (NECK_CRANE.y - rise * 0.34);
			c = mix(c, vec3(0.92, 0.91, 0.88), smoothstep(0.004, 0.012, back) * smoothstep(0.16, 0.22, rise) * smoothstep(0.47, 0.42, rise));
			c = mix(c, vec3(0.62, 0.08, 0.06), smoothstep(0.468, 0.478, rise));
		} else {
			// a heron: the black stripe from the eye back to its plume, and the
			// streaks down the front of its neck
			float rise = mp.y - NECK_HERON.x;
			c = mix(c, vec3(0.06, 0.06, 0.07), smoothstep(0.405, 0.415, rise) * smoothstep(-0.42, -0.39, mp.z));
			c = mix(c, vec3(0.12, 0.12, 0.15), smoothstep(0.014, 0.006, abs(mp.x)) * smoothstep(-0.2, -0.6, mnz) * smoothstep(0.04, 0.1, rise) * smoothstep(0.32, 0.26, rise) * 0.8);
		}
	}
	// (clamped: with MSAA a pixel a sliver of a triangle only partly covers is
	// shaded at its middle, outside the triangle, where the colour runs past its
	// range - and a power of a negative number is NaN, a black blot spreading)
	// feathers: a soft mottle, and a sheen at the edge where they catch the light
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(lp) * 0.6 + vnoise(lp * 2.7) * 0.4;
	}
	ALBEDO = pow(clamp(c, 0.0, 1.0), vec3(2.2)) * (0.88 + 0.24 * n);
	if (skin.z > -0.5) {
		ALBEDO = texture(skins, skin).rgb;
	}
	ROUGHNESS = 0.7;
	SPECULAR = 0.35;
	RIM = 0.3;
	RIM_TINT = 0.5;
}
