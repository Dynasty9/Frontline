
shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2DArray heights : filter_linear, repeat_disable;
uniform sampler2DArray voxels : filter_nearest, repeat_disable;
// the trench network's mask (TrenchNet): trenches are cut into the ground by the
// ground's own shader, not the height texture, so the probes cut them here too
uniform sampler2D trench_mask : hint_default_black, filter_linear, repeat_disable;
uniform float trench_floor = -1.2;
uniform float mode = 0.0;
uniform float map_half = 512.0;
uniform float vsz = 1.0;
uniform float rays = 32.0;
uniform bool bounce = true;
uniform vec3 sun_dir = vec3(0.0, 1.0, 0.0);
uniform vec3 sun_col = vec3(1.0);
uniform vec3 light_ref = vec3(1.0);  // the bounce is kept relative to this light (LightProbes._light_now)
uniform vec3 sky_col = vec3(0.4);
uniform vec3 ground_albedo = vec3(0.15, 0.14, 0.1);
// what floors under roofs are, near enough: tiles, boards and flags, lighter than the field
uniform vec3 floor_albedo = vec3(0.36, 0.3, 0.24);
// mode 2: fires and lamps (LightProbes._gather_lights): where each is and how far its
// glow reaches (w), and its colour times its steady brightness (w: how far round it
// the cubes are the burning thing itself, which doesn't stand in its own light's way)
uniform vec4 lights[16];
uniform vec4 light_cols[16];
uniform int light_count = 0;

varying vec2 px;

void vertex() {
	px = VERTEX;
}

// the ground's height (with craters) and the undisturbed geology under it
vec2 ground_at(vec2 xz) {
	vec2 uv = (xz + map_half) / (map_half * 2.0);
	float tiles = sqrt(float(textureSize(heights, 0).z));
	vec2 margin = vec2(0.5 / (tiles * __TILE__));
	vec2 grid = clamp(uv, margin, vec2(1.0) - margin) * tiles;
	vec2 cell = floor(grid);
	vec2 local_uv = (fract(grid) * __TILE__ + 1.0) / (__TILE__ + 2.0);
	vec2 h = textureLod(heights, vec3(local_uv, cell.y * tiles + cell.x), 0.0).rg;
	float cut = smoothstep(0.3, 0.7, textureLod(trench_mask, uv, 0.0).r);
	return vec2(min(h.x, h.y + trench_floor * cut), h.y);
}

// leaves, linear: the light a leaf lets through, about its albedo squared (a leaf
// passes on the green it reflects and drinks the red and blue), so a wood's shade
// is greener than the light the crowns take from it, not just darker
const vec3 LEAF = vec3(0.35, 0.55, 0.2) * 0.6;

bool leafy(float dn) {
	return abs(dn - 9.0 / 15.0) < 0.01;
}

// how much the cube at q stops, and its albedo
float cube(vec3 q, float geo, out float alb) {
	alb = 0.0;
	float rel = (q.y - geo) / vsz;
	vec2 v = (q.xz + map_half) / vsz;
	if (rel < 0.0 || rel >= 16.0 || v.x < 0.0 || v.y < 0.0 || v.x >= 1024.0 || v.y >= 1024.0) {
		return 0.0;
	}
	ivec2 iv = ivec2(v);
	ivec2 t = iv / ivec2(64);
	ivec2 l = iv - t * 64;
	int b = int(texelFetch(voxels, ivec3(l.x, (int(rel) << 6) + l.y, t.y * 16 + t.x), 0).r * 255.0 + 0.5);
	alb = float(b & 15) * (0.8 / 15.0);
	return float(b >> 4) / 15.0;
}

// is there a floor, roof or crown over this bit of ground?
bool covered(vec2 xz, float geo) {
	float a;
	for (int k = 0; k < 16; k++) {
		if (cube(vec3(xz.x, geo + (float(k) + 0.5) * vsz, xz.y), geo, a) > 0.5) {
			return true;
		}
	}
	return false;
}

// how much sunlight reaches o
float sunlit(vec3 o) {
	float T = 1.0;
	bool roof = false;  // through a roof: as much sun as the game lets in under a lifted one
	for (int i = 0; i < 18; i++) {
		vec3 q = o + sun_dir * (float(i) * 0.9 + 0.5) * vsz;
		vec2 h = ground_at(q.xz);
		if (q.y < h.x) {
			return 0.0;
		}
		if (q.y - h.y >= 16.0 * vsz) {
			break;
		}
		float a;
		float dn = cube(q, h.y, a);
		if (abs(dn - 14.0 / 15.0) < 0.01) {
			roof = true;
		} else {
			T *= 1.0 - dn;
		}
		if (T < 0.03) {
			return 0.0;
		}
	}
	return roof ? T * __ROOF_SUN__ : T;
}

// where the probe at layer (0..7) over xz stands: a probe that fell inside a wall
// or a roof steps out of it, down first (out of a roof, into the room it
// covers), then to either side (out of a wall), then up
vec3 probe_pos(vec2 xz, float layer, vec2 h0, float ps) {
	float base = min(h0.y, h0.x);
	vec3 o = vec3(xz.x, base + (layer + 0.5) * ps, xz.y);
	o.y = max(o.y, h0.x + 0.3);
	float a;
	if (cube(o, h0.y, a) >= 0.5) {
		vec3 steps[6] = vec3[](vec3(0.0, -1.0, 0.0), vec3(1.0, 0.0, 0.0), vec3(-1.0, 0.0, 0.0),
			vec3(0.0, 0.0, 1.0), vec3(0.0, 0.0, -1.0), vec3(0.0, 1.0, 0.0));
		for (int k = 0; k < 6; k++) {
			vec3 q = o + steps[k] * vsz;
			if (q.y > h0.x + 0.2 && cube(q, h0.y, a) < 0.5) {
				return q;
			}
		}
	}
	return o;
}

// the light of the fires and lamps round o: each one's light, falling off
// with distance, through whatever cubes stand between. Flames climb out of
// what's burning, so the light is traced to a metre over it, and the cubes
// round it (the burning roof or wreck itself) don't count.
vec3 local_light(vec3 o) {
	vec3 sum = vec3(0.0);
	for (int i = 0; i < light_count; i++) {
		vec3 d = lights[i].xyz + vec3(0.0, vsz, 0.0) - o;
		float dist = length(d);
		float reach = lights[i].w;
		if (dist >= reach) {
			continue;
		}
		vec3 dir = d / max(dist, 0.001);
		float T = 1.0;
		float run = dist - max(light_cols[i].w, 1.5 * vsz);
		for (int s = 0; s < 24; s++) {
			float u = (float(s) * 0.9 + 0.5) * vsz;
			if (u >= run || T < 0.03) {
				break;
			}
			vec3 q = o + dir * u;
			vec2 h = ground_at(q.xz);
			if (q.y < h.x - 0.3) {
				T = 0.0;
				break;
			}
			float a;
			T *= 1.0 - cube(q, h.y, a);
		}
		float fall = 1.0 / (1.0 + 0.3 * dist * dist) * (1.0 - smoothstep(reach * 0.5, reach, dist));
		sum += light_cols[i].rgb * fall * T;
	}
	return sum;
}

void fragment() {
	ivec2 p = ivec2(floor(px));
	int block = p.y / 512;
	int iz = p.y - block * 512;
	int layer = p.x / 512;
	int ix = p.x - layer * 512;
	float ps = vsz * 2.0;
	vec2 xz = (vec2(float(ix), float(iz)) + 0.5) * ps - map_half;
	vec2 h0 = ground_at(xz);
	// the probes stand on the geology, or down in a trench or crater cut below it
	float base = min(h0.y, h0.x);
	if (block >= 2 && layer >= 1) {
		// the fires' and lamps' light, layers 0 to 6 (to 14 m up), as sqrt(L / 8)
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		if (mode > 1.5) {
			vec3 L = local_light(probe_pos(xz, float(layer - 1), h0, ps));
			COLOR = vec4(sqrt(clamp(L / 8.0, 0.0, 1.0)), 1.0);
		}
	} else if (block >= 2) {
		// the geology, to 5 cm, in two bytes (they filter apart and add back exactly)
		float g = clamp(floor((base + 200.0) / 0.05 + 0.5), 0.0, 65535.0);
		float hi = floor(g / 256.0);
		COLOR = vec4(hi / 255.0, (g - hi * 256.0) / 255.0, 0.0, 1.0);
	} else if (mode < 0.5 || (block == 1 && !bounce)) {
		COLOR = block == 0 ? vec4(0.5, 0.5, 0.5, 1.0) : vec4(0.0);
	} else {
		vec3 o = probe_pos(xz, float(layer), h0, ps);
		float seen = 0.0;
		vec3 m1 = vec3(0.0);
		vec3 lsum = vec3(0.0);
		float wsum = 0.0;
		float fsum = 0.0;  // how much of what's in the way is leaves
		int n = int(rays);
		for (int i = 0; i < n; i++) {
			// an even spread of directions over the sphere (a Fibonacci spiral)
			float y = 1.0 - 2.0 * (float(i) + 0.5) / rays;
			float r = sqrt(max(0.0, 1.0 - y * y));
			float ph = float(i) * 2.39996323;
			vec3 d = vec3(cos(ph) * r, y, sin(ph) * r);
			float T = 1.0;
			int kind = 0;  // 0: out to the sky (or the open ground), 1: a solid cube, 2: the ground, in the way, 3: a floor under a roof
			vec3 hit = o;
			float halb = 0.0;
			float palb = 0.0;
			bool leaf = false;  // the last thing it went through: a crown
			for (int s = 0; s < 18; s++) {
				vec3 q = o + d * (float(s) * 0.9 + 0.5) * vsz;
				if (abs(q.x) >= map_half || abs(q.z) >= map_half) {
					break;
				}
				vec2 h = ground_at(q.xz);
				if (q.y < h.x) {
					if (covered(q.xz, h.y)) {
						kind = 3;  // a floor under a roof
						hit = vec3(q.x, h.x, q.z);
					} else if (d.y > 0.05) {
						kind = 2;
						hit = vec3(q.x, h.x, q.z);
					}
					break;
				}
				if (q.y - h.y >= 16.0 * vsz && d.y >= 0.0) {
					break;
				}
				float va;
				float dn = cube(q, h.y, va);
				if (dn > 0.0) {
					T *= 1.0 - dn;
					palb = va;
					leaf = leafy(dn);
					if (T < 0.03) {
						kind = 1;
						hit = q;
						halb = va;
						break;
					}
				}
			}
			float vis = kind == 0 ? T : 0.0;
			seen += vis;
			m1 += d * vis;
			if (block == 1 && vis < 0.999) {
				vec3 lh;
				if (leaf && kind < 2) {
					// leaves, in the way or let through: green light, the sky's and the
					// sun's sent on through and off them (a crown's top and sides sunlit)
					lh = LEAF * (sky_col + sun_col * 0.5 * max(sun_dir.y, 0.0));
				} else if (kind == 0) {
					// through netting: lit from all round, a little sun through it
					lh = vec3(palb) * vec3(0.9, 1.0, 0.8) * (sky_col * 0.5 + sun_col * 0.2);
				} else {
					vec3 nh = vec3(0.0, 1.0, 0.0);
					vec3 alb3 = ground_albedo;
					if (kind == 3) {
						alb3 = floor_albedo;
					} else if (kind == 1) {
						// the face of the cube the ray went in by
						vec3 ad = abs(d);
						nh = ad.x > ad.y && ad.x > ad.z ? vec3(-sign(d.x), 0.0, 0.0) : (ad.y > ad.z ? vec3(0.0, -sign(d.y), 0.0) : vec3(0.0, 0.0, -sign(d.z)));
						alb3 = vec3(halb) * vec3(1.04, 1.0, 0.94);
					}
					float ndl = max(dot(nh, sun_dir), 0.0);
					float lit = ndl > 0.0 ? sunlit(hit + nh * 0.6 * vsz) : 0.0;
					// a surface under a roof sees little sky itself: only what comes in round it
					float sky_seen = covered(hit.xz, ground_at(hit.xz).y) ? 0.1 : 0.5;
					lh = alb3 * (sun_col * ndl * lit + sky_col * sky_seen);
				}
				lsum += lh * (1.0 - vis);
				wsum += 1.0 - vis;
				fsum += leaf && kind < 2 ? 1.0 - vis : 0.0;
			}
		}
		seen /= rays;
		m1 /= rays;
		if (block == 0) {
			COLOR = vec4(clamp(m1 * 0.5 + 0.5, 0.0, 1.0), seen);
		} else {
			vec3 lb = lsum / max(wsum, 0.001);
			COLOR = vec4(sqrt(clamp(lb / light_ref / 4.0, 0.0, 1.0)), fsum / max(wsum, 0.001));
		}
	}
}
