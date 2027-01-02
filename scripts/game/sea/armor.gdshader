shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;

uniform vec2 rating = vec2(-1.0);
uniform vec3 probe;
uniform vec3 facing;
varying vec3 station;
varying vec3 slope;

void vertex() {
	station = VERTEX;
	slope = NORMAL;
}

// Stagger the shell courses just like the seams in the exterior paint.
// Work in metres so two cuts through the same plate share a rectangle.
vec2 grid(vec3 p, vec3 n, float group) {
	vec2 at = n.y > 0.72 ? p.zx : (n.z > 0.8 ? p.xy : p.zy);
	vec2 span = group == 8.0 || group == 4.0 ? vec2(2.8,2.41) : vec2(6.4,1.46);
	return at / span;
}

void fragment() {
	vec3 n = normalize(slope);
	vec3 c = COLOR.rgb*(0.61+0.29*abs(dot(NORMAL,VIEW))+0.23*n.y);
	vec2 q = grid(station,abs(n),round(UV.x));
	// Measure line widths before the stagger, which jumps between rows.
	vec2 px = max(fwidth(q),vec2(0.0001));
	q.x += floor(q.y)*0.54;
	vec2 edges = (0.5-abs(fract(q)-0.5))/px;
	float gap = min(edges.x,edges.y);
	float close = 1.0-smoothstep(0.06,0.18,max(px.x,px.y));
	c *= 1.0-0.17*close*(1.0-smoothstep(0.0,1.2,gap));

	vec3 d = station-probe;
	if (all(equal(round(UV),rating)) && abs(dot(facing,n))>0.78 && abs(dot(d,facing))<0.6) {
		vec2 hit = grid(probe,abs(facing),rating.x);
		hit.x += floor(hit.y)*0.54;
		vec2 offset = grid(d,abs(facing),rating.x)+fract(hit)-0.5;
		vec2 inset = (0.5-abs(offset))/px;
		float edge = min(inset.x,inset.y);
		float cover = smoothstep(-0.5,0.5,edge);
		c = mix(c,vec3(1.0),cover*0.35);
		c = mix(c,vec3(1.2),cover*(1.0-smoothstep(1.0,2.1,edge)));
	}
	ALBEDO = OUTPUT_IS_SRGB ? c : pow(c,vec3(2.2));
}
