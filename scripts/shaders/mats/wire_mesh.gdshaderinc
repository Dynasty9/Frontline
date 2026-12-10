
shader_type spatial;
render_mode cull_disabled;
instance uniform vec4 tint : source_color = vec4(0.58, 0.59, 0.58, 1.0);
uniform bool use_vcolor = false;
uniform bool welded = false;
// CLOUD_SHADOW
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
// How much of a pixel the wires at every whole x cover, `duty` the wire's
// share of the spacing: sharp lines up close, their average once they're
// finer than a pixel (so a run of fence doesn't shimmer into moire).
float wires(float x, float duty) {
	float fw = max(fwidth(x), 1e-5);
	float d = abs(fract(x + 0.5) - 0.5);
	float sharp = 1.0 - smoothstep(duty * 0.5 - fw * 0.5, duty * 0.5 + fw * 0.5, d);
	// (the far average is drawn heavier than the wire's true share: a run of
	// chain-link reads at range as a grey veil, the light caught on every wire)
	return mix(sharp, min(1.0, duty * 2.6), smoothstep(0.18, 0.5, fw));
}
void fragment() {
	vec3 along = cross(vec3(0.0, 1.0, 0.0), wn);
	along = length(along) > 0.01 ? normalize(along) : vec3(1.0, 0.0, 0.0);
	float u = dot(wp, along);
	float v = wp.y;
	float cover;
	if (welded) {
		// 4 mm wire welded on a 75 x 225 mm grid
		cover = max(wires(u / 0.075, 0.06), wires(v / 0.225, 0.02));
	} else {
		// 50 mm diamonds of 3 mm wire (drawn a little heavy to read at range)
		float a = wires((u + v) / 0.0707, 0.085);
		float b = wires((u - v) / 0.0707, 0.085);
		cover = a + b - a * b;
	}
	if (cover < 0.01) { discard; }
	vec3 c = use_vcolor ? COLOR.rgb : tint.rgb;
	if (OUTPUT_IS_SRGB) { c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
	ALBEDO = c;
	if (OUTPUT_IS_SRGB) { ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO)); }
	ALPHA = clamp(cover, 0.0, 1.0);
	METALLIC = 0.55;
	ROUGHNESS = 0.5;
	// CLOUD_FRAGMENT cloud_sun(wp)
}
