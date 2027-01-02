shader_type spatial;
// The coated glass of a holographic or a red dot sight, a hand's breadth from
// the eye. What's seen through it is a shade cooler and darker than beside it:
// the coating that throws the lit mark back at him keeps a little of the red.
// A faint film of the bright sky behind him lies across it and slides as it
// turns, the more of it the more aslant it's seen, and amber and blue gather at
// the edge, where the coating thins. The sun itself is kept off it: one glint
// this near the lens and the whole view is glare.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, specular_disabled;
uniform bool tube = false;  // a round lens, not a window
uniform float wide = 1.0;  // and how wide (its radius, m)
varying vec2 across;

void vertex() {
	across = tube ? VERTEX.xz : UV * 2.0 - 1.0;
}

void fragment() {
	vec3 to_eye = normalize(VIEW);
	float aslant = pow(1.0 - abs(dot(to_eye, normalize(NORMAL))), 3.0);
	vec2 on = tube ? across / wide : across;
	float out_ = tube ? length(on) : max(abs(on.x), abs(on.y));
	float rim = smoothstep(0.62, 1.0, out_);
	// (the film: two soft bands, as of a window or the edge of a cloud behind him)
	float along = on.x * 0.7 - on.y * 0.5 + to_eye.x * 9.0 + to_eye.y * 6.0;
	float film = smoothstep(0.25, 0.6, sin(along * 1.7) * 0.5 + 0.5) * 0.6 + smoothstep(0.55, 0.9, sin(along * 3.1 + 1.0) * 0.5 + 0.5) * 0.4;
	vec3 coat = mix(vec3(0.02, 0.10, 0.13), mix(vec3(0.05, 0.14, 0.38), vec3(0.34, 0.17, 0.05), smoothstep(-0.7, 0.7, on.y * (tube ? 1.0 : -1.0))), rim * rim);
	float sky = 0.035 * film * (0.4 + 0.6 * smoothstep(-0.9, 0.9, -on.y));
	float a = 0.075 + 0.20 * rim * rim + 0.5 * aslant;
	ALBEDO = (coat * a + vec3(0.62, 0.74, 0.90) * sky) / (a + sky);
	METALLIC = 0.0;
	SPECULAR = 0.7;
	ROUGHNESS = 0.06;
	// (its own edge is lost in the frame, which is out of focus round it)
	ALPHA = clamp(a + sky, 0.0, 0.7) * (1.0 - smoothstep(0.90, 1.0, out_));
}
