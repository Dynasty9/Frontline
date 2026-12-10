
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D gbuf_tex;
layout(set = 0, binding = 2) uniform sampler2D hist_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D filt_img;

void main() {
	ivec2 h = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(P.size.zw);
	if (h.x >= hs.x || h.y >= hs.y) {
		return;
	}
	vec4 g = texelFetch(gbuf_tex, h, 0);
	if (g.w <= 0.0) {
		imageStore(filt_img, h, vec4(0.0));
		return;
	}
	vec4 c0 = texelFetch(hist_tex, h, 0);
	// a pixel with little history yet is noisier: blur it wider
	float reach = c0.a < 4.0 ? 2.0 : 1.0;
	vec3 sum = c0.rgb;
	float wsum = 1.0;
	for (int y = -2; y <= 2; y++) {
		for (int x = -2; x <= 2; x++) {
			if (x == 0 && y == 0) {
				continue;
			}
			ivec2 o = clamp(h + ivec2(vec2(x, y) * reach), ivec2(0), hs - 1);
			vec4 og = texelFetch(gbuf_tex, o, 0);
			if (og.w <= 0.0) {
				continue;
			}
			float wz = exp(-abs(og.w - g.w) / (g.w * 0.02 + 0.02));
			float wnorm = pow(clamp(dot(og.xyz, g.xyz), 0.0, 1.0), 16.0);
			float ws = exp(-float(x * x + y * y) / 4.5);
			float w = wz * wnorm * ws;
			sum += texelFetch(hist_tex, o, 0).rgb * w;
			wsum += w;
		}
	}
	imageStore(filt_img, h, vec4(clean(sum / wsum), c0.a));
}
