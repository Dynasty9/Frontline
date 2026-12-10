
float cloud_fresnel(float u) {
	float m = 1.0 - u;
	float m2 = m * m;
	return m2 * m2 * m;
}

float cloud_ggx(float noh, float r) {
	float a = noh * r;
	float k = r / (1.0 - noh * noh + a * a);
	return k * k * (1.0 / PI);
}

void light() {
	float att = ATTENUATION;
	float A = 0.0;
	if (LIGHT_IS_DIRECTIONAL && cloud_is_sun(LIGHT, VIEW_MATRIX)) {
		att *= cloud_k;
		A = cloud_sun_disc.w;
#ifdef PROBE_LIGHT
		att *= probe_sun();  // indoors, under a lifted roof (LightProbes)
#endif
	}
#ifdef PROBE_LIGHT
	else if (LIGHT_IS_DIRECTIONAL) {
		att *= probe_fill;  // the sky's fill light, shut out as the sky is (LightProbes)
	}
#endif
	float cNdotL = clamp(A + dot(NORMAL, LIGHT), 0.0, 1.0);
	float cNdotV = max(dot(NORMAL, VIEW), 1e-4);
	vec3 H = normalize(VIEW + LIGHT);
	float cLdotH = clamp(A + dot(LIGHT, H), 0.0, 1.0);
	float cLdotH5 = cloud_fresnel(cLdotH);
	float cc = 1.0;
#ifdef CLOUD_CLEARCOAT
	if (cloud_coat.x > 0.0) {
		float ccNdotL = clamp(A + dot(cloud_geo, LIGHT), 0.0, 1.0);
		float ccNdotH = clamp(A + dot(cloud_geo, H), 0.0, 1.0);
		float Fr = mix(0.04, 1.0, cLdotH5) * cloud_coat.x;
		cc = 1.0 - Fr;
		float Gr = 0.25 / (cLdotH * cLdotH + 1e-4);
		SPECULAR_LIGHT += cloud_ggx(ccNdotH, mix(0.001, 0.1, cloud_coat.y)) * Gr * Fr * ccNdotL * LIGHT_COLOR * att * SPECULAR_AMOUNT;
	}
#endif
	if (METALLIC < 1.0) {
		float brdf = cNdotL * (1.0 / PI);
		DIFFUSE_LIGHT += LIGHT_COLOR * brdf * att * cc;
#ifdef CLOUD_BACKLIGHT
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		DIFFUSE_LIGHT += LIGHT_COLOR * (vec3(1.0 / PI) - brdf) * BACKLIGHT * att * cc;
#else
		DIFFUSE_LIGHT += LIGHT_COLOR * (vec3(1.0 / PI) - brdf) * BACKLIGHT * att;
#endif
#endif
	}
#ifndef CLOUD_NO_SPECULAR
	if (ROUGHNESS > 0.0) {
		float cNdotH = clamp(A + dot(NORMAL, H), 0.0, 1.0);
		float a2 = ROUGHNESS * ROUGHNESS;
		float D = cloud_ggx(cNdotH, a2);
		float G = 0.5 / mix(2.0 * cNdotL * cNdotV, cNdotL + cNdotV, a2);
		vec3 f0 = mix(vec3(0.16 * cloud_specular * cloud_specular), ALBEDO, METALLIC);
#ifdef CLOUD_CLEARCOAT
		f0 = mix(f0, clamp(f0 * (f0 * (0.941892 - 0.263008 * f0) + 0.346479) - 0.0285998, 0.0, 1.0), cloud_coat.x);
#endif
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		float f90 = clamp(50.0 * f0.g, 0.0, 1.0);
		vec3 ec = vec3(1.0);
#else
		float f90 = clamp(dot(f0, vec3(50.0 * 0.33)), METALLIC, 1.0);
		vec4 r = ROUGHNESS * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
		float a004 = min(r.x * r.x, exp2(-9.28 * clamp(dot(NORMAL, VIEW), 0.0001, 1.0))) * r.x + r.y;
		vec2 env = vec2(-1.04, 1.04) * a004 + r.zw;
		vec3 ec = 1.0 + f0 * (1.0 / max(env.x + env.y, 0.05) - 1.0);
#endif
		vec3 F = f0 + (f90 - f0) * cLdotH5;
		SPECULAR_LIGHT += ec * cNdotL * D * F * G * LIGHT_COLOR * att * cc * SPECULAR_AMOUNT;
	}
#endif
}
