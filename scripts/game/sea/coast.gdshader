shader_type spatial;
render_mode cull_disabled;
uniform sampler2D scree : repeat_enable, filter_linear_mipmap;
uniform sampler2D rock : repeat_enable, filter_linear_mipmap;
varying vec3 p;
varying vec3 slope;

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1)).xyz;
	slope = NORMAL;
}

void fragment() {
	vec4 g = texture(scree, p.xz / 312.0);
	vec2 uv = vec2(p.x + p.z * 0.77,-p.y * 1.1) / 118.0;
	// Two overlapping scales break up cliffs in the gun sight.
	vec4 cliffs = mix(texture(rock,uv + 0.18*g.ga),texture(rock,vec2(-uv.x,uv.y)*0.54),0.38);
	float grain = texture(scree, p.xz / 32.0).g;
	float high = smoothstep(390.0,670.0,p.y+cliffs.a*140.0);
	float cliff = smoothstep(0.22,0.46,1.0-abs(slope.y) + grain * 0.5 - 0.06);
	cliff = max(high,cliff);
	vec3 green = mix(vec3(0.08,0.14,0.13),vec3(0.32,0.37,0.24),g.g) * (0.58+grain*1.4);
	vec3 col = mix(green,cliffs.rgb * vec3(0.82,0.82,0.79),cliff);
	col *= 0.68 + g.a * 0.62;
	col = mix(col,vec3(0.86,0.9,0.91),smoothstep(770.0,920.0,p.y-cliff*cliffs.a*325.0));
	col = mix(col,cliffs.rgb * vec3(0.82,0.73,0.58),1.0 - smoothstep(2.0,22.0,p.y));
	float haze = 0.58*smoothstep(5500.0,28000.0,length(VERTEX));
	col = mix(col,vec3(0.44,0.56,0.68),haze);
	ALBEDO = OUTPUT_IS_SRGB ? col : pow(col,vec3(2.2));
	ROUGHNESS = 0.97;
	SPECULAR = 0.14;
}
