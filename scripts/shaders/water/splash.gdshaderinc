
shader_type canvas_item;
render_mode blend_add, unshaded;

global uniform float water_time;
uniform sampler2D detail_tex : filter_linear_mipmap, repeat_enable;
uniform float texel = 0.25;  // a texel of the layer (m)

varying vec4 fp;

void vertex() {
	fp = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 q = UV * 2.0 - 1.0;
	float r = length(q);
	float since = water_time - fp.x;
	if (r >= 1.0 || fp.y <= 0.0 || since < 0.0 || since >= fp.y) {
		discard;
	}
	float u = since / fp.y;
	float seed = fract(fp.z) * 11.0;
	float wob = texture(detail_tex, q * 0.3 + seed).r - 0.5;
	float amt;
	float aer;
	float h;
	if (fp.z < 1.0) {
		// a ring running outward and breaking up, foam where the column fell
		// back; and the ripples it sends out, a train of them behind its front
		float rr = 0.25 + 0.68 * (1.0 - pow(1.0 - u, 2.2));
		float band = 1.0 - smoothstep(0.0, 0.1 + 0.22 * u, abs(r + wob * 0.45 - rr));
		float mid = (1.0 - smoothstep(0.0, 0.22 + 0.35 * u, r + wob * 0.3)) * (1.0 - u);
		amt = min(band * 0.8 + mid * 0.8, 0.85) * pow(1.0 - u, 1.3);
		aer = mid * 0.7;
		float d = rr - (r + wob * 0.12);
		// (ripples finer than the layer can draw are left out, not drawn as noise)
		float fine = smoothstep(2.5, 5.0, 0.29 * fp.w / texel);
		h = clamp(0.07 * fp.w, 0.03, 0.34) * sin(d * 21.7) * smoothstep(-0.07, 0.0, d) * exp(-d * 4.5) * pow(1.0 - u, 1.2) * fine;
	} else {
		// boiling up white and spreading, breaking into islands as it goes
		float edge = 1.0 - smoothstep(0.35 + 0.3 * u, 0.95, r + wob * 0.5);
		amt = edge * (1.0 - u) * (1.0 - u * 0.5) * 0.78 * smoothstep(0.0, 0.04, u);
		aer = edge * (1.0 - u) * 0.8;
		float heave = texture(detail_tex, q * 0.8 + seed + water_time * 0.04).r - 0.5;
		h = heave * clamp(0.05 * fp.w, 0.03, 0.3) * edge * (1.0 - u) * smoothstep(2.0, 4.0, 0.5 * fp.w / texel);
	}
	COLOR = vec4(vec3(h, amt, aer) * smoothstep(1.0, 0.75, r), 1.0);
}
