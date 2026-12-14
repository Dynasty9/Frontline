shader_type spatial;
render_mode cull_disabled;

uniform sampler2D grain : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float length_m;
uniform float freeboard;
uniform float stem;
uniform vec3 hull_coat;
uniform vec3 works_coat;
uniform vec3 roof_coat;
uniform vec3 deck_coat;
uniform vec3 bottom_coat = vec3(0.435,0.184,0.131);
uniform float belt_y;
uniform float recognition_m;
uniform vec2 air_walk;
uniform sampler2D panels : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 rows;
uniform sampler2D stencil : repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec4 digits;
uniform vec3 ink;
uniform bool counterchange;
uniform vec4 pennant;
uniform float draft_m;
uniform bool feet;
instance uniform vec4 stowed = vec4(0.0);
instance uniform vec3 crown = vec3(0.0);
uniform float damage = 0.0;
uniform int scar_count;
uniform vec4 scars[16]; // XYZ in the paint's frame, signed inverse radius
uniform vec4 rupture; // centre and signed radius of a collapsed funnel
varying vec3 p;
varying vec3 local_n;
varying vec3 station;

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
	float a = cos(stowed.w), b = sin(stowed.w);
	station = stowed.xyz + vec3(a*p.x+b*p.z, p.y, a*p.z-b*p.x);
	if (rupture.w!=0.0) {
		// Move the casing, rim and pipes together, folding the throat
		// above the boiler room without pulling the adjacent deck apart.
		vec3 q = (station-rupture.xyz)/abs(rupture.w);
		float core = 1.0-smoothstep(1.02,1.28,length(q.xz));
		float h = core*smoothstep(-1.86,.17,q.y)*(1.0-smoothstep(.24,1.18,q.y));
		float fold = .086*sin(q.z*11.8+q.x*8.2);
		VERTEX.x += rupture.w*h*(.82+fold);
		VERTEX.y -= abs(rupture.w)*h*(.63+.42*q.x*sign(rupture.w)+fold);
		NORMAL.y -= h*NORMAL.x*.42*sign(rupture.w);
	}
	if (UV.x == 7.0 && PROJECTION_MATRIX[3][3] == 0.0) {
		float depth = -(MODELVIEW_MATRIX * vec4(VERTEX,1.0)).z;
		float pixel = 2.0*depth / (abs(PROJECTION_MATRIX[1][1])*VIEWPORT_SIZE.y);
		VERTEX += NORMAL*clamp(0.47*pixel-UV.y,0.0,0.038);
	}
}

// Elevations and plan occupy separate rows. Take derivatives before
// choosing a side to keep a turret's centreline out of the mip calculation.
vec3 painted(vec3 base, bool plan) {
	float row = plan ? rows.z : (station.x < 0.0 ? rows.x : rows.y);
	if (row < 0.0) return base;
	vec2 uv = vec2(station.z-stem,plan ? station.x : station.y)/length_m;
	uv.y = clamp(uv.y*4.0 + (plan ? 0.5 : 0.0),0.002,0.998)*rows.w;
	vec4 mask = textureGrad(panels,uv+vec2(0.0,row*rows.w),dFdx(uv),dFdy(uv));
	return base*(1.0-mask.a)+mask.rgb;
}

float numeral(vec2 q,float index) {
	vec2 uv = vec2((fract(q.x)+index)/16.0,q.y);
	vec2 scale = vec2(0.0625,1.0);
	return textureGrad(stencil,uv,dFdx(q)*scale,dFdy(q)*scale).a;
}

vec3 markings(vec3 c, float deck, float pixel) {
	float x = p.z-stem;
	float side = p.x < 0.0 ? 1.0 : -1.0;
	if (pennant.w>0.0) {
		vec2 q = vec2((x-length_m*pennant.x)*side,deck-p.y-pennant.z);
		q /= pennant.y*vec2(0.96,1.28);
		q += vec2(0.5*pennant.w,0.5);
		if (q.x>=0.0 && q.x<pennant.w && q.y>0.0 && q.y<1.0) {
			vec3 pigment = counterchange && c.g<0.6 ? vec3(0.93) : ink;
			c = mix(c,pigment,numeral(q,digits[int(q.x)]));
		}
	}
	// A draught scale is read at the foot of each figure.
	float dx = x - (x<0.5*length_m ? 0.021 : 0.972)*length_m;
	if (abs(dx)<0.18 && abs(p.y)<2.6 && pixel<0.18) {
		float step_m = feet ? 0.3048 : 0.2;
		float mark = (p.y+draft_m)/step_m;
		float level = floor(mark);
		float unit = mod(2.0*level,10.0);
		float number = feet ? level : (unit>0.0 ? unit : floor(level/5.0));
		vec2 q = vec2(dx*side/(step_m*0.45),0.89-1.56*fract(mark));
		if (q.x >= (number>=10.0 ? -1.0 : 0.0) && q.x<1.0 && q.y>0.0) {
			float index = q.x<0.0 ? floor(number/10.0) : mod(number,10.0);
			c = mix(c,vec3(0.82),numeral(q,index)*(1.0-smoothstep(0.04,0.18,pixel)));
		}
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
	float z = (p.z-stem)/length_m-0.5;
	float deck = UV.y;
	float pixel = max(0.001,length(fwidth(p)));
	float fine = 1.0-smoothstep(0.08,0.34,pixel);
	float broad = texture(grain,st*0.031).r-0.5;
	float brush = texture(grain,st*vec2(0.62,0.087)+broad*0.019).r-0.5;
	float fleck = texture(grain,st*1.34).r-0.5;
	float chip = texture(grain,st*3.28).r-0.5;
	float relief = 0.00083*fleck+0.00051*chip;
	float polish = 0.57+0.1*brush+0.12*fleck;
	float weather = 0.0;
	float metal = 0.094;
	float shade = 0.85;
	if (kind==1) {
		vec3 base = belt_y>0.0 && p.y>belt_y ? works_coat : hull_coat;
		c = painted(base,false);
	} else if (kind==5) {
		c = crown.r>0.0 ? crown : painted(roof_coat,true);
	} else if (kind==2 || kind==9 || kind==10) {
		c = painted(deck_coat.r>0.0 ? deck_coat : c,true);
		if (recognition_m>0.0 && station.z-stem < recognition_m) {
			float d = 0.866*(station.z-stem) + 0.5*station.x;
			float band = seam(mod(d+4.0,8.0)-4.0,2.0,max(0.001,fwidth(d)));
			c = mix(vec3(0.91,0.89,0.82),vec3(0.78,0.17,0.14),band);
		}
		// The Yamato class had a separate aircraft deck. One sister's
		// linoleum strips converge aft. The other's are parallel.
		if (air_walk.x>0.0 && p.z>62.4+0.72*max(abs(p.x)-11.0,0.0)) {
			float strip = abs(p.x)-air_walk.x-(104.0-p.z)*air_walk.y;
			float lino = p.z<104.0 && abs(p.y-8.4)<0.3 ? seam(strip,0.63,max(0.001,fwidth(strip))) : 0.0;
			kind = lino>0.5 ? 9 : 10;
			c = mix(vec3(0.42,0.44,0.45),vec3(0.55,0.32,0.22),lino);
		}
	} else if (kind>=16) {
		// Local stencil coordinates on range dials.
		c = mix(c,vec3(0.94),texture(stencil,vec2(UV.x/16.0-1.0,UV.y)).a);
	} else if (kind==0 || kind==3 || kind==4) {
		// Retain the workshop's darker shades, brass, canvas and glass.
		float value = dot(c,vec3(0.30,0.59,0.11));
		float spread = max(c.r,max(c.b,c.g))-min(c.r,min(c.b,c.g));
		float coated = smoothstep(0.33,0.5,value)*(1.0-smoothstep(0.09,0.17,spread));
		if (coated>0.0) {
			vec3 base = works_coat;
			if (n.y<0.93 && station.y>0.45*freeboard) base = painted(base,false);
			c = mix(c,base*clamp(value*1.49,0.71,1.19),coated);
		}
	}
	if (kind==1 || kind==3 || kind==4 || kind==5) {
		bool hull = kind==1;
		if (hull) {
			float boot = clamp(freeboard*0.082,0.22,0.65);
			if (p.y<boot) c = p.y>-1.55*boot ? vec3(0.11,0.12,0.128) : bottom_coat;
			// Fouling just below the waterline.
			float scum = smoothstep(-6.1,-1.2,p.y+broad*1.3)*(1.0-smoothstep(-0.76,0.12,p.y+0.39*brush));
			c = mix(c,vec3(0.46,0.358,0.198)*(1.0+0.48*fleck+0.43*chip+0.42*broad),scum*clamp(0.87+broad+fleck,0.0,1.0));
			polish += scum*0.3;
			shade *= 0.915+0.066*smoothstep(0.1,deck,p.y);
			c = markings(c,deck,pixel);
		}
		vec2 size = hull ? vec2(6.4,1.46) : vec2(2.8,2.41);
		vec2 grid = st/size;
		grid.x += floor(grid.y)*0.54;
		vec2 edge = (fract(grid+0.5)-0.5)*size;
		float line = max(seam(edge.x,0.009,pixel),seam(edge.y,0.014,pixel));
		float ridge = max(seam(edge.x-0.021,0.009,pixel),seam(edge.y-0.023,0.013,pixel));
		float plate = stamp(floor(grid))-0.5;
		shade *= 1.0+0.036*plate+0.13*ridge-0.21*line;
		relief += 0.0026*(ridge-line)+0.0015*brush;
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
			if (count>0.29 && abs(z)<0.445 && abs(z+.5-pennant.x)*length_m>(0.5*pennant.w+0.2)*pennant.y) {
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
		c = mix(c,vec3(dot(c,vec3(0.34,0.5,0.16))),0.17);
		// Rain darkens the ends of adjacent planks by different amounts.
		float damp = smoothstep(0.12,0.31,texture(grain,p.xz*vec2(0.039,0.025)).r-0.5 + 0.3*fibre);
		shade *= 1.0-0.18*damp;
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
		weather += fine*worn*.29*smoothstep(.21,.36,flakes+.26*salt);
		shade += fine*(.084*exp(-abs(flakes-.187)*31.0)+.086*salt);
		relief += fine*.0016*salt;
	}
	c = mix(c,vec3(0.47,0.236,0.089),clamp(weather,0.0,0.78));
	shade *= 1.0 + 0.086*broad + 0.059*brush + 0.05*fleck + 0.055*chip;
	c *= shade*(1.0-damage*0.17);
	// Work on the skin itself so the spall follows the curvature of the
	// hull. The nearest mark supplies the torn lip even in a tight salvo.
	if (scar_count>0) {
		float nearest = 1.6;
		float cut = 0.0;
		for (int i=0; i<scar_count; i++) {
			vec4 hit = scars[i];
			vec3 d = (station-hit.xyz)*hit.w;
			if (hit.w<0.0) d.y *= 2.6;
			float r2 = dot(d,d);
			if (r2<nearest) {
				nearest = r2;
				cut = hit.w;
			}
		}
		if (cut!=0.0) {
			float r = sqrt(nearest);
			float soot = 1.0-smoothstep(.10,1.08,r+.32*brush+.36*fleck);
			c *= 1.0-.69*soot;
			polish = mix(polish,.96,soot);
			float tear = r-.14+(.056*fleck+.031*chip)*fine;
			float aa = max(.003,abs(cut)*pixel*.48);
			float lip = seam(tear-.017,.021,aa*2.0);
			float pit = 1.0-smoothstep(-aa,aa,tear);
			vec3 iron = vec3(.54,.48,.39)*(.92+.48*fleck);
			c = mix(c,iron,lip);
			c = mix(c,cut>0.0 ? vec3(.022,.017,.015) : iron*.81,pit);
			metal = mix(metal,.52,lip);
			relief += (.025*lip-.044*pit)/abs(cut);
		}
	}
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
