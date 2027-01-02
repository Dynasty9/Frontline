
varying vec3 wpos;
varying float puddle;
varying float terrain_sun;
varying float rock_damp;

// BACKDROP_HEIGHT

// The ground's colour cache (GroundCache): what the colour work below worked
// out, baked once into rings round the camera, each a layer of three texture
// arrays at twice the last one's spacing, laid out by world position and
// wrapping round (a clipmap), so as the camera moves only the strip it moves
// onto is baked again. The water's edges and anything nearer than
// ground_cache_near are worked out every frame as before.
// Steep faces are kept too (any slope under this, rise over run): a cliff's
// texels are stretched down its face, but the ring is picked by the pixel's
// footprint over the map, which a steep face shrinks the same way, so a
// finer ring serves it. (Left live, at 0.7, the cliffs at a commander's height
// were a quarter of the ground and 5 ms of an M4 Pro's frame at Cinematic.)
const float GROUND_CACHE_STEEP = 9.0;
#ifdef GROUND_BAKE
// where the camera was as the tile was baked (GroundCache keeps tiles baked
// from a camera near where it is now): the fades with distance below
uniform vec3 ground_bake_eye = vec3(0.0);
#endif
// How far the camera is from here, for what fades with distance (the bake
// from far above: as from the camera that will see it).
float ground_view_d(vec3 at, vec3 cam) {
#ifdef GROUND_BAKE
	return distance(ground_bake_eye, at);
#else
	return distance(cam, at);
#endif
}
// Whether a direction isn't a number, told by its bits (isnan() may be compiled
// away on Metal).
bool ground_unreal(vec3 v) {
	return (floatBitsToUint(dot(v, vec3(1.0))) & 0x7F800000u) == 0x7F800000u;
}
#ifdef GROUND_BAKE
uniform int ground_bake_pass = 0;
// four opaque passes, RGB each (what the bake clears to, 0, reads as "not kept"):
// [col.rgb] / [ao, rough, spec + 2 where it's kept] / [n.x, n.z, puddle] /
// [rock_damp, wet_k, ring_on + grey's 16ths]
vec3 ground_bake_pack(vec3 col, float ao, vec3 n, float rough, float spec, float pud, float damp, float wet_k, float ring_on, float grey, bool keep) {
	if (ground_bake_pass == 0) {
		return col;
	}
	if (ground_bake_pass == 1) {
		return vec3(ao, rough, clamp(spec, 0.0, 1.0) + (keep ? 2.0 : 0.0));
	}
	if (ground_bake_pass == 2) {
		return vec3(n.x * 0.5 + 0.5, n.z * 0.5 + 0.5, pud);
	}
	return vec3(damp, wet_k, clamp(ring_on, 0.0, 1.0) * 0.5 + floor(clamp(grey, 0.0, 1.0) * 15.0 + 0.5));
}
#endif
#ifdef GROUND_CACHE
uniform sampler2DArray ground_cache_a : filter_linear, repeat_enable;
uniform sampler2DArray ground_cache_b : filter_linear, repeat_enable;
uniform sampler2DArray ground_cache_c : filter_linear, repeat_enable;
uniform sampler2DArray ground_cache_d : filter_linear, repeat_enable;
// how much of each ring has been baked: a tile a texel, wrapping as the rings do
uniform sampler2DArray ground_cache_ready : filter_nearest, repeat_enable;
// each ring: the middle it's baked round (x, z), its spacing, and how far
// from the middle it reaches (0: not yet)
uniform vec4 ground_cache_rings[GROUND_CACHE_RINGS];
uniform float ground_cache_size = 1024.0;  // texels across a ring
uniform float ground_cache_near = 20.0;
// the most a cache texel may be across, in pixels' footprints on the ground
uniform float ground_cache_sharp = 1.25;
// and the finest, likewise (GroundCache.FLOOR)
uniform float ground_cache_floor = 0.5;
// (measuring: what's read from the cache tinted red)
uniform bool ground_cache_tint = false;
// (measuring, FL_GROUND_CACHE_WHY=ring: see ground_cache_read)
uniform bool ground_cache_why_ring = false;
// (measuring, FL_GC_WHY_READY=ring: that ring's ready map painted over its
// window, white ready, black not; grey outside the window)
uniform int ground_cache_why_ready = -1;
// (FL_GC_WHY_READS=1 with it: the reads the ring test makes, see ground_cache_read)
uniform bool ground_cache_why_reads = false;
// (measuring, FL_GC_MAX_TAPS: the most taps along a slanted footprint)
uniform float ground_cache_max_taps = 4.0;
// (measuring, FL_GROUND_CACHE_WHY: every pixel the cache doesn't hold painted
// by why: white nearer than ground_cache_near, green no ring fine enough
// (or the finer ones' tiles not baked: yellow), blue outside every ring,
// magenta a texel the bake didn't keep; what it holds red over its colour)
#ifdef GROUND_CACHE_WHY
#define GROUND_CACHE_NOT(r, g, b) { col = vec3(r, g, b); return true; }
#else
#define GROUND_CACHE_NOT(r, g, b) { return false; }
#endif

// The colour read through a Catmull-Rom cubic (in five bilinear reads), not
// plain bilinear: the bake has already filtered to its texel, and bilinear
// blurred by about a texel again, a second softening the live ground hasn't
// (distant turf kept three quarters of its grain, on the Mac).
vec3 ground_cache_sharp_read(sampler2DArray tex, vec3 uv) {
	float size = ground_cache_size;
	vec2 at = uv.xy * size;
	vec2 t1 = floor(at - 0.5) + 0.5;
	vec2 f = at - t1;
	vec2 w0 = f * (-0.5 + f * (1.0 - 0.5 * f));
	vec2 w1 = 1.0 + f * f * (-2.5 + 1.5 * f);
	vec2 w2 = f * (0.5 + f * (2.0 - 1.5 * f));
	vec2 w3 = f * f * (-0.5 + 0.5 * f);
	vec2 w12 = w1 + w2;
	vec2 t0 = (t1 - 1.0) / size;
	vec2 t3 = (t1 + 2.0) / size;
	vec2 t12 = (t1 + w2 / w12) / size;
	vec3 c = textureLod(tex, vec3(t12.x, t0.y, uv.z), 0.0).rgb * (w12.x * w0.y);
	c += textureLod(tex, vec3(t0.x, t12.y, uv.z), 0.0).rgb * (w0.x * w12.y);
	c += textureLod(tex, vec3(t12, uv.z), 0.0).rgb * (w12.x * w12.y);
	c += textureLod(tex, vec3(t3.x, t12.y, uv.z), 0.0).rgb * (w3.x * w12.y);
	c += textureLod(tex, vec3(t12.x, t3.y, uv.z), 0.0).rgb * (w12.x * w3.y);
	float w = w12.x * w0.y + w0.x * w12.y + w12.x * w12.y + w3.x * w12.y + w12.x * w3.y;
	return max(c / w, vec3(0.0));
}

// (measuring, FL_GROUND_CACHE_WHY=ring: the first unready ring's colour,
// 0 black, 1 blue, 2 cyan, 3 green, 4 orange, 5 magenta, 6 white, 7 pink;
// 0.6 as bright when only the tap ends failed, and a third as bright when the
// rings ran out rather than the next being too coarse)
vec3 ground_cache_why_paint(int ring, float how, bool ran_out) {
	vec3 pal[8] = vec3[8](vec3(0.0), vec3(0.0, 0.0, 1.0), vec3(0.0, 1.0, 1.0), vec3(0.0, 1.0, 0.0), vec3(1.0, 0.5, 0.0), vec3(1.0, 0.0, 1.0), vec3(1.0), vec3(1.0, 0.5, 0.6));
	vec3 c = pal[clamp(ring, 0, 7)] * how;
	return ran_out ? c * 0.333 : c;
}

bool ground_cache_read(vec2 p, float dist, vec2 fdx, vec2 fdy, out vec3 col, out float ao, out vec3 n, out float rough, out float spec, out float pud, out float damp, out float wet_k, out float ring_on, out float grey) {
	col = vec3(0.0); ao = 1.0; n = vec3(0.0, 1.0, 0.0); rough = 1.0; spec = 0.5; pud = 0.0; damp = 0.0; wet_k = 0.0; ring_on = 0.0; grey = 0.0;
	if (dist < ground_cache_near) {
		GROUND_CACHE_NOT(1.0, 1.0, 1.0)
	}
	bool unready = false;
#ifdef GROUND_CACHE_WHY
	if (ground_cache_why_ready >= 0) {
		vec4 wr = ground_cache_rings[ground_cache_why_ready];
		vec2 wo = abs(p - wr.xy);
		if (max(wo.x, wo.y) > wr.w) {
			GROUND_CACHE_NOT(0.3, 0.3, 0.3)
		}
		float wspan = wr.z * ground_cache_size;
		vec3 wuv = vec3(p / wspan, float(ground_cache_why_ready));
		float rv = textureLod(ground_cache_ready, wuv, 0.0).r;
		if (ground_cache_why_reads) {
			// (R the footprint's corners' reads, G the tap ends', B the reach
			// out along the footprint in parts of a tile, 1 a whole tile)
			float wh = 2.0 * wr.z / wspan;
			float wc = min(min(textureLod(ground_cache_ready, wuv + vec3(-wh, -wh, 0.0), 0.0).r, textureLod(ground_cache_ready, wuv + vec3(wh, wh, 0.0), 0.0).r),
				min(textureLod(ground_cache_ready, wuv + vec3(wh, -wh, 0.0), 0.0).r, textureLod(ground_cache_ready, wuv + vec3(-wh, wh, 0.0), 0.0).r));
			float wlx = length(fdx);
			float wly = length(fdy);
			vec2 walong = wlx > wly ? fdx : fdy;
			vec3 wt = vec3(walong * 0.5 / wspan, 0.0);
			float wtap = min(textureLod(ground_cache_ready, wuv + wt, 0.0).r, textureLod(ground_cache_ready, wuv - wt, 0.0).r);
			GROUND_CACHE_NOT(wc, wtap, clamp(0.5 * max(wlx, wly) / (wr.z * float(ground_cache_size) / 8.0), 0.0, 1.0))
		}
		GROUND_CACHE_NOT(rv, rv, rv)
	}
	// (measuring, FL_GROUND_CACHE_WHY=ring: an unready pixel painted by the
	// first ring found unready, r = ring / 8, and by which reads failed: g 1
	// the footprint's corners, g 0.5 only the tap ends; b = rings unready / 8)
	int why_ring = -1;
	float why_how = 0.0;
	float why_n = 0.0;
#endif
	// A pixel's footprint on the ground is long and thin where the ground is
	// seen at a slant: the ring is picked by its width (the finest detail the
	// pixel can still show), and up to four taps along its length average what
	// it covers that way, as the hardware's anisotropic filtering does for the
	// ground's own textures. (Picked by its length, distant ground came out
	// soft across: the grain of the turf and the small stones smoothed away.)
	float lx = length(fdx);
	float ly = length(fdy);
	vec2 along = lx > ly ? fdx : fdy;
	float footprint = max(min(lx, ly), 1e-5);
	float reach_out = 0.5 * max(lx, ly);
	for (int i = 0; i < GROUND_CACHE_RINGS; i++) {
		vec4 ring = ground_cache_rings[i];
		vec2 off = abs(p - ring.xy);
		// (three texels short of the edge, so the filtering never reaches past it)
		// (and no finer than a pixel's footprint over the ground: the rings have
		// no mipmaps, and a finer one would shimmer)
		if (ring.w <= 0.0 || max(off.x, off.y) > ring.w - ring.z * 3.0 - reach_out || ring.z < footprint * ground_cache_floor) {
			continue;
		}
		// (nor much coarser than one: there the bake would blur what the
		// pixels can still show, the grain of the soil and the shapes of the
		// stones, so it's worked out as before)
		if (ring.z > footprint * ground_cache_sharp) {
			if (unready) {
#ifdef GROUND_CACHE_WHY
				if (ground_cache_why_ring) {
					GROUND_CACHE_NOT(ground_cache_why_paint(why_ring, why_how, false).r, ground_cache_why_paint(why_ring, why_how, false).g, ground_cache_why_paint(why_ring, why_how, false).b)
				}
#endif
				GROUND_CACHE_NOT(1.0, 1.0, 0.0)
			}
			GROUND_CACHE_NOT(0.0, 1.0, 0.0)
		}
		float span = ring.z * ground_cache_size;
		vec3 uv = vec3(p / span, float(i));
		// every tile the filtering reaches baked (the corners of its footprint)
		// (two texels out: the cubic reads that far)
		float h = 2.0 * ring.z / span;
		float ready = textureLod(ground_cache_ready, vec3(uv.xy + vec2(-h, -h), uv.z), 0.0).r;
		ready = min(ready, textureLod(ground_cache_ready, vec3(uv.xy + vec2(h, h), uv.z), 0.0).r);
		ready = min(ready, textureLod(ground_cache_ready, vec3(uv.xy + vec2(h, -h), uv.z), 0.0).r);
		ready = min(ready, textureLod(ground_cache_ready, vec3(uv.xy + vec2(-h, h), uv.z), 0.0).r);
#ifdef GROUND_CACHE_WHY
		float corners_ready = ready;
#endif
		// (and the ends of the taps)
		vec2 tap_uv = along * 0.5 / span;
		ready = min(ready, textureLod(ground_cache_ready, vec3(uv.xy + tap_uv, uv.z), 0.0).r);
		ready = min(ready, textureLod(ground_cache_ready, vec3(uv.xy - tap_uv, uv.z), 0.0).r);
#ifdef GROUND_CACHE_WHY
		// (measuring, FL_GC_WHY_READS=1 without FL_GC_WHY_READY: the first ring
		// a pixel tries, its reads as this loop makes them: R the corners, G
		// all six, B = ring / 8)
		if (ground_cache_why_reads) {
			// (the ring by colour: 0 red, 1 orange, 2 yellow, 3 cyan, 4 magenta,
			// 5 purple, 6 grey, 7 brown; a third as bright when a tap end
			// failed, black when a corner did)
			vec3 rpal[8] = vec3[8](vec3(1.0, 0.0, 0.0), vec3(1.0, 0.5, 0.0), vec3(1.0, 1.0, 0.0), vec3(0.0, 1.0, 1.0), vec3(1.0, 0.0, 1.0), vec3(0.5, 0.0, 1.0), vec3(0.5), vec3(0.5, 0.25, 0.0));
			vec3 rc = corners_ready < 0.5 ? vec3(0.0) : rpal[i] * (ready < 0.5 ? 0.333 : 1.0);
			GROUND_CACHE_NOT(rc.r, rc.g, rc.b)
		}
#endif
		if (ready < 0.5) {
#ifdef GROUND_CACHE_WHY
			if (why_ring < 0) {
				why_ring = i;
				why_how = corners_ready < 0.5 ? 1.0 : 0.6;
			}
			why_n += 1.0;
#endif
			unready = true;
			continue;
		}
		int taps = int(clamp(ceil(2.0 * reach_out / max(ring.z, footprint)), 1.0, ground_cache_max_taps));
		vec3 b = vec3(0.0);
		vec3 c = vec3(0.0);
		vec3 a = vec3(0.0);
		vec2 dxy = vec2(0.0);
		for (int k = 0; k < taps; k++) {
			vec3 tuv = vec3(uv.xy + tap_uv * ((float(k) + 0.5) / float(taps) * 2.0 - 1.0), uv.z);
			b += textureLod(ground_cache_b, tuv, 0.0).rgb;
#ifdef GROUND_CACHE_BILINEAR
			a += textureLod(ground_cache_a, tuv, 0.0).rgb;
#else
			a += ground_cache_sharp_read(ground_cache_a, tuv);
#endif
			c += textureLod(ground_cache_c, tuv, 0.0).rgb;
			dxy += textureLod(ground_cache_d, tuv, 0.0).rg;
		}
		float inv = 1.0 / float(taps);
		b *= inv;
		// (any texel the filtering blends in not kept pulls this under 2)
		if (b.z < 1.999) {
			GROUND_CACHE_NOT(1.0, 0.0, 1.0)
		}
		col = a * inv;
		c *= inv;
		// (the packed ring and grey from the middle only: an average would mix the packing)
		vec3 d = vec3(dxy * inv, textureLod(ground_cache_d, uv, 0.0).b);
		ao = b.x;
		rough = b.y;
		spec = b.z - 2.0;
		vec2 nxz = c.xy * 2.0 - 1.0;
		n = normalize(vec3(nxz.x, sqrt(max(0.0, 1.0 - dot(nxz, nxz))), nxz.y));
		pud = c.z;
		damp = d.x;
		wet_k = d.y;
		grey = floor(d.z) / 15.0;
		ring_on = fract(d.z) * 2.0;
		// (here and there the normal comes out of the cache as no number at all.
		// It is one black dot in the picture, but caught by the mountains'
		// reflection, Atmosphere._terrain_probe, it spread through all of that and
		// every lit surface on the map went black. Of all that's read only this
		// needs looking at, and looking at everything cost 0.3 ms a frame.)
		if (ground_unreal(n)) {
			GROUND_CACHE_NOT(1.0, 0.0, 1.0)
		}
#ifdef GROUND_CACHE_WHY
		col = mix(col, vec3(0.6, 0.0, 0.0), 0.6);
		// (and with the ring paint on, cyan: proof the switch reaches the ground)
		if (ground_cache_why_ring) {
			col = vec3(0.0, 0.8, 0.8);
		}
#endif
		return true;
	}
	if (unready) {
#ifdef GROUND_CACHE_WHY
		if (ground_cache_why_ring) {
			GROUND_CACHE_NOT(ground_cache_why_paint(why_ring, why_how, true).r, ground_cache_why_paint(why_ring, why_how, true).g, ground_cache_why_paint(why_ring, why_how, true).b)
		}
#endif
		GROUND_CACHE_NOT(1.0, 1.0, 0.0)
	}
	GROUND_CACHE_NOT(0.0, 0.0, 1.0)
}
#endif

float dfm(vec2 p) {
	if (max(abs(p.x), abs(p.y)) >= __MAP_HALF__) { return backdrop(p); }
	return terrain_height(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
}

// GROUND_LOD_BAND: the share of a grid's reach over which its vertices slide onto the next grid
const float LOD_BAND = 0.3;
// How far the chunks' edge curtains hang below the ground (Atmosphere._grid_mesh):
// more than the most a distant block's coarse edge strays from a chunk's beside it.
const float SKIRT_DEPTH = 6.0;

void vertex() {
	// (the curtain's lower edge comes marked with a height of -1)
	float skirt = VERTEX.y < -0.5 ? SKIRT_DEPTH : 0.0;
	VERTEX.y = -skirt;
	// A battlefield chunk's grid (UV2: its level and spacing; UV: the vertex's
	// index on it). Over the last part of each grid's reach every other vertex
	// slides onto its neighbour (odd columns back, odd rows on), which folds
	// the grid's triangles into the next grid's, exactly: a chunk drawn on the
	// coarser grid then looks the same (Atmosphere._ground_lod).
	if (UV2.y > 0.0) {
		vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		at.y = dfm(at.xz);
		float d = distance(lod_eye, at);
		vec2 idx = UV;
		float spacing = UV2.y;
		for (int level = int(UV2.x + 0.5); level < 3; level++) {
			float reach = lod_ranges[level];
			float m = clamp((d - reach * (1.0 - LOD_BAND)) / (reach * LOD_BAND), 0.0, 1.0);
			if (m <= 0.0) {
				break;
			}
			vec2 odd = mod(idx, 2.0);
			vec2 slide = vec2(-odd.x, odd.y);
			VERTEX.xz += slide * spacing * m;
			if (m < 1.0) {
				break;
			}
			idx = (idx + slide) * 0.5;
			spacing *= 2.0;
		}
	}
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// The browser lights vertices, so displaced mountains need their slope here too.
	if (vertex_lit) {
		float spacing = max(abs(wpos.x), abs(wpos.z)) >= __MAP_HALF__ ? 16.0 : 1.0;
		float dx = dfm(wpos.xz + vec2(spacing, 0.0)) - dfm(wpos.xz - vec2(spacing, 0.0));
		float dz = dfm(wpos.xz + vec2(0.0, spacing)) - dfm(wpos.xz - vec2(0.0, spacing));
		NORMAL = normalize(vec3(-dx, 2.0 * spacing, -dz));
	}
	if (abs(wpos.x) < __MAP_HALF__ && abs(wpos.z) < __MAP_HALF__) {
		float d = dfm(wpos.xz);
		VERTEX.y += d;
		wpos.y += d;
	} else {
		float d = backdrop(wpos.xz);
		VERTEX.y += d;
		wpos.y += d;
	}
}

float hgt(vec2 p) {
	return texture(detail_tex, p / 9.0).r * 0.6 + texture(detail_tex, p / 2.3 + 0.31).r * 0.4;
}

// On level ground the side projections together contribute less than one
// part in 65536. Retain their original mip footprints where the hillside turns.
bool top_projection(vec3 weights) {
	return weights.x + weights.z < (1.0 / 65536.0);
}

// Packed scans are sRGB colour; every blend below happens in linear light on both renderers.
vec3 scan_linear(vec3 c) {
	if (OUTPUT_IS_SRGB) {
		c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
	}
	return c;
}

vec4 surface_color(float layer, vec3 p, vec3 weights) {
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec4 y = texture(material_colors, vec3(p.xz, layer));
	y.rgb = scan_linear(y.rgb);
	if (top_projection(weights)) { return y; }
	vec4 x = textureGrad(material_colors, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_colors, vec3(p.xy, layer), dx.xy, dy.xy);
	x.rgb = scan_linear(x.rgb);
	z.rgb = scan_linear(z.rgb);
	return x * weights.x + y * weights.y + z * weights.z;
}

// The same, given the coordinate's screen derivatives: for reads inside a branch
// that neighbouring pixels may not take, where dFdx would read a pixel that isn't
// running and pick the wrong mip.
vec4 surface_color_grad(float layer, vec3 p, vec3 weights, vec3 dx, vec3 dy) {
	vec4 y = textureGrad(material_colors, vec3(p.xz, layer), dx.xz, dy.xz);
	y.rgb = scan_linear(y.rgb);
	if (top_projection(weights)) { return y; }
	vec4 x = textureGrad(material_colors, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_colors, vec3(p.xy, layer), dx.xy, dy.xy);
	x.rgb = scan_linear(x.rgb);
	z.rgb = scan_linear(z.rgb);
	return x * weights.x + y * weights.y + z * weights.z;
}

// A scan's relief: normal XY, baked crevice visibility and roughness, in one
// linear-data texture (on Compatibility a flat, rough stand-in: see above).
vec4 surface_scan(vec3 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec4(0.5, 0.5, 0.8, 0.9);
#else
	return texture(material_surfaces, uv);
#endif
}

// Normal XY, baked crevice visibility and roughness share one linear-data texture.
vec2 surface_data(float layer, vec3 p, vec3 weights, vec3 geometric, out vec3 mapped) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// This renderer uses a flat normal and the same crevice and roughness on every face.
	mapped = geometric;
	return vec2(0.8, 0.9);
#else
	vec3 dx = dFdx(p), dy = dFdy(p);
	vec4 y = surface_scan(vec3(p.xz, layer));
	vec2 ny = y.rg * 2.0 - 1.0;
	vec3 ty = vec3(geometric.x + ny.x, geometric.y * sqrt(max(0.0, 1.0 - dot(ny, ny))), geometric.z + ny.y);
	if (top_projection(weights)) {
		mapped = normalize(ty);
		return y.ba;
	}
	vec4 x = textureGrad(material_surfaces, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_surfaces, vec3(p.xy, layer), dx.xy, dy.xy);
	vec2 nx = x.rg * 2.0 - 1.0;
	vec2 nz = z.rg * 2.0 - 1.0;
	vec3 tx = vec3(geometric.x * sqrt(max(0.0, 1.0 - dot(nx, nx))), geometric.y + nx.y, geometric.z + nx.x);
	vec3 tz = vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z * sqrt(max(0.0, 1.0 - dot(nz, nz))));
	mapped = normalize(tx * weights.x + ty * weights.y + tz * weights.z);
	return x.ba * weights.x + y.ba * weights.y + z.ba * weights.z;
#endif
}

// (with the coordinate's screen derivatives: see surface_color_grad)
vec2 surface_data_grad(float layer, vec3 p, vec3 weights, vec3 geometric, vec3 dx, vec3 dy, out vec3 mapped) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	mapped = geometric;
	return vec2(0.8, 0.9);
#else
	vec4 y = textureGrad(material_surfaces, vec3(p.xz, layer), dx.xz, dy.xz);
	vec2 ny = y.rg * 2.0 - 1.0;
	vec3 ty = vec3(geometric.x + ny.x, geometric.y * sqrt(max(0.0, 1.0 - dot(ny, ny))), geometric.z + ny.y);
	if (top_projection(weights)) {
		mapped = normalize(ty);
		return y.ba;
	}
	vec4 x = textureGrad(material_surfaces, vec3(p.zy, layer), dx.zy, dy.zy);
	vec4 z = textureGrad(material_surfaces, vec3(p.xy, layer), dx.xy, dy.xy);
	vec2 nx = x.rg * 2.0 - 1.0;
	vec2 nz = z.rg * 2.0 - 1.0;
	vec3 tx = vec3(geometric.x * sqrt(max(0.0, 1.0 - dot(nx, nx))), geometric.y + nx.y, geometric.z + nx.x);
	vec3 tz = vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z * sqrt(max(0.0, 1.0 - dot(nz, nz))));
	mapped = normalize(tx * weights.x + ty * weights.y + tz * weights.z);
	return x.ba * weights.x + y.ba * weights.y + z.ba * weights.z;
#endif
}

vec3 surface_relief(vec3 normal, float height, float strength) {
	vec3 dx = dFdx(wpos); vec3 dy = dFdy(wpos);
	// (a triangle folded shut or seen edge-on has no face: normalising nothing
	// gives a NaN, and one of those in the terrain's reflection capture turns
	// every surface on the map black)
	vec3 face = cross(dx, dy);
	float area = length(face);
	if (!(area > 1e-16)) {
		return normal;
	}
	face /= area;
	face *= sign(dot(face, normal));
	vec3 r1 = cross(dy, face); vec3 r2 = cross(face, dx);
	float det = dot(dx, r1);
	vec3 gradient = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	return normalize(normal - gradient * strength / max(abs(det), 0.000001));
}

// The scree scan, greyed towards the rock it broke from.
vec4 debris_scan(vec3 uv, vec3 weights, vec3 dx, vec3 dy) {
	vec4 debris = surface_color_grad(1.0, uv, weights, dx, dy);
	float luma = dot(debris.rgb, vec3(0.2126, 0.7152, 0.0722));
	debris.rgb = mix(vec3(luma), debris.rgb, 0.18) * vec3(0.90, 0.97, 1.03);
	return debris;
}

float height_blend(float bed, float deposit, float coverage) {
	vec2 relief = vec2(bed * 0.36 + 1.0 - coverage, deposit * 0.36 + coverage);
	vec2 weight = max(relief - max(relief.x, relief.y) + 0.18, vec2(0.0));
	return weight.y / max(0.001, weight.x + weight.y);
}

// What the soil holds decides the turf: hollows, drainage lines and river banks
// stay lush, crests and banks facing the sun dry to thin straw, and broad soil
// differences part one pasture from the next even where the ground lies flat.
// Atmosphere.meadow_moisture() repeats this for the grass clumps; keep them alike.
float meadow_moisture(vec2 p, vec4 surface, vec3 geometric, float slope, vec2 warp, float rise) {
	float hollow = clamp((surface.g - 0.5) * 5.0, -1.0, 1.0);
	float damp = smoothstep(0.04, 0.5, surface.a);
	vec2 sun_ground = sun_direction.xz / max(length(sun_direction.xz), 0.001);
	float sunward = dot(geometric.xz, sun_ground);
	vec2 q = p + (warp - 0.5) * 260.0;
	float soil = texture(detail_tex, q / 1900.0 + 0.27).r * 0.65 + texture(detail_tex, q / 560.0 + 0.61).r * 0.35;
	// (soil thins on the hills above the valley floor)
	float thin = smoothstep(10.0, 55.0, rise) * 0.35;
	return clamp(0.62 + hollow * 0.32 + damp * 0.42 - sunward * 1.5 - slope * 0.2 + (soil - 0.5) * 1.3 - thin, 0.0, 1.0);
}

// Pasture is photographed at three scales: a drone survey of grazed grassland
// over 90 and 230 m for the patterns one field makes, and leafy blades and dry
// turf at 2 m. Each is drawn twice, turned against itself, so no repeat lines up
// into rows. Damp ground takes the survey's green with the leafy scan's light and
// shade; thin dry turf shows through first where its own relief stands highest.
vec3 survey_grass(vec2 uv) {
	// (only its broad colour: read sharp, the stones' dark rims and the paler
	// ones that pass the test below still drew rings like flagstones in the turf;
	// the blades and the turf scan give the fine detail)
	vec3 here = scan_linear(texture(material_colors, vec3(uv, 7.0), 4.0).rgb);
	vec3 around = scan_linear(texture(material_colors, vec3(uv, 7.0), 6.0).rgb);
	vec3 lum = vec3(0.2126, 0.7152, 0.0722);
	float bright = dot(here, lum) / max(dot(around, lum), 0.0001);
	return mix(here, around, smoothstep(1.08, 1.5, bright));
}

vec3 meadow_color(vec2 p, float moisture, float blend) {
	vec2 turned = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// (the survey scaled to the leafy scan's mean light, for its light and shade)
	vec3 blades_a = scan_linear(texture(material_colors, vec3(p * 0.5, 7.0)).rgb) * (0.2445 / 0.0747);
	vec3 blades_b = scan_linear(texture(material_colors, vec3(turned * 0.43 + 0.37, 7.0)).rgb) * (0.2445 / 0.0747);
#else
	vec3 blades_a = scan_linear(texture(meadow_grass, p * 0.5).rgb);
	vec3 blades_b = scan_linear(texture(meadow_grass, turned * 0.43 + 0.37).rgb);
#endif
	float light_a = dot(blades_a, vec3(0.2126, 0.7152, 0.0722));
	float light_b = dot(blades_b, vec3(0.2126, 0.7152, 0.0722));
	float blades = mix(light_a, light_b, height_blend(light_a * 2.5, light_b * 2.5, blend));
	vec4 turf_a = texture(material_colors, vec3(p * 0.5, 6.0));
	vec4 turf_b = texture(material_colors, vec3(turned * 0.47 + 0.61, 6.0));
	float turf_mix = height_blend(turf_a.a, turf_b.a, blend);
	vec3 turf = scan_linear(mix(turf_a.rgb, turf_b.rgb, turf_mix));
	float turf_relief = mix(turf_a.a, turf_b.a, turf_mix);
	// (the survey's stones, a metre across at this scale and pale, are its grass
	// round them instead: blown up from a drone's height they read as blurred
	// white blots strewn on the field, the same blots every 90 m)
	vec3 survey_a = survey_grass(p / 90.0);
	vec3 survey_b = survey_grass(turned / 230.0 + 0.19);
	vec3 survey = survey_a * 0.6 + survey_b * 0.4;
	// (the scans' mean linear luminance: leafy grass 0.2445, the survey 0.0747)
	vec3 lush = survey * vec3(0.85, 1.15, 1.8) * pow(max(blades, 0.0) / 0.2445, 0.75);
	float grazing = dot(survey, vec3(0.2126, 0.7152, 0.0722)) / 0.0747;
	vec3 cured = turf * vec3(0.72, 0.8, 0.74) * mix(1.0, grazing, 0.5);
	// (the steppe's grass cures on the stem, feather grass and fescue gone to
	// a pale gold, not the grey-brown of grazed pasture)
	// In drifts a few hundred metres across it's paler or greyer (wormwood and
	// sage among it), so the steppe isn't one flat colour to the horizon.
	float straw_drift = texture(detail_tex, p / 170.0 + 0.4).r;
	float straw = land_straw * (0.45 + 0.85 * straw_drift);
	cured *= mix(vec3(1.0), vec3(1.26, 1.1, 0.78), straw);
	cured = mix(cured, cured * vec3(0.86, 0.96, 0.92), land_straw * smoothstep(0.55, 0.3, straw_drift) * 0.7);
	// (cured grass is bleached, nearer grey than yellow, and what's still green
	// among it is a dull olive, never a lawn)
	float cured_l = dot(cured, vec3(0.2126, 0.7152, 0.0722));
	cured = mix(cured, cured_l * vec3(1.3, 1.04, 0.56), min(land_straw * 1.4, 0.85));
	float lush_l = dot(lush, vec3(0.2126, 0.7152, 0.0722));
	lush = mix(lush, lush_l * vec3(1.13, 1.0, 0.44), min(land_straw * 1.3, 0.8));
	// Where the dry turf breaks through is the soil's doing, in drifts a metre
	// or two across over two noises that never repeat in step; the scan's own
	// high spots (which repeat every 2 m, a pale spot in the same place in each
	// tile) only rag their edges.
	float drift = texture(detail_tex, p / 17.0 + 0.47).r * 0.6 + texture(detail_tex, turned / 41.0 + 0.13).r * 0.4;
	float dry_height = mix(turf_relief, smoothstep(0.3, 0.7, drift), 0.7);
	return mix(lush, cured, height_blend(blades * 1.6, dry_height, 1.0 - moisture));
}

// Where a bog opens into water: pools a few strides across, and narrow leads
// winding between the reed beds (Grass.bog_pool() repeats it for the reeds).
float bog_pool(vec2 p) {
	float pool = texture(detail_tex, p / 57.0 + 0.31).r * 0.7 + texture(detail_tex, p / 13.0 + 0.77).r * 0.3 - BOG_POOL;
	float lead = BOG_LEAD - abs(texture(detail_tex, p / 130.0 + 0.63).r * 0.8 + texture(detail_tex, p / 21.0 + 0.17).r * 0.2 - 0.5);
	return max(pool, lead);
}

// Fine rounded grains share the sand's warm palette; mountain scree reads as giant chips here.
vec3 shore_gravel_color(vec2 p) {
	vec3 scan = texture(material_colors, vec3(p * 0.65, 5.0)).rgb;
	if (OUTPUT_IS_SRGB) {
		scan = mix(scan / 12.92, pow((scan + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), scan));
	}
	float luma = dot(scan, vec3(0.2126, 0.7152, 0.0722));
	return mix(vec3(luma), scan, 0.4) * vec3(1.12, 1.09, 1.02);
}

// A surface normal opposes the height gradient: the far side of a rut
// rises out of the depression, so its normal points back into the rut.
vec3 track_normal(vec3 base, vec2 outward, float slope, float coverage) {
	return normalize(base - vec3(outward.x, 0.0, outward.y) * slope * coverage);
}

void fragment() {
	vec2 p = wpos.xz;
	float old_water = 0.0;  // rain left standing in shell holes and on trodden mud (set with the scars below)
	float bog_still = 0.0;  // a bog's open pool: still water, glassy (set with the fen below)
	if (texture(trench_mask, (p + __MAP_HALF__) / __MAP_SIZE__).r > 0.5) {
		discard;
	}
	// The sun's shadow map wants only where the ground is, and the trench cut
	// above is all of that. Its colour work below (which the trench
	// discard keeps from being dropped as unused) cost ~4 ms a frame on High
	// drawn again into each shadow cascade.
	if (!IN_SHADOW_PASS) {
		float edge = max(abs(p.x), abs(p.y));
		vec3 g_col = vec3(0.0);
		vec3 g_n = vec3(0.0, 1.0, 0.0);
		float g_ao = 1.0;
		float g_rough = 1.0;
		float g_spec = 0.5;
		float g_wet_k = 0.0;
		float g_ring_on = 0.0;
		float g_grey = 0.0;
		bool g_keep = false;
		bool from_cache = false;
#ifdef GROUND_CACHE
		float c_puddle = 0.0;
		float c_damp = 0.0;
		from_cache = ground_cache_read(p, distance(CAMERA_POSITION_WORLD, wpos), dFdx(p), dFdy(p), g_col, g_ao, g_n, g_rough, g_spec, c_puddle, c_damp, g_wet_k, g_ring_on, g_grey);
		// (the whole of each 2x2 block of pixels one way or the other: the colour
		// work takes screen derivatives, which need all four of them running it.
		// Twice, as a block's diagonal pixels see each other only through a third.)
#ifndef GROUND_CACHE_ONLY
		float fc = from_cache ? 1.0 : 0.0;
		fc = fwidthFine(fc) > 0.0 ? 0.0 : fc;
		fc = fwidthFine(fc) > 0.0 ? 0.0 : fc;
		from_cache = fc > 0.5;
#endif
		if (from_cache && ground_cache_tint) {
			g_col = mix(g_col, vec3(0.6, 0.0, 0.0), 0.6);
		}
		if (from_cache) {
			puddle = c_puddle;
			rock_damp = c_damp;
			// (the hills' and the scenery's shadow, which the sun moves: never kept)
			terrain_sun = min(texture(surface_bake, (p + __MAP_HALF__) / __MAP_SIZE__).b,
				texture(scenery_bake, (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0)).b);
		}
#endif
#ifdef GROUND_CACHE_ONLY
		// (measuring: nothing but the cache drawn; what it doesn't hold flat grey)
		if (!from_cache) {
			g_col = vec3(0.18);
		}
#else
		if (!from_cache) {
		float b = texture(biome_tex, (p + __BIOME_HALF__) / __BIOME__).r;
		float d1 = texture(detail_tex, p / 41.0).r;
		float d2 = texture(detail_tex, p / 7.0 + 0.37).r;
		float d3 = texture(detail_tex, p / 1.7 + 0.71).r;
		// (the edge of bare ground frays: the turf creeps out over it in tongues
		// and tussocks and gives up in scabs and hoof-sized holes, not a clean line)
		float dirt_m = smoothstep(0.62, 0.74, b + (d1 - 0.5) * 0.18 + (d2 - 0.5) * 0.09 + (d3 - 0.5) * 0.05) * (1.0 - land_dry);
		dirt_m *= bare_ground;
		float dry_m = smoothstep(0.42, 0.66, d1 * 0.55 + b * 0.55);
		vec3 grass = mix(grass_a, grass_b, smoothstep(0.25, 0.75, d2));
		vec3 col = mix(grass, dry, dry_m * 0.7);
		vec3 soil = mix(dirt, mud, smoothstep(0.3, 0.8, d1) * 0.6);
		soil *= 0.9 + 0.2 * d2;
		col = mix(col, soil, dirt_m);
		col *= 0.9 + 0.2 * d3;
		int field_crop = 0;
		vec3 field_col = vec3(0.0);
		float field_in = 0.0;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// The farmland: each field its crop's ground, in from its headland
		// (the grass strip inside the hedge where the tractor turns), drilled
		// in rows along its length, and every one of them a little unlike its
		// neighbours of the same crop: sown a week apart, a different seed, a
		// wetter corner. The crop doesn't hide the ground under it, the scan's
		// grain and the soil's light and dark still come through.
		vec2 field_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
		ivec2 field_n = textureSize(field_map, 0);
		vec4 field = texelFetch(field_map, clamp(ivec2(field_uv * vec2(field_n)), ivec2(0), field_n - 1), 0);
		int crop = int(field.r * 255.0 + 0.5);
		if (crop > 0 && field_n.x > 1) {
			float inside = smoothstep(0.2, 0.9, texture(field_map, field_uv).a);
			field_crop = crop;
			float heading = field.g * PI;
			vec2 along_v = vec2(cos(heading), sin(heading));
			float across = dot(p, vec2(-along_v.y, along_v.x));
			float along = dot(p, along_v);
			float own = field.b;
			// (the soil itself, light where it's dried, dark where it's damp)
			float grain = (d1 - 0.5) * 0.5 + (d2 - 0.5) * 0.35 + (d3 - 0.5) * 0.2;
			vec3 earth = mix(dirt, mud, 0.45 + (own - 0.5) * 0.4) * (0.95 + grain * 0.6);
			vec3 crop_col = col;
			float cover = 1.0;
			if (crop == 1) {
				// ploughed: furrows every 0.4 m, their shadowed sides and
				// the turned slices catching the light
				float furrow = 0.5 + 0.5 * sin(across * TAU / 0.42);
				crop_col = earth * mix(0.72, 1.06, furrow) * mix(0.88, 1.0, own);
			} else if (crop == 2) {
				// ripe wheat: straw gold, grey-green where it ripened late,
				// combed by the wind in long soft streaks
				vec3 straw = mix(dry * vec3(1.18, 1.08, 0.78), dry * vec3(1.02, 1.0, 0.82), own);
				float streak = texture(detail_tex, vec2(along / 60.0, across / 9.0) + own).r;
				crop_col = straw * (0.86 + 0.24 * streak + grain * 0.35);
				crop_col = mix(crop_col, grass_a * 1.05, smoothstep(0.66, 0.9, d1) * 0.25);
				// the sprayer's tramlines, a wheel's width of earth every 18 m
				float tram = abs(mod(across, 18.0) - 9.0);
				crop_col = mix(crop_col, earth * 0.9, (smoothstep(0.25, 0.35, tram) - smoothstep(0.75, 0.85, tram)) * 0.8);
			} else if (crop == 3) {
				// a green crop (beet, potatoes, young maize) in drills 0.75 m
				// apart, the earth showing between the rows
				float drill = smoothstep(0.15, 0.4, abs(fract(across / 0.75) - 0.5) * 2.0);
				vec3 leaf = mix(grass_a * vec3(0.8, 0.98, 0.8), grass_b * vec3(0.85, 1.0, 0.78), own) * (0.85 + grain * 0.5);
				crop_col = mix(leaf, earth, drill * 0.55);
			} else if (crop == 4) {
				// stubble: the cut straw pale, the combine's swaths a little
				// lighter and darker in turn, the bales gone
				vec3 cut = mix(dry, dirt, 0.25 + own * 0.2) * vec3(1.1, 1.05, 0.92);
				float swath = step(0.5, fract(across / 9.0));
				crop_col = cut * mix(0.92, 1.05, swath) * (0.95 + grain * 0.5);
			} else if (crop == 5) {
				// rapeseed in flower: a muted mustard over its green, thinner
				// where it was drilled late
				vec3 bloom = vec3(0.16, 0.13, 0.014) * mix(0.85, 1.05, own);
				crop_col = mix(grass_a * 0.9, bloom, smoothstep(0.25, 0.6, d2 * 0.6 + d1 * 0.4 + own * 0.2)) * (0.92 + grain * 0.4);
			} else if (crop == 6) {
				// a hay meadow mown in strips: the mower's passes light and
				// dark along the field
				float pass = step(0.5, fract(across / 4.0));
				crop_col = mix(grass_b, dry, 0.18 + own * 0.15) * mix(0.9, 1.08, pass) * (0.95 + grain * 0.3);
			} else {
				// grazed pasture: its own green, a shade off the next field's
				crop_col = mix(grass_a, grass_b, own) * mix(0.92, 1.04, own) * (0.95 + grain * 0.3);
			}
			col = mix(col, crop_col, inside * cover);
			dirt_m *= 1.0 - inside;
			field_col = crop_col;
			field_in = inside * cover;
		}
#endif
		puddle = wet * smoothstep(0.6, 0.66, d1 * 0.7 + d2 * 0.3 + dirt_m * 0.12);
		col *= 1.0 - wet * 0.3;
		col = mix(col, col * 0.35 + vec3(0.01, 0.012, 0.015), puddle);
		// the shore: sand along the sea, a muddy bank along fresh water, the
		// bed darker and wet under the water
		vec4 wm = texture(water_mask, (p + __MAP_HALF__) / __MAP_SIZE__);
		if (abs(p.x) >= __MAP_HALF__ || abs(p.y) >= __MAP_HALF__) {
			wm = scenery_sea_mask(p, sea_x);
			if (wm.a < 0.5 && wm.g <= 0.0) { wm = scenery_river_mask(p); }
			// The broad coastal slope can stand well above the water mask below it.
			wm *= 1.0 - smoothstep(0.0, 6.0, wpos.y);
		}
		// (linear colours, like the rest: pale sand, dark wet mud)
		vec3 sand = vec3(0.38, 0.31, 0.19) * (0.88 + 0.24 * d2) * (0.92 + 0.16 * d3);
		vec3 bank = mix(vec3(0.04, 0.032, 0.021), vec3(0.068, 0.054, 0.035), d3) * (0.9 + 0.2 * d2);
		// a river's bank is no kerb of mud a set width wide: here the turf comes
		// down to the water, there the bank is bare for metres. And the mud is dark
		// only where it's wet, a hand's breadth above the water: higher up it dries
		// pale, silt with gravel washed out of it lying in drifts
		float fresh = 1.0 - wm.b;
		float over = wpos.y - (-0.450);
		float ragged = wm.g + fresh * smoothstep(0.0, 0.3, wm.g) * (1.0 - wm.a) * ((d1 - 0.5) * 1.1 + (d2 - 0.5) * 0.5);
		float damp = 1.0 - smoothstep(0.02, 0.14, over + (d2 - 0.5) * 0.1 + (d3 - 0.5) * 0.06);
		vec3 silt = vec3(0.09, 0.073, 0.048) * (0.85 + 0.3 * d3);
		float pebbles = smoothstep(0.6, 0.72, texture(detail_tex, p / 0.55 + 0.23).r) * smoothstep(0.4, 0.65, texture(detail_tex, p / 9.0 + 0.61).r);
		silt = mix(silt, vec3(0.15, 0.14, 0.125) * (0.7 + 0.6 * d3), pebbles * 0.7);
		bank = mix(silt, bank, damp * 0.7);
		vec3 shore_col = mix(bank, sand, wm.b);
		// (a beach is sand from the water to where the turf begins, and that edge frays)
		float beach = smoothstep(0.08, 0.3, wm.g + (d1 - 0.5) * 0.14 + (d2 - 0.5) * 0.06);
		col = mix(col, shore_col, mix(beach, smoothstep(0.42, 0.85, ragged), fresh));
		// the sand the surf runs over stays dark and wet
		// (as far up the beach as the last big wave reached: a line that follows the
		// sand's own height, uneven where the sand is, not the map's squares)
		float dry_side = smoothstep(-0.2, -0.02, wpos.y - (-0.450));
		// (soaked to a line, scalloped as the last waves' tongues left it; only damp,
		// and paling, for a few strides above)
		float wet_line = 0.275 + 0.03 * sin(p.y * 0.41 + 1.0) * sin(p.y * 0.13 + 2.0) + (d2 - 0.5) * 0.024 + (d3 - 0.5) * 0.012;
		float soaked = 1.0 - smoothstep(wet_line - 0.012, wet_line + 0.016, over);
		float dampish = 1.0 - smoothstep(0.26, 0.5, over + (d2 - 0.5) * 0.16 + (d3 - 0.5) * 0.08);
		float wet_sand = smoothstep(0.05, 0.75, wm.g + (d2 - 0.5) * 0.3) * wm.b * dry_side * (0.3 * dampish + 0.7 * soaked);
		col *= 1.0 - wet_sand * (0.38 + 0.08 * d3);
		// and where a breaker has just run back off it the sand shines, a film of
		// water on it that sinks away before the next comes
		float film = wm.b * dry_side * swash_film(p, wpos.y, surf_coast, water_time);
		col *= 1.0 - film * 0.22;
		// (and the froth along the wave's edge as it runs up and draws back,
		// broken, never a ruled line)
		// (a hand's breadth wide across the sand whatever its slope: where the
		// beach lies dead flat a rim drawn by height alone floods whole squares
		// of the height grid white. And the sand's grain moves it in and out.)
		vec2 sw_edge = swash_edge(p, wpos.y + (d2 - 0.5) * 0.016 + (d3 - 0.5) * 0.008, surf_coast, water_time);
		float sw_fall = length(vec2(dFdx(sw_edge.x), dFdy(sw_edge.x))) / max(length(fwidth(p)) * 0.7, 0.0001);
		float sw_off = sw_edge.x / max(sw_fall, 0.008);
		float sw_rim = max(1.0 - smoothstep(0.03, 0.13, abs(sw_off)), (1.0 - smoothstep(0.0, 0.6, -sw_off)) * step(sw_off, 0.0) * 0.3);
		float sw_froth = wm.b * dry_side * sw_rim * sw_edge.y * smoothstep(0.25, 0.6, d2 * 0.6 + d3 * 0.4);
		col = mix(col, vec3(0.72, 0.74, 0.74), sw_froth * 0.85);
		// (the water over it darkens the sea's sand as it deepens: see WaterView)
		// (the sea's by how deep the sand lies under it, so the change follows the
		// waterline and not the map's squares)
		// (a river's bed is silt and gravel with weed on it in dark patches: pale
		// enough to show through the shallows along the bank, WaterView)
		vec3 river_bed = mix(silt * 0.75, vec3(0.03, 0.045, 0.018), smoothstep(0.42, 0.85, d2 * 0.45 + d1 * 0.35 + d3 * 0.2) * 0.55);
		col = mix(col, mix(river_bed, shore_col * 0.85, wm.b), wm.a * mix(smoothstep(-0.02, 0.1, -over), smoothstep(0.0, 0.35, -0.450 - wpos.y), wm.b));
		// (and the sea's bed is not one sheet of sand: weed and stones lie on it in
		// dark patches, from a stride's depth down)
		float weedy = wm.b * wm.a * smoothstep(0.35, 0.9, -0.450 - wpos.y) * smoothstep(0.52, 0.72, d1 * 0.55 + d2 * 0.3 + d3 * 0.15);
		col = mix(col, vec3(0.035, 0.05, 0.03) * (0.8 + 0.4 * d3), weedy * 0.75);
		// shell holes: churned dark earth in the bowl, dry thrown soil on the rim
		// The playable height and its undug geology share a texel. The scenery
		// beyond the boundary is never dug, so both heights there are the same.
		bool outside = edge >= __MAP_HALF__;
		vec2 heights;
		if (outside) {
			heights = vec2(backdrop(p));
		} else {
			heights = terrain_heights(deform_tex, (p + __MAP_HALF__) / __MAP_SIZE__);
		}
		float here = heights.x;
		float geology = heights.y;
		float hd = here - geology;
		float bowl = smoothstep(-0.03, -0.35, hd) * (1.0 - wm.g);
		float lip = smoothstep(0.02, 0.12, hd) * (1.0 - wm.g);
		// (linear colours: freshly turned earth is dark, the bottom blackened)
		vec3 churn = mix(vec3(0.042, 0.032, 0.023), vec3(0.075, 0.056, 0.038), d3) * (0.85 + 0.3 * d2);
		col = mix(col, churn, clamp(bowl * 1.1, 0.0, 1.0));
		col = mix(col, vec3(0.018, 0.016, 0.014), smoothstep(-0.3, -0.75, hd) * 0.55 * (1.0 - wm.g));
		col = mix(col, mix(dirt, vec3(0.085, 0.066, 0.047), 0.6) * (0.85 + 0.3 * d3), lip * 0.75);
		// Sample distant slopes across their mesh spacing, not within one height texel.
		float normal_step = edge >= __MAP_HALF__ ? 16.0 : 1.0;
		float rx = (dfm(p + vec2(normal_step, 0.0)) - dfm(p - vec2(normal_step, 0.0))) / (2.0 * normal_step);
		float rz = (dfm(p + vec2(0.0, normal_step)) - dfm(p - vec2(0.0, normal_step))) / (2.0 * normal_step);
		vec2 ground_gradient = vec2(rx, rz);
		if (terrain_detail && outside) {
			// Distant crags finer than the scenery mesh still catch the light, and break
			// the snow and bare rock on steep faces into ribs and gullies.
			float crag_steep = smoothstep(0.25, 0.8, length(vec2(rx, rz)));
			if (crag_steep > 0.0) {
				float c0 = scenery_crags(p * 3.0);
				rx += (scenery_crags((p + vec2(6.0, 0.0)) * 3.0) - c0) * 2.0 * crag_steep;
				rz += (scenery_crags((p + vec2(0.0, 6.0)) * 3.0) - c0) * 2.0 * crag_steep;
			}
		}
		float slope = length(vec2(rx, rz));
		// Standing water cannot flatten the normals of a steep cliff.
		puddle *= 1.0 - smoothstep(0.08, 0.25, slope);
		vec3 geometric = normalize(vec3(-rx, 1.0, -rz));
		vec3 weights = pow(abs(geometric), vec3(4.0));
		weights /= weights.x + weights.y + weights.z;
		// Metre-scale scree and broad bedrock share a palette, rather than fading into grey noise.
		vec2 warp = vec2(texture(detail_tex, p / 5000.0).r, texture(detail_tex, p / 5000.0 + 0.43).r);
		float region = smoothstep(0.25, 0.72, texture(detail_tex, p / 2300.0 + warp * 0.35).r);
		float patch = smoothstep(0.30, 0.68, texture(detail_tex, p / 620.0 + warp * 0.18).r);
		float seams = texture(detail_tex, vec2(p.x * 0.0005 + p.y * 0.00025, wpos.y * 0.0018) + warp * 0.12).r;
		// Warp the projection in three dimensions so the same slab does not repeat up every face.
		vec3 fracture_warp = vec3(
			texture(detail_tex, wpos.zy / 900.0 + 0.17).r,
			texture(detail_tex, wpos.xz / 1100.0 + 0.53).r,
			texture(detail_tex, wpos.xy / 800.0 + 0.81).r) - vec3(0.5);
		vec3 rock_uv = (wpos + fracture_warp * 22.0) / 48.0;
		vec3 scree_uv = wpos / 16.0 + 0.37;
		vec3 moss_uv = wpos / 18.0;
		vec4 moss_sample = surface_color(2.0, moss_uv, weights);
		float macro = texture(detail_tex, p / 190.0 + 0.19).r;
		vec4 surface = texture(surface_bake, (p + __MAP_HALF__) / __MAP_SIZE__);
		vec3 habitat_bake = surface.rgb;
		float flow = surface.a;
		vec3 scenery = texture(scenery_bake, (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0)).rgb;
		if (edge >= __MAP_HALF__) {
			habitat_bake = scenery;
			flow = texture(backdrop_tex, (p + __MAP_HALF__ + 1800.0) / (__MAP_SIZE__ + 3600.0)).g;
		}
		float shelter = smoothstep(0.48, 0.68, habitat_bake.g);
		// Loose debris persists below rock walls, especially in concave sheltered ground.
		float talus = smoothstep(0.12, 0.45, slope) * (1.0 - smoothstep(0.85, 1.5, slope));
		talus *= smoothstep(4.0, 22.0, geology) * (1.0 - smoothstep(snow_line * 0.65, snow_line, geology));
		talus *= smoothstep(0.25, 0.72, shelter * 0.55 + patch * 0.25 + macro * 0.2);
		float drainage = texture(detail_tex, p / 310.0 + vec2(warp.y, warp.x) * 0.7).r;
		talus *= smoothstep(0.40, 0.66, drainage + (macro - 0.5) * 0.32);
		float alpine_soil = clamp(0.52 + (habitat_bake.g - 0.5) * 1.3 + geometric.z * 0.18 - slope * 0.14, 0.0, 1.0);
		float local_snow_line = max(abs(p.x), abs(p.y)) >= __MAP_HALF__ ? max(150.0, snow_line * 1.5) : snow_line;
		// Most of a lowland battlefield is turf with no rock showing through it: there
		// the rock and scree scans (eight reads of the texture array, and three times
		// that on a slope) would be read only to be mixed away. Where even the
		// highest-standing rock could not reach the cover below (cover under 0.04:
		// no bare rock, no stones on the shoulders), no talus lies, no old snow can
		// lie and no fresh snow has fallen, they are left unread. Those bounds are
		// the formulas below at their extremes, so the ground looks exactly the same;
		// the gate follows the land, so whole tiles of pixels take one side of it.
		bool rocky = snow_cover > 0.0 || talus > 0.04 || geology > local_snow_line - 90.0
			|| slope + smoothstep(0.0, snow_line, geology) * 0.32 + (0.5 - alpine_soil) * 0.32 + (patch - 0.5) * 0.24 > 0.1;
		vec4 rock_sample = vec4(0.5);
		vec4 scree_sample = vec4(0.5);
		vec3 secondary_uv = rock_uv * 2.31 + vec3(0.37, 0.61, 0.23);
		float secondary_mix = smoothstep(0.25, 0.72, patch) * 0.55;
		// Up close a third, finer pass of the same rock brings back the cracks and grain
		// a 48 m scan blurs away; it fades out before it could shimmer at distance.
		float near_rock = terrain_detail ? 1.0 - smoothstep(60.0, 160.0, ground_view_d(wpos, CAMERA_POSITION_WORLD)) : 0.0;
		vec3 fine_uv = rock_uv * 6.5 + vec3(0.13, 0.47, 0.71);
		// (the reads' screen derivatives, taken where every pixel runs: the secondary
		// and fine passes are the rock's own coordinate scaled)
		vec3 rock_dx = dFdx(rock_uv), rock_dy = dFdy(rock_uv);
		vec3 scree_dx = dFdx(scree_uv), scree_dy = dFdy(scree_uv);
		if (rocky) {
			rock_sample = surface_color_grad(0.0, rock_uv, weights, rock_dx, rock_dy);
			if (terrain_detail) {
				rock_sample = mix(rock_sample, surface_color_grad(0.0, secondary_uv, weights, rock_dx * 2.31, rock_dy * 2.31), secondary_mix);
			}
			if (near_rock > 0.001) {
				vec4 fine = surface_color_grad(0.0, fine_uv, weights, rock_dx * 6.5, rock_dy * 6.5);
				float coarse_light = max(dot(rock_sample.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.02);
				float fine_light = dot(fine.rgb, vec3(0.2126, 0.7152, 0.0722)) / coarse_light;
				rock_sample.rgb *= mix(1.0, clamp(fine_light, 0.6, 1.5), 0.45 * near_rock);
				rock_sample.a = mix(rock_sample.a, fine.a, 0.3 * near_rock);
			}
			scree_sample = debris_scan(scree_uv, weights, scree_dx, scree_dy);
		}
		// Tilted beds break across the face; sheltered seams weather darker than exposed ribs.
		float bedding = sin(wpos.y * 0.32 + p.x * 0.045 + p.y * 0.025 + (seams - 0.5) * 12.0);
		float mineral = smoothstep(0.2, 0.85, bedding) * smoothstep(0.28, 0.65, patch);
		float weathered = smoothstep(0.32, 0.72, seams * 0.55 + patch * 0.25 + shelter * 0.20);
		float scree = clamp((1.0 - smoothstep(0.3, 1.15, slope)) * mix(0.15, 0.95, patch)
			+ shelter * patch * 0.35, 0.0, 1.0);
		talus *= height_blend(rock_sample.a, scree_sample.a, 0.65);
		scree = max(scree, talus);
		float stone = dot(rock_sample.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 rock = mix(vec3(stone), rock_sample.rgb, 0.45) * vec3(1.04, 1.10, 1.18);
		rock = mix(rock, scree_sample.rgb * vec3(1.04, 1.06, 1.07), scree * 0.7);
		// (the same rock near and far: a broad cool-to-warm shift, not beige hills before grey ranges)
		rock *= mix(vec3(0.56, 0.62, 0.7), vec3(0.84, 0.82, 0.8), region);
		rock *= mix(1.12, 0.65, weathered);
		rock = mix(rock, scree_sample.rgb * vec3(1.01, 1.04, 1.07), talus * 0.8);
		rock = mix(rock, rock * vec3(1.45, 1.40, 1.29), mineral * 0.65);
		rock *= mix(0.86, 1.14, smoothstep(0.25, 0.75, macro));
		// Weathering follows the baked downhill catchments rather than arbitrary stripes.
		float runoff = smoothstep(0.1, 0.65, flow);
		runoff *= smoothstep(0.55, 1.2, slope) * mix(0.25, 0.85, patch);
		rock *= mix(vec3(1.0), vec3(0.56, 0.61, 0.63), runoff);
		rock_damp = smoothstep(0.12, 0.7, flow) * 0.7;
		rock_damp *= mix(0.42, 1.0, shelter) * smoothstep(0.35, 1.0, slope);
		rock_damp *= 1.0 - smoothstep(snow_line * 0.75, snow_line * 1.1, geology);
		rock_damp *= 1.0 - land_dry;
		rock *= mix(vec3(1.0), vec3(0.27, 0.34, 0.38), rock_damp);
		// (a desert's rock is sun-baked sandstone and desert-varnished, warm
		// against its sand, never the valley's cold wet granite)
		float rock_l = dot(rock, vec3(0.2126, 0.7152, 0.0722));
		rock = mix(rock, vec3(rock_l) * vec3(1.5, 1.13, 0.76) * mix(1.75, 1.35, weathered), land_sand * 0.9);
		float rock_height = mix(rock_sample.a, scree_sample.a, scree * 0.7);
		float grass_detail = dot(moss_sample.rgb, vec3(0.2126, 0.7152, 0.0722));
		float alpine_dry = smoothstep(0.25, 0.85, 1.0 - alpine_soil + (patch - 0.5) * 0.12);
		vec3 moss = mix(vec3(0.05, 0.078, 0.025), vec3(0.115, 0.12, 0.06), alpine_dry) * (0.60 + grass_detail * 1.6);
		// Broad soil pockets connect the meadow colours; fine noise only supplies texture.
		float meadow = smoothstep(0.25, 0.72, region * 0.15 + patch * 0.2 + alpine_soil * 0.65);
		float turf = (1.0 - smoothstep(0.35, 0.9, slope)) * (1.0 - smoothstep(0.65, 1.0, geology / max(snow_line, 1.0)));
		vec3 dry_turf = vec3(0.135, 0.132, 0.065) * (0.65 + grass_detail * 1.3);
		vec3 rich_turf = moss * vec3(0.88, 1.0, 0.91);
		moss = mix(moss, mix(dry_turf, rich_turf, meadow), turf * 0.72);
		moss *= mix(0.93, 1.07, patch);
		float meadow_turf = turf * (1.0 - dirt_m);
		if (meadow_turf > 0.001) {
			float moisture = clamp(meadow_moisture(p, vec4(habitat_bake, flow), geometric, slope, warp, geology) + land_damp, 0.0, 1.0);
			float turn = smoothstep(0.3, 0.7, texture(detail_tex, p / 23.0 + 0.11).r);
			moss = mix(moss, meadow_color(p, moisture, turn), meadow_turf * 0.9);
		}
		// a field's crop over the turf (worked out above), the scans' grain
		// through it: the grass photograph's under a crop, the mud
		// photograph's turned up by the plough and under the stubble
		if (field_in > 0.001) {
			float grain_l = clamp(0.7 + (grass_detail - 0.12) * 2.2, 0.55, 1.35);
			if (field_crop == 1 || field_crop == 4) {
				vec4 clod = texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 9.0, 8.0));
				grain_l = clamp(pow(dot(scan_linear(clod.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329, 0.6), 0.5, 1.5);
			}
			moss = mix(moss, field_col * grain_l, field_in * turf);
		}
		// Mud lies where the biome map slows the men down (TerrainMap's MUD): rutted, puddled soil.
		float mud_cover = smoothstep(0.35, 1.0, dirt_m) * turf * (1.0 - land_sand);
		// (close by it reads as a bog; from high above, as a darker patch of grass)
		mud_cover *= 1.0 - 0.55 * smoothstep(120.0, 600.0, ground_view_d(wpos, CAMERA_POSITION_WORLD));
		if (mud_cover > 0.001) {
			vec2 rut_uv = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0;
			vec4 rutted = texture(material_colors, vec3(rut_uv, 8.0));
			// The scan's light and shade over dark wet soil: its dried pale tracks would read as brick.
			float rut_light = dot(scan_linear(rutted.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
			vec3 mud_scan = vec3(0.072, 0.06, 0.042) * pow(clamp(rut_light, 0.3, 1.6), 0.6);
			moss = mix(moss, mud_scan, height_blend(0.5, 1.0 - rutted.a, mud_cover * 0.7));
		}
		// Low ground holds the water: where the land dips a hand or more below the
		// ground a few metres round (the landform's own hollows, not shell holes) the
		// turf is trodden to dark, damp mud, and in rain it fills to a puddle.
		// Grass.ChunkJob.hollow() keeps the grass clumps out of the same places.
		float hollow = 0.0;
		if (edge < __MAP_HALF__ - 8.0) {
			vec2 sink_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			float sink_r = 6.0 / __MAP_SIZE__;
			float sink = (terrain_geology(deform_tex, sink_uv + vec2(sink_r, 0.0)) + terrain_geology(deform_tex, sink_uv - vec2(sink_r, 0.0))
				+ terrain_geology(deform_tex, sink_uv + vec2(0.0, sink_r)) + terrain_geology(deform_tex, sink_uv - vec2(0.0, sink_r))) * 0.25 - geology;
			hollow = smoothstep(0.05, 0.16, sink + (d1 - 0.5) * 0.06 + (texture(detail_tex, p / 3.1 + 0.83).r - 0.5) * 0.04)
				* (1.0 - smoothstep(0.04, 0.1, slope)) * turf * (1.0 - wm.g) * (1.0 - land_dry);
		}
		if (hollow > 0.001) {
			vec4 sump = texture(material_colors, vec3(mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p / 14.0 + 0.71, 8.0));
			float sump_light = dot(scan_linear(sump.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
			vec3 sump_mud = vec3(0.05, 0.042, 0.03) * pow(clamp(sump_light, 0.3, 1.6), 0.5);
			moss = mix(moss, sump_mud, height_blend(moss_sample.a, 1.0 - sump.a, hollow * 0.85));
			puddle = max(puddle, wet * smoothstep(0.35, 0.8, hollow));
		}
		// A fen's bog (TerrainMap.bog, in the wear map's alpha): black peat
		// under a mat of last year's reed and sedge, tawny and olive in patches,
		// and, deep in, pools of dark standing water open among the reeds
		// (Grass.bog_pool: the reeds keep out of the same places).
		// (the browser's renderer has no wear map: no bogs drawn there, though
		// they still slow men and vehicles)
		#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		float bog_m = edge < __MAP_HALF__ ? texture(ground_wear, (p + __MAP_HALF__) / __MAP_SIZE__).a : 0.0;
		#else
		float bog_m = 0.0;
		#endif
		if (bog_m > 0.002) {
			float fringe = smoothstep(0.0, 0.5, bog_m + (d2 - 0.5) * 0.3 + (d3 - 0.5) * 0.15);
			vec3 peat = vec3(0.03, 0.025, 0.017) * (0.8 + 0.4 * d3);
			// (from afar a fen is a patchwork: beds of last year's tawny reed,
			// olive sedge, and rust-brown bog where the peat shows through)
			float beds = texture(detail_tex, p / 83.0 + 0.57).r * 0.6 + d1 * 0.4;
			float litter = smoothstep(0.38, 0.62, beds + (d2 - 0.5) * 0.25);
			vec3 sedge = mix(vec3(0.105, 0.098, 0.042), vec3(0.19, 0.15, 0.078), litter);
			sedge = mix(sedge, vec3(0.115, 0.074, 0.036), smoothstep(0.5, 0.66, texture(detail_tex, p / 47.0 + 0.09).r) * 0.6);
			sedge *= (0.55 + grass_detail * 1.8) * (0.8 + 0.4 * d3);
			vec3 fen = mix(peat, sedge, 0.66 + 0.3 * smoothstep(0.3, 0.7, d2));
			moss = mix(moss, fen, fringe * turf * 0.92);
			float pool_d = bog_pool(p);
			float pool = smoothstep(0.0, 0.025, pool_d) * smoothstep(0.4, 0.6, bog_m) * (1.0 - smoothstep(0.04, 0.12, slope));
			// (round each pool a margin of wet black peat, so the water's edge
			// isn't a hard cut-out laid on the sedge)
			float margin = smoothstep(-0.06, 0.0, pool_d) * smoothstep(0.35, 0.55, bog_m) * (1.0 - pool);
			moss = mix(moss, peat * 1.6, margin * 0.75);
			puddle = max(puddle, margin * 0.35);
			// (black looking down into it; towards the horizon it takes the sky)
			float skim = pow(1.0 - clamp(normalize(CAMERA_POSITION_WORLD - wpos).y, 0.0, 1.0), 3.0);
			// (and from far off the reeds standing round it half hide it)
			pool *= 1.0 - 0.6 * skim * smoothstep(120.0, 300.0, ground_view_d(wpos, CAMERA_POSITION_WORLD));
			moss = mix(moss, vec3(0.014, 0.016, 0.013) + vec3(0.17, 0.2, 0.225) * skim, pool * 0.92);
			puddle = max(puddle, pool * 0.95);
			bog_still = pool;
		}
		// The desert (Biomes.SAND): no turf, but sand, pale where the wind has
		// sorted it fine and ribbed it into ripples, and between the drifts
		// the stony pavement the wind has left, the gravel scan dulled to the
		// sand's tan. (The rock on the slopes stays the rock.)
		if (land_sand > 0.001) {
			vec3 sand_col = vec3(0.42, 0.33, 0.2) * (0.86 + 0.28 * d2) * (0.92 + 0.16 * d3);
			float drift = smoothstep(0.42, 0.68, d1 * 0.55 + texture(detail_tex, p / 140.0 + 0.21).r * 0.45);
			vec2 across = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p;
			float ripple = 0.5 + 0.5 * sin(across.x * 2.6 + (d2 - 0.5) * 9.0 + d1 * 4.0);
			sand_col *= 0.95 + 0.09 * ripple * drift;
			vec3 reg = shore_gravel_color(p * 0.7) * vec3(0.92, 0.8, 0.62) * (0.85 + 0.3 * d3);
			vec3 desert = mix(reg, sand_col, 0.35 + 0.65 * drift);
			moss = mix(moss, desert, land_sand);
		}
		vec3 moss_n;
		vec2 moss_data = surface_data(2.0, moss_uv, weights, geometric, moss_n);
		vec3 rock_n = geometric;
		vec2 rock_data = vec2(1.0, 0.9);
		if (rocky) {
			vec3 scree_n;
			rock_data = surface_data_grad(0.0, rock_uv, weights, geometric, rock_dx, rock_dy, rock_n);
			if (terrain_detail) {
				vec3 secondary_n;
				vec2 secondary_data = surface_data_grad(0.0, secondary_uv, weights, geometric, rock_dx * 2.31, rock_dy * 2.31, secondary_n);
				rock_data = mix(rock_data, secondary_data, secondary_mix);
				rock_n = normalize(mix(rock_n, secondary_n, secondary_mix));
			}
			if (near_rock > 0.001) {
				vec3 fine_n;
				surface_data_grad(0.0, fine_uv, weights, geometric, rock_dx * 6.5, rock_dy * 6.5, fine_n);
				rock_n = normalize(mix(rock_n, fine_n, 0.4 * near_rock));
			}
			vec2 scree_data = surface_data_grad(1.0, scree_uv, weights, geometric, scree_dx, scree_dy, scree_n);
			rock_data = mix(rock_data, scree_data, scree * 0.7);
			rock_n = normalize(mix(rock_n, scree_n, scree * 0.7));
		}
		// Steep faces carry rain-cut gullies: an offline erosion bake whose channels run
		// down the texture's v axis, which the side projections map to world up, so on
		// any face they run downhill and branch as they gather, near and far.
		float gully_face = terrain_detail ? smoothstep(0.55, 1.15, slope) : 0.0;
		if (gully_face > 0.001) {
			// (channels some 15-30 m apart on the far ranges, a few metres on a near crag)
			float gully_scale = edge >= __MAP_HALF__ ? 450.0 : 90.0;
			vec2 side = vec2(weights.x, weights.z) / max(weights.x + weights.z, 0.0001);
			vec3 gully_p = wpos / gully_scale + vec3(0.31, 0.0, 0.17);
			vec4 across_x = surface_scan(vec3(gully_p.zy, 9.0));
			vec4 across_z = surface_scan(vec3(gully_p.xy, 9.0));
			// (the side projections as surface_data builds them, with the channel walls steepened)
			vec2 nx = (across_x.rg * 2.0 - 1.0) * 2.0;
			vec2 nz = (across_z.rg * 2.0 - 1.0) * 2.0;
			vec3 gully_n = normalize(vec3(geometric.x, geometric.y + nx.y, geometric.z + nx.x) * side.x
				+ vec3(geometric.x + nz.x, geometric.y + nz.y, geometric.z) * side.y);
			rock_n = normalize(mix(rock_n, gully_n, 0.85 * gully_face));
			// (the bake's shade runs 0.55 in the channels to 1.0 on the ribs between)
			float rib = clamp((across_x.b * side.x + across_z.b * side.y - 0.55) / 0.45, 0.0, 1.0);
			rock *= mix(1.0, 0.45 + 0.85 * rib, 0.8 * gully_face);
		}
		float elevation = smoothstep(0.0, snow_line, geology);
		vec3 baked = habitat_bake;
		terrain_sun = min(baked.b, scenery.b);
		float cavity = (baked.g - 0.5) * 2.0;
		float sky = baked.r;
		float cover = smoothstep(0.18, 1.05, slope + elevation * 0.32 + (0.5 - alpine_soil) * 0.32
			+ (patch - 0.5) * 0.24 + (rock_height - 0.5) * 0.35);
		// (the desert's gentle swells are sand over the rock, not bare pavement:
		// flat outcrops there read as dark stains in the dunes)
		cover -= land_sand * 0.18 * (1.0 - smoothstep(0.25, 0.7, slope));
		cover = max(cover, talus * 0.95);
		float exposed = height_blend(moss_sample.a, rock_height, cover);
		// Turf thins into rock over a few metres rather than stopping at a line.
		exposed = mix(exposed, smoothstep(0.15, 0.85, cover), 0.35);
		// (blown sand laps up over a desert's rock: no edge between them at all)
		exposed = mix(exposed, smoothstep(0.2, 1.0, cover + (d2 - 0.5) * 0.3), land_sand * 0.8);
		// Shoulders and aprons below the crags: grazed grass broken by stones (the drone
		// survey), so pasture turns to rock through stony ground rather than at a line.
		// The slope over twenty metres: ledges and benches on a crag read as part of it.
		// (the distant ranges' faces are read over forty, their mesh being coarser)
		float wide_step = edge >= __MAP_HALF__ ? 40.0 : 10.0;
		// (kept: the snow reads the lie of the land from them too, SnowLie)
		vec4 around = vec4(dfm(p + vec2(wide_step, 0.0)), dfm(p - vec2(wide_step, 0.0)), dfm(p + vec2(0.0, wide_step)), dfm(p - vec2(0.0, wide_step)));
		float wide = length(vec2(around.x - around.y, around.z - around.w)) / (2.0 * wide_step);
		// Ledges among the crags hold only thin turf between stones, not lush lawn.
		float ledge = smoothstep(0.35, 0.75, wide) * smoothstep(8.0, 20.0, geology);
		float stony = max(smoothstep(0.04, 0.35, cover), ledge) * (1.0 - exposed);
		if (terrain_detail && stony > 0.001) {
			vec4 shoulder = texture(material_colors, vec3(mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * p / 45.0 + 0.53, 7.0));
			vec3 stones = scan_linear(shoulder.rgb) * vec3(0.92, 1.08, 1.5);
			// (in the desert the shoulders are stony sand, on the steppe their turf is cured)
			float stones_l = dot(stones, vec3(0.2126, 0.7152, 0.0722));
			stones = mix(stones, vec3(stones_l) * vec3(1.45, 1.05, 0.62), max(land_sand, min(land_straw * 1.5, 0.9)));
			// (stones the sand's own colour, half buried in it and never lying
			// thick: a dark ring round every outcrop reads as a stain)
			stones = mix(stones, moss * clamp(stones_l / 0.0747, 0.65, 1.25) * vec3(0.93, 0.88, 0.82), land_sand * 0.85);
			moss = mix(moss, stones, height_blend(moss_sample.a, shoulder.a, stony * 0.85) * (1.0 - land_sand * 0.45));
		}
		// Needle litter and sheltered undergrowth connect the same stands as the tree cards.
		float wood_floor = 0.0;
		if (terrain_detail) {
			float woodland;
			if (max(abs(p.x), abs(p.y)) >= __MAP_HALF__) {
	#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
				woodland = 0.0;
	#else
				woodland = texture(forest_cover, (p + __MAP_HALF__ + 1400.0) / (__MAP_SIZE__ + 2800.0)).r;
				woodland *= forest_habitat(p, geology, slope);
				woodland *= 1.0 - land_sand;  // (no woods on a desert's hills, so no dark floor of them)
	#endif
			} else {
				vec2 half_texel = 0.5 / vec2(textureSize(biome_tex, 0));
				woodland = woodland_ready ? texture(biome_tex, clamp((p + __MAP_HALF__) / __MAP_SIZE__, half_texel, 1.0 - half_texel)).g : 0.0;
				woodland *= 1.0 - smoothstep(0.35, 0.8, slope);
				woodland *= 0.82 + (d2 - 0.5) * 0.32;
			}
			if (woodland > 0.001) {
				vec3 litter_uv = wpos / 3.0;
				vec4 litter = surface_color(4.0, litter_uv, weights);
				vec3 litter_n;
				vec2 litter_data = surface_data(4.0, litter_uv, weights, geometric, litter_n);
				float litter_blend = height_blend(moss_sample.a, litter.a, woodland * 0.9);
				float litter_luma = dot(litter.rgb, vec3(0.2126, 0.7152, 0.0722));
				vec3 floor_color = mix(vec3(litter_luma), litter.rgb, 0.6) * vec3(0.36, 0.36, 0.28);
				floor_color = mix(floor_color, moss * 0.7, smoothstep(0.48, 0.72, d2) * 0.45);
				moss = mix(moss, floor_color, litter_blend);
				moss_data = mix(moss_data, litter_data, litter_blend);
				moss_n = normalize(mix(moss_n, litter_n, litter_blend));
			}
			exposed *= 1.0 - woodland * 0.85;
			wood_floor = woodland;
		} else if (max(abs(p.x), abs(p.y)) < __MAP_HALF__) {
			// Keep shaded woodland soil when the expensive terrain layers are disabled.
			vec2 half_texel = 0.5 / vec2(textureSize(biome_tex, 0));
			float woodland = woodland_ready ? texture(biome_tex, clamp((p + __MAP_HALF__) / __MAP_SIZE__, half_texel, 1.0 - half_texel)).g : 0.0;
			woodland *= 1.0 - smoothstep(0.35, 0.8, slope);
			moss = mix(moss, mix(vec3(0.055, 0.043, 0.025), moss * 0.55, d2), woodland * 0.85);
			exposed *= 1.0 - woodland * 0.85;
			wood_floor = woodland;
		}
		// Gullies drop their load where they reach gentler ground: pale fans of washed
		// soil and gravel below the crags, as on any eroded hillside.
		float fan = smoothstep(0.08, 0.42, flow) * smoothstep(7.0, 16.0, geology)
			* smoothstep(0.12, 0.3, slope) * (1.0 - smoothstep(0.65, 0.95, slope));
		// Below a crag, where the ground eases off under steeper rock and turns concave,
		// fallen stone piles into pale talus aprons.
		float foot = smoothstep(0.04, 0.25, wide - slope) * smoothstep(0.3, 0.7, wide) * smoothstep(0.0, 0.3, cavity) * smoothstep(5.0, 12.0, geology);
		fan = max(fan, foot) * (1.0 - exposed);
		if (terrain_detail && fan > 0.001) {
			// (a fan can spread out below a crag onto turf the rock never reaches)
			if (!rocky) {
				scree_sample = debris_scan(scree_uv, weights, scree_dx, scree_dy);
			}
			vec3 silt = scan_linear(texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0 + 0.4, 8.0)).rgb);
			vec3 wash = mix(scree_sample.rgb * vec3(0.95, 0.97, 1.0), silt * vec3(0.82, 0.86, 0.9), 0.3);
			// (a desert's is washed out of its own sandstone)
			wash = mix(wash, dot(wash, vec3(0.2126, 0.7152, 0.0722)) * vec3(1.5, 1.13, 0.76) * 1.5, land_sand * 0.9);
			moss = mix(moss, wash, height_blend(moss_sample.a, scree_sample.a, fan * 0.8));
		}
		// Roads are the ground's own, not a strip laid over it: the road map (each
		// texel's nearness to a road in the biome texture's blue, and in its alpha
		// whether that road is gravelled, packed by the grass job) says where wheels
		// have worn the turf away, and the scans' heights decide, stone by stone,
		// where the meadow takes it back. The sides' supply routes are bare earth:
		// two wheel ruts a few centimetres deep with a crown of grass between them.
		// The country roads are gravel over packed fines: two lanes of wheel paths
		// pressed smooth, loose stone banked on the crown and swept to the
		// shoulders, and the shoulders roll off into the turf.
		// (and for the snow: how much of the ground here is road, its wheel ruts,
		// and the grass down a track's crown)
		float road_track = 0.0;
		float road_rut = 0.0;
		float road_crown = 0.0;
		float road_edge = -9.0;  // (metres in from where the wheels' wear gives out)
		if (woodland_ready && edge < __MAP_HALF__ - 1.0) {
			vec2 road_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			vec2 texel = 1.0 / vec2(textureSize(biome_tex, 0));
			vec4 road_map = texture(biome_tex, road_uv);
			float near_road = road_map.b;
			if (near_road > 0.01) {
				float road_d = (1.0 - near_road) * 4.5;  // metres from the road's middle (Grass.ROAD_REACH)
				float gravelled = smoothstep(0.3, 0.7, road_map.a);
				// (round a helipad, its alpha a little above a track's: the ground
				// the downwash has scoured, Grass.wash_field)
				float scoured = smoothstep(0.08, 0.13, road_map.a) * (1.0 - smoothstep(0.2, 0.26, road_map.a));
				// across the road, outward: down the nearness field
				vec2 down = vec2(texture(biome_tex, road_uv - vec2(texel.x, 0.0)).b - texture(biome_tex, road_uv + vec2(texel.x, 0.0)).b,
					texture(biome_tex, road_uv - vec2(0.0, texel.y)).b - texture(biome_tex, road_uv + vec2(0.0, texel.y)).b);
				vec2 outward = length(down) > 0.00001 ? normalize(down) : vec2(0.0);
				vec3 trail_uv = wpos / 2.0;
				vec4 trail = surface_color(11.0, trail_uv, weights);
				vec3 trail_n;
				vec2 trail_data = surface_data(11.0, trail_uv, weights, geometric, trail_n);
				// how far in from the ragged line where the turf has the ground back:
				// metre-scale bays, then a fringe of tufts (a gravel road is wider,
				// and its graded edge straighter)
				float ragged = (texture(detail_tex, p / 9.0 + 0.13).r - 0.5) * mix(1.1, 0.7, gravelled) + (texture(detail_tex, p / 2.1 + 0.57).r - 0.5) * 0.6
					+ (texture(detail_tex, p / 0.55 + 0.29).r - 0.5) * 0.35;
				float worn = mix(2.55, 3.15, gravelled) - road_d + ragged;
				// down the crown of a track, where no wheel runs, grass holds on in patches
				// (a strip half a metre wide, broken where the bumpers scrape it)
				float crown_grass = smoothstep(0.25, 0.6, (0.5 - road_d) / 0.5 + (d2 - 0.5) * 1.2 + (texture(detail_tex, p / 0.9 + 0.33).r - 0.5) * 0.7) * (1.0 - gravelled);
				// (in tufts with the earth between them, not a lawn)
				float tufts = texture(detail_tex, p / 0.31 + 0.71).r * 0.6 + texture(detail_tex, p / 0.13 + 0.19).r * 0.4;
				// (clumps a hand or two across on the crown: finer, they drew as a strip of
				// dots from the command camera)
				float crown_tufts = texture(detail_tex, p / 1.7 + 0.71).r * 0.5 + tufts * 0.5;
				// (the scoured ground feathers out into the turf over metres, not at a line)
				float coverage = smoothstep(mix(-0.25, -0.55, gravelled) - scoured * 1.1, 0.9 + scoured * 0.4, worn + (tufts - 0.5) * scoured * 0.8) * (1.0 - crown_grass * smoothstep(0.32, 0.66, crown_tufts));
				float track = height_blend(moss_sample.a, trail.a, coverage);
				// the trail's grain, in the dust of this country (its mean linear colour
				// 0.247, 0.150, 0.086, luminance 0.166): a warm, dull earth
				float grain = dot(trail.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.166;
				vec3 hue = clamp((trail.rgb / max(grain * 0.166, 0.002)) / vec3(1.488, 0.904, 0.518), vec3(0.6), vec3(1.6));
				vec3 dust = vec3(0.118, 0.092, 0.062) * pow(clamp(grain, 0.2, 3.0), 0.85) * mix(vec3(1.0), hue, 0.3);
				// the wheels' lines, 1.7 m apart on a track; on a gravel road two lanes
				// of them. Each wanders a hand's width, widens and fades as it goes,
				// and breaks up where drivers have pulled aside.
				float rut_wobble = (texture(detail_tex, p / 3.3 + 0.41).r - 0.5) * 0.3;
				float rut_w = mix(0.17, 0.32, texture(detail_tex, p / 5.7 + 0.83).r) * mix(1.0, 1.5, gravelled);
				float rk = (road_d - 0.86 - rut_wobble) / rut_w;
				// (on gravel most traffic keeps to the crown, pulling over only to
				// pass: the outer wheel paths are faint)
				float rk2 = (road_d - 2.0 + rut_wobble * 0.7) / rut_w;
				float outer_lane = mix(0.0, 0.4, gravelled) * smoothstep(0.35, 0.65, d2);
				float rk_near = abs(rk) < abs(rk2) || outer_lane < 0.01 ? rk : rk2;
				// (graded gravel keeps its wheel paths unbroken; a track's come and go)
				float rut = max(exp(-rk * rk), exp(-rk2 * rk2) * outer_lane) * smoothstep(mix(0.25, -0.2, gravelled), 0.65, d1 * 0.7 + texture(detail_tex, p / 1.3 + 0.17).r * 0.3);
				dust *= mix(1.0, 0.7, rut * (1.0 - gravelled));
				// the crown and the shoulders dry and dust paler where nothing wets them
				dust *= 1.0 + (1.0 - rut) * 0.08 * smoothstep(0.3, 0.7, d2);
				vec2 road_data = trail_data;
				vec3 road_n = trail_n;
				float road_height = trail.a;
				if (gravelled > 0.001) {
					// The gravel: a pale limestone aggregate (its scan's mean linear
					// colour 0.425, 0.404, 0.349) dulled with the dust of the road, over
					// fines the wheels have packed into a smooth, lighter crust.
					vec4 stones = surface_color(12.0, trail_uv * 1.15, weights);
					vec3 stones_n;
					vec2 stones_data = surface_data(12.0, trail_uv * 1.15, weights, geometric, stones_n);
					// (quarried locally, the stone takes the colour of the country: a
					// buff limestone, stained by the soil it is spread on)
					float stone_light = dot(stones.rgb, vec3(0.2126, 0.7152, 0.0722));
					vec3 aggregate = mix(stones.rgb * vec3(0.33, 0.31, 0.28), stone_light * vec3(0.4, 0.33, 0.25), 0.55);
					float fines_light = dot(dust, vec3(0.2126, 0.7152, 0.0722));
					vec3 fines = mix(dust, vec3(fines_light), 0.4) * vec3(1.08, 1.0, 0.9) * 1.06;
					// loose stone banks up where no wheel runs: along the crown, between
					// the lanes and out at the shoulders, in drifts; the wheels push it
					// aside and run on the fines beneath
					float drift = texture(detail_tex, p / 2.6 + 0.91).r * 0.6 + d3 * 0.4;
					float loose = clamp((1.0 - rut * 1.3) * 0.8 + (drift - 0.5) * 0.9 + smoothstep(2.2, 3.0, road_d) * 0.3 - 0.1, 0.0, 1.0);
					float stony = height_blend(trail.a * 0.6, stones.a, loose);
					vec3 gravel_col = mix(fines, aggregate, stony);
					// over tens of metres the road was laid and patched from different
					// loads, and the low spots hold the damp
					gravel_col *= mix(0.84, 1.14, smoothstep(0.2, 0.8, d1)) * mix(0.92, 1.06, texture(detail_tex, p / 17.0 + 0.27).r);
					// potholes, where water stood and traffic broke the crust: a dark
					// bowl of wet fines a hand deep
					// (they come in clusters, where the drainage is worst, and in the
					// wheel paths)
					float pothole_cluster = smoothstep(0.6, 0.72, texture(detail_tex, p / 29.0 + 0.11).r);
					float pothole = smoothstep(0.7, 0.75, texture(detail_tex, p / 1.5 + 0.63).r) * pothole_cluster * smoothstep(0.35, 0.75, rut);
					gravel_col = mix(gravel_col, fines * 0.55, pothole);
					stony *= 1.0 - pothole;
					puddle = max(puddle, wet * pothole * gravelled * track);
					// (a desert's roads lie under the sand that blows across them: tan
					// like the ground beside them, only packed darker by the wheels)
					float pale = dot(gravel_col, vec3(0.2126, 0.7152, 0.0722));
					gravel_col = mix(gravel_col, vec3(0.34, 0.262, 0.16) * clamp(0.55 + pale * 2.2, 0.7, 1.15), land_sand * 0.8);
					dust = mix(dust, gravel_col, gravelled);
					road_data = mix(road_data, mix(vec2(trail_data.x, 0.7), stones_data, stony), gravelled);
					road_n = normalize(mix(road_n, mix(normalize(mix(geometric, trail_n, 0.4)), stones_n, stony), gravelled));
					road_height = mix(road_height, max(trail.a * 0.7, stones.a), gravelled);
					// past the gravel's edge, its spill thins out into the grass
					track = mix(track, height_blend(moss_sample.a, road_height, coverage), gravelled);
				}
				// at the sides the grit gives way to the meadow's own bare soil (as the
				// mud is drawn above, from the same rutted-soil scan)
				vec4 rutted_soil = texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0, 8.0));
				float soil_light = dot(scan_linear(rutted_soil.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
				vec3 bare_soil = vec3(0.084, 0.07, 0.049) * pow(clamp(soil_light, 0.3, 1.6), 0.6) * 1.15;
				// (a gravel road's spill thins out over a metre of soil and stones)
				dust = mix(dust, bare_soil, (1.0 - smoothstep(mix(0.15, 0.1, gravelled), mix(0.95, 1.4, gravelled), worn)) * mix(0.85, 0.7, gravelled));
				// Round a helipad the downwash has stripped the meadow to its own bare
				// soil (not a track's pale dust), and past that beaten the grass flat
				// and dried it to straw, the more the nearer the pad.
				dust = mix(dust, bare_soil * (0.9 + 0.2 * tufts), scoured * 0.9);
				float straw_luma = dot(moss, vec3(0.2126, 0.7152, 0.0722));
				moss = mix(moss, straw_luma * vec3(1.45, 1.18, 0.62), scoured * smoothstep(0.02, 0.45, near_road) * (0.55 + 0.35 * tufts));
				dust *= 1.0 - wet * 0.3;
				// what grass there is down the crown is trampled and dusty
				moss = mix(moss, mix(moss * vec3(0.78, 0.76, 0.62), dust, 0.25), crown_grass * 0.8);
				moss = mix(moss, dust, track);
				moss_data = mix(moss_data, road_data, track);
				moss_n = normalize(mix(moss_n, road_n, track * 0.8));
				// the cross-section: ruts 5-8 cm deep on a track, a few millimetres on
				// gravel; shoulders rolling 5 cm down
				float rut_slope = mix(0.09, 0.02, gravelled) * rut * 2.0 * rk_near / rut_w;
				float roll = smoothstep(mix(1.4, 2.0, gravelled), mix(2.6, 3.2, gravelled), road_d);
				float roll_slope = -0.05 * roll * (1.0 - roll) * 4.0 / 1.2;
				moss_n = track_normal(moss_n, outward, rut_slope + roll_slope, track);
				exposed *= 1.0 - track;
				// rain lies in the ruts first
				puddle = max(puddle, wet * track * smoothstep(0.5, 0.7, rut * mix(0.45, 0.3, gravelled) + d1 * 0.55));
				road_track = track;
				road_rut = rut;
				road_crown = crown_grass;
				road_edge = mix(2.55, 3.15, gravelled) - road_d + ragged * 0.3;
			}
		}
		float scar_churn = 0.0;
		float lane_rut = 0.0;  // (how deep a wheel has gone in here, for the shelled ground to draw over itself)
		float lane_ridge = 0.0;  // (and the mud it squeezed up either side)
	#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		// Round the fields the farm's tractor has driven its headland, a few metres
		// in from the wall or hedge (Grass.field_tracks): two wheel lines 1.8 m
		// apart pressed into the turf, the grass standing between them, broken where
		// the ground was firm and deepest where it was soft. Rain lies in them first.
		if (woodland_ready && edge < __MAP_HALF__ - 1.0) {
			vec2 lane_uv = (p + __MAP_HALF__) / __MAP_SIZE__;
			vec4 ground_marks = texture(ground_wear, lane_uv);
			float lane_near = ground_marks.r;
			if (lane_near > 0.6) {
				float lane_d = (1.0 - lane_near) * 4.5;  // metres from the track's middle (Grass.ROAD_REACH)
				// Along the track its use comes and goes: stretches the grass has
				// nearly taken back, stretches pressed in plain, and soft stretches
				// churned to mud and puddled, the soil thrown up in a lip either
				// side. Each wheel line wanders on its own, wider and narrower,
				// ragged at its edge, with a fainter line beside it where the
				// tractor once ran a little wider.
				float lane_use = texture(detail_tex, p / 23.0 + 0.61).r * 0.7 + texture(detail_tex, p / 9.0 + 0.17).r * 0.3;
				float lane_fine = texture(detail_tex, p / 3.7 + 0.31).r;
				float lane_grain = texture(detail_tex, p / 1.1 + 0.77).r;
				float churn = smoothstep(0.63, 0.8, lane_use + (lane_fine - 0.5) * 0.25);
				float worn = mix(0.3, 1.0, smoothstep(0.26, 0.46, lane_use));
				float lane_wobble = (texture(detail_tex, p / 13.0 + 0.23).r - 0.5) * 0.3 + (lane_fine - 0.5) * 0.16;
				float lane_w = mix(0.22, 0.42, texture(detail_tex, p / 6.3 + 0.57).r) * mix(0.8, 1.25, lane_grain) * (1.0 + churn * 0.6);
				float lk = (lane_d - 0.9 - lane_wobble) / lane_w;
				float lk2 = (lane_d - 1.28 - lane_wobble * 1.7) / (lane_w * 0.8);
				float soft = max(smoothstep(0.22, 0.5, d1 * 0.55 + texture(detail_tex, p / 2.2 + 0.41).r * 0.45), churn);
				float rut = exp(-lk * lk) + 0.4 * exp(-lk2 * lk2) * (1.0 - churn) * smoothstep(0.45, 0.6, lane_fine);
				rut = clamp(rut * (1.0 + (lane_grain - 0.5) * 0.9), 0.0, 1.0);
				// (on across a bare or muddy patch too, where the soil is softest)
				float lane_ground = turf * max(meadow_turf, dirt_m);
				soft = max(soft, dirt_m);
				float wheel = rut * soft * worn * lane_ground * (1.0 - road_track);
				lane_rut = exp(-lk * lk) * (0.7 + 0.5 * lane_fine) * (1.0 - road_track);
				lane_ridge = exp(-pow(abs(lk) - 1.7, 2.0) * 2.2) * (0.6 + 0.6 * lane_grain) * (1.0 - road_track);
				// (the soil a deep wheel squeezed up either side of its rut)
				float lane_lip = exp(-pow(abs(lk) - 1.45, 2.0) * 3.0) * max(churn, dirt_m * 0.6) * lane_ground * (1.0 - road_track);
				moss = mix(moss, moss * vec3(0.7, 0.66, 0.52), lane_lip * 0.4);
				if (wheel > 0.001) {
					vec4 lane_soil = texture(material_colors, vec3(mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 20.0 + 0.27, 8.0));
					float lane_light = dot(scan_linear(lane_soil.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.1329;
					// (pressed: darker and smoother than the soil of a track worn bare)
					vec3 pressed = vec3(0.07, 0.058, 0.041) * pow(clamp(lane_light, 0.3, 1.6), 0.5);
					// (churned: darker, wetter mud, the tread's marks in it)
					pressed = mix(pressed, vec3(0.045, 0.036, 0.026) * (0.75 + 0.5 * lane_grain), churn * 0.8);
					// (in sand a wheel turns up only the damper, browner sand under it)
					pressed = mix(pressed, moss * vec3(0.66, 0.6, 0.53) * (0.8 + 0.4 * lane_grain), land_sand);
					// the turf at its edges is flattened and bruised, not torn away
					float bare = height_blend(moss_sample.a, 1.0 - lane_soil.a * 0.5, min(1.0, wheel * 1.25));
					moss = mix(moss, moss * vec3(0.8, 0.78, 0.62), smoothstep(0.05, 0.6, wheel) * 0.5);
					moss = mix(moss, pressed, bare);
					moss_data = mix(moss_data, vec2(moss_data.x, 0.75), bare);
					vec2 texel = 1.0 / vec2(textureSize(ground_wear, 0));
					vec2 lane_down = vec2(texture(ground_wear, lane_uv - vec2(texel.x, 0.0)).r - texture(ground_wear, lane_uv + vec2(texel.x, 0.0)).r,
						texture(ground_wear, lane_uv - vec2(0.0, texel.y)).r - texture(ground_wear, lane_uv + vec2(0.0, texel.y)).r);
					vec2 lane_out = length(lane_down) > 0.00001 ? normalize(lane_down) : vec2(0.0);
					// (a rut a few centimetres deep)
					moss_n = track_normal(moss_n, lane_out, mix(0.05, 0.12, max(churn, dirt_m)) * 2.0 * lk / lane_w * exp(-lk * lk), soft * worn * lane_ground);
					exposed *= 1.0 - bare;
					// (rain stands first where it's churned)
					puddle = max(puddle, wet * smoothstep(mix(0.4, 0.2, churn), 0.75, wheel * soft) * mix(0.6, 1.0, churn));
				}
			}
			// Round the buildings and walls the ground is strewn with what they've
			// shed (GroundClutter.paint): grit and plaster dust under the eaves, a
			// fallen house's spill of broken brick, the stones at a field wall's foot,
			// trodden earth round a post. Ragged at its edge; the debris lies in the
			// gravel scan's stones, coloured by what it came from.
			float debris = smoothstep(0.12, 0.6, ground_marks.g + (texture(detail_tex, p / 1.9 + 0.67).r - 0.5) * 0.55 + (d2 - 0.5) * 0.25);
			if (debris > 0.001) {
				vec3 grit_uv = wpos / 0.6 + vec3(0.31, 0.0, 0.53);
				vec4 grit = surface_color(12.0, grit_uv, weights);
				vec3 grit_n;
				vec2 grit_data = surface_data(12.0, grit_uv, weights, geometric, grit_n);
				// (the gravel scan's mean linear luminance is some 0.4)
				float grit_light = dot(scan_linear(grit.rgb), vec3(0.2126, 0.7152, 0.0722)) / 0.4;
				float db_what = ground_marks.b;
				vec3 db_brick = vec3(0.11, 0.05, 0.032);
				vec3 db_plaster = vec3(0.15, 0.138, 0.115);
				vec3 db_stone = vec3(0.1, 0.095, 0.085);
				vec3 db_earth = vec3(0.075, 0.06, 0.043);
				vec3 db_tint = mix(mix(db_brick, db_plaster, smoothstep(0.0, 0.33, db_what)), mix(db_stone, db_earth, smoothstep(0.67, 1.0, db_what)), smoothstep(0.33, 0.67, db_what));
				vec3 rubble = db_tint * pow(clamp(grit_light, 0.25, 2.0), 0.7) * (1.0 - wet * 0.3);
				// (grit, not slabs: the grains thin out into the turf at its edge)
				float strewn = clamp(debris * (0.45 + grit.a * 0.75), 0.0, 1.0);
				moss = mix(moss, rubble, strewn);
				moss_data = mix(moss_data, vec2(grit_data.x, 0.92), strewn);
				moss_n = normalize(mix(moss_n, grit_n, strewn * 0.6));
				exposed *= 1.0 - strewn;
			}
		}
		// What the shelling has done (BattleScars): each burst's thrown earth
		// lies over the turf in a skin of loose soil and clods, thick at the
		// lip and broken at its edge, the grass tips poking through it. Where
		// bursts overlap it is all turned over, one field of raw earth with the
		// holes running together, darker and wetter in their bottoms, stones and
		// chalk brought up in it. Soot lies round each burst, black and ashy
		// where fuel burnt. Rain stands in the holes first.
		if (scars_ready && edge < __MAP_HALF__ - 1.0) {
			// (the map is a metre a texel: its edge is wandered a metre or so either
			// way, so the bursts' circles run into one ragged shape)
			float lumps = texture(detail_tex, p / 3.3 + 0.47).r;
			vec2 scar_warp = (vec2(lumps, texture(detail_tex, p / 4.1 + 0.83).r) - 0.5) * 2.2 + (vec2(d3, d2) - 0.5) * 0.6;
			vec4 scars = terrain_texel(battle_scars, (p + scar_warp + __MAP_HALF__) / __MAP_SIZE__);
			if (scars.b + scars.a > 0.004) {
				float clods = texture(detail_tex, p / 0.9 + 0.13).r;
				float fleck = texture(detail_tex, p / 0.37 + 0.59).r;
				// round the edge of the thrown earth the turf is bruised and dusted
				// brown, flattened by the blast, before the soil covers it
				float dusted = smoothstep(0.0, 0.35, scars.b) * (1.0 - smoothstep(0.5, 0.9, scars.b));
				moss = mix(moss, moss * vec3(0.6, 0.52, 0.4) + vec3(0.012, 0.009, 0.006), dusted * 0.8);
				// (a thin spread breaks up into scatters and clods; a thick one is solid)
				scar_churn = smoothstep(0.08, 0.85, scars.b + ((clods - 0.5) * 0.45 + (lumps - 0.5) * 0.35) * (1.0 - scars.b * 0.7));
				// the close soil scan, twice over at angles and scales of its own so its
				// metre-and-a-bit tile never shows across a shelled field
				vec3 earth_uv = wpos / 1.3 + vec3(0.41, 0.0, 0.17);
				vec3 earth_uv2 = vec3(mat2(vec2(0.6, -0.8), vec2(0.8, 0.6)) * wpos.xz / 2.9, wpos.y / 2.9).xzy + vec3(0.73, 0.0, 0.29);
				vec4 earth = surface_color(10.0, earth_uv, weights);
				vec4 earth2 = surface_color(10.0, earth_uv2, weights);
				float pick = smoothstep(0.35, 0.65, lumps);
				earth = mix(earth, earth2, pick);
				vec3 earth_n;
				vec2 earth_data = surface_data(10.0, mix(earth_uv, earth_uv2, step(0.5, pick)), weights, geometric, earth_n);
				// (the scan's mean linear luminance is about 0.1: keep its grain, not its level)
				float earth_light = clamp(dot(earth.rgb, vec3(0.2126, 0.7152, 0.0722)) / 0.1, 0.3, 1.7);
				vec3 earth_hue = earth.rgb / max(dot(earth.rgb, vec3(0.2126, 0.7152, 0.0722)), 0.001);
				// thrown earth is dull brown, a little paler where it's dried on top;
				// ground turned right over is dark moist subsoil, darker still where
				// it lies wet, and darkest in the bottoms of the holes
				vec3 thrown = mix(earth_hue * 0.056, vec3(0.062, 0.047, 0.032), 0.5) * pow(earth_light, 0.8);
				vec3 turned = mix(earth_hue * 0.036, vec3(0.04, 0.029, 0.019), 0.55) * pow(earth_light, 0.9);
				float deep = smoothstep(0.4, 1.0, scars.b) * (0.6 + 0.4 * clods);
				float hole = smoothstep(-0.15, -0.8, hd);
				vec3 scar_col = mix(thrown, turned, max(deep, hole * 0.8));
				// patches of it lie wet and dark (the subsoil came up damp), most of all low down
				float damp = smoothstep(0.38, 0.68, texture(detail_tex, p / 6.5 + 0.21).r * 0.7 + hole * 0.5 + d2 * 0.15) * deep;
				scar_col *= 1.0 - 0.42 * damp;
				// (and broad swathes lighter and darker, as one burst brought up clay and the next loam)
				scar_col *= 0.82 + 0.36 * texture(detail_tex, p / 17.0 + 0.66).r;
				// clods: lit on top, shadowed between
				float clod = smoothstep(0.42, 0.72, clods) * scar_churn;
				scar_col *= 0.8 + 0.38 * clod;
				// stones and chalk the shells brought up
				float stone = smoothstep(0.82, 0.9, fleck) * smoothstep(0.35, 0.8, scars.b);
				scar_col = mix(scar_col, vec3(0.13, 0.124, 0.11) * (0.75 + 0.5 * d3), stone * 0.5);
				scar_col *= 1.0 - 0.3 * hole;
				scar_col *= 1.0 - wet * 0.35;
				// (the steppe's loam under a grey sky: brown, where the sky alone would turn it slate)
				scar_col *= mix(vec3(1.0), vec3(1.42, 1.17, 0.88), hole_water);
				float scar_cover = height_blend(moss_sample.a, earth.a, scar_churn);
				moss = mix(moss, scar_col, scar_cover);
				// (wet earth and the holes' bottoms have a sheen; dry thrown soil none)
				float sheen = max(damp * 0.6, hole * 0.7) + wet * 0.5;
				moss_data = mix(moss_data, vec2(earth_data.x, mix(0.93, 0.5, clamp(sheen, 0.0, 1.0))), scar_cover);
				// (all the soil's own relief: the turf's blades left in it read as fur)
				// (softened: at full strength the close scan's twigs and crumbs comb the low sun into a nap)
				moss_n = normalize(mix(moss_n, normalize(mix(earth_n, geometric, 0.45)), scar_cover));
				exposed *= 1.0 - scar_cover;
				// the soot: a brown-grey smudge fading out well round a burst, black
				// where it burnt hottest, fine grey ash on it in flecks (washed into
				// the soil by rain)
				float smudge = smoothstep(0.0, 0.5, scars.a);
				moss = mix(moss, moss * vec3(0.42, 0.39, 0.36), smudge * 0.75);
				float soot = smoothstep(0.25, 0.85, scars.a + (fleck - 0.5) * 0.35 + (lumps - 0.5) * 0.3);
				vec3 soot_col = mix(vec3(0.03, 0.027, 0.024), vec3(0.014, 0.013, 0.012), smoothstep(0.6, 1.0, scars.a)) * (0.8 + 0.4 * fleck);
				// (where a fire burnt right out its ash lies grey, in drifts with
				// char between, as burn.gdshaderinc leaves it)
				float ash_drift = max(smoothstep(0.42, 0.68, lumps * 0.6 + fleck * 0.4) * smoothstep(0.72, 0.98, scars.a), smoothstep(0.8, 0.9, fleck) * smoothstep(0.6, 1.0, scars.a) * 0.4);
				soot_col = mix(soot_col, mix(vec3(0.07, 0.067, 0.063), vec3(0.2, 0.192, 0.18), fleck), ash_drift * (1.0 - wet));
				moss = mix(moss, soot_col, soot * 0.85);
				moss_data.y = mix(moss_data.y, 0.97, soot * (1.0 - wet));
				exposed *= 1.0 - max(soot, smudge * 0.5);
				// rain: the churned earth goes to mud and the holes fill
				puddle = max(puddle, wet * smoothstep(-0.18, -0.5, hd + (d3 - 0.5) * 0.12) * scar_churn);
				// ground shelled for months: the bigger holes stand in brown water
				// long after the rain, one more than its neighbour
				if (hole_water > 0.0) {
					float level = mix(-0.75, -0.34, smoothstep(0.35, 0.65, texture(detail_tex, p / 29.0 + 0.4).r));
					// (water finds its own level: only the bigger lumps of the
					// bank break its edge, or it looks torn out of paper)
					float sunk = hd + (d3 - 0.5) * 0.05 + (d2 - 0.5) * 0.12 + (clods - 0.5) * 0.05;
					// (a margin of soaked black mud, the shallows brown with silt,
					// and the sky lying in what's deep enough to be still)
					float shore = hole_water * smoothstep(level + 0.22, level + 0.01, sunk) * scar_churn;
					float pond = hole_water * smoothstep(level + 0.02, level - 0.1, sunk) * scar_churn;
					moss *= 1.0 - 0.6 * shore;
					moss_data.y = mix(moss_data.y, 0.42, shore);
					// (milky with the clay stirred up in it, more in one place than the next)
					vec3 silt = vec3(0.034, 0.024, 0.0135) * (0.65 + 0.7 * smoothstep(0.3, 0.7, d1 * 0.5 + d2 * 0.5));
					float deep = smoothstep(level - 0.04, level - 0.3, sunk);
					moss = mix(moss, mix(silt, silt * 0.45, deep), pond * 0.92);
					puddle = max(puddle, pond * pond);
					old_water = pond * pond;
					// and it stands on the flat too, where boots, tracks and wheels have
					// puddled the soil till it holds water: long wheel ruts brim full, and
					// shallow sheets of it a stride or two across in the low spots
					float rutted = clamp(hole_water * lane_rut * scar_churn, 0.0, 1.0);
					moss *= 1.0 + 0.7 * hole_water * lane_ridge * scar_churn * (1.0 - rutted);
					moss = mix(moss, vec3(0.017, 0.013, 0.009) * (0.6 + 0.8 * clods), rutted * 0.9);
					moss_data.y = mix(moss_data.y, 0.42, rutted * 0.8);
					float lie = textureLod(detail_tex, p / 13.0 + 0.27, 3.0).r * 0.6 + textureLod(detail_tex, p / 4.7 + 0.71, 3.0).r * 0.4;
					float flat_ground = smoothstep(0.985, 0.998, geometric.y) * smoothstep(0.45, 0.8, scar_churn);
					float brim = lie + rutted * 0.13 - clod * 0.015 + (d2 - 0.5) * 0.02;
					float soaked = hole_water * flat_ground * smoothstep(0.56, 0.65, brim);
					float standing = hole_water * flat_ground * smoothstep(0.66, 0.7, brim);
					moss *= 1.0 - 0.55 * soaked;
					moss_data.y = mix(moss_data.y, 0.46, soaked * 0.8);
					moss = mix(moss, silt * mix(1.0, 0.5, smoothstep(0.7, 0.8, brim)), standing * 0.92);
					puddle = max(puddle, standing * 0.92);
					old_water = max(old_water, standing);
				}
			}
		}
	#endif
		vec3 alpine = mix(moss, rock, exposed);
		// (a shell hole is drawn with the earth round it where the scars are kept)
		float clean = (1.0 - mix(wm.g, beach, wm.b)) * (1.0 - wm.a) * (1.0 - clamp(bowl, 0.0, 1.0) * (1.0 - scar_churn));
		col = mix(col, alpine, clean);
		// Broad deposits feather into sand before the wash line, rather than tracing a rocky stripe.
		float shore_stone = smoothstep(0.05, 0.6, wm.g) * (1.0 - smoothstep(0.65, 1.0, wm.g));
		shore_stone *= wm.b * (1.0 - wm.a) * (1.0 - step(9999.0, snow_line));
		shore_stone *= mix(0.18, 0.7, smoothstep(0.25, 0.75, patch * 0.6 + d1 * 0.4));
		vec3 shore_normal = geometric;
		float shore_roughness = 0.9;
		if (shore_stone > 0.001) {
			col = mix(col, shore_gravel_color(p) * (1.0 - wet_sand * 0.25), shore_stone);
			vec4 grain = surface_scan(vec3(p * 0.65, 5.0));
			vec3 grain_n = grain.rgb * 2.0 - 1.0;
			shore_normal = normalize(geometric + vec3(grain_n.x, 0.0, grain_n.y) * 0.18);
			shore_roughness = clamp(grain.a, 0.65, 1.0);
		}
		// the wrack: what the last high water left along the top of its reach, a
		// wandering line of weed black as it dries, thick along one stretch and
		// thin the next, and a fainter line from the last storm up under the
		// grass (Waterside lays the weed, shells and driftwood that stand up off it)
		float strand = wm.b * (1.0 - wm.a) * smoothstep(0.02, 0.2, wm.g) * step(0.5, surf_coast.z);
		if (strand > 0.0) {
			float wander = wrack_wander(p.y);
			float lies = smoothstep(0.3, 0.62, texture(detail_tex, p / 23.0 + 0.5).r);
			// (in clots a hand or two across with soft edges: hard specks a finger
			// wide drew as a dotted pattern from the command camera)
			float fleck = smoothstep(0.32, 0.72, texture(detail_tex, p / 2.6 + 0.13).r * 0.65 + texture(detail_tex, p / 0.8 + 0.13).r * 0.35);
			float tide = (1.0 - smoothstep(0.004, 0.024, abs(over - WRACK_TIDE - wander))) * mix(0.45, 1.0, lies);
			float storm = (1.0 - smoothstep(0.002, 0.012, abs(over - WRACK_STORM - wander * 0.6))) * 0.55 * lies;
			col = mix(col, vec3(0.04, 0.034, 0.021) * (0.7 + 0.6 * d3), max(tide, storm) * mix(0.35, 0.85, fleck) * strand);
		}
		// Connected snowfields collect in sheltered bowls, leaving dark ribs and cliff faces.
		float snow_field = (geology - local_snow_line) / 35.0 + cavity * 0.8 - geometric.x * 0.25 + (d1 - 0.5) * 0.3;
		snow_field -= min(3.0, max(0.0, slope - 0.75)) * 0.18;
		// Snow catches behind ribs and in surface depressions; exposed faces retain bare rock.
		float lee = clamp(dot(geometric.xz, normalize(vec2(0.8, 0.6))) + cavity, -1.0, 1.0);
		snow_field += smoothstep(0.08, 0.6, flow) * 0.65 + (macro - 0.5) * 0.45 + lee * 0.18 + (0.5 - rock_height) * 0.22;
		float snow = height_blend(rock_height, 0.6, smoothstep(-0.16, 0.20, snow_field));
		snow *= 1.0 - smoothstep(0.85, 2.1, slope);
		float scoured = smoothstep(0.46, 0.72, rock_sample.a * 0.38 + macro * 0.38 + patch * 0.24);
		snow *= 1.0 - scoured * smoothstep(0.22, 0.95, slope) * mix(0.88, 0.25, flow);
		snow = height_blend(rock_sample.a, scree_sample.a, snow);
		snow *= clean;
		// Snow weather: a fresh fall lies white over the gentler ground, deep and
		// smooth in the hollows and the lee of the hills, thin on the rises facing
		// the wind, the ridges and the slopes facing the sun (SnowLie), and thin
		// under the trees, whose crowns caught most of it. Where it's thin what
		// stands in it pokes through, in clumps: the tussocks of a meadow, stones,
		// dead stalks, the litter under the trees; where it's deep the open ground
		// is clean. It slides off the steep, which stand out dark. Whatever has
		// been churned since it fell shows through as dark mud flecked with grey
		// slush: the bowl of a shell hole and the earth it threw out, and the soft
		// ground of a bog that boots and wheels have worked. (The tracks' own
		// prints draw over it: Vfx.tread_print.)
		float fall = 0.0;
		float slush = 0.0;
		float thawed = 0.0;
		float lie = 1.0;
		float road_slush = 0.0;
		float road_bank = 0.0;
		if (snow_cover > 0.0) {
			lie = snow_lie(p, here, around, wide_step, snow_sun());
			lie += smoothstep(0.1, 0.6, flow) * 0.35 + max(0.0, cavity) * 0.3;
			lie -= wood_floor * 0.4;
			// (a fresh fall fills the hollows first)
			float depth = lie * snow_cover;
			float clump = smoothstep(0.4, 0.8, d2 * 0.65 + d1 * 0.35 + meadow_turf * 0.12 + wood_floor * 0.25);
			float tussock = d3 * 0.4 + texture(detail_tex, p / 0.55 + 0.13).r * 0.6;
			float poke = tussock * mix(0.3, 1.5, clump);
			float lies = 1.0 - smoothstep(0.32, 0.95, slope + (patch - 0.5) * 0.3);
			// (a bog shows wet only in spots, where the water stands through)
			float boggy = mud_cover * smoothstep(0.62, 0.8, d2 * 0.5 + d1 * 0.3 + d3 * 0.2) * smoothstep(1.3, 0.6, lie);
			float churned = smoothstep(0.25, 0.6, bowl * 1.3 + lip * 1.2 + boggy * 0.7 + scar_churn * 0.8 + (d3 - 0.5) * 0.3);
			// (dusted at the edges, not cut out; and further off, where a tussock
			// is smaller than a pixel, a gradual thinning rather than a hard line)
			float soft = 0.3 + clamp(length(fwidth(p)) * 0.15, 0.0, 0.6);
			float cover_amt = smoothstep(-0.04, soft, depth - poke * 0.85);
			// (even where it's scoured, snow stays in the hollows between the tussocks)
			cover_amt = max(cover_amt, (1.0 - tussock) * 0.65 * smoothstep(-0.6, 0.3, depth));
			fall = cover_amt * lies * (1.0 - wm.a) * (1.0 - wet_sand);
			slush = fall * churned * smoothstep(0.3, 0.75, d2 * 0.6 + d3 * 0.4);
			fall *= 1.0 - churned;
			// Heat melts it (SnowMelt): round a fire down to bare, wet earth with
			// a rim of grey slush, under an idling engine to a damp, dark patch.
			if (melt_n > 0) {
				float melted = snow_melted(p, (d2 - 0.5) * 0.3 + (d3 - 0.5) * 0.12);
				float bare = smoothstep(0.55, 0.8, melted);
				float thin = smoothstep(0.1, 0.5, melted);
				slush = max(slush * (1.0 - bare), fall * thin * (1.0 - bare) * (0.6 + 0.4 * d2));
				fall *= 1.0 - thin;
				thawed = bare * lies * (1.0 - wm.a) * min(1.0, snow_cover * 4.0);
			}
			// A dirt road is a lane of slush between white verges: the wheels keep
			// the ruts open down to dark, wet mud, and the lane between them holds
			// a thin, trodden cover. (The town's streets are ploughed: ROAD_SHADER.)
			if (road_track > 0.001) {
				road_slush = fall * smoothstep(0.2, 0.6, road_rut) * road_track;
				fall *= (1.0 - road_track * 0.3 * (1.0 - road_crown)) * (1.0 - road_slush * 0.92);
			}
			// (and the plough has heaped what it cleared in a low bank along each
			// side, just past the lane's edge: some 20 cm, shaded as a ridge)
			road_bank = fall * exp(-pow((road_edge + 0.3) / 0.45, 2.0)) * 0.2 * (0.7 + 0.6 * d3);
			snow = max(snow, fall);
			// (under the snow the grass has died back to a dull winter brown: where
			// it shows through, it's straw and dead stalks, not a summer lawn)
			// (and in the open, bleached pale: dead straw stands out of snow light
			// and warm, not as dark holes)
			vec3 winter = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.05, 0.9, 0.7);
			winter = mix(winter, vec3(0.2, 0.18, 0.145) * (0.8 + 0.4 * d3), 0.85 * (1.0 - wood_floor));
			// (under the trees, a floor of dead leaves and needles, not the meadow's rows)
			winter = mix(winter, vec3(0.085, 0.065, 0.045) * (0.7 + 0.6 * d3), 0.8 * wood_floor);
			col = mix(col, winter, snow_cover * mix(0.75, 0.95, wood_floor) * (1.0 - exposed * clean));
		}
		// Wind ripples are resolved only while they cover several pixels.
		float snow_phase = dot(p, vec2(0.8, 0.6)) * 1.3 + (macro - 0.5) * 7.0 + patch * 9.0;
		float snow_resolved = 1.0 - smoothstep(0.5, 2.5, fwidth(snow_phase));
		float snow_ripple = sin(snow_phase) * snow_resolved * smoothstep(0.18, 0.65, macro) * 0.65;
		snow_ripple += sin(snow_phase * 0.47 + macro * 6.0) * (1.0 - smoothstep(0.5, 2.5, fwidth(snow_phase * 0.47))) * 0.35;
		vec3 snow_color = mix(vec3(0.65, 0.75, 0.84), vec3(0.88, 0.90, 0.92), smoothstep(-0.3, 0.6, lee + macro));
		vec3 snow_n = geometric;
		vec2 snow_data = vec2(1.0, mix(0.68, 0.94, macro));
		// Sastrugi: where the wind has packed the snow thin and hard it carves it
		// into low ridges along its line, a metre or two apart (shading, not
		// marks); deep in a hollow it lies smooth.
		vec2 sas_w = vec2(0.924, 0.382);
		vec2 sas_q = vec2(dot(p, sas_w) / 9.0, dot(p, vec2(-sas_w.y, sas_w.x)) / 1.7);
		// (none under the trees, where the wind can't get at it)
		float sas_keep = (1.0 - smoothstep(0.08, 0.3, length(fwidth(sas_q)))) * (1.0 - smoothstep(0.75, 1.35, lie)) * snow * (1.0 - wood_floor);
		// (one read: its slope comes from the pixel's neighbours, surface_relief)
		float sas_h = terrain_detail ? texture(detail_tex, sas_q + 0.29).r : 0.5;
		if (terrain_detail && snow > 0.001) {
			// Metre-scale powder and dirty melt edges stay separate from broad wind drifts.
			// (the scan read a second time at another size and angle and swapped in
			// patches, so its grain doesn't march across a field in rows)
			vec3 snow_uv = wpos / 2.0;
			vec4 powder = surface_color(3.0, snow_uv, weights);
			snow_data = surface_data(3.0, snow_uv, weights, geometric, snow_n);
			vec2 snow_uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 3.1 + 0.37;
			float swap = smoothstep(0.35, 0.65, texture(detail_tex, p / 13.0 + 0.61).r) * weights.y;
			// (its colour only, unbranched: the GI and shadow passes run this shader too,
			// and a branch with a second normal read there cost several milliseconds)
			vec4 other = texture(material_colors, vec3(snow_uv2, 3.0));
			if (OUTPUT_IS_SRGB) {
				other.rgb = mix(other.rgb / 12.92, pow((other.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), other.rgb));
			}
			powder = mix(powder, other, swap);
			// (and its dimples softened: pressed into a whole field they read as a pattern)
			float grain = min(dot(powder.rgb, vec3(0.2126, 0.7152, 0.0722)) * 2.0, 1.0);
			snow_color = vec3(0.9) * mix(1.0, grain, 0.45) * mix(vec3(0.82, 0.90, 1.0), vec3(1.0), smoothstep(-0.3, 0.6, lee + macro));
			// (deep, smooth snow in the hollows is the brightest; wind-packed, a shade greyer)
			snow_color *= mix(0.93, 1.03, smoothstep(0.5, 1.4, lie)) * (1.0 + (sas_h - 0.5) * 0.08 * sas_keep);
			float melt = (1.0 - smoothstep(0.0, 0.7, snow_field)) * smoothstep(0.2, 0.8, rock_height) * (1.0 - fall);
			snow_color *= mix(vec3(1.0), vec3(0.64, 0.62, 0.59), melt * 0.55);
		}
		// (a road's cover trodden grey, whiter on a track's crown where no wheel runs)
		vec3 trodden = mix(vec3(0.3, 0.3, 0.31), vec3(0.62, 0.64, 0.67), smoothstep(0.3, 0.8, d2 * 0.6 + d3 * 0.4));
		snow_color = mix(snow_color, trodden, road_track * (1.0 - road_crown * 0.6) * 0.75 * step(0.0001, snow_cover));
		// (the ruts' mud soaked dark with the meltwater)
		col = mix(col, col * 0.45 * vec3(1.0, 0.92, 0.82), road_slush);
		col = mix(col, snow_color * (0.94 + d3 * 0.06 + snow_ripple * 0.018), snow);
		// (linear: wet grey slush over the dark of the churned earth)
		col = mix(col, vec3(0.16, 0.165, 0.17) * (0.8 + 0.4 * d3), slush * 0.65);
		// (the thawed ground soaked dark, the grass under it flattened and gone to
		// a dull winter brown: not a summer lawn)
		col = mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(1.05, 0.9, 0.7), thawed * 0.75) * (1.0 - thawed * 0.4);
		vec2 material_data = mix(moss_data, rock_data, exposed);
		// Combine photographic crevices with broad shelter; do not bake a second direct-light shadow.
		float crevice = clamp(rock_data.x * mix(1.0, 0.72, shelter), 0.25, 1.0);
		float material_ao = mix(moss_data.x, crevice, exposed);
		// What the ground is made of here, worked out once: what the colour
		// cache (GroundCache) keeps of it, and all the rest needs.
		g_ao = sky * mix(1.0, max(0.25, mix(material_ao, snow_data.x, snow)), clean);
		col *= mix(vec3(0.72, 0.80, 0.90), vec3(1.0), sky);

		float rough = mix(mix(0.96, 0.82, dirt_m), clamp(material_data.y, 0.55, 1.0), clean);
		rough = mix(rough, clamp(snow_data.y + snow_ripple * 0.06, 0.6, 1.0), snow);
		rock_damp *= exposed * clean * (1.0 - snow);
		rough = mix(rough, 0.28, rock_damp);
		rough = mix(rough, 0.55, wet * 0.5);
		rough = mix(rough, mix(shore_roughness, 0.45, wet_sand), shore_stone);
		rough = mix(rough, 0.45, max(wm.a * 0.8, wet_sand * 0.6));
		rough = mix(rough, 0.07, film);
		rough = mix(rough, 0.16, puddle);
		rough = mix(rough, 0.06, old_water);  // (the clouds lie in it, not a grey blur of them)
		rough = mix(rough, 0.04, bog_still);  // (calm enough to mirror the reeds and the sky)
		rough = mix(rough, 0.5, slush);
		rough = mix(rough, 0.45, road_slush);
		g_rough = mix(rough, 0.42, thawed);
		g_spec = mix(mix(0.25, 0.38, wet), 0.5, film);
		g_spec = mix(g_spec, 0.33, old_water);  // (water throws back a fiftieth of what falls straight on it)
		float e = 0.12;
		float hc = hgt(p);
		float hx = hgt(p + vec2(e, 0.0));
		float hz = hgt(p + vec2(0.0, e));
		// (a film of water lies level over the sand's grain)
		float bm = bump * mix(0.6, 1.4, dirt_m) * (1.0 + bowl * 1.5) * (1.0 - film * 0.8);
		vec3 n = normalize(vec3((hc - hx) * bm / e * 0.1, 1.0, (hc - hz) * bm / e * 0.1));
		// Small craters need the height field's quarter-metre spacing. Sampling
		// two metres either side can skip their walls and shade a dug bowl flat.
		// On the scenery this is the same 16 m slope already sampled above,
		// before the extra shading on the crags.
		if (!outside) {
			float de = mix(2.0, 0.25, smoothstep(0.002, 0.03, abs(hd)));
			ground_gradient.x = (dfm(p + vec2(de, 0.0)) - dfm(p - vec2(de, 0.0))) / (2.0 * de);
			ground_gradient.y = (dfm(p + vec2(0.0, de)) - dfm(p - vec2(0.0, de))) / (2.0 * de);
		}
		n = normalize(n + vec3(-ground_gradient.x, 0.0, -ground_gradient.y));
		vec3 mapped = normalize(mix(moss_n, rock_n, exposed));
		n = normalize(mix(n, mapped, 0.85 * clean * (1.0 - snow)));
		n = surface_relief(n, mineral * 0.28, exposed * clean * (1.0 - snow) * smoothstep(0.3, 1.0, slope));
		n = normalize(mix(n, normalize(mix(geometric, snow_n, 0.6)), snow * 0.9));
		n = surface_relief(n, snow_ripple * 0.065 + scree_sample.a * 0.025, snow);
		// (the sastrugi, some five centimetres deep)
		n = surface_relief(n, sas_h * 0.05, sas_keep);
		n = surface_relief(n, road_bank, 1.0);
		n = normalize(mix(n, shore_normal, shore_stone));
			g_n = normalize(mix(n, vec3(0.0, 1.0, 0.0), puddle * 0.9));
			g_ring_on = max(puddle, wet * dirt_m * 0.3 * (1.0 - smoothstep(0.08, 0.25, slope)));
			g_wet_k = max(puddle, wet * (road_track * 0.5 + dirt_m * 0.2));
			g_grey = snow_cover > 0.0 && wood_floor > 0.0 ? wood_floor * snow_cover * 0.8 : 0.0;
			g_col = col;
			// (the cache keeps only what moves with nothing but the ground itself:
			// not where the surf runs, the banks the water's edge draws on by the
			// centimetre)
			g_keep = wm.b <= 0.0 && wm.g <= 0.0 && wm.a <= 0.0 && slope < GROUND_CACHE_STEEP && !outside;
		}
#endif
#ifdef GROUND_BAKE
		ALBEDO = ground_bake_pack(g_col, g_ao, g_n, g_rough, g_spec, puddle, rock_damp, g_wet_k, g_ring_on, g_grey, g_keep);
#else
		// (the sky shut out round the men and vehicles standing here: UnitShade)
		vec3 col = g_col * (1.0 - unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD)));
		AO = g_ao;
		AO_LIGHT_AFFECT = 0.25;
		// Thin low-altitude air separates ranges without whitening their sunlit faces.
		float optical_depth = max(0.0, distance(CAMERA_POSITION_WORLD, wpos) - 500.0) * terrain_air;
		// (thinning with height, as clear air does; in the rain after dark the
		// cloud sits down on the hills, and the peaks go into it the most of all)
		float aerial = min(air_max, 1.0 - exp(-optical_depth * exp(-max(wpos.y, 0.0) / 520.0 * (1.0 - air_inside))));
		aerial *= max(smoothstep(__MAP_HALF__, __MAP_HALF__ + 200.0, edge), air_inside);
		ALBEDO = col * (1.0 - aerial);
		// (in the rain after dark the murk is lit as the fog over the sky is,
		// so a hill fades into the cloud behind it: RAIN_VEIL_GLOW)
		EMISSION = air_color * aerial * air_glow;
		// Surface blends above are linear; Compatibility expects sRGB material output.
		if (OUTPUT_IS_SRGB) {
			ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO));
		}
		ROUGHNESS = g_rough;
		SPECULAR = g_spec;
		vec3 n = g_n;
		// The rain rings the standing water and, faintly, wet bare soil. Further
		// off the rings are too fine to draw, but they still roughen the water.
		if (rain_fx.x > 0.0 && g_ring_on > 0.001) {
			float footprint = length(fwidth(p));
			vec2 ring = rain_rings(p, footprint, g_ring_on);
			n = normalize(n - vec3(ring.x, 0.0, ring.y));
			ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.24), rain_far(footprint) * puddle);
		}
		NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
		// the lamps, headlights and fires smeared toward the eye down the wet
		// ground (WetLights): in the puddles, and fainter in the film of water on
		// the tracks and the bare soil; the grass's blades glint for it (Grass)
		if (g_wet_k > 0.001) {
			EMISSION += wet_light_streaks(wpos, n, CAMERA_POSITION_WORLD, ROUGHNESS, g_wet_k);
		}
		// CLOUD_FRAGMENT cloud_sun(wpos)
		// (in snow the crowns are laden and the floor white, so the light under a
		// wood is grey, not the green the probes' leaves give it in summer)
		if (g_grey > 0.0) {
			ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.5, 0.2))), g_grey);
			EMISSION = mix(EMISSION, vec3(dot(EMISSION, vec3(0.3, 0.5, 0.2))), g_grey);
		}
#ifdef GROUND_CACHE_WHY
		// (measuring, with the ring paint on: what this shader draws without
		// the cache, magenta, whatever the reason)
		if (ground_cache_why_ring && !from_cache) {
			ALBEDO = vec3(1.0, 0.0, 1.0);
		}
#endif
#endif
	}
}

void light() {
	// the clouds and the mountains stand in front of the sun, not the rim light
	float cloud = 1.0;
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		cloud = cloud_sun(wpos);
#ifdef PROBE_LIGHT
		cloud *= probe_sun();  // indoors, under a lifted roof (LightProbes)
#endif
#ifdef CLOUD_LIGHT
		// what stands on it, close up (ContactShadowFx); grass and stones cast
		// on the ground too, so it is taken softer here or every tuft sits in a
		// black pool
		cloud *= mix(1.0, contact_k, 0.6);
#endif
	}
#ifdef PROBE_LIGHT
	else if (LIGHT_IS_DIRECTIONAL) {
		cloud = probe_fill;  // the sky's fill light, shut out as the sky is (LightProbes)
	}
#endif
	// (and the ground itself: its bake of where the hills shadow it, for the
	// sun where it was baked; sun_direction is the sun the meadows grew under)
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		cloud *= terrain_sun;
	}
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI * cloud;
	// shortcut: Compatibility produces bright facets with this seepage lobe; retain colour and roughness until its lighting path is fixed.
	if (wet > 0.0 || (!OUTPUT_IS_SRGB && rock_damp > 0.0)) {
		vec3 hv = normalize(LIGHT + VIEW);
		float sp = pow(clamp(dot(NORMAL, hv), 0.0, 1.0), mix(16.0, 60.0, puddle));
		SPECULAR_LIGHT += sp * ATTENUATION * LIGHT_COLOR * (wet * (0.03 + puddle * 0.2) + (OUTPUT_IS_SRGB ? 0.0 : rock_damp * 0.045)) * cloud;
	}
}
