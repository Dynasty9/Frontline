#if BAKED_SEA
// the wind sea at p, the patch laid `size` times its own size along `dir`
// (and so played sqrt(size) times slower: a wave four times as long runs
// twice as fast and takes twice as long to pass). Two frames, blended. .xy
// its slope in the world, .z the foam its breaking crests have left, .w its
// height (as stored, about a half).
vec4 sea_patch(vec2 p, vec2 dir, float size, float lag) {
	vec2 uv = vec2(dot(p, dir), dot(p, vec2(-dir.y, dir.x))) / (SEA_L * size);
	// (a mipmap sharper than the pixel asks: looked along, the waves' facets
	// are what the sea is made of, and averaging them all away leaves it oiled)
	vec2 dx = dFdx(uv) * 0.45;
	vec2 dy = dFdy(uv) * 0.45;
	float f = fract(water_time / (SEA_T * sqrt(size)) + lag) * SEA_FRAMES;
	float i0 = floor(f);
	vec4 a = textureGrad(sea_waves, vec3(uv, i0), dx, dy);
	vec4 b = textureGrad(sea_waves, vec3(uv, mod(i0 + 1.0, SEA_FRAMES)), dx, dy);
	vec4 v = mix(a, b, f - i0);
	vec2 sl = (v.rg * 2.0 - 1.0) * SEA_SLOPE;
	return vec4(sl.x * dir + sl.y * vec2(-dir.y, dir.x), v.b, v.a);
}
#endif

#if WQ >= 2
#if WQ >= 3
#define MIRROR_STEPS 16
#else
#define MIRROR_STEPS 11
#endif
// how far in front of the eye the opaque world lies at uv (metres, along -z)
float scene_z(vec2 uv, mat4 ip) {
	vec2 zw = (ip * vec4(0.0, 0.0, NDC_Z(textureLod(depth_tex, uv, 0.0).r), 1.0)).zw;
	return -zw.x / zw.y;
}

vec2 to_uv(vec3 v, mat4 pr) {
	vec4 c = pr * vec4(v, 1.0);
	return c.xy / c.w * 0.5 + 0.5;
}

// what stands above the water mirrored in it - a bank, the trees, a bridge, a
// ship: a ray marched out along the reflection over the screen in growing
// strides, then narrowed down to where it meets something. .a how sure it is
// (0: nothing there, or off the screen, so the sky shows instead).
vec4 mirror(vec3 o, vec3 dir, float dist, float previous, mat4 pr, mat4 ip) {
	float stride = max(0.35, dist * 0.012);
	vec3 a = o;
	for (int i = 0; i < MIRROR_STEPS; i++) {
		vec3 b = a + dir * stride;
		if (b.z > -0.2) {
			break;  // (back past the eye)
		}
		vec2 uv = to_uv(b, pr);
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
			break;
		}
		float behind = -b.z - scene_z(uv, ip);
		// Only refine a crossing from in front of the depth surface. A ray
		// already behind a foreground hull must not mirror its silhouette.
		if (previous <= 0.0 && behind > 0.0 && behind < stride * 1.5 + 0.6) {
			vec3 lo = a;
			vec3 hi = b;
			float gap = behind;
			for (int j = 0; j < 4; j++) {
				vec3 m = (lo + hi) * 0.5;
				float mid_gap = -m.z - scene_z(to_uv(m, pr), ip);
				if (mid_gap > 0.0) {
					gap = mid_gap;
					hi = m;
				} else {
					lo = m;
				}
			}
			uv = to_uv(hi, pr);
			// A silhouette is a depth discontinuity, not a surface crossing.
			// Reject its residual after refinement; never grow this thickness
			// with the march stride or distant banks become thick mirrors.
			// (It does grow with the water's distance from the eye: a tree's
			// crown is metres deep, full of gaps the ray slips through, and
			// held to a hull's thickness far off only loose flakes of it were
			// left. Close to it stays tight, where a false edge would show.)
			float thick = clamp(0.6 + (dist - 25.0) * 0.035, 0.6, 8.0);
			float confidence = 1.0 - smoothstep(0.25 * thick, thick, gap);
			if (confidence > 0.0) {
				vec2 e = smoothstep(vec2(0.0), vec2(0.07), uv) * (vec2(1.0) - smoothstep(vec2(0.93), vec2(1.0), uv));
				return vec4(textureLod(screen_tex, uv, 0.0).rgb, confidence * e.x * e.y * (1.0 - smoothstep(0.5, 1.0, float(i) / float(MIRROR_STEPS))));
			}
		}
		// (passing behind something nearer: it may come out beyond it)
		previous = behind;
		a = b;
		stride *= 1.4;
	}
	return vec4(0.0);
}
#endif
