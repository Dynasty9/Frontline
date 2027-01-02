shader_type spatial;
render_mode cull_disabled;

// A metric work surface for the isolated armament view. It receives
// real shadows and fades away as the observer moves below the bearing.
varying vec2 metres;

void vertex() {
	metres = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	vec2 pixel = max(vec2(0.001),fwidth(metres));
	vec2 d = abs(fract(metres+0.5)-0.5);
	vec2 line = (1.0-smoothstep(0.0,1.07,d/pixel))*(1.0-smoothstep(vec2(.04),vec2(.21),pixel));
	vec3 c = vec3(.015,.042,.061)*(1.0+.32*max(line.x,line.y));
	ALBEDO = OUTPUT_IS_SRGB ? pow(c,vec3(1.0/2.2)) : c;
	ROUGHNESS = 1.0;
	SPECULAR = .07;
	ALPHA = (1.0-smoothstep(.15,.49,length(UV-.5))) * smoothstep(0.01,.22,INV_VIEW_MATRIX[2].y);
}
