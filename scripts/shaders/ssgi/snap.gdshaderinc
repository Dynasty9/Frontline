
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D color_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D opaque_img;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x < int(P.size.x) && p.y < int(P.size.y)) {
		imageStore(opaque_img, p, vec4(clean(texelFetch(color_tex, p, 0).rgb), 1.0));
	}
}
