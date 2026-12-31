// CLOUD_SHADOW
// STREET_SURFACE
// RAIN_DROPS
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float h = terrain_geology(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__);
	vec2 town_inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float unpaved = 1.0 - max(smoothstep(-0.5, 0.5, min(town_inside.x, town_inside.y)) * min(country, 1.0), step(1.5, country));
	float camber = 0.045 * (1.0 - smoothstep(0.0, 0.5, abs(UV.x - 0.5))) * unpaved;
	VERTEX.y += h + camber; wpos.y += h + camber;
}
void fragment() {
	if (texture(trench_mask, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__).r > 0.5) {
		discard;
	}
	// a shell hole punches through the road surface
	if (terrain_height(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__) - terrain_geology(deform_tex, (wpos.xz + __MAP_HALF__) / __MAP_SIZE__) < -0.07) {
		discard;
	}
	float x = UV.x;
	// (country 2: an old tarmac road through a town of sand streets, wherever it
	// runs, its edges broken off and the sand blown over it: MogadishuMap.scar)
	float sanded = step(1.5, country);
	vec2 town_inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float town_distance = min(town_inside.x, town_inside.y);
	// Town kerbs keep their original width; loose shoulders belong outside them.
	if (UV2.x < 0.0) { discard; }
	if (country > 0.5 && town_distance > 0.0 && (x < 0.0 || x > 1.0)) { discard; }
	float n = texture(detail_tex, wpos.xz / 3.0).r;
	float n2 = texture(detail_tex, wpos.xz / 11.0 + 0.5).r;
	float n3 = texture(detail_tex, wpos.xz / 0.6 + 0.2).r;
	// Outside town the roads are the ground's own (GROUND_SHADER draws them
	// from the road map the grass job packs into the biome texture); the
	// ribbon draws only the town's asphalt, which tyres dust with the road's
	// fines where they come in off the gravel.
	vec3 col = vec3(0.105, 0.092, 0.072) * (0.8 + 0.4 * n3);
	float pud = 0.0;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
	mat3 ground_basis = ground_surface_basis(wpos);
	NORMAL = normalize((VIEW_MATRIX * vec4(ground_basis[2], 0.0)).xyz);
	// In snow the town's streets have been ploughed (below): how much has
	// fallen here, less what a fire or an engine has melted (SnowMelt).
	float lying = 0.0;
	float bank = 0.0;
	if (snow_cover > 0.0) {
		lying = smoothstep(0.0, 0.35, snow_cover * 1.3 - 0.3 + (n2 - 0.5) * 0.4);
		float melted = melt_n > 0 ? snow_melted(wpos.xz, (n2 - 0.5) * 0.3 + (n - 0.5) * 0.1) : 0.0;
		lying *= 1.0 - smoothstep(0.1, 0.6, melted);
	}
	// in town: patched asphalt between the curbs, a dashed centre line
	vec2 inside = min(wpos.xz - town.xy, town.zw - wpos.xz);
	float distance = mix(min(inside.x, inside.y), 100.0, sanded);
	// where the town's paving gives out, its edge has broken up: bays a metre
	// or two deep where frost and wheels have taken it, chipped at the rim
	float broken_edge = (texture(street_noise, wpos.xz * 0.06 + 0.4).r - 0.5) * 0.8 + (texture(street_noise, wpos.xz * 0.45).r - 0.5) * 1.6
		+ (texture(street_noise, wpos.xz * 1.9 + 0.2).r - 0.5) * 0.4;
	float edge_in = distance + 0.5 + broken_edge;
	float paved = smoothstep(-0.06, 0.06, edge_in) * min(country, 1.0) * max(step(1.0, town.z - town.x), sanded) * step(0.0, x) * step(x, 1.0);
	float drift = 0.0;
	if (sanded > 0.5) {
		float in_from_edge = min(x, 1.0 - x) * UV2.y;
		float rim = in_from_edge - 0.55 + broken_edge * 0.75;
		// sand lies in long tongues down the road, thickest toward its sides
		float blown = texture(street_noise, vec2(UV.y * 0.018, x * 0.35) + 0.17).r * 0.6 + texture(street_noise, wpos.xz * 0.11 + 0.7).r * 0.4;
		drift = clamp(smoothstep(0.32, 0.6, blown + 0.22 * (1.0 - smoothstep(0.3, 2.2, in_from_edge)) + (n3 - 0.5) * 0.12), 0.0, 1.0);
		paved *= smoothstep(-0.05, 0.07, rim) * (1.0 - drift * 0.82);
	}
	float pud2 = 0.0;
	if (paved <= 0.001) {
		discard;
	}
	{
		float tar = 0.0;
		vec3 asph = street_surface(paving_noise, street_noise, wpos.xz, tar);
		if (OUTPUT_IS_SRGB) { asph = mix(asph / 12.92, pow((asph + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), asph)); }
		// Across a town street, kerb to kerb (5.8 m, UV2.y), traffic keeps to two
		// lanes: tyres polish the wheel paths, engines drip oil down the middle
		// of each lane, and grit and damp gather in the gutters along the kerbs.
		// A main street is wider by a parking lane down each side (TownGen.
		// PARK_LANE), where the oil drips from cars standing.
		float wide = UV2.y > 1.0 ? UV2.y : 5.8;
		float xm = x * wide;
		float park = max(0.0, (wide - 5.8) * 0.5);
		float xt = (xm - park) / 5.8;
		float traffic = step(0.0, xt) * step(xt, 1.0);
		float along = UV.y;
		float aa = max(fwidth(xm), 0.002);
		float ga = max(fwidth(along), 0.002);
		float lane = fract(clamp(xt, 0.0, 1.0) * 2.0) - 0.5;
		float drip = texture(street_noise, vec2(along * 0.09, xt * 2.0) + 0.43).r;
		float oil = (1.0 - smoothstep(0.03, 0.11, abs(lane))) * smoothstep(0.3, 0.7, drip) * traffic;
		float wheel = (1.0 - smoothstep(0.03, 0.12, abs(abs(lane) - 0.27))) * traffic;
		float kerb = min(xm, wide - xm);
		float gutter = 1.0 - smoothstep(0.12, 0.5, kerb);
		float parked = (1.0 - traffic) * step(1.0, park) * (1.0 - smoothstep(0.15, 0.85, abs(kerb - park * 0.5)))
			* smoothstep(0.5, 0.75, texture(street_noise, wpos.xz * 0.35 + 0.21).r);
		asph *= 1.0 - oil * 0.24 - parked * 0.16;
		asph = mix(asph, asph * 1.14 + 0.004, wheel * 0.45);
		asph = mix(asph, vec3(0.115, 0.105, 0.09) * (0.75 + 0.5 * n), gutter * 0.5);
		// Tyres carry loose fines a few metres onto the paving at the town entrance.
		float entry_dust = (1.0 - smoothstep(0.0, 3.5, distance + (n2 - 0.5))) * (0.25 + wheel * 0.55) * (0.6 + n3 * 0.4);
		asph = mix(asph, col, entry_dust * 0.65);
		// the broken rim: crumbling, its cracks packed with the road's grit
		asph = mix(asph, mix(asph * 0.8, col, 0.4), (1.0 - smoothstep(0.0, 0.35, edge_in)) * 0.8);
		asph *= 1.0 - (1.0 - smoothstep(0.02, 0.09, kerb)) * 0.35;
		// Dead leaves and litter drift into the gutter against the kerb, thick
		// in some stretches and swept clean in others. (Each leaf is a few
		// centimetres: they fade to their average once smaller than a pixel.)
		float leaf_px = clamp(0.05 / max(fwidth(wpos.x) + fwidth(wpos.z), 0.0001), 0.0, 1.0);
		float drift_bank = (1.0 - sanded) * smoothstep(0.42, 0.66, texture(street_noise, vec2(along * 0.05, x * 0.5) + 0.9).r);
		float leaf_bed = (1.0 - smoothstep(0.08, 0.45 + 0.25 * drift_bank, kerb)) * drift_bank;
		float leaf_shape = texture(street_noise, wpos.xz * 1.6 + 0.47).r;
		float leaves = leaf_bed * mix(0.3, smoothstep(0.55, 0.62, leaf_shape + leaf_bed * 0.08), leaf_px);
		vec3 leaf_col = mix(vec3(0.075, 0.05, 0.026), vec3(0.14, 0.095, 0.045), texture(street_noise, wpos.xz * 3.1 + 0.2).r);
		asph = mix(asph, leaf_col, leaves * 0.75);
		// a drain grate in the gutter every 32 m, the sides taking turns
		float stretch = floor(along / 32.0);
		float from_grate = abs(along - stretch * 32.0 - 16.0);
		from_grate += sanded * 100.0;  // (nor drains, nor covers, nor paint since the war)
		float side = mod(stretch, 2.0) < 0.5 ? xm : wide - xm;
		float grate = (1.0 - smoothstep(0.3 - ga, 0.3 + ga, from_grate)) * smoothstep(0.06 - aa, 0.06 + aa, side) * (1.0 - smoothstep(0.52 - aa, 0.52 + aa, side));
		float grate_inner = (1.0 - smoothstep(0.25 - ga, 0.25 + ga, from_grate)) * smoothstep(0.1 - aa, 0.1 + aa, side) * (1.0 - smoothstep(0.48 - aa, 0.48 + aa, side));
		float slot = smoothstep(0.32, 0.45, abs(fract(side / 0.055) - 0.5)) * clamp(0.055 / (aa * 4.0), 0.0, 1.0) * grate_inner;
		vec3 iron = vec3(0.045, 0.042, 0.04) * (0.8 + 0.4 * n3);
		vec3 grate_col = mix(mix(iron * 1.3 + vec3(0.012, 0.006, 0.0), iron, grate_inner), vec3(0.006), slot);
		// a manhole cover down the middle of a lane every 46 m
		float run = floor((along + 9.0) / 46.0);
		vec2 to_cover = vec2(xm - park - (mod(run, 2.0) < 0.5 ? 1.45 : 4.35), along - run * 46.0 - 14.0);
		float r = length(to_cover) + sanded * 100.0;
		float ra = max(fwidth(r), 0.002);
		float cover = 1.0 - smoothstep(0.34 - ra, 0.34 + ra, r);
		float ring = cover * smoothstep(0.30 - ra, 0.30 + ra, r);
		vec2 g = abs(fract(to_cover / 0.07) - 0.5);
		float studs = smoothstep(0.30, 0.42, max(g.x, g.y)) * clamp(0.07 / (ra * 4.0), 0.0, 1.0);
		vec3 cover_col = mix(iron * (1.2 - studs * 0.5), iron * 1.6, ring);
		// the asphalt laid round a cover settles and darkens in a ring of its own
		asph *= 1.0 - 0.12 * (1.0 - smoothstep(0.34, 0.75, r)) * (1.0 - cover);
		asph = mix(asph, grate_col, grate);
		asph = mix(asph, cover_col, cover);
		float metal_part = max(grate, cover);
		// the centre line, a broken dash, worn thin where wheels cross it
		float dash_x = 1.0 - smoothstep(0.065 - aa, 0.065 + aa, abs(xm - wide * 0.5));
		float dash_y = fract(along / 7.0);
		float dash = dash_x * smoothstep(0.0, ga / 7.0 + 0.002, dash_y) * (1.0 - smoothstep(0.5 - ga / 7.0 - 0.002, 0.5, dash_y));
		float paint_wear = smoothstep(0.55, 0.85, texture(street_noise, wpos.xz * 0.9 + 0.6).r * 0.7 + n3 * 0.45);
		dash *= (1.0 - sanded * 0.92) * (1.0 - paint_wear * 0.85) * smoothstep(0.6, 0.95, paved) * (1.0 - metal_part);
		// (years of sun and dust have it grey, and warm where the sand is ground in)
		asph = mix(asph, vec3(0.19, 0.165, 0.13) * (0.75 + 0.5 * n), sanded * (0.35 + 0.4 * drift));
		asph = mix(asph, vec3(0.74, 0.73, 0.68) * (0.8 + 0.25 * n3), dash);
		// rain lies in the wheel ruts and the gutters first
		// (the wheel paths and gutters only nudge the shared field, so puddles carry
		// on across junction paving, which has neither)
		vec2 rain = street_wetness(wet, street_puddle(street_noise, wpos.xz) + wheel * 0.06 + gutter * 0.1);
		pud2 = rain.y * (1.0 - metal_part);
		// (soaked asphalt goes near black: the water fills the grain that
		// scattered the light back, so what's left is the mirror on top)
		asph *= 1.0 - rain.x * 0.62;
		// in snow the street has been ploughed: the snow thrown to the kerbs in
		// a low, rough bank, the wheel paths slush, black and wet, and a thin
		// grey film scraped flat between them and down the crown
		float heap = lying * (1.0 - smoothstep(0.2, 0.85 + (n2 - 0.5) * 0.35, kerb)) * (1.0 - metal_part * 0.6);
		float lane_snow = lying * clamp((1.0 - wheel) * 0.45 - oil * 0.2, 0.0, 1.0) * (1.0 - metal_part * 0.6) * (1.0 - heap);
		asph = mix(asph, asph * 0.5, lying * wheel);
		asph = mix(asph, vec3(0.3, 0.31, 0.32) * (0.85 + 0.3 * n3), lane_snow);
		asph = mix(asph, vec3(0.78, 0.8, 0.84) * (0.9 + 0.12 * n3), smoothstep(0.0, 0.25, heap));
		bank = mix(bank, heap * 0.24 * (0.7 + 0.6 * n), paved);
		ALBEDO = mix(asph, asph * 0.4, pud2);
		vec4 surface = texture(paving_surface, wpos.xz / 2.2);
		vec3 normal = surface.rgb * 2.0 - 1.0;
		normal.xy *= 0.18 * (1.0 - metal_part) * (1.0 - dash * 0.5) * (1.0 - pud2) * (1.0 - rain.x * 0.6);
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(ground_basis * normal, 0.0)).xyz, paved));
		float asphalt_rough = clamp(surface.a, 0.65, 1.0) - wheel * 0.1 - tar * 0.3 + gutter * 0.05 + leaves * 0.15;
		asphalt_rough = mix(asphalt_rough, 0.58, dash);
		asphalt_rough = mix(asphalt_rough, mix(0.5, 0.8, slot), metal_part);
		// the film of water is smooth where it lies (a little rougher on the
		// crown, where it runs thin, and broken by the coarse aggregate)
		float street_rough = mix(asphalt_rough, 0.1 + 0.12 * n3 + 0.06 * (1.0 - wheel), rain.x);
		street_rough = mix(street_rough, 0.32, lying * wheel);
		street_rough = mix(street_rough, 0.85, max(lane_snow, heap));
		ROUGHNESS = mix(ROUGHNESS, mix(street_rough, 0.03, pud2), paved);
		SPECULAR = mix(SPECULAR, mix(0.4, 0.5, pud2), paved);
		METALLIC = metal_part * 0.45 * paved;
		ALPHA = paved;
	}
	if (snow_cover > 0.0) {
		// (the plough's banks: shaded as a low ridge, lit on one side)
		vec3 bn = bank_relief(wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), bank);
		NORMAL = normalize((VIEW_MATRIX * vec4(bn, 0.0)).xyz);
		ALBEDO = mix(ALBEDO, vec3(0.8, 0.82, 0.86), smoothstep(0.05, 0.12, bank) * (1.0 - paved) * 0.6);
	}
	// the rain rings the puddles (and the wet ground off the asphalt,
	// faintly); on the asphalt's thin film the drops only shiver it, a fine
	// flicker that never holds still
	float ring_on = mix(max(pud, wet * 0.2), pud2, paved);
	if (rain_fx.x > 0.0 && (ring_on > 0.001 || wet * paved > 0.001)) {
		float footprint = length(fwidth(wpos.xz));
		vec2 ring = rain_rings(wpos.xz, footprint, ring_on);
		float shiver = wet * paved * (1.0 - pud2) * rain_fx.x * (1.0 - smoothstep(0.01, 0.05, footprint));
		if (shiver > 0.001) {
			float k = rain_fx.w;
			float a1 = texture(street_noise, wpos.xz * 2.7 + vec2(k * 0.83, -k * 0.61)).r;
			float a2 = texture(street_noise, wpos.xz * 3.3 + vec2(-k * 0.71, k * 0.94) + 0.37).r;
			ring += (vec2(a1, a2) - 0.5) * 0.06 * shiver;
		}
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(ring.x, 0.0, ring.y, 0.0)).xyz);
		ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.22), rain_far(footprint) * mix(pud, pud2, paved));
	}
	// the lamps, headlights and fires smeared toward the eye down the wet
	// asphalt, sharper in the puddles (WetLights)
	if (wet > 0.0) {
		float film = (wet * 0.55 + pud2 * 0.45) * paved;
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		EMISSION += wet_light_streaks(wpos, wn, CAMERA_POSITION_WORLD, ROUGHNESS, film);
		// and the street round it mirrored in the water (WetLights.MIRROR_GLSL):
		// the lit windows, the shopfronts, the lamps' heads, upside down and
		// broken by the rain; where it finds nothing the sky's reflection stays
		vec4 mir = wet_mirror(VERTEX, NORMAL, PROJECTION_MATRIX, INV_PROJECTION_MATRIX, ROUGHNESS, film);
		if (mir.a > 0.0) {
			float ndv = clamp(dot(NORMAL, -normalize(VERTEX)), 0.0, 1.0);
			float cover = mir.a * min(film * 1.6, 1.0);
			float fr = 0.02 + 0.98 * pow(1.0 - ndv, 5.0);
			EMISSION += mir.rgb * fr * cover;
			SPECULAR *= 1.0 - cover * 0.85;
			ALBEDO *= 1.0 - fr * cover;
		}
	}
	// (the shade round the men and vehicles on it, as on the ground: UnitShade)
	ALBEDO *= 1.0 - unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD));
	if (OUTPUT_IS_SRGB) { ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO)); }
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
