
shader_type spatial;
// CLOUD_SHADOW
// MAN_LIFT_UNIFORMS
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	// MAN_LIFT
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
