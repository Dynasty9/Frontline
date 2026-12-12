shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ensign : source_color, filter_linear_mipmap;
void vertex() {
	float u = UV.x;
	float wave = TIME * 3.8 - u * 8.0 + UV.y;
	VERTEX.z += u * (0.14 * sin(wave) + 0.044 * sin(wave * 2.8));
	VERTEX.y += u * (0.036 * sin(wave * 0.93) - 0.09);
	NORMAL = normalize(vec3(u * cos(wave), 0.0, 1.0));
}
void fragment() {
	ALBEDO = texture(ensign, UV).rgb;
	EMISSION = ALBEDO * 0.17;
}
