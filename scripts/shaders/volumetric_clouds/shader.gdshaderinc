
// --- volumetric clouds (VolumetricClouds) ---
uniform sampler3D vc_shape : filter_linear, repeat_enable;
uniform sampler3D vc_detail : filter_linear, repeat_enable;
uniform sampler2D vc_pattern : filter_linear, repeat_enable;  // the cloud shadows' pattern, softened (cover())
uniform sampler2D vc_dither : filter_nearest, repeat_enable;  // blue noise, 64 x 64
uniform vec4 vc_layer = vec4(1400.0, 1500.0, 0.0, 1.0);  // base, thickness (m), fill, cumulus
uniform float vc_density = 0.04;
uniform vec2 vc_kind = vec2(0.0);  // variety, towers
uniform vec4 vc_air = vec4(0.0);  // streets; how far a cloud's top leans downwind (m); how far into the coming weather (vc_system)
uniform vec2 vc_wind = vec2(1.0, 0.0);  // the way the wind blows
uniform vec3 vc_light_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 vc_light = vec3(2.0);
uniform vec3 vc_amb_top = vec3(0.4);
uniform vec3 vc_amb_base = vec3(0.2);
uniform vec2 vc_shift = vec2(0.0);
uniform float vc_debug = 0.0;
uniform vec4 vc_shape_k = vec4(0.4, 0.9, 160.0, 0.8);  // cover from, to; warp (m); erosion
uniform vec4 vc_lit_k = vec4(1.25, 0.7, 0.5, 1.0);  // sun; billows' contrast; sky light; density
uniform vec2 vc_spans = vec2(0.000434, 0.00347);  // the shape and detail volumes a metre
uniform vec4 vc_eye;  // the eye this drawing of the dome is from
uniform vec4 cloud_shadow;  // the drift it is at (CloudShadow's own global, as it stood: strength, drift, scale)

float vc_remap(float v, float lo, float hi) {
	return (v - lo) / max(hi - lo, 1e-4);
}

// The weather over a point. x: how much cloud the pattern puts there, 0..1: the
// cloud shadows' own pattern and drift, read where the sun's ray through this
// column meets the ground. A wide ramp, not a cut-out: the pattern says roughly
// where, and the billows of the shape volume draw the cloud's actual edge.
// y: the kind of cloud, from a flat sheet (0) to heaped cumulus (1). z: how
// much of the slab's height the cloud here may stand to.
vec3 vc_weather(vec2 xz) {
	vec2 q = xz - vc_shift;
	float c = textureLod(vc_pattern, q * cloud_shadow.w + cloud_shadow.yz, 0.0).r;
	// far off, a second reading turned and stretched, so the pattern's tile
	// doesn't repeat across the sky
	float far = smoothstep(5000.0, 14000.0, length(xz - vc_eye.xz));
	if (far > 0.0) {
		vec2 r = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 0.37;
		float c2 = textureLod(vc_pattern, r * cloud_shadow.w + vec2(0.37, 0.71), 0.0).r;
		c = mix(c, c2 + (c - 0.5) * 0.4, far);
	}
	// the same pattern read broadly: stretches of sky with little in them, and
	// others where the cumulus crowd and heap up
	float broad = textureLod(vc_pattern, q.yx * cloud_shadow.w * 0.19 + vec2(0.13, 0.57), 0.0).r;
	c += (broad - 0.5) * 0.22;
	// One sky holds more than one kind of cloud. Read broader still, the
	// pattern says which: some quarters of the sky are sheets of stratocumulus,
	// flat and spread wide, others heaped cumulus standing apart.
	float quarter = textureLod(vc_pattern, q * cloud_shadow.w * 0.083 + vec2(0.71, 0.29), 0.0).r;
	float kn = smoothstep(0.38, 0.62, quarter);
	// Cumulus is the sun's work: thermals off warm ground. Towards the weather
	// coming on, under its thickening shield of high cloud, the ground is in
	// shade: fewer of them there, and flatter.
	float shade = smoothstep(0.55, 1.0, vc_system(xz, vc_wind, vc_air.z)) * (1.0 - smoothstep(0.0, 0.3, vc_layer.z));
	float kind = clamp(vc_layer.w + (kn - 0.5) * 2.0 * vc_kind.x - 0.4 * shade, 0.0, 1.0);
	// In a wind the thermals line up in rolls along it, and the cumulus stand in
	// streets over the rising side of each, some three kilometres apart (twice
	// or more the depth of the air they stir), with clear lanes between. (They
	// lie along the wind, so the drift carries each street down its own length.)
	c += sin(dot(q, vec2(-vc_wind.y, vc_wind.x)) * (6.2832 / VC_STREETS) + broad * 5.0) * 0.09 * vc_air.x * kind - 0.15 * shade;
	// and among the cumulus the odd one towers (congestus), the rest keeping
	// to the lower part of the slab
	float tower = smoothstep(0.54, 0.7, textureLod(vc_pattern, q.yx * cloud_shadow.w * 0.23 + vec2(0.37, 0.11), 0.0).r) * kind;
	float stand = 1.0 - 0.45 * vc_kind.y * (1.0 - tower);
	// (a sheet is cloud that has spread out under the lid: it takes most of its
	// stretch of sky, with gaps, where cumulus take a quarter of theirs)
	c += (1.0 - smoothstep(0.47, 0.53, kind)) * 0.3 + tower * vc_kind.y * 0.08;
	// (a sheet ends in clear air: there is a lane of sky between it and the
	// cumulus beyond, not one kind of cloud turning into the other. The lane is
	// laid out across the ground, some hundreds of metres to each side of where
	// the kinds change over, for each cloud by it to round off in: `kind` itself
	// can change over within the width of one billow, and a lane as narrow as
	// that cut the clouds off in tall flat walls.)
	float over = 0.5 - (vc_layer.w - 0.4 * shade - 0.5) / max(2.0 * vc_kind.x, 0.01);  // (kn, where kind is a half)
	float border = 0.38 + 0.24 * (0.5 - sin(asin(1.0 - 2.0 * clamp(over, 0.0, 1.0)) / 3.0));  // (and the pattern there: smoothstep, backwards)
	// (a deck of rain cloud has no clear lanes in it)
	c -= 0.6 * (1.0 - smoothstep(0.0, 0.3, vc_layer.z)) * (1.0 - smoothstep(0.0, 0.1, abs(quarter - border))) * smoothstep(-0.1, 0.05, over) * smoothstep(1.1, 0.95, over);
	// (eased in: a faint patch of the pattern makes no cloud, not a scrap of one)
	float a = clamp(vc_remap(c, vc_shape_k.x, vc_shape_k.y), 0.0, 1.0);
	a = a * a * (3.0 - 2.0 * a);
	// (and a cumulus too small to hold together against the dry air round it is
	// gone in a minute: the sky between the clouds is clean, not full of crumbs)
	a = max(a - 0.1 * kind, 0.0) / (1.0 - 0.1 * kind);
	return vec3(clamp(a + vc_layer.z, 0.0, 1.0), kind, stand);
}

// cloud density at p (0..1): `drift` the wind's carry. Schneider's recipe: the
// shape volume under a height profile, cut back by the cover, its edges eaten
// by the detail volume.
// (`mode` 0: the shape alone, for the light's way in; 1: in full; 2: the shape
// with room to spare, for the strides that look for cloud; `step_m`: the
// march's step out here, since what is finer than a step has to be left out of
// the cloud, or it is sampled as grain)
float vc_density_at(vec3 p, vec3 drift, int mode, float step_m) {
	float h = (p.y - vc_layer.x) / vc_layer.y;
	if (h <= 0.0 || h >= 1.0) {
		return 0.0;
	}
	vec3 q = p + drift;
	// the air is turbulent: the pattern is read a few hundred metres aside, a
	// different way at every height, so no cloud is its outline stood on end
	vec2 warp = (vec2(textureLod(vc_shape, q.zxy * vc_spans.x * 0.31 + 0.31, 0.0).r, textureLod(vc_shape, q.yzx * vc_spans.x * 0.27 + 0.67, 0.0).r) - 0.5)
		* 2.0 * vc_shape_k.z;
	// (and the wind is stronger aloft: a cloud's top is carried on ahead of its base)
	vec3 wx = vc_weather(p.xz + warp - vc_wind * (h * vc_air.y));
	float a = wx.x;
	if (a <= 0.01) {
		return 0.0;
	}
	// Every cumulus starts at the one level where the rising air cools to its dew
	// point: flat bases all at the slab's floor, and a dome above, steep at the
	// cloud's edge and level over its middle. Most stop at the lid of warmer air
	// over the day's stirred layer (wx.z); a tower is one that broke through.
	float top_cu = (0.12 + 0.88 * sqrt(a * (2.0 - a))) * wx.z;
	float g_cu = smoothstep(0.0, 0.06, h) * (1.0 - smoothstep(top_cu * 0.6, top_cu, h)) * smoothstep(0.47, 0.53, wx.y);
	// Stratocumulus is what gathers under that lid: a sheet a few hundred metres
	// thick with its top at the lid, well above the cumulus bases. (Its base hangs lower where it is
	// thick and lifts where it thins: the swags and brighter gaps seen from
	// below.) A deck of rain cloud has no such lid and fills the slab.
	float deck = smoothstep(0.0, 0.3, vc_layer.z);
	// (the lid is one level over the whole sky, whatever towers break through it)
	float lid = 1.0 - 0.45 * vc_kind.y;
	float sc_top = mix(0.95, 0.8, deck) * lid;
	float sc_base = mix(0.5 + 0.2 * (1.0 - a), (1.0 - a) * 0.45, deck) * lid;
	float g_sc = smoothstep(sc_base, sc_base + mix(0.14, 0.06, deck), h) * (1.0 - smoothstep(mix(sc_base, sc_top, 0.5), sc_top, h)) * (1.0 - smoothstep(0.47, 0.53, wx.y));
	float grad = max(g_cu, g_sc);
	if (grad <= 0.0) {
		return 0.0;
	}
	// (which of the two this is a part of: its own floor and top)
	float lo = g_cu >= g_sc ? 0.0 : sc_base;
	float top = g_cu >= g_sc ? top_cu : sc_top;
	float up = clamp((h - lo) / max(top - lo, 0.05), 0.0, 1.0);
	float s = textureLod(vc_shape, q * vc_spans.x, 0.0).r;
	// thin and soft at the base, dense and crisp towards the top
	float rise = mix(0.45, 1.0, up);
	// (even in the thick of the cover the shape volume has its say, so a
	// cloud's surface is its billows and not the smooth swell of the pattern)
	float need = 1.0 - a * mix(0.95, 0.85, wx.y);
	// (a sheet is never one slab: the air under the lid turns over in cells a
	// kilometre or so across, cloud where it rises and a crack of light where it
	// sinks, so however much cloud the pattern asks for the shape volume still
	// parts it into rounded masses)
	if (g_sc > g_cu) {
		need = max(need, 0.4);
	}
	if (mode == 2) {
		return s * grad > need - vc_shape_k.w * 0.38 - 0.06 ? 1.0 : 0.0;
	}
	if (mode == 0) {
		return clamp(vc_remap(s * grad, need, 1.0) * 2.0, 0.0, 1.0) * rise;
	}
	if (s * grad < need - vc_shape_k.w * 0.38) {
		return 0.0;
	}
	// the detail: it bites the whole surface into small hard billows (the
	// cauliflower of a growing cumulus), and frays the base into wisps. It only
	// ever takes cloud away, so no scraps are left standing off the surface.
	vec3 dq = (q + vec3(warp.x, 0.0, warp.y) * 0.3) * vc_spans.y;
	float dn = textureLod(vc_detail, dq, 0.0).r * 0.75 + textureLod(vc_detail, dq * 2.3 + 0.37, 0.0).r * 0.25;
	dn = mix(dn, 0.5, clamp((step_m - 45.0) / 115.0, 0.0, 1.0));
	float dm = mix(1.0 - dn, dn, clamp((h - lo) * 5.0, 0.0, 1.0));
	float base = vc_remap((s - (1.0 - dm) * vc_shape_k.w) * grad, need - vc_shape_k.w * 0.38, 1.0);
	// (out where the shape alone would be clear air, only the peaks of the
	// detail are left: they fade, or they stand round the cloud as specks)
	float fringe = smoothstep(0.1, 0.3, s * grad - need + vc_shape_k.w * 0.38);
	// (a growing top has a hard edge; the base trails off)
	return clamp(base * mix(2.0, clamp(210.0 / step_m, 2.2, 10.0), up), 0.0, 1.0) * rise * fringe;
}

float vc_hg(float c, float g) {
	float g2 = g * g;
	return (1.0 - g2) / pow(1.0 + g2 - 2.0 * g * c, 1.5);  // (x 4 pi: 1 where it scatters evenly)
}

// The clouds along direction d: what they scatter towards the eye (rgb) and
// how much of the sky behind still shows (a).
vec4 vol_clouds(vec3 d, vec2 frag) {
	if (d.y < -0.012) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	float base = vc_layer.x;
	float thick = vc_layer.y;
	float e = min(vc_eye.y, base - 30.0);
	float mu = d.y;
	float t0 = vc_shell(e, mu, base);
	float t1 = vc_shell(e, mu, base + thick);
	if (t0 > 70000.0) {
		return vec4(0.0, 0.0, 0.0, 1.0);
	}
	if (vc_debug > 0.5 && vc_debug < 4.5) {
		vec3 pd = vec3(vc_eye.x, e, vc_eye.z) + d * t0;
		vec2 offd = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
		float v = vc_debug < 1.5 ? vc_weather(pd.xz).x : (vc_debug < 2.5 ? textureLod(vc_shape, (pd + vec3(offd.x, 0.0, offd.y)) * vc_spans.x, 0.0).r : (vc_debug < 3.5 ? t0 / 20000.0 : cloud_shadow.w * 4608.0));
		return vec4(vec3(v), 0.0);
	}
	// Long strides through clear air, on the cheap density; at the first cloud a
	// step back and short ones, until the ray has been clear of it a while
	// (Schneider 2015). The short step grows with distance, as the detail shrinks.
	int n = 128;
	float t_end = min(t1, t0 + 22000.0);
	float fine_step = clamp(t0 * 0.009, 18.0, 160.0);
	float stride = fine_step * 3.0;
	// Where along its step each ray starts: blue noise, so neighbouring rays
	// start as far apart as can be and the grain left in the picture is fine and
	// even, with no rows or weave in it.
	float dither = textureLod(vc_dither, (floor(frag) + 0.5) / 64.0, 0.0).r;
	vec3 ro = vec3(vc_eye.x, e, vc_eye.z);
	vec2 off = cloud_shadow.w > 0.0 ? cloud_shadow.yz / cloud_shadow.w : vec2(0.0);
	vec3 drift = vec3(off.x, 0.0, off.y);
	vec3 L = normalize(vc_light_dir);
	float cosl = dot(d, L);
	// forward scatter round the sun (the silver lining) and a little back
	float ph[3];
	float gk = 1.0;
	for (int k = 0; k < 3; k++) {
		ph[k] = mix(vc_hg(cosl, -0.2 * gk), vc_hg(cosl, 0.75 * gk), 0.5);
		gk *= 0.5;
	}
	float curve = (1.0 - mu * mu) / (2.0 * VC_EARTH);
	float light_step = thick * 0.045;
	vec3 S = vec3(0.0);
	float T = 1.0;
	float t = t0 + dither * stride;
	bool inside = false;
	int clear = 0;
	for (int i = 0; i < n; i++) {
		if (t > t_end) {
			break;
		}
		vec3 p = ro + d * t;
		p.y = e + t * mu + t * t * curve;
		if (!inside) {
			if (vc_density_at(p, drift, 2, fine_step) > 0.0) {
				inside = true;
				clear = 0;
				t -= stride - fine_step;
			} else {
				t += stride;
			}
			continue;
		}
		float dt = fine_step;
		t += dt;
		float den = vc_density_at(p, drift, 1, fine_step);
		if (den <= 0.002) {
			clear++;
			if (clear > 5) {
				inside = false;
			}
			continue;
		}
		clear = 0;
		float h = (p.y - base) / thick;
		float sigma = den * vc_density * vc_lit_k.w;
		// the sunlight left after its way in through the cloud towards p
		float od = 0.0;
		float ls = light_step;
		float lt = 0.0;
		for (int j = 0; j < 5; j++) {
			lt += ls;
			// (the nearest in full: the billows shade one another)
			od += vc_density_at(p + L * (lt - ls * 0.5), drift, j < 2 ? 1 : 0, fine_step) * ls;
			ls *= 1.9;
		}
		od *= vc_density * vc_lit_k.w;
		// single scattering and the octaves of light scattered over and over
		float sun = 0.0;
		float ak = 1.0;
		float bk = 1.0;
		for (int k = 0; k < 3; k++) {
			sun += ak * exp(-bk * od) * ph[k];
			ak *= 0.6;
			bk *= 0.5;
		}
		// light gathers in the body of a cloud and leaks from its thin edges and
		// creases: the round billows stand out bright with dark folds between
		// (Schneider 2017's in-scatter probability), more so towards the top
		float gather = 0.05 + pow(den, mix(0.5, 1.6, clamp((h - 0.2) / 0.6, 0.0, 1.0)));
		// (seen against the light; a cloud lit from behind the eye is bright to its skin)
		sun *= mix(1.0, min(gather * 1.6, 1.2), vc_lit_k.y * smoothstep(-0.3, 0.7, cosl));
		// (and little of it finds the very base of a cloud)
		sun *= 0.35 + 0.65 * smoothstep(0.02, 0.22, h);
		// the sky lights the top and sides; little reaches the flat base but
		// what the ground throws back
		float open = exp(-od * 0.5);
		vec3 amb = mix(vc_amb_base, vc_amb_top * (0.35 + 0.65 * open), smoothstep(0.0, 0.7, h));
		vec3 lum = (vc_light * sun * vc_lit_k.x + amb * vc_lit_k.z) * sigma;
		float tr = exp(-sigma * dt);
		S += T * (lum - lum * tr) / max(sigma, 1e-7);
		T *= tr;
		if (T < 0.01) {
			T = 0.0;
			break;
		}
	}
	// far off, the clouds sink into the haze of the sky behind them
	float fade = exp(-max(t0 - 3000.0, 0.0) / 26000.0) * smoothstep(70000.0, 40000.0, t0) * smoothstep(-0.012, 0.01, mu);
	if (vc_debug > 4.5) {
		return vec4(vc_debug < 5.5 ? vec3(T) : S, 0.0);
	}
	return vec4(S * fade, mix(1.0, T, fade));
}
