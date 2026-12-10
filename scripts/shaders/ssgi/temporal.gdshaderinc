
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D gbuf_tex;
layout(set = 0, binding = 2) uniform sampler2D raw_tex;
layout(set = 0, binding = 3) uniform sampler2D prev_gbuf_tex;
layout(set = 0, binding = 4) uniform sampler2D prev_hist_tex;
layout(rgba16f, set = 0, binding = 5) uniform restrict writeonly image2D hist_img;

void main() {
	ivec2 h = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(P.size.zw);
	if (h.x >= hs.x || h.y >= hs.y) {
		return;
	}
	vec4 g = texelFetch(gbuf_tex, h, 0);
	vec3 cur = texelFetch(raw_tex, h, 0).rgb;
	if (g.w <= 0.0) {
		imageStore(hist_img, h, vec4(0.0));
		return;
	}
	// what this frame's rays say round the pixel: their mean and spread
	vec3 m1 = vec3(0.0);
	vec3 m2 = vec3(0.0);
	float wn = 0.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			ivec2 o = clamp(h + ivec2(x, y), ivec2(0), hs - 1);
			vec4 og = texelFetch(gbuf_tex, o, 0);
			if (og.w <= 0.0 || abs(og.w - g.w) > g.w * 0.1) {
				continue;  // another surface
			}
			vec3 c = texelFetch(raw_tex, o, 0).rgb;
			m1 += c;
			m2 += c * c;
			wn += 1.0;
		}
	}
	m1 /= max(wn, 1.0);
	vec3 sigma = sqrt(max(m2 / max(wn, 1.0) - m1 * m1, vec3(0.0)));
	vec3 lo = m1 - sigma * 1.5;
	vec3 hi = m1 + sigma * 1.5;
	vec3 outc = cur;
	float n = 1.0;
	if (C.info.x > 0.5) {
		vec2 uv = (vec2(h) + 0.5) / P.size.zw;
		vec3 dir_px = view_at(uv, 0.5);
		vec3 pos = dir_px * (g.w / max(-dir_px.z, 1e-6));
		vec4 world = C.cam * vec4(pos, 1.0);
		vec4 was = C.prev_vp * world;
		vec2 puv = was.xy / max(was.w, 1e-6) * 0.5 + 0.5;
		float pz = -(C.prev_view * world).z;
		if (was.w > 0.0 && puv.x >= 0.0 && puv.y >= 0.0 && puv.x <= 1.0 && puv.y <= 1.0) {
			ivec2 pp = clamp(ivec2(puv * P.size.zw), ivec2(0), hs - 1);
			vec4 pg = texelFetch(prev_gbuf_tex, pp, 0);
			// the same surface was there: as far off, facing the same way
			if (pg.w > 0.0 && abs(pg.w - pz) < pz * 0.04 + 0.05 && dot(pg.xyz, g.xyz) > 0.85) {
				vec4 ph = textureLod(prev_hist_tex, puv, 0.0);
				n = min(ph.a + 1.0, P.misc.y);
				// (the clipping is also what lets a flash show: a gun or a shell
				// bursting lights the walls round it the frame it goes off, as
				// this frame's rays lift the window the memory is held to, and
				// it goes out as fast. Cutting the memory short where the rays
				// jumped was tried: it added nothing to that, only shimmer)
				outc = mix(clamp(ph.rgb, lo, hi), cur, 1.0 / n);
			}
		}
	}
	imageStore(hist_img, h, vec4(clean(outc), n));
}
