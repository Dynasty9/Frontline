
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D gbuf_tex;
layout(set = 0, binding = 2) uniform sampler2D rad_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D raw_img;

void main() {
	ivec2 h = ivec2(gl_GlobalInvocationID.xy);
	ivec2 hs = ivec2(P.size.zw);
	if (h.x >= hs.x || h.y >= hs.y) {
		return;
	}
	vec4 g = texelFetch(gbuf_tex, h, 0);
	// a man's or a vehicle's own rays run into himself first, and would bring
	// his own colour back onto him, a muddy cast that greys his camouflage:
	// what moves takes nothing from what moves
	bool mover = texelFetch(rad_tex, h, 0).a > 1.5;
	if (g.w <= 0.0) {
		imageStore(raw_img, h, vec4(0.0));
		return;
	}
	vec2 uv = (vec2(h) + 0.5) / P.size.zw;
	mat3 to_view = transpose(mat3(C.cam));
	vec3 n = normalize(to_view * g.xyz);
	// this pixel in view space, from its distance along its own ray
	vec3 dir_px = view_at(uv, 0.5);
	vec3 pos = dir_px * (g.w / max(-dir_px.z, 1e-6));
	// a frame round the facing, to turn the rays out of the surface
	vec3 t = normalize(abs(n.y) < 0.99 ? cross(n, vec3(0.0, 1.0, 0.0)) : cross(n, vec3(1.0, 0.0, 0.0)));
	vec3 b = cross(n, t);
	int rays = int(P.gi.z);
	int steps = int(P.gi.w);
	float jit = ign(vec2(h), P.misc.x);
	float spin = ign(vec2(h) + vec2(17.0, 59.0), P.misc.x) * 6.2831853;
	// seen from afar a pixel stands for more of the world, and the walls a
	// player sees from the usual command height are a few pixels tall: the
	// rays reach further there, so a street still gathers its walls' light
	float far_k = smoothstep(P.far.x, P.far.y, g.w);
	float len = P.gi.x * mix(1.0, P.far.z, far_k);
	// start a little off the surface, more far away (where a depth step is coarser)
	vec3 start = pos + n * (0.05 + g.w * 0.002);
	vec3 sum = vec3(0.0);
	float hit = 0.0;
	// rays that leave the screen (or pass behind the camera): what lies there,
	// the frame doesn't know. Most are rays that rose into the open sky (from
	// up close, nearly every one that climbs), so they count as misses, left
	// to the engine's sky light like any other, never darker than that. (They
	// are counted for the debug view: taking them as unknown instead, and
	// letting the rest stand for them, lit open ground three times over.)
	float lost = 0.0;
	for (int i = 0; i < rays; i++) {
		// cosine-weighted directions (Malley's method on a spun, stratified disc):
		// each ray stands for an equal share of the light the surface can see
		float u = (float(i) + jit) / float(rays);
		float a = spin + float(i) * 2.3999632;
		float r = sqrt(u);
		vec3 d = normalize(t * (r * cos(a)) + b * (r * sin(a)) + n * sqrt(max(1.0 - u, 0.0)));
		// (four steps' surfaces are fetched together, then tested in order:
		// see prep. The answer is the same step for step)
		bool done = false;
		for (int g0 = 0; g0 < steps && !done; g0 += 4) {
			vec3 q4[4];
			vec2 uv4[4];
			vec4 sg4[4];
			for (int k = 0; k < 4; k++) {
				float f = (float(g0 + k + 1) - 0.5 + jit * 0.5) / float(steps);
				q4[k] = start + d * (len * f * f);
				vec4 c = C.proj * vec4(q4[k], 1.0);
				uv4[k] = c.xy / c.w * 0.5 + 0.5;
				sg4[k] = texelFetch(gbuf_tex, clamp(ivec2(uv4[k] * P.size.zw), ivec2(0), hs - 1), 0);
			}
			for (int k = 0; k < 4 && g0 + k < steps; k++) {
				// steps closer together near the surface, where most light comes from
				float f = (float(g0 + k + 1) - 0.5 + jit * 0.5) / float(steps);
				float dist = len * f * f;
				vec3 q = q4[k];
				if (q.z > -0.05) {
					lost += 1.0;  // behind the camera
					done = true;
					break;
				}
				vec2 quv = uv4[k];
				if (quv.x < 0.0 || quv.y < 0.0 || quv.x > 1.0 || quv.y > 1.0) {
					lost += 1.0;  // left the screen
					done = true;
					break;
				}
				ivec2 qp = clamp(ivec2(quv * P.size.zw), ivec2(0), hs - 1);
				vec4 sg = sg4[k];
				if (sg.w <= 0.0) {
					continue;  // the sky in front of it
				}
				float behind = -q.z - sg.w;
				// the ray has gone behind a surface, and not so far that it passed
				// behind it unseen: it hit that surface. (How deep counts grows with
				// how far the ray has gone, for steps that lengthen and walls seen
				// at a slant from afar. It would let a post or a man catch rays
				// that pass behind him, but that has been looked for and doesn't
				// show: what such a thin thing catches is little, and only its own
				// colour, the same as it throws anyway. Holding it to each step's
				// own depth instead lost a third of the light off real walls.)
				if (behind > 0.02 && behind < max(0.4, dist * P.misc.w)) {
					done = true;
					// a surface lights the ray's start only with its front
					vec4 hr = texelFetch(rad_tex, qp, 0);
					if (mover && hr.a > 1.5) {
						break;  // (as if it went on into the open sky)
					}
					vec3 sn = normalize(to_view * sg.xyz);
					float facing = clamp(-dot(sn, d) * 4.0, 0.0, 1.0);
					sum += hr.rgb * facing;
					hit += facing;
					break;
				}
			}
		}
	}
	// laid on stronger than physical (the rays miss what is off screen, and
	// from afar a wall is a few pixels tall), but never brighter than what the
	// rays hit: a surface walled in by its source on every side gets that
	// source's own light, no more, so a yard can't outshine the wall lighting it
	float seen = float(rays) - lost;
	vec3 e = sum / float(rays) * P.gi.y * mix(1.0, P.far.w, far_k);
	vec3 src = sum / max(hit, 1e-4);
	float el = dot(e, vec3(0.2126, 0.7152, 0.0722));
	float sl = dot(src, vec3(0.2126, 0.7152, 0.0722));
	if (el > sl && el > 1e-6) {
		e *= sl / el;
	}
	// (alpha: how much of it the rays could see)
	imageStore(raw_img, h, vec4(clean(e), seen / float(rays)));
}
