
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D color_tex;
layout(set = 0, binding = 2) uniform sampler2D mvel_tex;
layout(set = 0, binding = 3) uniform sampler2D neigh_tex;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D out_img;

float cone(float dist, float len) {
	return clamp(1.0 - dist / len, 0.0, 1.0);
}

// Averaged as the eye sees them, not as raw light: a gun's flash, hundreds of
// times brighter than what's round it, filled every pixel whose smear only
// brushed it, and stood there as a white box a tile across.
vec3 seen(vec3 c) {
	c = clean(c) * P.tone.z;
	return c / (1.0 + c);
}

vec3 light(vec3 s) {
	return s / max(vec3(1.0) - s, vec3(1e-3)) / P.tone.z;
}

float cylinder(float dist, float len) {
	return 1.0 - smoothstep(0.95 * len, 1.05 * len, dist);
}

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(P.size.x) || p.y >= int(P.size.y)) {
		return;
	}
	vec4 c0 = texelFetch(color_tex, p, 0);
	vec4 mc = texelFetch(mvel_tex, p, 0);
	if (P.film.w > 5.5) {
		// debug views: 6 each pixel's blur (px / 16), 7 the velocity check (see mvel)
		imageStore(out_img, p, vec4(abs(mc.xy) / (P.film.w > 6.5 ? 0.02 * P.size.y : 16.0), 0.02, c0.a));
		return;
	}
	// (the tile is looked up a little to one side or the other, so that one's edge
	// against the next doesn't show as a line)
	vec2 aside = vec2(ign(vec2(p) + 17.0), ign(vec2(p.yx) + 41.0)) - 0.5;
	ivec2 tile = clamp(ivec2(vec2(p) + aside * 20.0), ivec2(0), ivec2(P.size.xy) - 1) / 32;
	vec2 vn = texelFetch(neigh_tex, tile, 0).xy;
	float ln = length(vn);
	if (ln < 0.5) {
		imageStore(out_img, p, c0);
		return;
	}
	ivec2 m = ivec2(P.size.xy) - 1;
	float lc = max(length(mc.xy), 0.5);
	float zc = mc.z;
	// what counts as the same surface: a little depth, more far off
	float extent = max(0.25, zc * 0.02);
	float wsum = 1.0 / lc;
	vec3 sum = seen(c0.rgb) * wsum;
	const int S = 14;
	float j = ign(vec2(p)) - 0.5;
	for (int i = 0; i < S; i++) {
		float t = (float(i) + 0.5 + j) / float(S) * 2.0 - 1.0;
		ivec2 sp = clamp(ivec2(vec2(p) + 0.5 + vn * t), ivec2(0), m);
		vec4 ms = texelFetch(mvel_tex, sp, 0);
		float ls = max(length(ms.xy), 0.5);
		float dist = abs(t) * ln;
		// a sample in front smears over this pixel by its own blur; this pixel, if
		// in front, smears over what's behind it by this one's; and two moving
		// together blend
		float in_front = clamp(1.0 - (ms.z - zc) / extent, 0.0, 1.0);
		float behind = clamp(1.0 - (zc - ms.z) / extent, 0.0, 1.0);
		float w = in_front * cone(dist, ls) + behind * cone(dist, lc) + cylinder(dist, ls) * cylinder(dist, lc) * 2.0;
		sum += seen(texelFetch(color_tex, sp, 0).rgb) * w;
		wsum += w;
	}
	imageStore(out_img, p, vec4(light(sum / wsum), c0.a));
}
