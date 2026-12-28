
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D glow_tex;
layout(set = 0, binding = 2) uniform sampler2D streak_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D flare_img;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), f.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), f.x), f.y);
}

// grease smudges and soft dust motes on the front element, heavier towards its rim
float dirt(vec2 uv) {
	vec2 p = (uv - 0.5) * vec2(P.sun.w, 1.0);
	float d = smoothstep(0.5, 0.9, vnoise(p * 2.3 + 3.1) * 0.6 + vnoise(p * 5.1 - 1.7) * 0.4) * 0.6;
	for (int k = 0; k < 2; k++) {
		float sc = k == 0 ? 4.0 : 9.0;
		vec2 g = p * sc + float(k) * 11.3;
		vec2 cell = floor(g);
		float h = hash12(cell);
		if (h > 0.62) {
			vec2 c = vec2(0.32) + 0.36 * vec2(hash12(cell + 7.1), hash12(cell + 3.7));
			float r = 0.1 + 0.18 * hash12(cell + 1.3);
			float disc = 1.0 - smoothstep(r * 0.15, r, length(fract(g) - c));
			d += disc * disc * (0.2 + 0.5 * fract(h * 7.0));
		}
	}
	return d * (0.25 + 0.75 * smoothstep(0.1, 0.9, length(p)));
}

vec3 chroma(vec2 uv, vec2 dir, float spread) {
	return vec3(textureLod(glow_tex, uv - dir * spread, 0.0).r, textureLod(glow_tex, uv, 0.0).g,
		textureLod(glow_tex, uv + dir * spread, 0.0).b);
}

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 texel = 1.0 / P.size.zw;
	vec2 uv = (vec2(q) + 0.5) * texel;
	vec2 aspect = vec2(P.sun.w, 1.0);
	vec3 col = vec3(0.0);
	if (P.lens.x > 0.0) {
		// each light is mirrored through the centre, then repeated along the line through it
		vec2 f = vec2(1.0) - uv;
		vec2 gv = (vec2(0.5) - f) * 0.42;
		vec2 dir = normalize(gv * aspect + 1e-5) / aspect;
		vec3 ghosts = vec3(0.0);
		for (int i = 0; i < 5; i++) {
			vec2 g = f + gv * float(i);
			float r = length((vec2(0.5) - g) * aspect) / (0.5 * P.sun.w);
			float w = pow(max(1.0 - r, 0.0), 6.0);
			// each ghost takes the colour of the coating that reflected it
			vec3 tint = mix(vec3(1.0, 0.72, 0.42), vec3(0.42, 0.78, 1.0), fract(float(i) * 0.37 + r * 0.6));
			// (glass splits the colours more the further from its middle the light
			// goes through, and not at all there: split by as much everywhere, a
			// flash near the middle threw a patch of plain blue on what was dark
			// beside it)
			ghosts += chroma(g, dir, texel.x * 3.0 * float(i + 1) * min(r * 2.0, 1.0)) * w * tint;
		}
		// the halo: a ring the aperture throws round the centre
		vec2 h = f + dir * 0.46;
		float hr = length((vec2(0.5) - h) * aspect) / (0.5 * P.sun.w);
		float hw = pow(max(1.0 - hr, 0.0), 5.0);
		vec3 halo = chroma(h, dir, texel.x * 6.0) * hw * vec3(1.0, 0.86, 0.7);
		// (only from light far past white, as the streaks: the sun throws a ring,
		// a fire filling a quarter of the frame never did through a real lens)
		halo *= smoothstep(P.lens.w * 2.0, P.lens.w * 8.0, luma(halo) / max(hw, 1e-3) * P.tone.z);
		col += (ghosts * 0.45 + halo * 0.35) * P.lens.x;
	}
	if (P.lens.y > 0.0) {
		col += textureLod(streak_tex, uv, 0.0).rgb * vec3(0.55, 0.72, 1.0) * P.lens.y;
	}
	if (P.lens.z > 0.0) {
		// the glare round each light, as far as the dirt on the glass catches it
		vec3 wide = textureLod(glow_tex, uv, 0.0).rgb;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 2.39996;
			float r = sqrt((float(i) + 0.5) / 8.0) * 0.08;
			wide += textureLod(glow_tex, uv + vec2(cos(a), sin(a)) * r / aspect, 0.0).rgb;
		}
		col += wide * (1.0 / 9.0) * dirt(uv) * P.lens.z;
	}
	imageStore(flare_img, q, vec4(col, 1.0));
}
