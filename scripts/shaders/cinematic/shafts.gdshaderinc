
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D mask_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D shaft_img;

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 uv = (vec2(q) + 0.5) / P.size.zw;
	const int N = 56;
	vec2 delta = (P.sun.xy - uv) * (0.94 / float(N));
	vec2 s = uv + delta * ign(vec2(q));
	float fall = 1.0;
	float acc = 0.0;
	for (int i = 0; i < N; i++) {
		acc += textureLod(mask_tex, s, 0.0).r * fall;
		fall *= 0.955;
		s += delta;
	}
	vec3 col = P.sun_col.rgb * (acc * 0.5 / float(N)) * P.sun_col.w * P.sun.z / max(P.tone.z, 1e-3);
	imageStore(shaft_img, q, vec4(col, 1.0));
}
