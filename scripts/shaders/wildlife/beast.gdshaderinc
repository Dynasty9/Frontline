
shader_type spatial;
render_mode cull_disabled;

// deer, coyote, black bear, a village dog, a tabby cat (sRGB; the dog and the cat on the coyote's frame, see Pet): back, belly, legs, dark (nose, hooves, eyes), muzzle (and antler), white
const vec3 PAL[30] = {
	vec3(0.45, 0.36, 0.27), vec3(0.72, 0.64, 0.54), vec3(0.44, 0.35, 0.27), vec3(0.06, 0.05, 0.045), vec3(0.62, 0.56, 0.47), vec3(0.93, 0.92, 0.89),
	vec3(0.5, 0.46, 0.4), vec3(0.82, 0.77, 0.69), vec3(0.6, 0.51, 0.41), vec3(0.08, 0.07, 0.065), vec3(0.72, 0.6, 0.45), vec3(0.9, 0.88, 0.84),
	vec3(0.31, 0.25, 0.2), vec3(0.2, 0.165, 0.135), vec3(0.17, 0.14, 0.115), vec3(0.05, 0.045, 0.04), vec3(0.47, 0.39, 0.31), vec3(0.85, 0.83, 0.8),
	vec3(0.36, 0.26, 0.16), vec3(0.7, 0.58, 0.42), vec3(0.4, 0.3, 0.2), vec3(0.05, 0.045, 0.04), vec3(0.22, 0.17, 0.12), vec3(0.92, 0.9, 0.86),
	vec3(0.42, 0.4, 0.38), vec3(0.78, 0.75, 0.7), vec3(0.45, 0.43, 0.4), vec3(0.07, 0.07, 0.07), vec3(0.8, 0.76, 0.72), vec3(0.95, 0.94, 0.92)
};
// where each one's legs hang from (y, z): fore, hind
const vec2 HIP[10] = {vec2(0.78, -0.42), vec2(0.8, 0.38), vec2(0.47, -0.27), vec2(0.47, 0.25), vec2(0.55, -0.38), vec2(0.58, 0.36),
	vec2(0.47, -0.27), vec2(0.47, 0.25), vec2(0.47, -0.27), vec2(0.47, 0.25)};
// where the neck bends from (y, z), and how far it comes down (rad)
const vec3 NECK[5] = {vec3(0.88, -0.5, 1.85), vec3(0.52, -0.3, 1.45), vec3(0.66, -0.55, 1.2), vec3(0.52, -0.3, 1.45), vec3(0.52, -0.3, 1.45)};
// where the tail hinges (y, z), and how far it comes up at the gallop
const vec3 TAIL[5] = {vec3(0.88, 0.56, 1.5), vec3(0.49, 0.37, 0.9), vec3(0.6, 0.6, 0.0), vec3(0.49, 0.37, 1.3), vec3(0.49, 0.37, 1.6)};
// each leg's place in the stride (fore left, fore right, hind left, hind right):
// walking (one foot after another round the body), trotting (diagonal pairs), galloping
const float OFF[12] = {0.25, 0.75, 0.0, 0.5, 0.0, 0.5, 0.5, 0.0, 0.5, 0.58, 0.0, 0.08};
// how far the body rears back on its hind legs, up all the way (matches the script)
const float RISE = 1.2;
// how coarse the coat's grain is (per metre): a deer's short summer coat, a coyote's, a bear's shaggy one
const float GRAIN[5] = {55.0, 45.0, 26.0, 50.0, 70.0};

// the level of detail this material draws (2 near: fur and feathers' grain and
// markings; 1 further: markings, no grain; 0 far: plain colours)
uniform int detail = 2;

varying vec3 col;
varying vec3 lp;  // where on the body, as modelled (for the coat's grain)
varying float low;
varying float fur;

vec2 turn(vec2 yz, vec2 piv, float a) {
	vec2 d = yz - piv;
	float c = cos(a);
	float s = sin(a);
	return piv + vec2(d.x * c - d.y * s, d.x * s + d.y * c);
}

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
	float g8 = INSTANCE_CUSTOM.g * 8.0;
	int sp = clamp(int(floor(g8 + 0.01)), 0, 4);
	// (the tenth past the species: a bear up on its hind legs, or a deer that's a buck)
	float extra = clamp((g8 - float(sp)) * 1.25, 0.0, 1.0);
	float rise = sp == 2 ? extra : 0.0;
	int gait = clamp(int(floor(INSTANCE_CUSTOM.a * 0.5 + 0.001)), 0, 2);
	float head = clamp(INSTANCE_CUSTOM.a - float(gait) * 2.0, 0.0, 1.0);
	float amp = INSTANCE_CUSTOM.b;
	lp = VERTEX;
	low = smoothstep(0.0, HIP[sp * 2].x, VERTEX.y);
	int part = clamp(int(UV2.y * 8.0 + 0.5), 0, 5);
	// countershaded: dark along the back, shading to the pale belly round the flanks
	if (part <= 1) {
		col = mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.6, 0.3, NORMAL.y));
		col *= mix(1.0, 0.86, smoothstep(0.8, 1.0, NORMAL.y));
	} else if (part == 2) {
		// a leg is the coat where it leaves the body, darkening down to the foot
		col = mix(mix(PAL[sp * 6 + 1], PAL[sp * 6], smoothstep(-0.6, 0.3, NORMAL.y)), PAL[sp * 6 + 2], smoothstep(0.1, 0.65, UV.y));
	} else {
		col = PAL[sp * 6 + part];
	}
	// (hooves and claws are hard and dark, but a bear's paw is fur all round)
	fur = part == 3 && (UV.x < 0.5 || sp == 0) ? 0.0 : 1.0;
	if (UV.x > 0.5) {
		// a leg swings from the hip; the foot comes up and tucks under as it goes forward
		int leg = clamp(int(UV.x - 0.5), 0, 3);
		vec2 hip = HIP[sp * 2 + (leg < 2 ? 0 : 1)];
		float ph = (INSTANCE_CUSTOM.r + OFF[gait * 4 + leg]) * TAU;
		// (reared up, the hind legs stay straight under it and the forelegs hang)
		float a = amp * sin(ph) - rise * RISE * (leg < 2 ? 0.7 : 1.0);
		VERTEX.yz = turn(VERTEX.yz, hip, a);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a);
		float lift = max(0.0, cos(ph)) * amp * UV.y * hip.x;
		VERTEX.y += lift * 0.55;
		VERTEX.z += lift * 0.3;
	} else if (UV.x < -1.5) {
		// antlers: a buck's (a doe has none, so they're folded away inside the head)
		if (extra < 0.5) {
			VERTEX = vec3(0.0, 1.26, -0.86);
		}
		fur = 0.0;
	} else if (UV.x < -0.5) {
		// the tail, up at the gallop (a deer's white flag)
		vec3 tl = TAIL[sp];
		float up = gait == 2 ? tl.z : (gait == 1 ? tl.z * 0.25 : 0.0);
		VERTEX.yz = turn(VERTEX.yz, tl.xy, -up);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), -up);
	}
	if (UV2.x > 0.5) {
		// the neck and head come down to graze (and stay level when it rears up)
		vec3 nk = NECK[sp];
		float a = -head * nk.z - rise * RISE * 0.8;
		VERTEX.yz = turn(VERTEX.yz, nk.xy, a);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a);
	}
	lp *= GRAIN[sp];
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// the coat's grain: fine, a little longer along the body than across it
	float n = 0.5;
	if (detail >= 2) {
		n = vnoise(vec3(lp.x, lp.y, lp.z * 0.45)) * 0.6 + vnoise(lp * 2.3) * 0.4;
	}
	float grain = mix(1.0, 0.84 + 0.3 * n, fur);
	// (clamped: see the bird shader) a little darker low down, under the body and down the legs
	ALBEDO = pow(clamp(col, 0.0, 1.0), vec3(2.2)) * grain * mix(0.62, 1.0, clamp(low, 0.0, 1.0));
	ROUGHNESS = mix(0.6, 0.88, fur);
	SPECULAR = mix(0.3, 0.22, fur);
	// fur catches the light at the edge of the body
	RIM = 0.45 * fur;
	RIM_TINT = 0.6;
}
