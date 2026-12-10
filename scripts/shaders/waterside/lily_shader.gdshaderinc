
shader_type spatial;
render_mode cull_disabled;
global uniform float water_time;
global uniform float rain_wet;
global uniform float snow_cover;
// CLOUD_SHADOW
varying vec3 wpos;
varying vec3 tint;
varying float rnd;
varying vec2 at;
varying float up;
varying float flower;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	tint = INSTANCE_CUSTOM.rgb;
	rnd = INSTANCE_CUSTOM.a;
	at = UV;
	up = UV.y;
	flower = step(2.0, UV.x);
	// afloat: each rocks a little on what ripples a pond has, in its own time
	float t = water_time * (0.9 + rnd * 0.6) + o.x * 1.7 + o.z * 2.3;
	VERTEX.y += (sin(t) * VERTEX.x + cos(t * 0.8) * VERTEX.z) * 0.018;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 col = tint;
	float gloss = 0.0;
	if (flower < 0.5) {
		// a pad: paler veins fanning from where the stalk joins, the rim
		// browning, the whole leaf waxy enough to throw the sun back
		float r = length(at);
		float vein = smoothstep(0.86, 1.0, abs(sin(atan(at.y, at.x) * 6.5 + rnd * 6.0))) * smoothstep(0.08, 0.5, r) * (1.0 - smoothstep(0.7, 1.0, r));
		col *= 0.85 + 0.3 * rnd;
		col = mix(col, col * 1.7 + vec3(0.01, 0.014, 0.0), vein * 0.5);
		col = mix(col, vec3(0.075, 0.055, 0.03), smoothstep(0.86, 1.0, r) * (0.3 + 0.5 * rnd));
		gloss = 1.0;
	} else {
		// a flower: its petals paling to the tip, yellow at the heart
		col = mix(vec3(0.75, 0.55, 0.08), col, smoothstep(0.05, 0.45, up));
		col *= 0.8 + 0.25 * up;
	}
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	col *= 1.0 - rain_wet * 0.2;
	if (snow_cover > 0.0) {
		col = mix(col, vec3(0.78, 0.8, 0.85), snow_cover * 0.8);
	}
	if (OUTPUT_IS_SRGB) {
		col = mix(col * 12.92, 1.055 * pow(max(col, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), col));
	}
	ALBEDO = col;
	ROUGHNESS = mix(0.8, mix(0.32, 0.2, rain_wet), gloss);
	SPECULAR = mix(0.3, 0.6, gloss);
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
