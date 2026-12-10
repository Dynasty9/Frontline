
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D wet_screen : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D wet_depth : hint_depth_texture, filter_nearest;

vec4 wet_mirror(vec3 vp, vec3 vn, mat4 proj, mat4 inv_proj, float wm_rough, float wm_wet) {
	if (wet_light_info.z <= 0.0 || wm_wet <= 0.01 || vp.z < -90.0) {
		return vec4(0.0);
	}
	vec3 v = normalize(vp);
	vec3 r = reflect(v, vn);
	// (a ray back toward the camera leaves the picture)
	if (r.z > 0.2) {
		return vec4(0.0);
	}
	// steps that lengthen with the distance travelled: fine near the
	// surface, where contact matters, coarse far off (but never so coarse that
	// an edge's outline falls into stair steps a step long: a fifth longer
	// each time)
	float t = 0.25 + 0.02 * -vp.z;
	vec2 hit_uv = vec2(-1.0);
	float prev_t = 0.0;
	float fit = 1.0;
	for (int i = 0; i < 28; i++) {
		vec3 q = vp + r * t;
		vec4 c = proj * vec4(q, 1.0);
		vec2 uv = c.xy / c.w * 0.5 + 0.5;
		if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0 || q.z > -0.05) {
			break;
		}
		float zd = textureLod(wet_depth, uv, 0.0).r;
		vec4 sp = inv_proj * vec4(uv * 2.0 - 1.0, zd, 1.0);
		float scene_z = sp.z / sp.w;
		float behind = scene_z - q.z;  // (> 0: the ray has passed behind what's drawn there)
		// (as thick as the step just taken, so a ray can't step clean over an
		// edge it passed behind)
		float tol = max(0.6, (t - prev_t) * 1.2);
		if (behind > 0.0 && behind < tol) {
			// (a ray that only just counts as passing behind the surface,
			// at the edge of what it's sure of, shows its find faintly)
			fit = 1.0 - smoothstep(0.5, 1.0, behind / tol);
			// halve back onto the surface it went through
			float lo = prev_t;
			float hi = t;
			for (int k = 0; k < 5; k++) {
				float mid = (lo + hi) * 0.5;
				vec3 m = vp + r * mid;
				vec4 mc = proj * vec4(m, 1.0);
				vec2 muv = mc.xy / mc.w * 0.5 + 0.5;
				vec4 ms = inv_proj * vec4(muv * 2.0 - 1.0, textureLod(wet_depth, muv, 0.0).r, 1.0);
				if (ms.z / ms.w - m.z > 0.0) {
					hi = mid;
				} else {
					lo = mid;
				}
			}
			vec3 hq = vp + r * hi;
			vec4 hc = proj * vec4(hq, 1.0);
			hit_uv = hc.xy / hc.w * 0.5 + 0.5;
			t = hi;
			break;
		}
		prev_t = t;
		t *= 1.2;
	}
	if (hit_uv.x < 0.0) {
		return vec4(0.0);
	}
	// fade at the picture's edges and with the distance the ray ran (what lies
	// beyond the screen or far up the street isn't known)
	vec2 edge = smoothstep(vec2(0.0), vec2(0.08), hit_uv) * (1.0 - smoothstep(vec2(0.92), vec2(1.0), hit_uv));
	float sure = edge.x * edge.y * (1.0 - smoothstep(30.0, 70.0, t)) * (1.0 - smoothstep(50.0, 90.0, -vp.z)) * (0.35 + 0.65 * fit);
	// the rougher the water, the more the image blurs, and the more with the
	// distance to what it shows; and the ripples draw it out up and down the
	// screen far more than across (a reflection in a wet street is smeared
	// toward the eye, never a sharp copy), so it's gathered from a few taps
	// spread mostly vertically, softening the edges of what it shows
	float lod = clamp(wm_rough * (2.0 + t * 0.25) * 6.0, 0.5, 6.0);
	float spread = (0.003 + wm_rough * 0.03) * (1.0 + t * 0.04);
	vec2 sv = vec2(spread * 0.3, spread);
	vec3 img = textureLod(wet_screen, hit_uv, lod).rgb * 0.36;
	img += textureLod(wet_screen, hit_uv + sv * vec2(1.0, 1.0), lod).rgb * 0.18;
	img += textureLod(wet_screen, hit_uv - sv * vec2(1.0, 1.0), lod).rgb * 0.18;
	img += textureLod(wet_screen, hit_uv + sv * vec2(-0.5, 2.2), lod + 0.5).rgb * 0.14;
	img += textureLod(wet_screen, hit_uv - sv * vec2(-0.5, 2.2), lod + 0.5).rgb * 0.14;
	return vec4(img, sure);
}
#else
vec4 wet_mirror(vec3 vp, vec3 vn, mat4 proj, mat4 inv_proj, float wm_rough, float wm_wet) {
	return vec4(0.0);
}
#endif
