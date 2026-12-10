#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0, std140) uniform Params {
	mat4 proj;
	mat4 inv_proj;
	vec4 light;  // towards the sun (view space), strength
	vec4 size;   // width, height, reach share, steps
	vec4 reach;  // shortest and longest ray (m), fade start and end (m)
};
layout(set = 0, binding = 1) uniform sampler2D depth_tex;
layout(rg16f, set = 0, binding = 2) uniform restrict writeonly image2D mask;

vec3 view_at(vec2 uv, float d) {
	vec4 p = inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return p.xyz / p.w;
}

// Jimenez's interleaved gradient noise: a different start along the ray for
// each pixel of a small tile, so sixteen steps look like many more, and the
// same each frame (nothing here is blended over time, so nothing shimmers).
float ign(vec2 px) {
	return fract(52.9829189 * fract(dot(px, vec2(0.06711056, 0.00583715))));
}

void main() {
	ivec2 px = ivec2(gl_GlobalInvocationID.xy);
	if (px.x >= int(size.x) || px.y >= int(size.y)) {
		return;
	}
	vec2 uv = (vec2(px) + 0.5) / size.xy;
	float d = texelFetch(depth_tex, px, 0).r;
	if (d <= 0.0 || light.w <= 0.0) {
		imageStore(mask, px, vec4(1.0, 0.0, 0.0, 0.0));  // the sky, or off
		return;
	}
	vec3 p = view_at(uv, d);
	float dist = -p.z;
	float fade = 1.0 - smoothstep(reach.z, reach.w, dist);
	if (fade <= 0.0 || light.y < -0.999) {
		imageStore(mask, px, vec4(1.0, dist, 0.0, 0.0));
		return;
	}
	float len = clamp(dist * size.z, reach.x, reach.y);
	// how deep behind the depth buffer a surface is taken to go: thinner, and
	// a ray slips behind a pole's edge; thicker, and the front of a house
	// shadows the street behind it, and every blade of grass is a wall
	float thick = 0.1 + dist * 0.005;
	// a step clear of the surface itself, more the further off (depth precision)
	float bias = 0.004 + dist * 0.0012;
	vec3 o = p + light.xyz * (bias * 2.0);
	float steps = size.w;
	float j = ign(vec2(px));
	float occ = 0.0;
	for (float i = 0.0; i < steps; i += 1.0) {
		float t = (i + j) / steps;
		t *= t;  // closer together near the surface, where contact is
		vec3 q = o + light.xyz * (len * t);
		vec4 c = proj * vec4(q, 1.0);
		vec2 quv = c.xy / c.w * 0.5 + 0.5;
		if (any(lessThan(quv, vec2(0.0))) || any(greaterThan(quv, vec2(1.0)))) {
			break;
		}
		ivec2 qpx = ivec2(quv * size.xy);
		if (qpx == px) {
			continue;
		}
		float sd = texelFetch(depth_tex, qpx, 0).r;
		if (sd <= 0.0) {
			continue;  // past the sky
		}
		float sz = -view_at(quv, sd).z;
		float behind = -q.z - sz;
		if (behind > bias && behind < thick) {
			// a hit close to the surface is hard; one at the ray's far end
			// fades, so the shadow has no hard end where the ray stops
			occ = 1.0 - smoothstep(0.5, 1.0, t);
			break;
		}
	}
	// near the image's edges the ray may leave it before it finds anything:
	// fade there rather than show a seam
	vec2 e = min(uv, 1.0 - uv);
	float edge = smoothstep(0.0, 0.04, min(e.x, e.y));
	imageStore(mask, px, vec4(1.0 - occ * light.w * fade * edge, dist, 0.0, 0.0));
}
