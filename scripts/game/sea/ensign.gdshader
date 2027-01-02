shader_type spatial;
render_mode cull_disabled;
uniform sampler2D ensign : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 tile;
uniform vec2 span;

void vertex() {
	// The hoist stays on the halyard. A slower swell and a short trailing
	// ripple travel at different speeds, with most of the twist at the fly.
	float u = UV.x;
	float a = u*8.5 - TIME*3.4 + UV.y*1.7;
	float b = u*22.0 - TIME*6.25 - UV.y*2.6;
	float wave = 0.071*sin(a) + 0.014*u*sin(b);
	VERTEX.z += span.x*u*wave;
	VERTEX.y += span.y*u*(0.061*sin(a-1.1)-0.14);
	VERTEX.x -= span.x*u*u*0.066;
	float dx = wave+u*(0.603*cos(a)+0.014*sin(b)+0.308*u*cos(b));
	float dy = u*(0.121*cos(a)-0.036*u*cos(b))*span.x/span.y;
	NORMAL = normalize(vec3(-dx,dy,1.0));
}

void fragment() {
	vec2 uv = clamp(UV,vec2(0.004),vec2(0.996));
	vec4 swatch = texture(ensign,(tile+uv)/vec2(4.0,6.0));
	if (swatch.a<0.5) discard;
	vec2 edge = span*min(UV,1.0-UV);
	float hem = smoothstep(0.009,0.03,min(edge.x,edge.y));
	ALBEDO = swatch.rgb*mix(0.73,0.92,hem);
	EMISSION = ALBEDO*0.07;
	ROUGHNESS = 0.91;
	SPECULAR = 0.21;
}
