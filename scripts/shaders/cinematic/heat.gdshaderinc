
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 2) uniform restrict writeonly image2D heat_img;

// erf to about 1e-4 (Winitzki 2008)
float erf_w(float x) {
	float x2 = x * x;
	float ax2 = 0.147 * x2;
	return sign(x) * sqrt(max(1.0 - exp(-x2 * (1.2732395 + ax2) / (1.0 + ax2)), 0.0));
}

float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

float vnoise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash13(i), hash13(i + vec3(1.0, 0.0, 0.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 0.0)), hash13(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
		mix(mix(hash13(i + vec3(0.0, 0.0, 1.0)), hash13(i + vec3(1.0, 0.0, 1.0)), f.x),
			mix(hash13(i + vec3(0.0, 1.0, 1.0)), hash13(i + vec3(1.0, 1.0, 1.0)), f.x), f.y), f.z);
}

// two octaves of turbulence, each pulling the view two ways at once (-0.75 .. 0.75)
vec2 churn(vec3 p) {
	vec2 a = vec2(vnoise3(p), vnoise3(p + vec3(19.1, 7.3, 11.7)));
	vec3 p2 = p * 2.13 + vec3(5.2, 13.9, 3.1);
	vec2 b = vec2(vnoise3(p2), vnoise3(p2 + vec3(3.7, 17.5, 8.9)));
	return (a - 0.5) + (b - 0.5) * 0.5;
}

void main() {
	ivec2 q = ivec2(gl_GlobalInvocationID.xy);
	if (q.x >= int(P.size.z) || q.y >= int(P.size.w)) {
		return;
	}
	vec2 uv = (vec2(q) * 4.0 + 2.0) / P.size.xy;
	// the farthest point under this texel: the haze reaches round whatever stands
	// in front of it here, and the composite cuts it off that at full resolution
	ivec2 f = q * 4;
	ivec2 fm = ivec2(P.size.xy) - 1;
	float d = min(min(texelFetch(depth_tex, min(f + ivec2(1, 1), fm), 0).r, texelFetch(depth_tex, min(f + ivec2(3, 1), fm), 0).r),
		min(texelFetch(depth_tex, min(f + ivec2(1, 3), fm), 0).r, texelFetch(depth_tex, min(f + ivec2(3, 3), fm), 0).r));
	vec3 vp = view_at(uv, max(d, 1e-6));
	float far = d < 1e-7 ? 1e6 : length(vp);
	vec3 o = H.cam[3].xyz;
	vec3 rd = normalize(mat3(H.cam) * vp);
	float tt = H.info.x;
	int n = int(H.info.y + 0.5);
	vec2 off = vec2(0.0);
	float mask = 0.0;
	float front = 0.0;
	for (int i = 0; i < n; i++) {
		vec4 s0 = H.src[i * 3];
		vec4 s1 = H.src[i * 3 + 1];
		vec4 s2 = H.src[i * 3 + 2];
		// in the blob's own coordinates, where it is round: how near the ray
		// comes to its centre, and how much of it lies before the scene does
		vec3 oc = o - s0.xyz;
		float k = 1.0 / (s1.w * s1.w) - 1.0;
		float du = dot(rd, s1.xyz);
		float ou = dot(oc, s1.xyz);
		float a = 1.0 + k * du * du;
		float b = dot(oc, rd) + k * ou * du;
		float c = dot(oc, oc) + k * ou * ou;
		float m2 = (c - b * b / a) / (s0.w * s0.w);
		if (m2 > 9.0) {
			continue;
		}
		float tm = -b / a;
		float sa = sqrt(0.5 * a) / s0.w;
		float along = 0.5 * (erf_w(sa * (far - tm)) + erf_w(sa * tm));
		float w = s2.x * exp(-0.5 * m2) * along;
		float dist = clamp(tm, 0.5, far);
		float ppm = H.info.w / dist;
		// too small on screen to bend anything visibly: it would only sparkle
		w *= smoothstep(1.5, 5.0, s0.w * ppm);
		if (w < 0.004) {
			continue;
		}
		// the turbulence, carried up the axis as the air rises and churning as it
		// goes; never finer than this pass can draw (four of its texels a cell)
		float cell = max(s2.z, 16.0 / ppm);
		vec3 hp = o + rd * dist - s1.xyz * (tt * s2.y);
		off += churn(hp / cell + vec3(0.0, 0.0, tt * s2.w)) * (w * ppm * H.info.z);
		mask += w;
		// where the hot air begins along the ray (weighted: divided out in the composite)
		front += w * max(tm - 1.5 * s0.w * inversesqrt(a), 0.0);
	}
	// (a house burns with a dozen fires at once: their hot air is one body, no
	// hotter for being counted a dozen times)
	off /= max(mask, 1.0);
	// never more than a few pixels, however near the camera comes
	float cap = 4.0 * P.size.y / 1080.0;
	float len = length(off);
	if (len > cap) {
		off *= cap / len;
	}
	imageStore(heat_img, q, vec4(off, mask, front));
}
