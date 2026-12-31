
shader_type spatial;
#include "res://scripts/game/structures/trench_earth.gdshaderinc"
uniform float bank_surface = 0.0;
uniform bool cut_trench = false;
uniform float fresh = 0.0;  // 1: dug this season, bare earth where old spoil has grassed over (TrenchMap)
uniform float sand = 0.0;  // 1: dug in a desert (Biomes.SAND): loose sand, and nothing grows on it
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform float map_half = 1.0;
global uniform float snow_cover;  // (Atmosphere._snow_tick)
// CLOUD_SHADOW
varying vec3 wpos;
varying float upness;
void vertex() { wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; upness = abs((MODEL_NORMAL_MATRIX * NORMAL).y); }
void fragment() {
	// Excavating beside an existing bunker also cuts its ground-level spoil.
	if (cut_trench && texture(trench_mask, (wpos.xz + vec2(map_half)) / (map_half * 2.0)).r > 0.5) discard;
	float patches = earth_noise(wpos.xz * 1.7);
	float torn = earth_noise(wpos.xz * 5.1);
	float wet = clamp(rain_wet * 0.7 + earth_noise(wpos.xz * 0.38) * 0.12, 0.0, 1.0);
	vec3 soil; vec4 soil_surface;
	earth_material(wpos.xz / 1.3, wpos, 0.65, wet, soil, soil_surface);
	vec3 turf = earth_color(wpos.xz * 0.4, 6.0) * vec3(0.43, 0.53, 0.30);
	float edge = mix(UV.x, upness * 0.7, bank_surface);
	float grass = smoothstep(0.58, 0.96, edge + (patches - 0.5) * 0.8 + (torn - 0.5) * 0.3) * (1.0 - fresh);
	vec4 surface = mix(soil_surface, texture(earth_surfaces, vec3(wpos.xz * 0.4, 6.0)), grass);
	vec3 col = mix(soil, turf * (1.0 - wet * 0.45), grass);
	// Fresh spoil runs out into the churned black earth round it: the same scan in
	// the same tone as the ground shader's turned soil, the last of it lying in clods.
	if (fresh > 0.0) {
		float crumbs = earth_noise(wpos.xz * 11.0);
		float run_out = edge + (patches - 0.5) * 0.4 + (torn - 0.5) * 0.3 + (crumbs - 0.5) * 0.2;
		// (it breaks up only where it lies a few centimetres thick, UV.y: cut any
		// higher, the bank ended in a ragged flap with daylight under it)
		if (bank_surface < 0.5 && edge > 0.7 && UV.y < fresh * 0.045 * clamp(torn * 0.6 + crumbs * 0.9 - 0.25, 0.0, 1.0)) discard;
		vec3 scan = earth_color(wpos.xz / 1.3 + vec2(0.41, 0.17), 10.0);
		float light = max(dot(scan, vec3(0.2126, 0.7152, 0.0722)), 0.001);
		vec3 turned = mix(scan / light * 0.042, vec3(0.046, 0.034, 0.023), 0.55) * pow(clamp(light / 0.1, 0.3, 1.7), 0.9) * vec3(1.42, 1.17, 0.88);
		float dark = fresh * smoothstep(0.3, 0.72, run_out);
		// black topsoil thrown up with the clay under it: lumps of each, the hollows
		// between them dark, and a wet sheen where the rain has lain on it
		float lump = earth_noise(wpos.xz * 3.1 + vec2(7.3, 1.9)) * 0.55 + earth_noise(wpos.xz * 7.7) * 0.45;
		float loam = smoothstep(0.34, 0.66, patches * 0.55 + lump * 0.45);
		col = mix(col * vec3(0.95, 0.78, 0.6), turned * 1.15, loam * 0.85 * fresh);
		col *= mix(1.0, 0.7 + 0.55 * lump, fresh);
		float slick = fresh * smoothstep(0.5, 0.75, earth_noise(wpos.xz * 0.9 + vec2(3.1, 8.7)) * 0.7 + (1.0 - lump) * 0.3);
		col *= 1.0 - 0.3 * slick;
		wet = max(wet, slick * 0.9);
		col = mix(col * (1.0 - 0.22 * fresh), turned * (0.85 + 0.3 * torn) * (1.0 - wet * 0.35), dark);
		surface = mix(surface, texture(earth_surfaces, vec3(wpos.xz / 1.3 + vec2(0.41, 0.17), 10.0)), dark);
		// (at the cut the bank breaks into crumbs, with the dark of the trench between them)
		if (bank_surface < 0.5) col *= mix(1.0, mix(0.35 + 0.9 * crumbs, 1.0, smoothstep(0.0, 0.1 + 0.2 * torn, edge)), fresh);
	}
	// in snow the old, grassed-over spoil and the tops of the banks lie white;
	// the fresh-dug earth, turned over since it fell, stays dark mud
	if (sand > 0.0) {
		float grain = dot(soil, vec3(0.2126, 0.7152, 0.0722)) / 0.06;
		vec3 dune = vec3(0.3, 0.222, 0.132) * mix(0.72, 1.08, patches) * (0.85 + 0.3 * torn) * pow(clamp(grain, 0.4, 1.6), 0.35);
		col = mix(col, dune, sand * smoothstep(-0.1, 0.35, edge + (torn - 0.5) * 0.4));
	}
	float snowed = 0.0;
	if (snow_cover > 0.0) {
		snowed = smoothstep(0.0, 0.3, grass * 0.8 + upness * 0.45 + (patches - 0.5) * 0.5 - 0.6 - (1.0 - snow_cover) * 1.4);
		col = mix(col, vec3(0.78, 0.8, 0.85) * (0.92 + 0.08 * torn), snowed);
	}
	ALBEDO = earth_output(col);
	ROUGHNESS = mix(mix(clamp(surface.a, 0.72, 0.98), 0.64, wet), 0.85, snowed);
	NORMAL = earth_detail_normal(NORMAL, VERTEX, wpos.xz, surface.xy, mix(0.75, 1.15, fresh));
	AO = surface.b;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
