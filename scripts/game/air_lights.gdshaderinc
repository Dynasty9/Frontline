// The battle's lights in the smoke and the air (air_lights.gd, AirLights):
// the lights that matter most to the camera this frame, three texels each
// (where and how far it reaches; its colour times its strength, and whether
// it's a line; a line's other end, and whether it's a fire's own glow).
global uniform sampler2D air_lights : filter_nearest;
global uniform vec4 air_light_info;  // how many lights, how many of them glow in the fog, the fog's and the smoke's share

// how much of a light reaches d2 (the distance squared) from it, r2 its reach
// squared: bright close in, falling away as the square of the distance and
// gone at the light's range
float air_light_falloff(float d2, float r2) {
	float w = max(1.0 - d2 / r2, 0.0);
	return w * w / (1.0 + d2 * 20.0 / r2);
}

vec3 air_light(vec3 p, int n, out vec3 dir) {
	vec3 sum = vec3(0.0);
	dir = vec3(0.0);
	for (int i = 0; i < n; i++) {
		vec4 a = texelFetch(air_lights, ivec2(i, 0), 0);
		vec4 b = texelFetch(air_lights, ivec2(i, 1), 0);
		vec3 q = a.xyz;
		if (b.w > 0.5) {
			// a tracer: the nearest point of its lit streak
			vec3 s = texelFetch(air_lights, ivec2(i, 2), 0).xyz - q;
			q += s * clamp(dot(p - q, s) / max(dot(s, s), 1e-4), 0.0, 1.0);
		}
		vec3 d = q - p;
		float d2 = dot(d, d);
		float r2 = a.w * a.w;
		if (d2 < r2) {
			vec3 c = b.rgb * air_light_falloff(d2, r2);
			sum += c;
			dir += d * ((c.r + c.g + c.b) * inversesqrt(d2 + 0.04));
		}
	}
	return sum;
}

// The strongest flash, fire or lamp at p (a point, not a tracer): its place
// and reach (top), and its colour times its strength. A big cloud draws this
// one per pixel, so a burst inside it is hot at its core and dim at its edges.
void air_light_top(vec3 p, int n, out vec4 top, out vec3 col) {
	top = vec4(0.0, 0.0, 0.0, 1.0);
	col = vec3(0.0);
	float best = 0.0;
	for (int i = 0; i < n; i++) {
		vec4 b = texelFetch(air_lights, ivec2(i, 1), 0);
		if (b.w > 0.5) {
			continue;
		}
		vec4 a = texelFetch(air_lights, ivec2(i, 0), 0);
		vec3 d = a.xyz - p;
		float k = (b.r + b.g + b.b) * air_light_falloff(dot(d, d), a.w * a.w);
		if (k > best) {
			best = k;
			top = a;
			col = b.rgb;
		}
	}
}

// how much of a light's glow the fog takes at this density (the fog weighs
// it by the density again): all of it in the thin night haze, where a streak
// would hardly show otherwise, and no more than that in thick mist or smoke,
// where it would blaze
float air_light_glow(float thick) {
	return air_light_info.z * min(1.0, 0.008 / max(thick, 1e-6));
}

// How fiercely a fire burns behind a surface at p facing n (0 with none):
// the fires' own glows only, not flashes or lamps, and only those on the far
// side of it, falling away over a light's reach. A window with the room
// behind it on fire glows with it (Mats: fire_glass).
float air_fire_behind(vec3 p, vec3 n) {
	float sum = 0.0;
	int count = int(air_light_info.x);
	for (int i = 0; i < count; i++) {
		if (texelFetch(air_lights, ivec2(i, 2), 0).w < 0.5) {
			continue;
		}
		vec4 a = texelFetch(air_lights, ivec2(i, 0), 0);
		vec3 d = a.xyz - p;
		if (dot(d, n) > -0.2) {
			continue;
		}
		vec3 c = texelFetch(air_lights, ivec2(i, 1), 0).rgb;
		sum += (c.r + c.g + c.b) * air_light_falloff(dot(d, d), a.w * a.w);
	}
	return sum;
}
