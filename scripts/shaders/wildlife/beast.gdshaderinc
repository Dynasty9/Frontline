
shader_type spatial;
render_mode cull_disabled;

// Deer, coyotes, bears, and the village's dogs and cats: a modelled animal with
// its coat painted on (PaintedBeasts), its corners told by their second UV what
// moves them:
//   x   which leg (0 to 3: fore left, fore right, hind left, hind right) plus
//       how far it goes along with it (0.1 to 0.9)
//   y   how far it goes with the neck (0 to 1) and then the head (1 to 2) or,
//       below 0, with the tail; antlers 3
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
// where its joints are (y, z), each species' own (tools/generated/animals.json)
uniform vec4 hips;  // the legs hang from: fore, hind
uniform vec4 knees;  // fore knees, hocks
uniform vec2 neck;
uniform vec2 poll;  // the head on the neck
uniform vec2 tail;
// how far the neck comes down to graze and the head nods back up (rad), how far
// the neck stretches down doing it (m), how far the tail comes up at the gallop
uniform vec4 bends;
// what the tenth past the species in its custom data is: 1 whether he has
// antlers (a deer), 2 how far up on its hind legs (a bear)
uniform int extra_is = 0;
// how coarse the coat's grain is (per metre)
uniform float grain = 50.0;
// the level of detail this material draws (2 near: the coat's grain)
uniform int detail = 2;

// each leg's place in the stride (fore left, fore right, hind left, hind right):
// walking (one foot after another round the body), trotting (diagonal pairs), galloping
const float OFF[12] = {0.25, 0.75, 0.0, 0.5, 0.0, 0.5, 0.5, 0.0, 0.5, 0.58, 0.0, 0.08};
// how far the body rears back on its hind legs, up all the way (matches the script)
const float RISE = 1.2;
// the pictures are of animals in a studio's light: how much darker their coats are
const float TONE = 0.55;

varying vec3 lp;  // where on the body, as modelled (for the coat's grain)
varying float low;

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
	float extra = clamp((g8 - floor(g8 + 0.01)) * 1.25, 0.0, 1.0);
	float rise = extra_is == 2 ? extra * RISE : 0.0;
	int gait = clamp(int(floor(INSTANCE_CUSTOM.a * 0.5 + 0.001)), 0, 2);
	float head = clamp(INSTANCE_CUSTOM.a - float(gait) * 2.0, 0.0, 1.0);
	float amp = INSTANCE_CUSTOM.b;
	lp = VERTEX * grain;
	low = smoothstep(0.0, hips.x, VERTEX.y);
	int leg = clamp(int(floor(UV2.x)), 0, 3);
	float along = clamp((UV2.x - float(leg) - 0.1) / 0.8, 0.0, 1.0);
	if (along > 0.001) {
		// a leg swings from the hip, and as it goes forward it bends at the knee
		// (or the hock) to bring the foot through clear of the ground
		bool fore = leg < 2;
		vec2 hip = fore ? hips.xy : hips.zw;
		vec2 knee = fore ? knees.xy : knees.zw;
		float ph = (INSTANCE_CUSTOM.r + OFF[gait * 4 + leg]) * TAU;
		float bend = -max(0.0, cos(ph)) * amp * (fore ? 1.5 : 1.0) * smoothstep(knee.x + 0.05 * hip.x, knee.x - 0.1 * hip.x, VERTEX.y);
		// (reared up, the hind legs stay straight under it and the forelegs hang)
		float a = (amp * sin(ph) - rise * (fore ? 0.7 : 1.0)) * along;
		VERTEX.yz = turn(turn(VERTEX.yz, knee, bend), hip, a);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a + bend);
	}
	if (UV2.y < 0.0) {
		// the tail, up at the gallop (a deer's white flag)
		float up = bends.w * UV2.y * (gait == 2 ? 1.0 : (gait == 1 ? 0.25 : 0.0));
		VERTEX.yz = turn(VERTEX.yz, tail, up);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), up);
	} else if (UV2.y > 0.0) {
		// the neck and head come down to graze (and stay level when it rears up)
		if (UV2.y > 2.5 && (extra_is != 1 || extra < 0.5)) {
			// (a doe has no antlers: they're folded away inside the head)
			VERTEX = vec3(0.0, poll);
		}
		float n = min(UV2.y, 1.0);
		float nod = head * bends.y * clamp(UV2.y - 1.0, 0.0, 1.0);
		float a = -(head * bends.x + rise * 0.8) * n;
		VERTEX.yz = turn(turn(VERTEX.yz, poll, nod), neck, a) - head * n * n * bends.z * vec2(1.0, 0.7);
		NORMAL.yz = turn(NORMAL.yz, vec2(0.0), a + nod);
	}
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
	// (a little darker low down, under the body and down the legs)
	vec3 coat = texture(skin, UV).rgb;
	coat = mix(vec3(dot(coat, vec3(0.3, 0.5, 0.2))), coat, 0.82);
	ALBEDO = coat * TONE * (0.9 + 0.2 * n) * mix(0.72, 1.0, clamp(low, 0.0, 1.0));
	ROUGHNESS = 0.88;
	SPECULAR = 0.22;
	// fur catches the light at the edge of the body
	RIM = 0.35;
	RIM_TINT = 0.6;
}
