
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Pass {
	vec2 dir;
	float from_alpha;
	float pad;
} pc;

float pick(vec4 s) {
	return pc.from_alpha > 0.5 ? s.a : s.r;
}

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 texel = 1.0 / P.size.zw;
	vec2 uv = (vec2(q) + 0.5) * texel;
	float c = pick(textureLod(src_tex, uv, 0.0));
	float sum = 0.0;
	float wsum = 0.0;
	for (int i = -12; i <= 12; i++) {
		float v = pick(textureLod(src_tex, uv + pc.dir * texel * float(i) * 2.0, 0.0));
		float dv = v - c;
		// spatial sigma 12 texels (about a twentieth of the screen), range sigma about a stop
		float w = exp(-float(i * i) / 72.0) * exp(-dv * dv * 0.5);
		sum += v * w;
		wsum += w;
	}
	imageStore(dst_img, q, vec4(sum / wsum));
}
