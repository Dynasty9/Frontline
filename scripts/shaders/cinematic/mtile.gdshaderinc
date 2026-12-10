
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D mvel_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D tile_img;

void main() {
	ivec2 t = ivec2(gl_GlobalInvocationID.xy);
	ivec2 tiles = (ivec2(P.size.xy) + 31) / 32;
	if (t.x >= tiles.x || t.y >= tiles.y) {
		return;
	}
	ivec2 m = ivec2(P.size.xy) - 1;
	vec2 best = vec2(0.0);
	float bl = 0.0;
	// every other pixel: a thin fast thing is still two pixels wide in its own blur
	for (int y = 0; y < 32; y += 2) {
		for (int x = 0; x < 32; x += 2) {
			vec2 b = texelFetch(mvel_tex, min(t * 32 + ivec2(x, y), m), 0).xy;
			float l = dot(b, b);
			if (l > bl) {
				bl = l;
				best = b;
			}
		}
	}
	imageStore(tile_img, t, vec4(best, 0.0, 0.0));
}
