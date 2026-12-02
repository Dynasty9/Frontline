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

// The tracers' light on the ground (and whatever else takes it) at p, facing
// n: the burning pellet at each streak's head (a metre of it), a small pool of
// its colour on whatever it passes within a couple of metres. They come first in
// the list, so the loop stops at the first that isn't one. Night's share
// only: by day a tracer lights nothing you'd see.
vec3 air_tracer_light(vec3 p, vec3 n) {
	vec3 sum = vec3(0.0);
	int count = min(int(air_light_info.x), 8);
	float night = smoothstep(0.1, 0.35, air_light_info.w);
	if (night <= 0.0) {
		return sum;
	}
	for (int i = 0; i < count; i++) {
		vec4 b = texelFetch(air_lights, ivec2(i, 1), 0);
		if (b.w < 0.5) {
			break;
		}
		vec3 q = texelFetch(air_lights, ivec2(i, 0), 0).xyz;
		vec3 s = texelFetch(air_lights, ivec2(i, 2), 0).xyz - q;
		q += s * clamp(dot(p - q, s) / max(dot(s, s), 1e-4), 0.0, 1.0);
		vec3 d = q - p;
		float d2 = dot(d, d);
		// a tracer's pellet is a small flare, not a lamp: a pool of its colour on
		// what it passes within a couple of metres, nothing beyond
		if (d2 < 6.25) {
			float w = 1.0 - d2 / 6.25;
			float lambert = max(dot(n, d * inversesqrt(d2 + 1e-4)), 0.0);
			// (the colour came in at a twenty-fifth of the streak's own: see AirLights)
			sum += b.rgb * 5.0 * lambert * w * w / (1.0 + d2 * 2.0);
		}
	}
	return sum * night;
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
