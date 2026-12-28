
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D src_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;
layout(push_constant, std430) uniform Pass {
	vec2 dir;
	vec2 pad;
} pc;

float weight(float texels) {
	return exp(-texels * texels / 162.0);
}

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 texel = 1.0 / P.size.zw;
	vec2 uv = (vec2(q) + 0.5) * texel;
	vec3 sum = textureLod(src_tex, uv, 0.0).rgb;
	float wsum = 1.0;
	// Every texel counts once by its own weight, two to a tap (set between them
	// by their weights). Taps a step and a half apart took some texels whole and
	// others by halves, and the ghosts of a small light came out striped.
	for (int i = 1; i < 18; i += 2) {
		float w0 = weight(float(i));
		float w1 = weight(float(i + 1));
		float w = w0 + w1;
		vec2 at = pc.dir * texel * (float(i) + w1 / w);
		sum += (textureLod(src_tex, uv + at, 0.0).rgb + textureLod(src_tex, uv - at, 0.0).rgb) * w;
		wsum += 2.0 * w;
	}
	imageStore(dst_img, q, vec4(sum / wsum, 1.0));
}
