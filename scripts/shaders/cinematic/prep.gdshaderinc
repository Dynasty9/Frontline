
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D color_tex;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D bright_img;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D mask_img;

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 px = 1.0 / P.size.xy;
	vec2 uv = (vec2(q) * 4.0 + 2.0) * px;
	// four bilinear taps, each the mean of a 2 x 2 block: the 4 x 4 block under this texel
	vec3 c0 = clean(textureLod(color_tex, uv + vec2(-px.x, -px.y), 0.0).rgb);
	vec3 c1 = clean(textureLod(color_tex, uv + vec2(px.x, -px.y), 0.0).rgb);
	vec3 c2 = clean(textureLod(color_tex, uv + vec2(-px.x, px.y), 0.0).rgb);
	vec3 c3 = clean(textureLod(color_tex, uv + vec2(px.x, px.y), 0.0).rgb);
	float e = P.tone.z;
	float w0 = 1.0 / (1.0 + luma(c0) * e);
	float w1 = 1.0 / (1.0 + luma(c1) * e);
	float w2 = 1.0 / (1.0 + luma(c2) * e);
	float w3 = 1.0 / (1.0 + luma(c3) * e);
	vec3 c = (c0 * w0 + c1 * w1 + c2 * w2 + c3 * w3) / (w0 + w1 + w2 + w3);
	vec3 m = (c0 + c1 + c2 + c3) * 0.25;
	float ll = log2(clamp(luma(m) * e, 1e-4, 6e4));
	// soft-kneed threshold: only light well past white flares the lens
	float le = luma(c) * e;
	float t = P.lens.w;
	float knee = t * 0.5;
	float soft = clamp(le - t + knee, 0.0, 2.0 * knee);
	soft = soft * soft / (4.0 * knee + 1e-5);
	vec3 b = c * (max(soft, le - t) / max(le, 1e-5));
	b = min(b, vec3(48.0 / e));
	if (any(isnan(b))) {
		b = vec3(0.0);
	}
	imageStore(bright_img, q, vec4(b, ll));
	if (P.flags.x > 0.5) {
		// open sky (nothing drawn there: reversed depth reads 0) near the sun
		ivec2 f = q * 4;
		ivec2 fm = ivec2(P.size.xy) - 1;
		float sky = step(texelFetch(depth_tex, min(f + ivec2(1, 1), fm), 0).r, 1e-7)
			+ step(texelFetch(depth_tex, min(f + ivec2(3, 1), fm), 0).r, 1e-7)
			+ step(texelFetch(depth_tex, min(f + ivec2(1, 3), fm), 0).r, 1e-7)
			+ step(texelFetch(depth_tex, min(f + ivec2(3, 3), fm), 0).r, 1e-7);
		vec2 d = (uv - P.sun.xy) * vec2(P.sun.w, 1.0);
		float near_sun = 1.0 - smoothstep(0.0, 0.38, length(d));
		imageStore(mask_img, q, vec4(sky * 0.25 * near_sun * near_sun * min(luma(m) * e, 3.0)));
	}
}
