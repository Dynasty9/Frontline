
uniform vec3 zenith : source_color;
uniform vec3 horizon : source_color;
uniform vec3 ground_col : source_color;
uniform vec3 sun_col : source_color;
uniform vec3 night_cloud : source_color;
uniform float cloud_cover = 0.5;
uniform float stars = 0.0;
uniform float dark_cloud = 0.0;  // how far the cloud goes to the night's (Atmosphere.DARK_CLOUD)
uniform float sun_disc = 1.0;  // how much of a disc there is to see (none under a lid of cloud: Atmosphere.SUN_DISC)
uniform float sun_glow = 1.0;  // and of its glow in the sky round it (Atmosphere.SUN_GLOW)
uniform vec4 flash = vec4(0.0, 1.0, 0.0, 0.0);  // lightning: towards it (xyz), how bright (w)
uniform vec4 gunflash = vec4(1.0, 0.0, 8.0, 0.0);  // a far-off gun's flash below the horizon: towards it (xy: x, z), how narrow (z), how bright (w)
uniform float far_side = 0.0;  // how much the horizon away from the sun cools (Atmosphere.EARTH_SHADOW)
uniform float flat_clouds = 1.0;  // the flat layer of cloud (0 while the volumetric clouds are drawn instead: VolumetricClouds)

// d: the view direction; L: toward the light (sun or moon); time: for the stars' twinkle
vec3 painted_sky(vec3 d, vec3 L, float time) {
	float h = d.y;
	// with the sun just down or about to go, only its side of the sky keeps the
	// fire: the far side holds the earth's shadow, a cold blue-violet band, and
	// that half of the sky is what lights the shade blue
	vec3 hz = horizon;
	if (far_side > 0.0) {
		float toward = dot(normalize(d.xz + vec2(1e-4)), normalize(L.xz + vec2(1e-4))) * 0.5 + 0.5;
		vec3 away = vec3(0.55, 0.5, 0.95) * dot(horizon, vec3(0.3, 0.5, 0.2)) * 0.8;
		hz = mix(horizon, mix(away, horizon, smoothstep(0.2, 0.85, toward)), far_side);
	}
	vec3 col = mix(hz, zenith, pow(clamp(h, 0.0, 1.0), 0.5));
	if (h < 0.0) {
		col = mix(hz * 0.9, ground_col, clamp(-h * 3.0, 0.0, 1.0));
	}
	float sd = max(dot(d, L), 0.0);
	col += sun_col * (pow(sd, 1200.0) * 40.0 * sun_disc + (pow(sd, 18.0) * 0.45 * mix(0.5, 1.0, sun_disc) + pow(sd, 3.0) * 0.12) * sun_glow);
	// (under a thick lid the cloud is lit evenly, not brighter toward the light)
	sd *= sun_glow;
	if (h > 0.0 && stars > 0.0) {
		vec3 sd3 = normalize(d) * 420.0;
		vec3 cell = floor(sd3);
		float sh = hash(cell.xy + cell.z * 17.13);
		vec3 fp = fract(sd3) - 0.5;
		float star = step(0.985, sh) * smoothstep(0.32, 0.0, length(fp));
		float tw = 0.6 + 0.4 * sin(time * (2.0 + sh * 5.0) + sh * 40.0);
		col += vec3(0.85, 0.9, 1.0) * star * tw * stars * 3.0 * smoothstep(0.0, 0.25, h);
		float band = fbm(vec2(d.x * 3.0 + d.z, d.y * 6.0) * 2.0);
		col += vec3(0.04, 0.05, 0.08) * smoothstep(0.55, 0.9, band) * stars * smoothstep(0.1, 0.5, h);
	}
	float c = 0.0;
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.18) * 1.2;
		c = fbm(uv * 1.6);
		c = smoothstep(1.0 - cloud_cover - 0.15, 1.0 - cloud_cover + 0.35, c) * smoothstep(0.0, 0.2, h) * flat_clouds;
		vec3 cl = mix(hz * 0.95, mix(vec3(1.0), night_cloud, max(stars, dark_cloud)), 0.55) * (0.75 + 0.5 * sd);
		cl = mix(cl, sun_col, 0.18 * sd);
		col = mix(col, cl, c * 0.85);
	}
	if (gunflash.w > 0.0) {
		// a gun firing beyond the hills: no flash to see, only the glow it
		// throws up on the haze along the skyline, and the undersides of the
		// low cloud above it lit for an instant, warm
		vec2 hd = d.xz / max(length(d.xz), 1e-4);
		float az = pow(max(dot(hd, gunflash.xy), 0.0), gunflash.z);
		float low = exp(-max(h, 0.0) * 40.0) * smoothstep(-0.04, 0.0, h);
		float under = c * exp(-max(h, 0.0) * 9.0) * pow(max(dot(hd, gunflash.xy), 0.0), gunflash.z * 0.5);
		col += vec3(1.0, 0.6, 0.3) * gunflash.w * az * (low + under * 1.6);
	}
	return col;
}
