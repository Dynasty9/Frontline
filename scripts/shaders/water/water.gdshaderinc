

vec4 wmask(vec2 p) {
	if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
		vec4 sea_mask = scenery_sea_mask(p, sea_x);
		return sea_mask.g > 0.0 || sea_mask.a > 0.5 ? sea_mask : scenery_river_mask(p);
	}
	return textureLod(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
}

// metres out to sea from the shoreline (WaterMap.coast_x); negative up the beach
float coast_into(vec2 p) {
	if (max(abs(p.x), abs(p.y)) > __MAP_HALF__) {
		return max(p.x - scenery_shore(p, coast.x), scenery_buffer_into(p, coast.x));
	}
	float s = coast.y;
	return p.x - (coast.x + 22.0 * sin(p.y * 0.0105 + s) + 9.0 * sin(p.y * 0.031 + s * 2.3) + 4.0 * sin(p.y * 0.077 + s * 0.7));
}

// how far the breakers have come: its fraction is 0 on a breaker's front,
// rising to 1 just ahead of the next (the fronts bend along the shore)
float surf_run(vec2 p, float into) {
	return (into + 1.8 * sin(p.y * 0.043 + coast.y * 3.0) + 0.7 * sin(p.y * 0.13 + coast.y) + water_time * SURF_C) / SURF_L;
}

float surf_phase(vec2 p, float into) {
	return fract(surf_run(p, into));
}

// the run-up behind a breaker: the water surges up the sand and drains away
float surge_at(vec2 p, float into) {
	float run = surf_run(p, into);
	float s = fract(run);
	return swash_rise(s) * swash_lobes(p.y, floor(run)) * smoothstep(-11.0, -2.0, into) * (1.0 - smoothstep(2.0, 9.0, into));
}

// a breaker rising as the water shoals under it, steepest just before it spills
float surf_hump(vec2 p, float into) {
	float s = surf_phase(p, into);
	// A periodic crest has no height jump at the phase wrap, which drew a hard offshore ribbon.
	float crest = pow(0.5 + 0.5 * cos((s - 0.82) * 6.2831853), 4.0);
	float broken = 0.45 + 0.2 * sin(p.y * 0.11 + coast.y);
	return crest * broken * smoothstep(20.0, 7.0, into) * smoothstep(-1.0, 3.0, into);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	gp = wpos.xz;
	vec4 m = wmask(gp);
	// the waves out at sea, building up away from the beach (in nearer the surf
	// takes over; still on rivers and ponds)
	float into = coast.z > 0.5 ? coast_into(gp) : 1e4;
	swell_k = m.b * smoothstep(0.06, 0.55, m.r) * smoothstep(OFFSHORE.x, OFFSHORE.y, into);
	vec3 n;
	vec3 d = vec3(0.0);
	if (swell_k > 0.0) {
		d = gerst(gp, water_time, n) * swell_k;
	}
	if (coast.z > 0.5 && m.b > 0.5 && into > -11.0 && into < 20.0) {
		d.y += surge_at(gp, into) * SURGE + surf_hump(gp, into) * SURF_H * sea.x;
	}
	VERTEX += d;
	wpos += d;
}

// the chop's slopes at p, `size` metres to a tile, carried along at `vel`
// m/s. On a river (`bends`) two layers are carried, each only a few seconds
// before it fades out and starts afresh as the other fades in (a flow map), so
// the ripples follow the stream round its bends without smearing. `lag` puts
// each stretch of the river at its own point in that cycle, so the whole
// river doesn't pulse together.
vec2 chop_at(vec2 p, float size, vec2 off, vec2 vel, bool bends, float lag) {
	vec2 uv = p / size + off;
	vec2 dx = dFdx(uv);
	vec2 dy = dFdy(uv);
	if (!bends) {
		return textureGrad(chop_tex, uv - vel * water_time / size, dx, dy).xy * 2.0 - 1.0;
	}
	float ph = fract(water_time * 0.25 + lag);
	float ph2 = fract(water_time * 0.25 + lag + 0.5);
	vec2 a = textureGrad(chop_tex, uv - vel * ph * 4.0 / size, dx, dy).xy * 2.0 - 1.0;
	vec2 b = textureGrad(chop_tex, uv + vec2(0.37, 0.61) - vel * ph2 * 4.0 / size, dx, dy).xy * 2.0 - 1.0;
	// (two layers blended lose some of their relief, most when evenly mixed: given back)
	float w = abs(ph - 0.5) * 2.0;
	return mix(a, b, w) * inversesqrt(w * w + (1.0 - w) * (1.0 - w));
}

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

float lace(vec2 p) {
	// (fine bubbles in the coarser net)
	vec2 q = p;
	float a = texture(foam_tex, q / 3.3 + vec2(water_time * 0.011, water_time * 0.006)).r;
	float b = texture(foam_tex, q / 1.35 - vec2(water_time * 0.017, -water_time * 0.01)).r;
	float c = texture(foam_tex, q / 0.43 + vec2(water_time * 0.02, 0.013)).r;
	// (and thicker here, thinner there, as the water under it wells up and draws apart)
	float d = texture(detail_tex, p / 6.1 + vec2(0.0, water_time * 0.004)).r;
	// (a net within a net: the big holes of the coarse one laced across by the finer)
	return max(a, b * 0.94) * 0.72 + c * 0.16 + d * 0.2 - 0.06;
}

// the slope of the rings spreading from raindrops, one to a cell
vec2 drops(vec2 p, float seed) {
	vec2 cell = floor(p / 1.3);
	vec2 f = fract(p / 1.3) - 0.5;
	float h = fract(sin(dot(cell, vec2(12.9898, 78.233)) + seed) * 43758.5453);
	float ph = fract(water_time * 1.1 + h);
	vec2 d = f - (vec2(fract(h * 7.1), fract(h * 13.7)) - 0.5) * 0.5;
	float r = length(d);
	float wave = sin((r - ph * 0.42) * 45.0) * smoothstep(0.08, 0.0, abs(r - ph * 0.42)) * (1.0 - ph);
	return d / max(r, 0.001) * wave * 0.5;
}

#if WQ >= 1
// (Medium) a web of light lines where the cells of the caustic noise meet:
// crisp in the shallows, softer and broader deeper down, where the light that
// came together has spread again (`soft` 0..1)
float caustic_web(vec2 uv, float soft) {
	float c = textureLod(caustic_tex, uv, soft).r;
	return pow(1.0 - smoothstep(0.0, mix(0.16, 0.32, soft), c), mix(2.6, 1.6, soft)) * mix(1.0, 0.5, soft);
}

#if WQ >= 2
// CAUSTICS_GLSL
#endif

// the light the ripples focus on the bed at p, as a share of the sunlight: from
// High up the net worked out here (CAUSTICS_GLSL); on Ultra each colour comes
// together a little apart from the others, as the water splits the light
vec3 caustics(vec2 p, float soft) {
#if WQ >= 3
	float s = 0.012 * (0.5 + soft);
	return vec3(caustic_light(p, soft, -s), caustic_light(p, soft, 0.0), caustic_light(p, soft, s));
#elif WQ >= 2
	return vec3(caustic_light(p, soft, 0.0));
#else
	// (Medium, the browser's: one web, from the noise texture)
	return vec3(caustic_web(p / 26.0 + vec2(water_time * 0.009, water_time * 0.004), soft) * 0.8);
#endif
}

#endif

// (the swash's rim only where the surf runs: not round a quay or a far shore's rocks)
float zone_edge(float into) {
	return smoothstep(-12.0, -9.0, into);
}

// `amt` of foam: solid white at 1, opening into a lace of bubbles as it thins
float foam_of(float amt, float l) {
	return smoothstep(1.0 - amt - 0.08, 1.0 - amt + 0.3, l) * smoothstep(0.0, 0.08, amt);
}

void fragment() {
	vec2 p = wpos.xz;
	vec4 m = wmask(p);
	float salt = m.b;
	float into = coast.z > 0.5 ? coast_into(p) : 1e4;
#if WQ >= 1
	// (on the sea's beach the surf may run up over the sand; and along a bank
	// the water ends where the ground rises out of it, not on the mask's
	// squares: it's drawn a stride in under the bank, for the ground to hide)
	if (m.a < 0.5 && !(salt > 0.5 && into > -12.0) && m.g < 0.62) {
		discard;
	}
#else
	if (m.a < 0.5) {
		discard;
	}
#endif
	float dist = length(VERTEX);
	float far = smoothstep(80.0, 360.0, dist);
	// the surface: the waves, the short ones on them, the wind's chop on those
	// (rougher in the gusts that darken patches of the water)
	vec3 gn = vec3(0.0);
	vec2 short_waves = vec2(0.0);
	if (swell_k > 0.0) {
		gerst(gp, water_time, gn);
		gn *= swell_k;
		short_waves = ripples(gp, water_time) * swell_k;
	}
	float bunch = gn.y;  // how far the crests have bunched the water: where it breaks
	// (the slopes drawn steeper than they are, so the waves read from above)
	vec2 g = gn.xz * mix(2.6, 1.5, far) + short_waves * 1.5;
	if (coast.z > 0.5 && salt > 0.5 && into > -1.4 && into < 20.4) {
		// the faces of the breakers coming in
		g.x += (surf_hump(p + vec2(0.4, 0.0), into + 0.4) - surf_hump(p - vec2(0.4, 0.0), into - 0.4)) * 1.25 * SURF_H * sea.x * 3.2;
	}
	// the current: a river runs down its bed (fastest in mid-stream, slack
	// under the banks), the sea's chop runs before the wind, a pond's barely drifts
	vec4 fl = vec4(0.0);
	if (has_river_flow) {
		fl = textureLod(flow_tex, (p + __MAP_HALF__) / __MAP_SIZE__, 0.0);
	}
	float river = (1.0 - salt) * step(0.5, fl.b);
	float across = fl.b - 2.0;
	float spd = clamp(1.0 - across * across, 0.2, 1.0);
	vec2 vel = mix(mix(WIND * 0.05, fl.rg * FLOW_SHOWN * spd, river), WIND * 0.2, salt);
	bool bends = river > 0.5;
	float gust = texture(detail_tex, p / 260.0 + vec2(water_time * 0.0035, water_time * 0.001)).r;
	float lag = bends ? textureLod(detail_tex, p / 37.0, 0.0).r * 3.0 : 0.0;
	// a wake, a splash, a hull going down: the waves they send out, the foam
	// they leave, the water they've churned full of air (faded out toward the
	// layer's edge, so its end is never a line on the water)
	vec3 dfm = vec3(0.0);
	vec2 dslope = vec2(0.0);
	if (deform_map.z > 0.0) {
		vec2 duv = (p - deform_map.xy) * deform_map.z;
		vec2 de = min(duv, 1.0 - duv);
		float dk = smoothstep(0.0, 0.05, min(de.x, de.y));
		if (dk > 0.0) {
			dfm = textureLod(deform_tex, duv, 0.0).rgb * dk;
#if WQ >= 1
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			// (its slopes, taken no finer than a pixel sees: from far off the
			// waves average out rather than glitter)
			float dm = max(deform_map.w, length(fwidth(p)) * 0.6);
			float du = dm * deform_map.z;
			dslope = vec2(textureLod(deform_tex, duv + vec2(du, 0.0), 0.0).r - textureLod(deform_tex, duv - vec2(du, 0.0), 0.0).r,
				textureLod(deform_tex, duv + vec2(0.0, du), 0.0).r - textureLod(deform_tex, duv - vec2(0.0, du), 0.0).r) * dk / (2.0 * dm);
#endif
#endif
		}
	}
	float aer = clamp(dfm.b, 0.0, 1.0);
	// (where a turning boat's wake lies over itself it must not stand up into a wall)
	g += clamp(dslope, vec2(-0.8), vec2(0.8)) * 1.6;
	// fresh water: the wind's ripples, carried on the current
	vec2 c1 = vec2(0.0);
	vec2 c2 = vec2(0.0);
#if BAKED_SEA
	float rippled = 1.0 - salt;
#else
	float rippled = 1.0;
#endif
	if (rippled > 0.01) {
		c1 = chop_at(p, 12.0, vec2(0.0), vel, bends, lag);
#if WQ >= 1
		c2 = chop_at(p, 4.7, vec2(0.31, 0.17), vel * 1.2 + vec2(-vel.y, vel.x) * 0.25, bends, lag + 0.25);
#endif
	}
	// the sea: the wind's own waves, no two alike, the ripples on them and the
	// long uneven heave under them, and the foam their breaking crests leave
	vec2 wind_sea = vec2(0.0);
	vec2 wind_broad = vec2(0.0);
	float white = 0.0;
#if BAKED_SEA
	if (salt > 0.01) {
		vec4 w0 = sea_patch(p, SEA_DIR_0, SEA_SIZE_0, 0.0);
		wind_broad = w0.xy * SEA_SHOWN_0;
		white = w0.z;
#if WQ >= 2
		wind_broad += sea_patch(p, SEA_DIR_3, SEA_SIZE_3, 0.37).xy * SEA_SHOWN_3;
#endif
		wind_sea = wind_broad;
#if WQ >= 1
		wind_sea += sea_patch(p, SEA_DIR_1, SEA_SIZE_1, 0.71).xy * SEA_SHOWN_1;
#endif
#if WQ >= 2
		float fine = 1.0 - smoothstep(40.0, 220.0, dist);
		if (fine > 0.0) {
			wind_sea += sea_patch(p, SEA_DIR_2, SEA_SIZE_2, 0.19).xy * SEA_SHOWN_2 * fine;
		}
#endif
	}
#endif
	// the current's lanes: smooth slicks and lines of bubbles drawn out down
	// the stream and carried along it (off the map's edge the flow map has no
	// more river to follow)
	float lane = 0.5;
	float lane_k = 0.0;
#if WQ >= 1
	vec2 lq = vec2(across * 0.45, (fl.a - water_time * FLOW_SHOWN * 0.85) * 0.0042);
	vec2 lqx = dFdx(lq);
	vec2 lqy = dFdy(lq);
	if (bends) {
		lane = textureGrad(foam_tex, lq, lqx, lqy).r;
		lane_k = (1.0 - smoothstep(-25.0, 5.0, max(abs(p.x), abs(p.y)) - __MAP_HALF__)) * (1.0 - smoothstep(0.75, 1.1, abs(across)));
	}
#endif
	// (the chop is the wind sea's own: it gets up with it in a blow; the fine
	// ripples fade out with distance, before they shimmer)
	float chop = mix(0.2, 0.34, salt) * mix(0.55, 1.45, smoothstep(0.3, 0.75, gust)) * mix(1.0, 0.45 + 0.75 * sea.y, salt);
	// (the slicks lie glassy among the rippled lanes; the current roughens mid-stream)
	chop *= mix(1.0, mix(0.3, 1.25, smoothstep(0.1, 0.4, lane)) * mix(0.8, 1.15, spd), lane_k);
	// a riffle: where a river runs shallow over a ford's stones it breaks into
	// short steep ripples, with flecks of white carried down the stream
	float riffle = 0.0;
	float rfleck = 0.0;
#if WQ >= 1
	vec2 rq = vec2(across * 0.55, (fl.a - water_time * FLOW_SHOWN * 1.4) * 0.21);
	vec2 rqx = dFdx(rq);
	vec2 rqy = dFdy(rq);
	if (bends) {
		rfleck = textureGrad(foam_tex, rq, rqx, rqy).r;
		riffle = lane_k * (1.0 - smoothstep(0.1, 0.22, m.r)) * smoothstep(0.35, 0.75, spd) * step(0.5, m.a);
	}
#endif
	chop *= 1.0 + 1.3 * riffle;
	// (churned water lies smooth: the wind's ripples can't get up on it)
	chop *= 1.0 - 0.6 * aer;
	// (how hard the wind sea runs: with the weather, more in the gusts, laid flat where the water's churned)
	float seak = salt * mix(0.45, 1.55, smoothstep(0.25, 0.75, gust)) * (0.4 + 0.8 * sea.y) * (1.0 - 0.6 * aer) * swell_k;
	vec2 gs = g;
	g += (c1 * 0.6 * (1.0 - far * 0.7) + c2 * 0.4 * (1.0 - smoothstep(25.0, 150.0, dist))) * chop * 1.5 * rippled + wind_sea * seak * 1.7;
#if BAKED_SEA && WQ >= 1
	// (fresh water close to: the wind's own small ripples on the current's slow swirls)
	float near_fresh = (1.0 - salt) * (1.0 - smoothstep(30.0, 120.0, dist));
	if (near_fresh > 0.01) {
		g *= 1.0 - 0.45 * near_fresh;
		// (not carried on the current: across a stream it runs at every speed, and
		// would shear them out of all shape; they run before the wind as they do)
		g += (sea_patch(p, SEA_DIR_1, SEA_SIZE_2 * 1.7, 0.43).xy + sea_patch(p, SEA_DIR_2, SEA_SIZE_2 * 0.6, 0.11).xy * 0.7) * chop * 2.2 * near_fresh;
	}
#endif
#if WQ >= 1
	if (rain > 0.0 && dist < 90.0) {
		// rain: every drop a ring spreading out and dying away
		g += (drops(p, 0.0) + drops(p * 1.37 + 0.5, 0.5)) * rain * 1.5 * (1.0 - smoothstep(20.0, 90.0, dist));
	}
#endif
	// (bunched up on the crests, spread out in the troughs)
	float up = max(1.0 - bunch, 0.25);
	vec3 n = normalize(vec3(-g.x, up, -g.y));
	vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	// how much sky it reflects, by the broader slopes (by every ripple it sparkles)
	// (the sea's by all its waves: looked along, it's the small ones' faces,
	// here turned to the sky and there to the eye, that give it its grain)
	vec2 broad = c1 * chop * 0.6 * rippled + mix(wind_sea, wind_broad, 0.25) * seak * 1.3;
	vec3 ns = normalize(vec3(-(gs.x + broad.x), up, -(gs.y + broad.y)));
	// (a ruffled surface seen along it never mirrors like a still one: each
	// pixel takes in many small waves, the ones facing the eye most, so less
	// of the sky comes back off it and from higher up - Bruneton's fit for the
	// mean over the waves' slopes, `rough` their spread: the wind sea's, and
	// more of it the farther off, where the waves drawn one by one close in
	// are too small to draw)
	float rough = mix(0.05, mix(0.1, 0.22, clamp(sea.y, 0.0, 1.0)) * mix(0.6, 1.0, far), salt);
	// (close to, each small wave has its own share of sky: that is the sea's grain)
	vec3 nfr = normalize(mix(n, ns, mix(0.45, 1.0, far)));
	float fres = 0.02 + 0.98 * pow(1.0 - clamp(dot(nfr, eye), 0.0, 1.0), 5.0 * exp(-2.69 * rough)) / (1.0 + 22.7 * pow(rough, 1.5));
#if WQ >= 1
	// what lies under the water, bent by the ripples (but never something in front of it)
	float zd = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(zd), 1.0);
	vp.xyz /= vp.w;
	float thick = max(0.0, length(vp.xyz) - dist);
	vec2 roff = (VIEW_MATRIX * vec4(n.x, 0.0, n.z, 0.0)).xy * 1.1 * clamp(thick, 0.0, 2.0) / max(dist, 4.0);
	vec2 ruv = clamp(SCREEN_UV + roff, vec2(0.001), vec2(0.999));
	float zr = texture(depth_tex, ruv).r;
	vec4 rp = INV_PROJECTION_MATRIX * vec4(ruv * 2.0 - 1.0, NDC_Z(zr), 1.0);
	rp.xyz /= rp.w;
	if (length(rp.xyz) < dist + 0.05) {
		ruv = SCREEN_UV;
		rp = vp;
	}
	float rthick = max(0.0, length(rp.xyz) - dist);
	vec3 bed = textureLod(screen_tex, ruv, 0.0).rgb;
	// (where the bent view meets the bed, and how far that lies under the sea at rest)
	vec3 bedw = (INV_VIEW_MATRIX * vec4(rp.xyz, 1.0)).xyz;
	float below = max(__LEVEL__ - bedw.y, 0.0);
#else
	// (Low: the depth from the map, the bed showing through as the water's laid over it)
	float rthick = m.r * 3.0 / max(eye.y, 0.35);
	float thick = rthick;
	float below = m.r * 3.0;
#endif
	// (the sea's colour goes by the water there'd be at rest: a breaker's bore
	// stands a foot higher behind its front than before it, and by the water
	// really there the shallows would change colour along that line)
	float calm = mix(rthick, below / max(eye.y, 0.35), salt);
	// (the open sea runs deeper than the few metres carved into the map:
	// darker the farther out)
	// (and a beach's shelf, a stride deep for metres and then dropping away,
	// would show as two flat bands with a line between: the sea darkens
	// evenly from the waterline out, as over a bed that just keeps sloping)
	// (so the sea's depth, for its colour, is the depth of a bed that falls
	// away evenly from the waterline, taken over from the real one a few
	// strides out; over a hull or a wading man it's what water there is)
	float shelving = 0.055 * pow(clamp(into, 0.0, 120.0), 1.5);
	float depth = mix(rthick, mix(calm, min(shelving, calm * 4.0 + 0.3), smoothstep(1.0, 6.0, into)), salt);
	vec3 tr = exp(-mix(fresh_absorb, sea_absorb, salt) * depth);
	// (and the sunlight lighting the bed came down through the water first: a
	// river's channel goes dark while its shallows stay bright)
	vec3 tdown = exp(-mix(fresh_absorb, sea_absorb, salt) * calm * max(eye.y, 0.25) * 0.8);
#if WQ >= 1
	// the light the ripples focus onto the bed, dancing in the shallows. It
	// lies on the bed itself (where the bent view meets it) and comes down
	// along the sun's way through the water, so it slides across the bed as
	// the sun goes round; it's sharpest a metre or so down (just under the
	// surface the light hasn't come together yet) and fades out by three.
	// Seen from farther off the lines are finer than the eye picks out and
	// average back to the light the bed had anyway, so they fade out by
	// 90 m rather than lay a bright band along every shore at the command view
	vec2 cp = bedw.xz - sun_dir.xz / max(sun_dir.y, 0.25) * below * 0.75;
	float reach = smoothstep(0.03, 0.22, below) * (1.0 - smoothstep(1.2, 3.2, below)) * (1.0 - smoothstep(8.0, 45.0, dist));
	// (never an even net: the light comes together where the ripples above are
	// steep and regular, and is smeared to nothing between, in drifting patches)
	reach *= mix(0.25, 1.0, smoothstep(0.35, 0.7, texture(detail_tex, cp / 13.0 + vec2(water_time * 0.011, -water_time * 0.007)).r));
	if (reach > 0.0 && caustic_k > 0.0) {
		// (sunlight added to the bed's own, in the sun's colour: the sand keeps
		// its colour, warmer and brighter along the lines)
		vec3 tint = sun_col / max(max(sun_col.r, sun_col.g), max(sun_col.b, 0.001));
		bed *= 1.0 + min(caustics(cp, clamp(below / 2.5, 0.0, 1.0)), vec3(3.0)) * tint * mix(0.2, 0.3, salt) * caustic_k * reach;
	}
	// (and sand under water is wet sand: darker than the dry beach beside it)
	bed *= mix(1.0, 0.74, smoothstep(0.0, 0.05, rthick));
#endif
	// the breakers: a white front with foam trailing behind it, sand stirred up
	float surf = 0.0;
	float zone = 0.0;
	if (coast.z > 0.5 && salt > 0.5) {
		float run = surf_run(p, into);
		float s = fract(run);
		zone = smoothstep(17.0, 9.0, into) * smoothstep(-10.0, -1.0, into);
		// each breaker spills unevenly along its length, here white, there hardly at all
		float wob = texture(detail_tex, vec2(p.y / 45.0, floor(run) * 0.31)).r;
		float strength = mix(0.4, 1.0, smoothstep(0.15, 0.85, wob)) * mix(0.7, 1.15, smoothstep(0.4, 1.2, sea.x));
		// (the roller itself solid white a stride deep, a sheet of foam left
		// sliding behind it that opens into lace before the next comes)
		surf = (smoothstep(0.0, 0.02, s) * (exp(-s * 9.0) * 0.6 + exp(-s * 3.2) * 0.4) + exp(-s * 2.2) * 0.12) * strength * zone;
		surf *= mix(0.65, 1.0, smoothstep(-4.0, 1.0, into));  // (thinning as it runs up the sand)
	}
	// the surface is a sheet of flat facets a pace or two across, and up a
	// beach as flat as itself their corners reach past where the wave has
	// really come: tongues with straight sides. So on the sand the water ends
	// where its own height meets the sand's (as swash_edge has its rim drawn, in
	// the ground shader), whatever the facet says.
	float ashore = 1.0;
#if WQ >= 1
	if (coast.z > 0.5 && salt > 0.5 && into < 2.0) {
		float sand_y = (INV_VIEW_MATRIX * vec4(vp.xyz, 1.0)).y;
		float over_sand = __LEVEL__ + surge_at(p, into) * SURGE - sand_y;
		// (only against the sand itself: a hull or a man stood in the swash is not the beach)
		ashore = over_sand < -0.3 ? 1.0 : smoothstep(-0.008, 0.002, over_sand);
		surf *= ashore;
	}
#endif
	vec3 tint = mix(fresh_tint, mix(shoal_tint, sea_tint, smoothstep(1.0, 7.0, depth)), salt);
	tint = mix(tint, surf_tint, zone * 0.25);
	// water a screw or a shell has churned full of air: pale and milky, the
	// bed lost under it
	tint = mix(tint, mix(tint, shoal_tint, 0.6) * 1.15 + vec3(0.012), aer * 0.55);
	tr *= 1.0 - aer * 0.4;
	// foam: a line wherever the water meets something (the bank, a hull, a
	// pile), the breakers, whitecaps where the crests bunch up enough to break
	float l = lace(p);
#if WQ >= 1
	// (on the beach the surf's film is thin all over: only its very edge froths)
	float cw = mix(0.14, mix(0.05, 0.3, smoothstep(2.0, 8.0, into)), salt);
	// (still water leaves no white line round its banks: a few bubbles caught there, no more)
	float contact = (1.0 - smoothstep(0.0, cw, thick)) * mix(0.3, mix(0.5, 0.85, smoothstep(2.0, 8.0, into)), salt);
#else
	float contact = (1.0 - smoothstep(0.0, 0.05, m.r)) * 0.7;
#endif
	// Beach wash breaks into patches; a continuous contact line outlines the rasterized bank.
	contact *= mix(mix(0.0, 1.0, smoothstep(0.45, 0.8, l)), mix(0.12, 0.5, smoothstep(0.3, 0.75, l)), salt);
#if WQ >= 1
	// (the swash's own rim of froth is the sand's to draw - swash_edge, in the
	// ground shader: the surface is a sheet of flat facets a pace or two
	// across, and where it meets a beach as flat as itself a line drawn by its
	// own depth is those facets' outlines, not a wave's edge)
	if (coast.z > 0.5 && salt > 0.5) {
		contact *= smoothstep(0.5, 4.0, into);
	}
#endif
	// (whitecaps: the wind sea's crests breaking, the foam they leave trailing
	// behind them; none in a light air, more as it gets up and in the gusts,
	// and first where the swell's own crests heap the water up)
	float blow = smoothstep(0.25, 1.15, sea.y) + 0.12 * smoothstep(0.4, 0.8, gust) + 0.35 * smoothstep(0.2, 0.55, bunch);
	float cap_at = mix(1.1, 0.3, clamp(blow, 0.0, 1.0));
	// (never a solid sheet: the wind tears it into ribbons as it's left behind)
	vec2 wf = vec2(dot(p, WIND), dot(p, vec2(-WIND.y, WIND.x)));
	float torn = texture(foam_tex, vec2(wf.x * 0.045 - water_time * 0.02, wf.y * 0.19)).r;
	float caps = smoothstep(cap_at, cap_at + 0.55, white) * swell_k * mix(0.3, 0.78, smoothstep(0.3, 0.7, torn));
	// (the open sea's: in the shallows off a beach the waves break as surf instead)
	caps *= smoothstep(3.0, 16.0, into);
#if !BAKED_SEA
	// (without the baked sea: flecks the wind tears off the tops of the swell, more in the gusts)
	caps = smoothstep(0.3, 0.58, bunch) * mix(0.45, 1.0, smoothstep(0.4, 0.8, gust)) * smoothstep(0.5, 0.75, texture(foam_tex, p / 9.0 + WIND * water_time * 0.08).r);
#endif
	// (bubbles strung out along the lanes of the current)
	caps += smoothstep(0.66, 0.9, lane) * 0.16 * spd * lane_k;
	caps += smoothstep(0.52, 0.9, rfleck) * 0.38 * riffle;
#if WQ >= 2
	// in a blow, streaks of foam laid out down the wind
	float streak = smoothstep(0.6, 0.85, texture(foam_tex, vec2(wf.x * 0.012 - water_time * 0.01, wf.y * 0.35)).r);
	// (out where the wind has room to lay them: not in the lee of the beach's own surf)
	caps += streak * smoothstep(0.75, 1.15, sea.y) * swell_k * 0.55 * smoothstep(10.0, 35.0, into);
#endif
	float amt = clamp(contact + surf + caps, 0.0, 1.0);
	// (seen from afar the lace blurs to grey: thresholding that would break the
	// foam into blocks, so it gives way to a soft wash of white)
	float blur = smoothstep(0.04, 0.2, length(fwidth(p)));
#if BAKED_SEA
	// (but a whitecap far off is a fleck of white, not a grey smear: those keep their edges)
	float rest = clamp(amt - caps, 0.0, 1.0);
	float fleck = min(caps * caps * caps * 1.7, 0.85) * salt;
	float foam = mix(foam_of(amt, l), max(rest * rest * 0.7, fleck), blur);
#else
	float foam = mix(foam_of(amt, l), amt * amt * 0.7, blur);
#endif
	// (what a wake or a splash has left: thinner the less of it, where the
	// rest would open into lace and be gone)
	float left = clamp(dfm.g, 0.0, 1.0);
	// (thick of it - right astern, a splash's heart - it's a sheet of white with
	// only pinholes in it; the net of lace is what's left as it thins)
	float sheet = smoothstep(0.4, 0.85, left);
	float open = mix(0.16 + 1.04 * smoothstep(0.29, 0.71, l), 0.82 + 0.3 * smoothstep(0.15, 0.6, l), sheet);
	foam = 1.0 - (1.0 - foam) * (1.0 - min(left * mix(open, 0.85 * left, blur), 0.96));
	// the sky in it, and its clouds (mostly as the broad slopes of the waves
	// turn it, so a swell shows as long bands of light; the ripples sparkle)
	vec3 rr = reflect(-eye, n);
	vec3 rb = reflect(-eye, normalize(mix(n, ns, mix(0.3, 0.6, far))));
	vec3 r = vec3(rb.x, sqrt(rb.y * rb.y + rough * rough), rb.z);
	vec3 sky = mix(horizon, zenith, pow(r.y, 0.5));
	// (the clouds by the broadest slopes only, and blurred the more the flatter
	// the look: looked along, every ripple throws its own piece of sky, and
	// what the eye gets is their soft sum, never a cloud's edge)
	vec3 rc = reflect(-eye, normalize(mix(vec3(0.0, 1.0, 0.0), ns, 0.3)));
	rc.y = sqrt(rc.y * rc.y + rough * rough);
	float graze = 1.0 - smoothstep(0.08, 0.6, rc.y);
	vec2 cuv = rc.xz / (rc.y + 0.18) * 0.09 + vec2(water_time * 0.0015, water_time * 0.0007);
	float cl = smoothstep(1.0 - clouds - 0.15 - 0.15 * graze, 1.0 - clouds + 0.35 + 0.15 * graze, textureLod(detail_tex, cuv, mix(1.5, 3.5, graze)).r) * smoothstep(0.0, 0.2, rc.y);
	// (a sky that's all cloud has no gaps to mirror)
	cl = max(cl, smoothstep(0.8, 1.0, clouds) * smoothstep(0.0, 0.2, rc.y));
	sky = mix(sky, mix(horizon * 0.95, cloud_color, 0.55), cl * 0.6);
	if (terrain_reflections) { sky = vec3(0.0); }
#if WQ >= 2
	// (by the broad slopes: every ripple would shatter it)
	vec3 nm = normalize(mix(vec3(0.0, 1.0, 0.0), normalize(mix(n, ns, 0.7)), 0.45));
	// (looked down on steeply, calm water mirrors too little to show - a
	// couple of percent - so no ray is marched there: most of the screen from
	// the usual camera)
	float mirror_k = smoothstep(0.021, 0.035, 0.02 + 0.98 * pow(1.0 - clamp(eye.y, 0.0, 1.0), 5.0));
	// (and a wave's face turned to the eye throws the look down into the water:
	// marched, that ray would find the sea bed and mirror its sand)
	vec3 rm = reflect(-eye, nm);
	mirror_k *= smoothstep(0.0, 0.08, rm.y);
	vec4 mirrored = vec4(0.0);
	if (mirror_k > 0.0) {
		mirrored = mirror(VERTEX, (VIEW_MATRIX * vec4(rm, 0.0)).xyz, dist, vp.z - VERTEX.z, PROJECTION_MATRIX, INV_PROJECTION_MATRIX);
		mirrored.a *= mirror_k;
	}
	sky = mix(sky, mirrored.rgb, mirrored.a);
	SPECULAR = terrain_reflections ? 0.25 * (1.0 - mirrored.a) : 0.0;
#else
	SPECULAR = terrain_reflections ? 0.25 : 0.0;
#endif
	vec3 amb = terrain_reflections ? vec3(0.0) : mix(horizon, zenith, 0.5) * ambient;
#if WQ >= 1
	vec3 scatter = tint * (1.0 - tr);
	// (foam's not a flat white: heaped here, thin there, and the thin of it greyer)
	vec3 froth = foam_col * mix(0.78, 1.0, smoothstep(0.3, 0.75, l) * foam);
	ALBEDO = mix(scatter * (1.0 - fres), froth, foam);
	EMISSION = ((bed * tr * tdown + scatter * amb) * (1.0 - fres) + sky * fres) * (1.0 - foam) + foam_col * amb * foam * 0.6;
	// duckweed: on still fresh water a green scum gathers along the banks and
	// among the reeds, in drifts the wind has pushed into the corners; a
	// carpet of leaves each the size of a lentil, matt, with holes in it
	float scum = 0.0;
	if (salt < 0.5 && river < 0.5 && m.a > 0.5) {
		float sdrift = texture(detail_tex, p / 19.0 + vec2(0.31, 0.77)).r * 0.65 + texture(detail_tex, p / 4.3 + vec2(0.0, water_time * 0.002)).r * 0.35;
		float shoal = 1.0 - smoothstep(0.03, 0.2, m.r);
		scum = smoothstep(0.5, 0.6, sdrift + shoal * 0.2 - 0.08) * shoal * mix(0.5, 1.0, smoothstep(0.3, 0.6, texture(foam_tex, p / 0.9).r)) * (1.0 - foam);
		vec3 weed = vec3(0.055, 0.092, 0.02) * mix(0.75, 1.15, l);
		ALBEDO = mix(ALBEDO, weed, scum);
		EMISSION = EMISSION * (1.0 - scum) + weed * amb * scum * 0.5;
	}
	// (the water is all there from its very edge: it's what the bed's light
	// loses on the way up that grows with the depth, not the surface that
	// fades in. Only a finger's depth of it is thinned, to lap the bank softly)
	ALPHA = clamp(max(smoothstep(0.0, 0.07, thick), scum) + foam, 0.0, 1.0) * ashore;
#else
	// (laid over the bed: the deeper, the less of it shows through)
	// (with no bed to show through, the shallows' own colour stands in for it)
	vec3 body = mix(tint * 1.5, vec3(0.2, 0.19, 0.13), salt * (1.0 - smoothstep(0.0, 2.5, depth)) * 0.7);
	ALBEDO = mix(body * (1.0 - fres), foam_col, foam);
	EMISSION = (body * amb * 0.5 * (1.0 - fres) + sky * fres) * (1.0 - foam) + foam_col * amb * foam * 0.6;
	ALPHA = clamp(mix(0.4, 0.95, smoothstep(0.0, 4.0, depth)) + fres * 0.3 + foam, 0.0, 1.0);
#endif
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// shade lies in the water, not on it: the light a hull, a pier or a bank
	// cuts off is missing from the water under the surface, which is where the
	// sea's colour comes from. So the sun's shadow is looked up down the line
	// of sight (bent as the water bends it), part of the way to the bed, never
	// deeper than the light gets and, under a low sun, no deeper than throws
	// the shade a couple of metres along; a different depth from ripple to
	// ripple and pixel to pixel, so its edge is as soft and as uneven as a
	// shaft of shade in moving water. Foam, which floats, takes it at the surface
	vec3 sight = refract(normalize(VERTEX), (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, 0.75);
	float grain = fract(sin(dot(FRAGCOORD.xy, vec2(12.9898, 78.233))) * 43758.5453);
	float sunk = min(min(rthick * 0.5, SHADE_DEPTH), SHADE_THROW * sun_dir.y / max(length(sun_dir.xz), 0.2));
	LIGHT_VERTEX = VERTEX + sight * sunk * (0.25 + 0.5 * l + 0.25 * grain) * (1.0 - foam);
#endif
#if WQ >= 1
	ROUGHNESS = mix(mix(0.05, 0.6, foam), 0.75, scum);
#else
	ROUGHNESS = mix(0.05, 0.6, foam);
#endif
	// the sun's glitter comes off ripples far smaller than any wave drawn here:
	// a hand's breadth of water each, so it's a scatter of points, never a
	// patch of white as wide as a wave's face (close to; from far off they
	// average out)
#if WQ >= 1
	vec2 fine_r = (texture(chop_tex, p / 1.7 + WIND * water_time * 0.09).xy + texture(chop_tex, p.yx / 0.61 - vec2(water_time * 0.06, water_time * 0.045)).xy - 1.0) * 2.0;
#else
	// (Low draws only the broadest waves: its ripples are coarser, to break the glints on those)
	vec2 fine_r = (texture(chop_tex, p / 6.0 + WIND * water_time * 0.03).xy + texture(chop_tex, p.yx / 2.3 - vec2(water_time * 0.02, water_time * 0.015)).xy - 1.0) * 3.0;
#endif
	vec3 nf = normalize(vec3(n.x - fine_r.x * 0.3 * n.y, n.y, n.z - fine_r.y * 0.3 * n.y));
	NORMAL = normalize(mix((VIEW_MATRIX * vec4(nf, 0.0)).xyz, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, foam * 0.7));
	glint = (1.0 - foam) * mix(0.3, 1.0, fres) * sun_k;
#if WQ >= 1
	glint *= 1.0 - scum;
#endif
	crest_k = clamp((wpos.y - __LEVEL__) / 0.45, 0.0, 1.0) * swell_k * (1.0 - foam) * sun_k;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (lit per vertex there, which would lose every glint: the sun's glitter
	// is worked out here instead, for each pixel)
	float sd = clamp(dot(reflect(-eye, nf), sun_dir), 0.0, 1.0);
	EMISSION += sun_col * (pow(sd, 1400.0) * 4.0 + pow(sd, 160.0) * 0.16 + pow(sd, 20.0) * 0.012) * glint;
#endif
}

void light() {
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
	// the sun on the water: a hard glitter off every ripple facing it, a broad sheen round it
	float nh = clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0);
	// (not off the cool fill opposite the sun, which stands for the light of the
	// whole sky and has no disc to mirror: at dawn it lit the river with a
	// blue-white second sun)
	float disc = LIGHT_IS_DIRECTIONAL ? step(0.95, dot(LIGHT, normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz))) : 1.0;
	float sp = (pow(nh, 1600.0) * 9.0 + pow(nh, 220.0) * 0.25 + pow(nh, 30.0) * 0.025) * disc;
	SPECULAR_LIGHT += sp * glint * ATTENUATION * LIGHT_COLOR;
	// the sun through a wave's thin crest, glowing green, the more as it's behind it
	float back = pow(clamp(dot(VIEW, -LIGHT) * 0.5 + 0.5, 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += shoal_tint * crest_k * disc * (back * 0.5 + 0.06) * ATTENUATION * LIGHT_COLOR;
#endif
}
