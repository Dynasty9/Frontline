shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float length_m;
uniform float freeboard;
uniform int livery = 0;
uniform float damage = 0.0;
varying vec3 p;
varying vec3 local_n;

float stamp(vec2 q) {
	vec3 v = fract(vec3(q.xyx) * vec3(0.1031,0.11369,0.13787));
	v += dot(v,v.yzx+19.19);
	return fract((v.x+v.y)*v.z);
}

// Keep the coverage of a seam below one pixel. A threshold on a
// repeating pattern otherwise turns into marching dots as the camera moves.
float seam(float d, float radius, float width) {
	return clamp((radius+0.5*width-abs(d))/width,0.0,min(1.0,2.0*radius/width));
}

void vertex() {
	p = VERTEX;
	local_n = NORMAL;
	if (UV.x == 7.0 && PROJECTION_MATRIX[3][3] == 0.0) {
		float depth = -(MODELVIEW_MATRIX * vec4(VERTEX,1.0)).z;
		float pixel = 2.0*depth / (abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
		VERTEX += NORMAL*clamp(0.47*pixel-UV.y,0.0,0.038);
	}
}

vec3 camouflage(vec3 c, float z, float height) {
	if (livery == 1) {
		float band = min(abs(z+0.17-0.0028*height),abs(z-0.144+0.0028*height));
		if (band<0.021) {
			c = band<0.011 ? vec3(0.14,0.18,0.195) : vec3(0.81,0.79,0.74);
		}
		if (abs(z)>0.385+0.0022*height) c = vec3(0.26,0.31,0.325);
		float bow = 0.75+2.5*exp(-abs(z+0.4)*87.0);
		if (z < -0.29 && z > -0.406 && height < bow) c = vec3(0.79);
	} else if (livery == 2) {
		if (height < freeboard-0.65) c *= vec3(0.59,0.66,0.74);
	} else if (livery == 3 || livery == 4) {
		float cut = z*4.0 + (livery == 4 ? 0.9 : 0.15);
		float a = sin((cut+height*0.022)*7.7);
		float b = sin((cut-height*0.027)*4.1);
		if (min(a,b)>-0.22) c *= vec3(0.44,0.51,0.59);
		else if (max(a,b)>0.66) c *= vec3(0.74,0.82,0.83);
	}
	return c;
}

void fragment() {
	// Project paint in metres. Parts built in different yards see the
	// same scale of seams, runs and roll marks regardless of triangle size.
	int kind = int(round(UV.x));
	vec3 c = COLOR.rgb;
	vec3 n = abs(normalize(local_n));
	vec2 st = n.y > 0.72 ? p.xz : (n.x > n.z ? p.zy : p.xy);
	float z = p.z/length_m;
	float deck = freeboard*(1.0+0.48*pow(max(0.0,-2.0*z),2.8));
	float pixel = max(0.001,length(fwidth(p)));
	float fine = 1.0-smoothstep(0.08,0.34,pixel);
	float broad = texture(grain,st*0.031).r-0.5;
	float brush = texture(grain,st*vec2(0.62,0.087)+broad*0.019).r-0.5;
	float fleck = texture(grain,st*1.34).r-0.5;
	float chip = texture(grain,st*3.28).r-0.5;
	float relief = 0.00083*fleck+0.00051*chip;
	float polish = 0.445+0.13*brush+0.17*fleck;
	float weather = 0.0;
	float metal = 0.205;
	float shade = 0.819;
	if (kind==1 || kind==3 || kind==4 || kind==5) {
		bool hull = kind==1;
		if (hull) {
			c = camouflage(c,z,p.y);
			if (p.y<0.63) c = p.y>-0.82 ? vec3(0.135,0.146,0.152) : vec3(0.435,0.184,0.131);
			// Fouling just below the waterline, over red anti-fouling paint.
			float scum = smoothstep(-6.1,-1.2,p.y+broad*1.3)*(1.0-smoothstep(-0.76,0.12,p.y+0.39*brush));
			c = mix(c,vec3(0.46,0.358,0.198)*(1.0+0.48*fleck+0.43*chip+0.42*broad),scum*clamp(0.87+broad+fleck,0.0,1.0));
			polish += scum*0.3;
			shade *= 0.91+0.061*smoothstep(0.9,deck,p.y);
		}
		vec2 size = hull ? vec2(6.4,1.46) : vec2(2.8,2.41);
		vec2 grid = st/size;
		grid.x += floor(grid.y)*0.54;
		vec2 edge = (fract(grid+0.5)-0.5)*size;
		float line = max(seam(edge.x,0.009,pixel),seam(edge.y,0.014,pixel));
		float ridge = max(seam(edge.x-0.021,0.009,pixel),seam(edge.y-0.023,0.013,pixel));
		float plate = stamp(floor(grid))-0.5;
		shade *= 1.0+0.059*plate+0.17*ridge-0.23*line;
		relief += 0.004*(ridge-line)+0.0018*brush;
		float fault = smoothstep(0.06,0.33,broad*0.56+fleck+0.61*brush);
		weather += fault*(0.31*exp(-abs(edge.x)*13.0)+0.34*exp(-abs(edge.y)*17.0));
		// Concentrate rust at seams, with a narrow core and a fainter run below it.
		float streak = max(0.0,brush+0.2*broad);
		float drop = (1.0-fract(grid.y))*size.y;
		weather += fine*smoothstep(0.13,0.31,streak)*exp(-drop*(hull ? 2.65 : 4.75))*(0.37+0.38*plate);
		if (kind==4) {
			// Distance below the sloping roof. Oxide runs from the seam.
			float trim = abs(UV.y);
			weather += exp(-trim*(4.3-6.8*brush))*smoothstep(-0.28,0.28,brush+fleck)*0.46;
			shade *= 0.91+0.09*smoothstep(0.1,0.57,p.y);
		}
		if (kind==5) {
			c *= vec3(1.025,1.04,1.07);
			shade += 0.04;
			weather += smoothstep(0.1,0.4,fleck+0.26*broad)*0.21;
		}
		if (hull) {
			vec2 hole = vec2((fract(p.z/2.8)-0.5)*2.8,p.y-deck+1.29);
			float count = stamp(vec2(floor(p.z/9.34),1.0));
			if (count>0.29 && abs(z)<0.445) {
				float r = length(hole);
				float lip = seam(r-0.176,0.021,pixel);
				float dark = smoothstep(-0.49*pixel,0.48*pixel,0.145-r);
				shade *= 1.0 + 0.17*lip - dark*0.83*fine;
				relief += 0.017*lip-0.012*dark;
				float drip = exp(-abs(hole.x+fleck*0.03)*8.6+min(hole.y,0.0)*0.84);
				weather += drip*step(hole.y,-0.14)*(0.36+count*0.34);
			}
		}
		// Heads sit just off the seam and fade as their spacing becomes subpixel.
		float bolt = length(vec2(abs(edge.x)-0.055,(fract(st.y/0.176)-0.5)*0.176));
		float studs = seam(bolt,0.013,pixel);
		relief += 0.005*studs;
		shade -= 0.18*studs;
	} else if (kind==2) {
		// Offset end joints and fine, lengthwise grain in the deck planks.
		metal = 0.025;
		polish = 0.82;
		shade = 0.79;
		vec2 board = vec2(0.165,4.15);
		vec2 strip = p.xz/board;
		strip.y += floor(strip.x)*0.382;
		vec2 cut = abs(fract(strip+0.5)-0.5)*board;
		float line = max(seam(cut.x,0.01,max(fwidth(p.x),0.001)),seam(cut.y,0.009,max(fwidth(p.z),0.001)));
		float fibre = texture(grain,p.xz*vec2(3.3,0.07)).r-0.5;
		shade *= 1.0+fine*(0.23*(stamp(floor(strip))-0.5)-0.61*line+0.26*fibre);
		relief += 0.0015*fibre-0.0033*line;
		c = mix(c,vec3(dot(c,vec3(0.34,0.5,0.16))),0.37);
		// Rain darkens the ends of adjacent planks by different amounts.
		float damp = smoothstep(0.12,0.31,texture(grain,p.xz*vec2(0.039,0.025)).r-0.5 + 0.3*fibre);
		shade *= 1.0-0.18*damp;
		if (livery==5 && z < -0.34) {
			c = mix(vec3(0.85,0.79,0.69),vec3(0.61,0.078,0.054),step(0.5,fract((p.z-abs(p.x))/10.0)));
		}
	} else if (kind==9 || kind==10) {
		// Brass hold-down strips on linoleum and the shallow tread on steel.
		metal = 0.11;
		polish = 0.68;
		vec2 step_m = kind == 9 ? vec2(3.8,1.29) : vec2(1.6,3.6);
		vec2 cell = p.xz/step_m;
		vec2 edge = (fract(cell+0.5)-0.5)*step_m;
		float line = max(seam(edge.x,0.019,pixel),seam(edge.y,0.019,pixel));
		shade += (stamp(floor(cell))-0.5)*0.117;
		if (kind==9) {
			c = mix(c,vec3(0.66,0.51,0.282),line);
		} else {
			vec2 q = abs(fract(p.xz*8.52)-.5);
			float tread = (1.0-smoothstep(.1,.21,abs(q.x+q.y-.4)))*(1.0-smoothstep(.008,.055,pixel));
			shade += .193*tread - .195*line;
			relief += .0014*tread;
		}
		relief += .0036*line;
	} else if (kind==6) {
		metal = 0.015;
		polish = 0.88;
		float creases = texture(grain,vec2((p.x+p.y*0.74)*0.68+broad*.24,p.z*.12)).r-0.5;
		relief += 0.036*creases;
		shade *= 0.88 + 0.22*creases - 0.25*abs(UV.y-0.5);
	} else if (kind==7) {
		polish = 0.84;
	} else if (kind==8) {
		metal = 0.52;
		polish = 0.19;
	}
	if (kind != 6 && kind != 2 && kind != 7 && kind != 8) {
		c *= vec3(0.949,0.993,1.008);
		float flakes = 0.49*chip+0.77*fleck+0.37*brush;
		float salt = texture(grain,st*vec2(.32,.27)+.214).r-0.5;
		float worn = smoothstep(-.11,.11,salt+broad*.41);
		weather += fine*worn*.83*smoothstep(.16,.33,flakes+.26*salt);
		shade += fine*(.084*exp(-abs(flakes-.187)*31.0)+.086*salt);
		relief += fine*.0016*salt;
	}
	c = mix(c,vec3(0.47,0.236,0.089),clamp(weather,0.0,0.78));
	shade *= 1.0 + 0.086*broad + 0.059*brush + 0.05*fleck + 0.055*chip;
	c *= shade*(1.0-damage*0.31);
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(max(c,vec3(0.0)),vec3(2.2));
	METALLIC = metal;
	ROUGHNESS = clamp(polish+weather*.31,0.14,0.92);
	SPECULAR = kind == 7 ? 0.18 : 0.55;
	vec3 dx = cross(dFdy(VERTEX),NORMAL);
	vec3 dy = cross(NORMAL,dFdx(VERTEX));
	float det = dot(dFdx(VERTEX),dx);
	vec3 gradient = dx*dFdx(relief)+dy*dFdy(relief);
	NORMAL = normalize(NORMAL - sign(det)*fine*gradient/max(abs(det),0.000001));
}
