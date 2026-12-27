
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(rgba16f, set = 0, binding = 1) uniform restrict image2D color_img;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(set = 0, binding = 3) uniform sampler2D normal_tex;
layout(set = 0, binding = 4) uniform sampler2D gbuf_tex;
layout(set = 0, binding = 5) uniform sampler2D filt_tex;
layout(set = 0, binding = 6) uniform sampler2D rad_tex;
layout(set = 0, binding = 7) uniform sampler2D raw_tex;
layout(set = 0, binding = 8) uniform sampler2D hist_tex;
layout(set = 0, binding = 9) uniform sampler2D opaque_tex;
layout(set = 0, binding = 13) uniform sampler2D seen_tex;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(P.size.x) || p.y >= int(P.size.y)) {
		return;
	}
	float d = texelFetch(depth_tex, p, 0).r;
	vec4 col = imageLoad(color_img, p);
	int view_mode = int(P.misc.z + 0.5);
	if (d <= 1e-7) {
		if (view_mode > 0) {
			imageStore(color_img, p, vec4(0.0, 0.0, 0.0, col.a));
		}
		return;
	}
	vec2 uv = (vec2(p) + 0.5) / P.size.xy;
	float z = -view_at(uv, d).z;
	vec4 nr = texelFetch(normal_tex, p, 0);
	vec3 vn = normalize(nr.xyz * 2.0 - 1.0);
	vec3 wn = normalize(mat3(C.cam) * vn);
	// (the renderer keeps the roughness in alpha's low seven bits; the top
	// one marks things that move)
	float rough = nr.a > 0.5 ? 1.0 - nr.a : nr.a;
	rough = clamp(rough / (127.0 / 255.0), 0.0, 1.0);
	// the four half-resolution pixels round this one, weighed by distance on
	// screen and by how alike their surface is
	vec2 hp = uv * P.size.zw - 0.5;
	ivec2 base = ivec2(floor(hp));
	vec2 fr = hp - vec2(base);
	ivec2 hm = ivec2(P.size.zw) - 1;
	vec3 sum = vec3(0.0);
	float wsum = 0.0;
	float best = 0.0;  // how alike the likest of them is
	float vis = 0.0;  // and whether the sun reaches them
	float vsum = 0.0;
	// (which of them the sun reaches is told at half resolution, and a shadow's
	// edge runs through the full one: weighed also by how near each one's
	// brightness is to this pixel's, the edge follows the shadow, not the
	// half-resolution pixels' steps)
	vec3 lumw = vec3(0.2126, 0.7152, 0.0722);
	float pl = dot(clean(P.opt.w > 0.5 ? texelFetch(opaque_tex, p, 0).rgb : col.rgb), lumw);
	for (int i = 0; i < 4; i++) {
		ivec2 o = ivec2(i & 1, i >> 1);
		ivec2 q = clamp(base + o, ivec2(0), hm);
		vec4 g = texelFetch(gbuf_tex, q, 0);
		if (g.w <= 0.0) {
			continue;
		}
		vec2 bw = mix(1.0 - fr, fr, vec2(o));
		float like = exp(-abs(g.w - z) / (z * 0.02 + 0.02)) * (pow(clamp(dot(g.xyz, wn), 0.0, 1.0), 8.0) + 1e-4);
		float w = (bw.x * bw.y + 1e-3) * like;
		best = max(best, like);
		sum += texelFetch(filt_tex, q, 0).rgb * w;
		vec4 rq = texelFetch(rad_tex, q, 0);
		float wb = w * exp(-4.0 * abs(log((dot(rq.rgb, lumw) + 1e-3) / (pl + 1e-3))));
		vis += (rq.a > 1.5 ? rq.a - 2.0 : rq.a) * wb;
		vsum += wb;
		wsum += w;
	}
	float sunvis = vsum > 1e-6 ? vis / vsum : 0.0;
	// where the half-resolution answer is mixed (only near a shadow's edge),
	// the same steps towards the sun again from this very pixel: the edge of
	// the light laid on then follows the shadow, not the half-resolution
	// pixels' steps (they showed as a sawtooth along a room's sunlit floor)
	if (sunvis > 0.02 && sunvis < 0.98) {
		vec3 v = view_at(uv, d);
		vec3 lv = normalize(transpose(mat3(C.cam)) * P.sun.xyz);
		float reach = 0.0;
		if (dot(vn, lv) > 0.0 && P.sun.y > 0.0) {
			reach = 1.0;
			vec3 from = v + vn * (0.05 - v.z * 0.002);
			ivec2 fm = ivec2(P.size.xy) - 1;
			for (int s = 1; s <= 16; s++) {
				float f = (float(s) - 0.5) / 16.0;
				float dist = 10.0 * f * sqrt(f);
				vec3 q = from + lv * dist;
				if (q.z > -0.05) {
					break;
				}
				vec4 cq = C.proj * vec4(q, 1.0);
				vec2 quv = cq.xy / cq.w * 0.5 + 0.5;
				if (quv.x < 0.0 || quv.y < 0.0 || quv.x > 1.0 || quv.y > 1.0) {
					break;
				}
				float dq = texelFetch(depth_tex, clamp(ivec2(quv * P.size.xy), ivec2(0), fm), 0).r;
				if (dq <= 1e-7) {
					continue;
				}
				float behind = -q.z + view_at(quv, dq).z;
				if (behind > 0.05 && behind < max(1.5, dist * 0.7)) {
					reach = 0.0;
					break;
				}
			}
		}
		sunvis = reach;
	}
	// none of the four is this surface: a pixel at the edge of something thin
	// (a man, a post, a barrel's rim) whose half-resolution pixels all went to
	// whatever stands in front. Weighed as they are, it would take that
	// thing's light, a halo round it; it takes its own surface's from a pixel
	// further out instead
	if (best < 0.2 && P.opt.y > 0.5) {
		vec3 s2 = vec3(0.0);
		float w2 = 0.0;
		float b2 = 0.0;
		for (int y = -1; y <= 2; y++) {
			for (int x = -1; x <= 2; x++) {
				ivec2 q = clamp(base + ivec2(x, y), ivec2(0), hm);
				vec4 g = texelFetch(gbuf_tex, q, 0);
				if (g.w <= 0.0) {
					continue;
				}
				float like = exp(-abs(g.w - z) / (z * 0.02 + 0.02)) * pow(clamp(dot(g.xyz, wn), 0.0, 1.0), 8.0);
				float w = like * like;
				b2 = max(b2, like);
				s2 += texelFetch(filt_tex, q, 0).rgb * w;
				w2 += w;
			}
		}
		if (b2 > best && w2 > 1e-5) {
			sum = s2;
			wsum = w2;
		}
	}
	vec3 e = wsum > 1e-5 ? sum / wsum : vec3(0.0);
	// what a wall throws carries its own colour, but mixed over many rays and
	// a surface's own tint, it greys: brought back a little, so the green of
	// a wall reads in the tiles beside it
	// (from afar a little less: a wall's colour laid over a whole yard read
	// as a tint painted on, when sunlit yards took it too; now that only the
	// shade does, a red brick wall reddening its foot still reads from the
	// command height, a little over gathered)
	float far_k = smoothstep(P.far.x, P.far.y, z);
	float el = dot(e, vec3(0.2126, 0.7152, 0.0722));
	// (brought back against the sun's own colour, not white: the sun's warmth
	// is in everything it lights, and made richer with the rest it turned the
	// light off a pale wall or lawn orange, which browned a soldier's camouflage)
	vec3 sunhue = P.sun_col.rgb / max(dot(P.sun_col.rgb, vec3(0.2126, 0.7152, 0.0722)), 1e-4);
	sunhue = P.sun_col.r > 1e-4 ? sunhue : vec3(1.0);
	vec3 en = e / max(sunhue, vec3(0.05));
	float enl = dot(en, vec3(0.2126, 0.7152, 0.0722));
	e = max(vec3(enl) + (en - vec3(enl)) * mix(P.sun.w, P.opt.z, far_k), vec3(0.0)) * sunhue;
	// on a man or a vehicle the light off the ground round him is a fill, not
	// a recolouring: at most a sixth again the shade's own light on him (so
	// his shaded side keeps its depth against his sunlit one, as a cast
	// shadow does: see LEVEL_LIFT), and at half the colour, so camouflage
	// keeps its colours. (At half again, dark gear and the shade between the
	// men filled in, and the squad read washed out)
	if (nr.a > 0.5) {
		float ml = dot(e, vec3(0.2126, 0.7152, 0.0722));
		e = mix(vec3(ml), e, 0.5);
		float cap = LEVEL_LIFT * dot(shade_light(wn), vec3(0.2126, 0.7152, 0.0722));
		e *= ml > cap ? cap / ml : 1.0;
	}
	vec3 c = clean(col.rgb);
	// smoke, dust or a flame drawn over this pixel: the bounce light lands on
	// the world behind them, and shows only as much as they let through. How
	// much that is isn't kept, but how far they moved the pixel from the
	// world behind says it near enough: a thin haze leaves most, a thick
	// cloud over a dark hull next to none, and the fog of war's shade (a
	// multiply) exactly its own share. Level ground is left alone: roads,
	// paving and floors are drawn among the see-through things too (their
	// edges fade into the verges), so a road over grass would read as a
	// cloud, and a lift laid flat on the ground doesn't give away what is
	// behind the smoke the way a hull's or a wall's outline does
	float through = 1.0;
	if (P.opt.w > 0.5) {
		vec3 o = clean(texelFetch(opaque_tex, p, 0).rgb);
		float lc = dot(c, vec3(0.2126, 0.7152, 0.0722));
		float lo = dot(o, vec3(0.2126, 0.7152, 0.0722));
		// (the roads drawn among them are asphalt, darker than the ground
		// under them: level ground made brighter is under dust or smoke)
		float level = smoothstep(0.6, 0.85, wn.y) * (lc <= lo * 1.05 ? 1.0 : 0.0);
		// (and brightness alone misses a cloud as bright as what it hides: how
		// much of the world's own detail still shows is told beside it, in prep)
		float seen = min(min(lc, lo) / max(max(lc, lo), 1e-5), texture(seen_tex, uv).r);
		through = mix(seen, 1.0, level);
	}
	float sunny;
	vec3 alb = receiver_albedo(c, wn, sunvis, dull_floor(wn, nr.a > 0.5, nr.a), sunny);
	// (the gathered light already carries its strength: see gather.) In the
	// shade it is much of what lights a surface; in the sun, a few percent at
	// most. There the short rays overstate it: from a lawn they run into the
	// next sunlit blades of grass, whose faces turn every way, and a sunlit
	// lawn and a tank's deck came out a fifth brighter, tinted, while the
	// shade beside them is what should lift. So it is laid on only in part as
	// far as the pixel's light is the sun's
	e *= mix(1.0, SUNLIT, sunny);
	// A cast shadow on open level ground faces the sky, not the ground round
	// it, and takes little of the light off it: its rays run into the next
	// blades of grass, which overstates it, and the shadows under a squad
	// filled in, a washed-out grey. There it may raise the shadow by a sixth
	// at most, so the shadow keeps its depth against the sunlit ground
	// beside it (the shadow-to-sun ratio within about 15%). Walls, and what
	// stands in the shade of them, keep the full light
	vec3 add = alb * e * through;
	float level_k = smoothstep(0.6, 0.85, wn.y);
	float la = dot(add, vec3(0.2126, 0.7152, 0.0722));
	float lmax = dot(c, vec3(0.2126, 0.7152, 0.0722)) * mix(LIFT_MAX, LEVEL_LIFT, level_k);
	float k = la > lmax ? lmax / la : 1.0;
	add *= k;
	e *= k;
	vec3 outc = c + add;
	// and a surface gives some back as a sheen, more at a glancing look: a
	// wet road or a polished hull in shade picks up the colour of the walls
	// round it as well as the sky's. A rough sheen spreads wide, much as the
	// bounce light comes in, so the gathered light stands for what it
	// reflects; a mirror-smooth one shows a sharp picture of the world,
	// which is the screen-space reflections' work, so it fades out there
	// (Karis's fit of the split sum for a dielectric's 4%, "Physically Based
	// Shading on Mobile", 2014)
	float nv = clamp(dot(vn, -normalize(view_at(uv, d))), 0.0, 1.0);
	vec4 rr = rough * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float a004 = min(rr.x * rr.x, exp2(-9.28 * nv)) * rr.x + rr.y;
	vec2 ab = vec2(-1.04, 1.04) * a004 + rr.zw;
	vec3 sheen = e * (0.04 * ab.x + ab.y) * smoothstep(0.1, 0.3, rough) * through;
	// (on gloss black paint (see dull_floor) half the colour: the bounce's is
	// pushed towards the surface it came off, past what that surface shows,
	// and with nothing of its own to set against it, a black post on buff
	// paving came out brown)
	float gp = 0.5 * gloss_paint(nr.a);
	outc = c + mix(add, vec3(dot(add, vec3(0.2126, 0.7152, 0.0722))), gp);
	sheen = mix(sheen, vec3(dot(sheen, vec3(0.2126, 0.7152, 0.0722))), gp);
	outc += sheen;
	if (view_mode == 1) {
		outc = e;  // the bounce light alone
	} else if (view_mode == 2) {
		outc = alb;  // the colour estimated for each surface
	} else if (view_mode == 3) {
		outc = (add + sheen) * 4.0;  // what is added, four times over
	} else if (view_mode == 4) {
		outc = textureLod(rad_tex, uv, 0.0).rgb;  // the light each surface sends out
	} else if (view_mode == 5) {
		outc = texelFetch(gbuf_tex, ivec2(hp), 0).xyz * 0.5 + 0.5;  // facing (world)
	} else if (view_mode == 6) {
		outc = textureLod(raw_tex, uv, 0.0).rgb;  // this frame's rays alone
	} else if (view_mode == 7) {
		outc = vec3(textureLod(hist_tex, uv, 0.0).a / P.misc.y, texelFetch(gbuf_tex, ivec2(hp), 0).w / 200.0, 0.0);  // history length; distance
	} else if (view_mode == 8) {
		outc = sheen * 16.0;  // the sheen alone, sixteen times over
	} else if (view_mode == 9) {
		outc = vec3(1.0 - textureLod(raw_tex, uv, 0.0).a, rough, 0.0);  // share of rays lost off screen; roughness
	} else if (view_mode == 10) {
		outc = vec3(best < 0.2 ? 1.0 : 0.0, e.g * 4.0, 0.0);  // where the upsample looked further out; the light
	} else if (view_mode == 11) {
		outc = vec3(1.0 - through, e.g * 4.0, 0.0);  // where smoke or a flame hides it; the light
	} else if (view_mode == 14) {
		outc = vec3(nr.a > 0.5 ? 1.0 : 0.0, rough, 0.0);  // things that move (the renderer's flag); roughness
	} else if (view_mode == 13) {
		vec3 rw = c / max(shade_light(wn), vec3(1e-4));
		outc = vec3(sunny, max(rw.r, max(rw.g, rw.b)) * 0.1, sunvis);  // the sun's share of its light; brightness against the shade's light / 10; whether the sun reaches it
	} else if (view_mode == 12) {
		outc = texelFetch(opaque_tex, p, 0).rgb;  // the world before the see-through things
	}
	imageStore(color_img, p, vec4(clean(outc), col.a));
}
