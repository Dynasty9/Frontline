// A vehicle burnt out, laid over its own paint (as material_overlay): the fire
// spreads from where it took hold (source_world) as far as `extent`. Inside
// it the paint is gone: mostly black char and heat-dulled steel; round the
// heart of the fire, where it burnt hottest, the paint has burnt to a pale
// grey film in ragged sheets; bare steel rusting in streaks down the sides;
// soot run down from the hatches and grilles; ash drifted on the tops. At the
// edge of the fire the paint is blistered brown, and a few islands of it
// survive in the char. While it burns, the steel round the heart of the fire
// glows red hot and the cracks in the char brighter (`glow`).
shader_type spatial;
render_mode depth_draw_never;
uniform vec3 source_world;
uniform float extent;
uniform float glow = 0.0;
varying vec3 p;
varying vec3 n;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash(vec3 q) {
	q = fract(q * 0.3183099 + vec3(0.1, 0.17, 0.13));
	q *= 17.0;
	return fract(q.x * q.y * q.z * (q.x + q.y + q.z));
}

float vnoise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 x) {
	return vnoise(x) * 0.55 + vnoise(x * 2.03 + 7.1) * 0.3 + vnoise(x * 4.11 + 3.3) * 0.15;
}

void fragment() {
	// warped, so the burn lies in ragged sheets and runs rather than the round
	// blobs of a camouflage scheme
	vec3 w = p + vec3(vnoise(p * 0.7) - 0.5, (vnoise(p * 0.7 + 31.0) - 0.5) * 0.5, vnoise(p * 0.7 + 17.0) - 0.5) * 2.2;
	float big = fbm(w * 0.5);
	float mid = fbm(w * 1.9 + 11.0);
	float fine = vnoise(p * 9.0);
	float grain = vnoise(p * 33.0);
	// how far the fire reached: a ragged front, not a circle
	float border = length((p - source_world) * vec3(1.0, 0.74, 1.0)) + (big - 0.5) * extent * 0.3;
	float burnt = 1.0 - smoothstep(extent * 0.8, extent * 1.05, border);
	// a few islands of paint survive in the char
	burnt *= 1.0 - smoothstep(0.78, 0.86, mid) * 0.85;
	// and smoke has blackened what paint is left, well past the fire's edge:
	// clean sand paint between the char looked like a leopard's spots
	float smoked = 1.0 - smoothstep(extent * 0.95, extent * 1.7, border);
	if (max(burnt, smoked) < 0.02) { discard; }
	float up = clamp(n.y, 0.0, 1.0);
	float side = 1.0 - abs(n.y);
	// rust and soot run down the plates: noise drawn out along the vertical
	float streak = vnoise(vec3(w.x * 3.1, p.y * 0.42, w.z * 3.1) + 3.0) * 0.7 + mid * 0.3;
	// how near the heart of the fire, where it burnt hottest (ragged too)
	float heart = extent * 0.7;
	float hot = 1.0 - smoothstep(heart * 0.1, heart * 0.75, length(p - source_world) + (big - 0.5) * heart * 0.45);
	vec3 charred = vec3(0.021, 0.019, 0.017) * (0.72 + 0.4 * fine + 0.2 * grain);
	vec3 steel = vec3(0.046, 0.038, 0.032) * (0.8 + 0.3 * fine + 0.15 * grain);  // bare steel the heat has dulled
	vec3 film = mix(vec3(0.075, 0.071, 0.066), vec3(0.15, 0.144, 0.134), smoothstep(0.25, 0.85, fine * 0.6 + grain * 0.4)) * 0.6;
	vec3 rust = mix(vec3(0.055, 0.028, 0.015), vec3(0.105, 0.048, 0.022), mid) * (0.85 + 0.3 * fine);
	vec3 ash = vec3(0.12, 0.116, 0.11) * (0.8 + 0.4 * fine);
	vec3 c = mix(charred, steel, smoothstep(0.42, 0.66, big));
	// where it burnt hottest the paint is a pale grey film, in sheets
	float filmed = smoothstep(0.48, 0.64, big * 0.55 + mid * 0.45) * hot * (0.5 + 0.5 * up);
	c = mix(c, film, filmed * 0.6);
	// the bare steel rusts in runs down the sides, less on the tops
	float rusted = smoothstep(0.56, 0.76, mid * 0.5 + streak * 0.5) * (0.25 + 0.75 * side) * (1.0 - filmed);
	c = mix(c, rust, rusted * 0.85 * smoothstep(0.35, 0.75, burnt));
	// soot streaked down from the hatches and grilles
	c *= 1.0 - smoothstep(0.6, 0.82, streak) * side * 0.45;
	// ash settles on what faces up, in drifts
	c = mix(c, ash, smoothstep(0.6, 0.82, fine * 0.25 + mid * 0.75) * up * up * 0.6);
	// blistered, browned paint at the edge of the fire
	float edge = smoothstep(0.02, 0.3, burnt) * (1.0 - smoothstep(0.3, 0.75, burnt));
	c = mix(c, vec3(0.085, 0.055, 0.034) * (0.8 + 0.4 * fine), edge * 0.7);
	c = mix(vec3(0.04, 0.034, 0.028) * (0.7 + 0.6 * fine), c, smoothstep(0.05, 0.6, burnt));
	ALBEDO = c;
	ROUGHNESS = mix(0.86, 1.0, max(filmed, up * 0.5)) - rusted * 0.06;
	SPECULAR = 0.12;
	// While it burns the steel round the heart of the fire is red hot: the
	// thin plates and the edges glow a dull blood red in broad patches that
	// breathe as the flames shift, orange where it's hottest, and the cracks
	// in the char burn brighter still, yellow at the heart. Steel glows from
	// some 500 C, and a fire fed by fuel and ammunition inside a hull runs far
	// hotter; it fades back to black as the fire dies (`glow`).
	float heat = 1.0 - smoothstep(heart * 0.08, heart * 0.38, length(p - source_world) + (big - 0.5) * heart * 0.3);
	float breathe = vnoise(p * 1.3 + vec3(TIME * 0.35, -TIME * 0.5, TIME * 0.27));
	float temp = clamp(heat * glow * (0.55 + 0.6 * breathe), 0.0, 1.0);
	// (a slow swell of heat across the plates: any sharper, the glow was a coat of orange spots)
	float plate = smoothstep(0.35, 1.0, big * 0.5 + fine * 0.3 + breathe * 0.4) * (0.4 + 0.6 * up) * burnt;
	float crack = 1.0 - smoothstep(0.0, 0.016, abs(vnoise(p * 5.3 + 5.0) - 0.5));
	crack *= smoothstep(0.58, 0.8, mid) * (0.35 + 0.65 * up);
	vec3 body = mix(vec3(0.45, 0.025, 0.004), vec3(1.0, 0.2, 0.02), smoothstep(0.3, 0.9, temp));
	vec3 core = mix(vec3(1.0, 0.25, 0.03), vec3(1.0, 0.62, 0.22), smoothstep(0.5, 1.0, temp));
	float flick = 0.65 + 0.35 * sin(TIME * 3.3 + p.x * 2.1 + p.z * 1.7 + mid * 8.0);
	EMISSION = body * plate * temp * temp * 0.4 + core * crack * temp * 2.6 * flick;
	ALPHA = max(clamp(burnt * 1.15, 0.0, 1.0), smoked * 0.8);
}
