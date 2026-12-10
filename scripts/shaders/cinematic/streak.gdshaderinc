
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Pass {
	float stride;
	float hot;
	float pad1;
	float pad2;
} pc;

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 texel = 1.0 / P.size.zw;
	vec2 uv = (vec2(q) + 0.5) * texel;
	vec3 sum = vec3(0.0);
	float wsum = 0.0;
	for (int i = -3; i <= 3; i++) {
		float w = pow(0.983, abs(float(i)) * pc.stride);
		vec3 c = textureLod(src_tex, uv + vec2(float(i) * pc.stride * texel.x, 0.0), 0.0).rgb;
		if (pc.hot > 0.5) {
			c *= smoothstep(P.lens.w * 2.0, P.lens.w * 6.0, luma(c) * P.tone.z);
		}
		sum += c * w;
		wsum += w;
	}
	imageStore(dst_img, q, vec4(sum / wsum, 1.0));
}
