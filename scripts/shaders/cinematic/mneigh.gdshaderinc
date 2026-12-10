
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D tile_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D neigh_img;

void main() {
	ivec2 t = ivec2(gl_GlobalInvocationID.xy);
	ivec2 tiles = (ivec2(P.size.xy) + 31) / 32;
	if (t.x >= tiles.x || t.y >= tiles.y) {
		return;
	}
	vec2 best = vec2(0.0);
	float bl = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 b = texelFetch(tile_tex, clamp(t + ivec2(x, y), ivec2(0), tiles - 1), 0).xy;
			float l = dot(b, b);
			if (l > bl) {
				bl = l;
				best = b;
			}
		}
	}
	imageStore(neigh_img, t, vec4(best, 0.0, 0.0));
}
