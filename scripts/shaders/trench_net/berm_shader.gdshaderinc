
shader_type spatial;
#include "res://scripts/game/structures/trench_earth.gdshaderinc"
uniform float bank_surface = 0.0;
uniform bool cut_trench = false;
uniform float fresh = 0.0;  // 1: dug this season, bare earth where old spoil has grassed over (TrenchMap)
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
	// (fresh spoil runs out into the churned black earth round it, no turf on it yet)
	col *= 1.0 - 0.22 * fresh;
	col = mix(col, vec3(0.06, 0.046, 0.032) * (0.6 + 0.8 * torn), fresh * smoothstep(0.18, 0.74, edge + (patches - 0.5) * 0.45 + (torn - 0.5) * 0.2) * 0.95);
	// in snow the old, grassed-over spoil and the tops of the banks lie white;
	// the fresh-dug earth, turned over since it fell, stays dark mud
	float snowed = 0.0;
	if (snow_cover > 0.0) {
		snowed = smoothstep(0.0, 0.3, grass * 0.8 + upness * 0.45 + (patches - 0.5) * 0.5 - 0.6 - (1.0 - snow_cover) * 1.4);
		col = mix(col, vec3(0.78, 0.8, 0.85) * (0.92 + 0.08 * torn), snowed);
	}
	ALBEDO = earth_output(col);
	ROUGHNESS = mix(mix(clamp(surface.a, 0.72, 0.98), 0.64, wet), 0.85, snowed);
	NORMAL = earth_detail_normal(NORMAL, VERTEX, wpos.xz, surface.xy, 0.75);
	AO = surface.b;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
