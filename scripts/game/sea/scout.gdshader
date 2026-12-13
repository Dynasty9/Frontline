shader_type spatial;
render_mode cull_disabled;

uniform sampler2D markings : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int wing;
uniform int side;

void fragment() {
	vec3 c = COLOR.rgb;
	// Wrap the paint on the curved skin. Airframe UVs outside the
	// insignia land on the transparent margin of the same cell.
	bool fuselage = UV.y < -4.0;
	int badge = fuselage ? side : wing;
	vec2 q = vec2(UV.x, UV.y+(fuselage ? 8.0 : 0.0));
	if (wing == 4 && COLOR.g < .35 && COLOR.b < .33 && UV.x!=0.0) {
		float edge = fract(q.x*1.15+0.64*abs(q.y-0.35))-0.5;
		float blend = max(0.002, fwidth(edge));
		c *= mix(1.0,.69,smoothstep(.17-blend,.17+blend,abs(edge)));
	}
	if (COLOR.a>0.94 && q.x>0.0 && q.x<1.0 && q.y>0.0 && q.y<1.0) {
		vec2 size = vec2(4.0,3.0);
		vec2 tile = vec2(float(badge % 4),float(badge / 4));
		vec4 pigment = textureGrad(markings,(q+tile)/size,dFdx(UV)/size,dFdy(UV)/size);
		c = mix(c,pigment.rgb,pigment.a);
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	// Vertex alpha varies the finish between glazing and fabric.
	ROUGHNESS = mix(0.16,0.68,COLOR.a);
	METALLIC = mix(0.51,0.08,COLOR.a);
}
