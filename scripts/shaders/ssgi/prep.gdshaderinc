
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D color_tex;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(set = 0, binding = 3) uniform sampler2D normal_tex;
layout(rgba16f, set = 0, binding = 4) uniform restrict writeonly image2D gbuf_img;
layout(rgba16f, set = 0, binding = 5) uniform restrict writeonly image2D rad_img;
layout(set = 0, binding = 6) uniform sampler2D prev_filt_tex;
layout(set = 0, binding = 7) uniform sampler2D opaque_tex;
layout(set = 0, binding = 8) uniform sampler2D prev_gbuf_tex;
layout(rgba16f, set = 0, binding = 9) uniform restrict writeonly image2D seen_img;

// How much of the world behind still shows through smoke, dust or a flame drawn
// over it. A cloud as bright as what it hides leaves the brightness as it was:
// through brown dust over brown desert, every rock and wire post showed as a
// thin lit outline. But a cloud is smooth where the world behind has an edge, so
// the share of the world's own contrast round this pixel that is left in the
// picture is the share the cloud lets through (the slope of one against the
// other). It speaks only where there is contrast to go by, so it is asked twice:
// `apart` pixels from one sample to the next, close by for an edge, and wider
// for the flat side of a hull, which has none of its own: through a tank's
// black smoke another tank behind it showed as a pale ghost of its skirts.
float still_seen(ivec2 at, ivec2 lim, int apart) {
	const vec3 lumw = vec3(0.2126, 0.7152, 0.0722);
	float mo = 0.0;
	float mc = 0.0;
	float oo = 0.0;
	float oc = 0.0;
	for (int i = 0; i < 9; i++) {
		ivec2 q = clamp(at + (ivec2(i % 3, i / 3) - 1) * apart, ivec2(0), lim);
		// (held to a range, so a spark can't outweigh the rest)
		float o = min(dot(clean(texelFetch(opaque_tex, q, 0).rgb), lumw), 16.0);
		float c = min(dot(clean(texelFetch(color_tex, q, 0).rgb), lumw), 16.0);
		mo += o;
		mc += c;
		oo += o * o;
		oc += o * c;
	}
	mo /= 9.0;
	mc /= 9.0;
	float spread = max(oo / 9.0 - mo * mo, 0.0);
	float slope = clamp((oc / 9.0 - mo * mc) / max(spread, 1e-9), 0.0, 1.0);
	return mix(1.0, slope, smoothstep(0.03, 0.12, sqrt(spread) / max(mo, 1e-4)));
}

// Reprojection can land on a surface uncovered by a moving hull or camera.
// Validate each bilinear tap: checking only the nearest depth still lets a
// bright neighbour bleed across a silhouette and feed the next bounce.
vec3 previous_bounce(vec2 uv, float depth, vec3 normal) {
	vec2 pixel = uv * P.size.zw - 0.5;
	ivec2 base = ivec2(floor(pixel));
	vec2 f = fract(pixel);
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int i = 0; i < 4; i++) {
		ivec2 offset = ivec2(i & 1, i >> 1);
		ivec2 tap = clamp(base + offset, ivec2(0), ivec2(P.size.zw) - 1);
		vec4 surface = texelFetch(prev_gbuf_tex, tap, 0);
		if (surface.w <= 0.0 || abs(surface.w - depth) >= depth * 0.04 + 0.05 || dot(surface.xyz, normal) <= 0.85) {
			continue;
		}
		vec2 weights = mix(1.0 - f, f, vec2(offset));
		float w = weights.x * weights.y;
		sum += clean(texelFetch(prev_filt_tex, tap, 0).rgb) * w;
		weight += w;
	}
	return weight > 1e-5 ? sum / weight : vec3(0.0);
}

void main() {
	ivec2 h = ivec2(gl_GlobalInvocationID.xy);
	if (h.x >= int(P.size.z) || h.y >= int(P.size.w)) {
		return;
	}
	ivec2 m = ivec2(P.size.xy) - 1;
	// the nearest of the four full pixels stands for them: an edge keeps its
	// foreground, so light can't leak round it
	ivec2 best = min(h * 2, m);
	float bd = texelFetch(depth_tex, best, 0).r;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 4; i++) {
		ivec2 f = min(h * 2 + ivec2(i & 1, i >> 1), m);
		float d = texelFetch(depth_tex, f, 0).r;
		if (d > bd) {  // (reversed depth: nearer is larger)
			bd = d;
			best = f;
		}
		// (the world before smoke, dust and flames, where it was taken: a
		// muzzle flash's or a flame's sprite isn't a surface, and read as one
		// it lit the gun barrel it hung in front of. Fires and flashes still
		// throw their light, through the lights they bring, off the walls and
		// ground those light)
#ifndef PREP_ONETAP
		sum += clean(P.opt.w > 0.5 ? texelFetch(opaque_tex, f, 0).rgb : texelFetch(color_tex, f, 0).rgb);
#endif
	}
	imageStore(seen_img, h, vec4(P.opt.w > 0.5 ? min(still_seen(best, m, 2), still_seen(best, m, 18)) : 1.0));
#ifdef PREP_ONETAP
	sum = 4.0 * clean(P.opt.w > 0.5 ? texelFetch(opaque_tex, best, 0).rgb : texelFetch(color_tex, best, 0).rgb);
#endif
	if (bd <= 1e-7) {
		imageStore(gbuf_img, h, vec4(0.0, 0.0, 0.0, 0.0));  // the sky: nothing to light, nothing to bounce
		imageStore(rad_img, h, vec4(0.0));
		return;
	}
	vec3 v = view_at((vec2(best) + 0.5) / P.size.xy, bd);
	vec3 n = normalize(texelFetch(normal_tex, best, 0).xyz * 2.0 - 1.0);
	vec3 wn = normalize(mat3(C.cam) * n);
	if (any(isnan(wn))) {
		wn = vec3(0.0, 1.0, 0.0);
	}
	imageStore(gbuf_img, h, vec4(wn, -v.z));
	vec3 c = sum * 0.25;
	// whether the sun reaches it: steps towards the sun through the
	// depth buffer, as far as a house's shadow falls. (The engine's shadow
	// maps aren't open to this pass. Only what is on screen can cast here,
	// and a grass blade's own shadow is too fine to see at half resolution,
	// which is as wanted: the lawn reads as in the sun.)
	float sunvis = 0.0;
	vec3 lv = normalize(transpose(mat3(C.cam)) * P.sun.xyz);
	if (dot(n, lv) > 0.0 && P.sun.y > 0.0) {
		sunvis = 1.0;
#ifndef PREP_NOSUN
		vec3 from = v + n * (0.05 - v.z * 0.002);
		float jit = ign(vec2(h) + vec2(31.0, 7.0), P.misc.x);
		// (steps close enough not to step over a wall's thickness near the
		// pixel, where the shadows that matter here are cast)
		// (four steps' depths are fetched together, then tested in order:
		// one at a time, each step waited on its own fetch, and a march of
		// sixteen was sixteen waits. The answer is the same step for step)
		bool done = false;
		for (int g = 0; g < 16 && !done; g += 4) {
			vec3 q4[4];
			vec2 uv4[4];
			float d4[4];
			for (int k = 0; k < 4; k++) {
				float f = (float(g + k + 1) - 0.5 + jit * 0.5) / 16.0;
				float dist = 10.0 * f * sqrt(f);
				q4[k] = from + lv * dist;
				vec4 cq = C.proj * vec4(q4[k], 1.0);
				uv4[k] = cq.xy / cq.w * 0.5 + 0.5;
				d4[k] = texelFetch(depth_tex, clamp(ivec2(uv4[k] * P.size.xy), ivec2(0), m), 0).r;
			}
			for (int k = 0; k < 4; k++) {
				vec3 q = q4[k];
				vec2 quv = uv4[k];
				float f = (float(g + k + 1) - 0.5 + jit * 0.5) / 16.0;
				float dist = 10.0 * f * sqrt(f);
				if (q.z > -0.05 || quv.x < 0.0 || quv.y < 0.0 || quv.x > 1.0 || quv.y > 1.0) {
					done = true;
					break;
				}
				float dq = d4[k];
				if (dq <= 1e-7) {
					continue;  // the sky
				}
				float behind = -q.z + view_at(quv, dq).z;
				// (deeper than a ray of bounce light may pass: under a table the
				// step is most of a metre behind the table top the camera sees)
				if (behind > 0.05 && behind < max(1.5, dist * 0.7)) {
					sunvis = 0.0;
					done = true;
					break;
				}
			}
		}
#endif
	}
	// light bounces more than once: a wall lit by the sunlit street lights
	// the floor beside it in turn. Last frame's bounce light, found again
	// through last frame's camera, is added to what each surface sends out,
	// so every frame carries the light one bounce further (it converges in a
	// few frames, each bounce weaker by the surface's colour)
#ifndef PREP_NOBOUNCE
	if (C.info.x > 0.5) {
		vec4 world = C.cam * vec4(v, 1.0);
		vec4 was = C.prev_vp * world;
		vec2 puv = was.xy / max(was.w, 1e-6) * 0.5 + 0.5;
		if (was.w > 0.0 && puv.x >= 0.0 && puv.y >= 0.0 && puv.x <= 1.0 && puv.y <= 1.0) {
			float previous_depth = -(C.prev_view * world).z;
			vec3 again = previous_bounce(puv, previous_depth, wn);
			// (as bright as it is laid on, so a surface throws on the light it
			// shows, and a little under that: each round is weaker by the
			// surface's colour and this share, and gather holds what comes back
			// to the light of what the rays hit, so a closed room settles
			// instead of feeding its own light back without end)
			float sunny;
			float na = texelFetch(normal_tex, best, 0).a;
			vec3 ra = receiver_albedo(c, wn, sunvis, dull_floor(wn, na > 0.5, na), sunny);
			c += ra * again * P.opt.x * mix(1.0, SUNLIT, sunny);
		}
	}
#endif
	// (fires and muzzle flashes are far brighter than any wall: kept in
	// bounds so a single hot pixel can't light the street)
	vec3 r = min(c, vec3(8.0));
	// (alpha: whether the sun reaches it, and 2 more for something that moves,
	// a man or a vehicle: the renderer marks them in the top bit of the
	// roughness. See gather and composite)
	float mover = texelFetch(normal_tex, best, 0).a > 0.5 ? 2.0 : 0.0;
	imageStore(rad_img, h, vec4(r, sunvis + mover));
}
