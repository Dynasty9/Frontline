shader_type spatial;
// Eight-strand plaited rope: the strands cross in a diamond weave, olive with
// a paler fleck, and the hollows between them sit darker.
uniform vec3 strand : source_color = vec3(0.23, 0.25, 0.15);
uniform vec3 fleck : source_color = vec3(0.42, 0.42, 0.29);
varying float along;
void vertex() {
	// the pieces are stretched to length, so the weave is counted in metres
	along = (UV.y * 2.0 - 0.5) * length(MODEL_MATRIX[1].xyz);
}
void fragment() {
	float u = UV.x * 8.0;
	float v = along * 22.0;
	float a = abs(fract(u + v) - 0.5);
	float b = abs(fract(u - v) - 0.5);
	float weave = smoothstep(0.05, 0.3, min(a, b));
	float over = step(0.5, fract((u + v) * 0.5));
	vec3 woven = mix(strand * 0.45, mix(strand, fleck, over * 0.55), weave);
	// too far off to pick out a strand: one even colour, not a shimmer
	float far = clamp(fwidth(v) * 2.5, 0.0, 1.0);
	ALBEDO = mix(woven, mix(strand, fleck, 0.2) * 0.85, far);
	ROUGHNESS = 0.95;
}
