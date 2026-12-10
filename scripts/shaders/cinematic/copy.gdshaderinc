
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 1) uniform restrict readonly image2D src_img;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D dst_img;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(P.size.x) || p.y >= int(P.size.y)) {
		return;
	}
	imageStore(dst_img, p, imageLoad(src_img, p));
}
