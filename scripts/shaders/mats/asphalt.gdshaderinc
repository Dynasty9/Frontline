
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D street_detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
mat3 ground_surface_basis(vec3 position) {
	vec3 up = cross(dFdx(position), dFdy(position));
	up = length(up) > 0.00000001 ? normalize(up) : vec3(0.0, 1.0, 0.0);
	if (up.y < 0.0) { up = -up; }
	vec3 across = normalize(vec3(1.0, 0.0, 0.0) - up * up.x);
	return mat3(across, -normalize(cross(across, up)), up);
}

// A height `bank` metres above the road shades it as a low ridge (world normal in and out).
vec3 bank_relief(vec3 position, vec3 normal, float bank) {
	vec3 dx = dFdx(position); vec3 dy = dFdy(position);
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
	vec3 gradient = sign(det) * (dFdx(bank) * r1 + dFdy(bank) * r2);
	return normalize(normal - gradient / max(abs(det), 0.000001));
}

// Asphalt cracks along and across the way it was laid: town streets run on
// the world's axes, so two families of lines, each stretched along one
// axis, give long cracks down a street and shorter ones across it. They are
// drawn where value noise crosses its middle, about 3 cm wide; with distance
// a line covers less of a pixel, so it fades rather than crawl.
float street_crack_family(sampler2D noise, vec2 q, vec2 wiggle) {
	float n = texture(noise, q).r + (texture(noise, wiggle).r - 0.5) * 0.08 - 0.5;
	float w = max(fwidth(n), 0.00001);
	float half_width = 0.005;
	return (1.0 - smoothstep(half_width - w, half_width + w, abs(n))) * clamp(half_width * 2.0 / w, 0.0, 1.0);
}
float street_crack_line(sampler2D noise, vec2 p) {
	float along_x = street_crack_family(noise, p * vec2(0.006, 0.034) + 0.37, p * 0.05 + 0.71);
	float along_z = street_crack_family(noise, p * vec2(0.034, 0.006) + 0.11, p * 0.05 + 0.29);
	// each family only in stretches, so a street isn't netted all over
	along_x *= smoothstep(0.5, 0.62, texture(noise, p * vec2(0.004, 0.02) + 0.53).r);
	along_z *= smoothstep(0.5, 0.62, texture(noise, p * vec2(0.02, 0.004) + 0.17).r);
	return max(along_x, along_z);
}

// Where rain stands on a street: the dips in its surface, the same for the
// road ribbons and the paving laid over them (junctions, markings), so a
// puddle runs on across both.
float street_puddle(sampler2D noise, vec2 p) {
	return texture(noise, p * 0.012 + 0.5).r * 0.8 + (texture(noise, p * 0.05 + 0.2).r - 0.5) * 0.3;
}

// How rain lies on a street, given its puddle field (street_puddle plus
// whatever lowers the surface there): a glossy dark film everywhere, more of
// it where water runs, and standing water in the dips. Returns (film, pool).
vec2 street_wetness(float wet_amount, float field) {
	return vec2(wet_amount * (0.6 + 0.4 * smoothstep(0.25, 0.5, field)), wet_amount * smoothstep(0.52, 0.64, field));
}

// tar: how much of this point is tar (sealed cracks, the seams round patches),
// which is darker and smoother than the worn aggregate round it.
vec3 street_surface(sampler2D tex, sampler2D noise, vec2 p, out float tar) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 aggregate = texture(tex, p / 2.2).rgb;
#else
	vec3 aggregate = texture(street_detail, p / 2.2).rgb;
#endif
	if (OUTPUT_IS_SRGB) {
		aggregate = mix(aggregate / 12.92, pow((aggregate + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), aggregate));
	}
	float gray = dot(aggregate, vec3(0.2126, 0.7152, 0.0722));
	aggregate = mix(aggregate, vec3(gray), 0.9);
	// The aerial scan supplies cracks and weathering; fine aggregate stays at its surveyed scale.
	vec3 wear = texture(tex, p / 30.0).rgb;
	if (OUTPUT_IS_SRGB) {
		wear = mix(wear / 12.92, pow((wear + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), wear));
	}
	vec3 base = aggregate * mix(1.0, clamp(dot(wear, vec3(0.2126, 0.7152, 0.0722)) / 0.126, 0.5, 1.4), 0.35);
	float weather = texture(noise, p * 0.006 + 0.17).r;
	// Spills and soot soak in as soft, uneven stains, not round blots.
	float stains = smoothstep(0.58, 0.80, texture(noise, p * 0.035 + 0.63).r * 0.7 + texture(noise, p * 0.16 + 0.29).r * 0.3);
	base *= 0.80 + weather * 0.45;
	// Saw-cut repairs: rectangles of newer, darker binder, a few years apart
	// in age, each edged with a ribbon of sealant where it meets the old road.
	vec2 cell = floor(p / vec2(13.0, 9.0));
	vec2 f = fract(p / vec2(13.0, 9.0));
	vec2 variation = vec2(fract(sin(dot(cell, vec2(12.9898,78.233))) * 43758.5453), fract(sin(dot(cell, vec2(39.346,11.135))) * 23421.631));
	float chosen = step(0.62, texture(noise, cell * 0.17).r);
	vec2 center = vec2(0.3) + variation * 0.4;
	vec2 half_size = vec2(0.05, 0.07) + variation.yx * vec2(0.12, 0.14);
	vec2 off_center = abs(f - center) / half_size;
	float shape = max(off_center.x, off_center.y);
	float edge_px = max(fwidth(shape), 0.0001);
	float repair = chosen * (1.0 - smoothstep(1.0 - edge_px, 1.0 + edge_px, shape));
	// the sealant ribbon, about 6 cm, wider than a pixel or not drawn at all
	float seam_w = 0.06 / (min(half_size.x * 13.0, half_size.y * 9.0));
	float seam = chosen * (1.0 - smoothstep(seam_w * 0.5, seam_w * 0.5 + edge_px, abs(shape - 1.0))) * clamp(seam_w / edge_px, 0.0, 1.0);
	float age = fract(variation.x * 7.31);
	vec3 patched = aggregate * mix(0.74, 0.96, age) * (0.9 + 0.2 * weather);
	base = mix(base, patched, repair);
	float cracks = street_crack_line(noise, p) * (1.0 - repair);
	tar = max(seam, cracks);
	base = mix(base, aggregate * 0.42, tar * 0.6);
	base *= 1.0 - stains * 0.16;
	// Compatibility reads sRGB samples; blend in linear light, then return its expected output.
	if (OUTPUT_IS_SRGB) {
		base = mix(base * 12.92, 1.055 * pow(max(base, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), base));
	}
	return base;
}
