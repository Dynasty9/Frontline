shader_type spatial;
render_mode cull_disabled;

uniform sampler2D markings : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform int wing;
uniform int side;
uniform bool striped;
varying vec3 skin;

void vertex() {
	skin = VERTEX;
}

float seam(float offset, float half_width, float px) {
	return clamp((half_width-abs(offset))/px+0.5,0.0,min(1.0,2.0*half_width/px));
}

void fragment() {
	vec3 c = COLOR.rgb;
	// Wrap the paint on the curved skin. Airframe UVs outside the
	// insignia land on the transparent margin of the same cell.
	bool fuselage = UV.y < -4.0;
	bool wing_skin = UV.y > 4.0;
	bool painted = wing_skin || fuselage;
	int badge = fuselage ? side : wing;
	vec2 q = vec2(UV.x, UV.y+(fuselage ? 8.0 : -8.0));
	if (wing==2 && painted) {
		float edge = sin(q.x*5.27 + sin(q.y*2.73)) - .3*sin(q.x*3.2+q.y*5.014);
		float blend = max(.026,fwidth(edge));
		c *= mix(vec3(1.0),vec3(.742,.824,.751),smoothstep(-blend,blend,edge)*(1.0-smoothstep(.53,.67,c.g)));
	}
	if (wing == 4 && COLOR.g < .35 && COLOR.b < .33 && painted) {
		float edge = fract(q.x*1.15+0.64*abs(q.y-0.35))-0.5;
		float blend = max(0.002, fwidth(edge));
		c *= mix(1.0,.69,smoothstep(.17-blend,.17+blend,abs(edge)));
	}
	if (wing==7 && painted) {
		if (striped && wing_skin) {
			float d = q.x*3.96-q.y*1.28;
			c = mix(c,vec3(.67,.126,.11),seam(fract(d)-.5,.209,max(.001,fwidth(d))));
		} else if (!striped && fuselage) {
			c = mix(c,vec3(.871,.874,.84),seam(q.x-.438,.182,max(.001,fwidth(q.x))));
		}
	}
	if (painted && COLOR.a>0.94 && q.x>0.0 && q.x<1.0 && q.y>0.0 && q.y<1.0) {
		vec2 size = vec2(4.0,3.0);
		vec2 tile = vec2(float(badge % 4),float(badge / 4));
		vec4 pigment = textureGrad(markings,(q+tile)/size,dFdx(UV)/size,dFdy(UV)/size);
		c = mix(c,pigment.rgb,pigment.a);
	}
	// The keel carries mooring marks. On the airframe, ribs, joints
	// and fasteners follow its own axes even when the aircraft turns.
	bool pontoon = UV.x>=16.0;
	if (pontoon && wing==3) {
		float along = UV.x-16.0;
		float pixel = max(.00001,fwidth(along));
		float paint = seam(along-.12,.017,pixel)+seam(along-.31,.004,pixel)+seam(along-.57,.004,pixel);
		c = mix(c,vec3(.85,.84,.77),0.84*paint);
	}
	if (painted || pontoon) {
		vec2 p = pontoon ? vec2((UV.x-16.0)*10.0,UV.y) : q*vec2(2.1,1.05);
		vec2 gap = vec2(fuselage ? .61 : .407,.52);
		vec2 edge = (fract(p/gap+.5)-.5)*gap;
		float px = max(.0005,length(fwidth(p)));
		float line = max(seam(edge.x,.006,px),seam(edge.y,.004,px));
		float d = length(vec2(abs(edge.x)-.021,(fract(p.y/.10)-.5)*.10));
		float exposed = seam(d,.007,px)*(1.0-smoothstep(.02,.075,px));
		c = c*(1.0-.25*line)+.07*exposed;
	}
	vec2 st = skin.xz + vec2(.63,.27)*skin.y;
	float mottling = texture(grain,st*.32).r-.5;
	float scuff = texture(grain,st*2.58).r-.5;
	c *= 1.0+(0.13*mottling+0.091*scuff)*COLOR.a;
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
	// Vertex alpha varies the finish between glazing and fabric.
	ROUGHNESS = mix(0.16,0.68,COLOR.a);
	METALLIC = mix(0.51,0.08,COLOR.a);
}
