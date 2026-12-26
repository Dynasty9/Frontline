
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// By day the falling rain is lit by the whole grey sky alike: a constant pale
// grey. After dark there's no sky to light it, and a drop shows only where a
// lamp, a headlight or a fire is behind or beside it: the glass bead throws
// the light on forward, so the rain sparkles in the beams and round the
// lamps and is invisible in between (window_glow: how dark it is).
global uniform float window_glow;
varying float thin;
void vertex() {
	// never narrower than a pixel and a half: a thinner streak falls between
	// pixels and sparkles on and off, so a far one widens and fades instead
	float d = length((MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz);
	float pixel = 2.0 * d / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float w = max(1.0, 1.5 * pixel / 0.025);
	VERTEX.x *= w;
	thin = 1.0 / w;
}
void fragment() {
	float x = abs(UV.x * 2.0 - 1.0);
	float a = (1.0 - x) * smoothstep(0.0, 0.3, UV.y) * smoothstep(1.0, 0.6, UV.y);
	// A drop falling right past the lens would fill a column of the screen for a
	// frame: the eye never catches those, so streaks fade out within a few metres.
	a *= smoothstep(2.0, 6.0, -VERTEX.z) * thin;
	float day = 1.0 - clamp(window_glow, 0.0, 1.0);
	ALBEDO = vec3(0.0);
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
	EMISSION = vec3(0.7, 0.75, 0.82) * 0.9 * day;
	ALPHA = a * mix(0.3, 0.18, day);
}
void light() {
	// (the drop as a lens: a little light all round, far more thrown on
	// toward an eye that looks into the light through it; kept as the
	// surface's own glint, so the sky's ambient doesn't grey it)
	float behind = max(dot(LIGHT, -VIEW), 0.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (0.04 + 1.6 * pow(behind, 6.0)) * (1.0 - clamp(1.0 - window_glow, 0.0, 1.0) * 0.9);
}
