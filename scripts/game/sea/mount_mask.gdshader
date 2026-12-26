shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

uniform vec3 code;

void fragment() {
	ALBEDO = code;
}
