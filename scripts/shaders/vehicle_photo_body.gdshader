// A vehicle's body with textures of its own (VehiclePhotoBody): its paint
// takes the truck's colour (`tint`) wherever the surface map's blue says it's
// paint, so rust, trim, lamps and the grille keep theirs. The road's dust and
// mud ride up it from the sills, rain soaks it and snow settles on its flat
// tops as on every other vehicle (surface_tail.gdshaderinc).
shader_type spatial;
uniform sampler2D body_color : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D body_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D body_surface : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
// the colour of the paint in the picture, which `tint` takes the place of
uniform vec3 paint_was : source_color = vec3(0.86, 0.835, 0.775);
// how high up the body the road's dust reaches: thick at x, gone by y (metres);
// a craft that never leaves the water has none (y below 0)
uniform vec2 dust_reach = vec2(0.45, 1.05);
uniform vec3 dust : source_color = vec3(0.47, 0.4, 0.3);
// a rear door off another truck, still in grey primer; sand brushed over the paint
uniform bool primer_door = false;
uniform bool sand_daubs = false;
// a livery: twin stripes over bonnet, roof and tail (alpha 1 where there are
// any), a band round the flanks between two heights and behind the bonnet
// (metres: from y, to y, from z)
uniform vec4 stripes : source_color = vec4(0.0);
uniform vec4 band : source_color = vec4(0.0);
uniform vec3 band_at = vec3(0.0);
// camouflage in place of one colour: the four colours and the scale of the
// army's painted steel (VehicleMaterials), whose patches it carries on, with
// `tint` over them as on that
uniform bool camo = false;
uniform vec3 camo_a : source_color = vec3(0.3);
uniform vec3 camo_b : source_color = vec3(0.3);
uniform vec3 camo_c : source_color = vec3(0.3);
uniform vec3 camo_d : source_color = vec3(0.3);
uniform float camo_scale = 0.7;
// burnt out: the paint gone to soot and rust, the lamps cracked and black
uniform bool burnt = false;
// (in the shared surface's order: see Mats.INSTANCE_SLOTS)
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec3 pofs = vec3(0.0);
instance uniform vec4 snow_k = vec4(1.0, 0.0, 10000.0, 10000.0);
global uniform float rain_wet;
global uniform float snow_cover;
// RAIN_COVER
// CLOUD_SHADOW

varying vec3 part;
varying vec3 wpos;

float tnoise(vec2 p) { return (texture(noise_tex, p * 0.0625).r - 0.467) * 1.103 + 0.5; }

float tfbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * tnoise(p); p = p * 2.03 + 17.1; a *= 0.5; } return v; }

vec3 linear(vec3 c) { return OUTPUT_IS_SRGB ? mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)) : c; }

void vertex() {
	part = VERTEX;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = linear(texture(body_color, UV).rgb);
	vec3 surface = texture(body_surface, UV).rgb;
	float paint = surface.b;
	float rough = surface.g;
	vec2 flank = vec2(part.z, part.y);

	vec3 coat = linear(tint.rgb);
	if (camo) {
		vec3 side = abs(normalize(cross(dFdx(part), dFdy(part))));
		vec2 at = (side.y > 0.6 ? part.xz : side.x > side.z ? part.zy : part.xy) * camo_scale * 2.4;
		float soft = 0.02 + fwidth(at.x + at.y) * 0.25;
		vec3 patches = linear(camo_a);
		patches = mix(patches, linear(camo_b), smoothstep(0.5 - soft, 0.53 + soft, tfbm(at)));
		patches = mix(patches, linear(camo_c), smoothstep(0.56 - soft, 0.59 + soft, tfbm(at * 1.25 + 13.0)));
		coat *= mix(patches, linear(camo_d), smoothstep(0.62 - soft, 0.65 + soft, tfbm(at * 1.6 + 29.0)));
	}
	if (sand_daubs) {
		// brushed on by hand: ragged patches, dry at their edges
		float daub = tnoise(flank * 1.3 + part.x * 0.4 + 3.1) * 0.75 + tnoise(vec2(flank.x * 3.0, flank.y * 14.0)) * 0.25;
		vec3 sand = dot(coat, vec3(0.333)) < 0.3 ? vec3(0.27, 0.19, 0.09) : vec3(0.15, 0.11, 0.055);
		coat = mix(coat, sand, smoothstep(0.56, 0.62, daub) * 0.9);
	}
	if (primer_door) {
		float door = step(0.5, part.x) * step(0.08, part.z) * step(part.z, 0.79) * step(0.56, part.y) * step(part.y, 1.24);
		coat = mix(coat, vec3(0.18, 0.18, 0.165), door);
		rough = mix(rough, 0.95, door * paint);
	}
	float edge = max(fwidth(part.x), 0.001);
	coat = mix(coat, linear(stripes.rgb), stripes.a * smoothstep(0.09 + edge, 0.09, abs(abs(part.x) - 0.14)));
	float rim = max(fwidth(part.y), 0.001);
	coat = mix(coat, linear(band.rgb), band.a * smoothstep(-rim, 0.0, part.y - band_at.x) * smoothstep(rim, 0.0, part.y - band_at.y) * step(band_at.z, part.z));
	// the paint's own wear and shading kept: only its colour is swapped
	col = mix(col, col / linear(paint_was) * coat, paint);

	float grain = tnoise(flank * 3.0 + part.x * 2.0) * 0.6 + tnoise(vec2(part.x, part.z) * 11.0 + part.y * 7.0) * 0.4;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// dust thrown up over the sills and arches, thinning toward the bonnet, and
	// a film of it lying on the flat tops
	float low = 1.0 - smoothstep(dust_reach.x, dust_reach.y, part.y + (grain - 0.5) * 0.35);
	float dusty = clamp(low * 0.5 + smoothstep(0.7, 1.0, wn.y) * smoothstep(0.25, 0.9, grain) * 0.16, 0.0, 1.0) * step(0.0, dust_reach.y);
	if (burnt) {
		float rust = smoothstep(0.45, 0.75, grain);
		col = mix(vec3(0.02, 0.018, 0.017), vec3(0.1, 0.045, 0.02), rust * mix(0.25, 1.0, paint)) * mix(0.6, 1.0, paint);
		rough = 0.95;
		dusty = 0.0;
	}
	col = mix(col, linear(dust) * (0.75 + 0.5 * grain), dusty);
	rough = mix(rough, 0.95, dusty);

	NORMAL_MAP = texture(body_normal, UV).xyz;
	if (rain_wet > 0.0) {
		float soak = rain_wet * rain_reach(wpos, 0.5).x * mix(0.35, 1.0, smoothstep(-0.6, 0.5, wn.y));
		float porous = clamp((rough - 0.35) * 1.8, 0.0, 1.0);
		col *= 1.0 - soak * (0.08 + 0.35 * porous);
		rough = mix(rough, mix(0.34, 0.12, smoothstep(0.4, 0.9, wn.y)), soak * mix(0.85, 0.45, porous));
	}
	if (snow_cover > 0.0 && !burnt) {
		float depth = clamp(snow_cover * snow_k.x, 0.0, 1.0);
		vec2 at = part.xz + fract(snow_k.y) * vec2(13.7, 7.9);
		float drift = tnoise(at * vec2(0.9, 0.5)) * 0.5 + tnoise(at * 1.7 + 2.1) * 0.38 + tnoise(at * 6.0) * 0.12;
		float lying = (drift - 0.5) * 3.8 + (depth - 0.68) * 2.4;
		// (the bonnet over the engine is warm, barer the longer it has run)
		lying -= (1.0 - smoothstep(0.5, 1.1, abs(part.z - snow_k.w))) * (0.4 + floor(snow_k.y) * 0.5);
		float settled = smoothstep(0.0, 0.35, lying) * smoothstep(0.72, 0.92, wn.y);
		col = mix(col, vec3(0.78, 0.81, 0.86), settled);
		rough = mix(rough, 0.85, settled);
	}
	if (OUTPUT_IS_SRGB) { col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col)); }
	ALBEDO = col;
	// (no glossier than this: the glass is a few flat panes' worth of triangles,
	// and a mirror on one threw the whole of a flare back as a white shard)
	ROUGHNESS = max(rough, 0.24);
	SPECULAR = 0.45;
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
