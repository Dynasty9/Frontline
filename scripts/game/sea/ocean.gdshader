shader_type spatial;
render_mode unshaded, depth_draw_always;

#define BAKED_SEA 1
#define WQ 2
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) (2.0 * (d) - 1.0)
#else
#define NDC_Z(d) (d)
#endif
const float SEA_L = 40.0;
const float SEA_T = 16.0;
const float SEA_FRAMES = 64.0;
const float SEA_SLOPE = 0.75;
uniform float water_time;
uniform int quality = 2;
uniform bool harbour = false;
uniform sampler2DArray sea_waves : repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_tex : hint_depth_texture, repeat_disable, filter_nearest;
uniform int count;
uniform vec4 heading[6]; // x, z, forward.x, forward.z
uniform vec4 hull[6];    // length, beam, speed fraction, curvature
uniform int track_count;
uniform vec4 tracks[32]; // torpedo head XZ and heading * distance of visible trail
uniform int boil_count;
uniform vec4 boils[8]; // XZ, fraction of lifetime, radius in metres
uniform vec4 launcher;   // bank XZ and outgoing heading
uniform vec3 torp_fan;   // reach, tangent of half spread, loaded
uniform vec3 sun;
varying vec3 pos;
#include "res://scripts/shaders/water/sea_surface.gdshaderinc"

void vertex() {
	// Spend nearly all the vertices at the waterline of the ship in view.
	vec2 d = VERTEX.xz;
	VERTEX.xz = 300.0 * d + sign(d) * pow(abs(d), vec2(19.0)) * 61000.0;
	vec2 p = MODEL_MATRIX[3].xz + VERTEX.xz;
	float f = fract(water_time / SEA_T) * SEA_FRAMES;
	float a = textureLod(sea_waves, vec3(p / SEA_L, floor(f)), 1.85).a;
	float b = textureLod(sea_waves, vec3(p / SEA_L, mod(floor(f)+1.0, SEA_FRAMES)), 1.85).a;
	float swell = sin(dot(p, vec2(0.128, 0.095)) - water_time * 1.25);
	VERTEX.y = (swell * 0.29 + 2.45 * (mix(a,b,fract(f)) - 0.5)) * (1.0 - smoothstep(210.0, 390.0, length(VERTEX.xz)));
	// In the sight a kilometer of sea can project to a few scan lines.
	// Fade geometric waves at range to avoid a sharp ridge across the aim.
	VERTEX.y *= (harbour ? 0.35 : 1.0) * (1.0 - smoothstep(900.0,2700.0,length(CAMERA_POSITION_WORLD.xz - p)));
	pos = vec3(p.x, VERTEX.y, p.y);
}

// Approximate the bow and shoulder wave, propeller wash and the dark
// trough alongside the ship. Bend the wash onto the current turning circle.
vec3 wake(vec2 p, float chop) {
	vec3 w = vec3(0.0);
	for (int i=0; i<count; i++) {
		vec4 h = hull[i];
		vec2 delta = p - heading[i].xy;
		if (dot(delta, delta) > h.x * h.x * 7.0) { continue; }
		vec2 dir = heading[i].zw;
		if (h.z < 0.0) {
			// Water closes over the wreck. Spread the churn along the
			// keel, then let the last bubbles and the hull shadow die away.
			float fall = -h.z;
			vec2 local = vec2(dot(dir,delta),dot(vec2(-dir.y,dir.x),delta));
			float r = length(local / vec2(h.x*0.52,h.y*(0.53+fall*0.64)));
			float fade = 1.0-smoothstep(0.75,1.0,fall);
			float wash = (1.0-smoothstep(0.67,1.18,r+0.15*chop))*fade;
			w.z = max(w.z,(1.0-smoothstep(0.55,1.0,r))*fade);
			w.xy = max(w.xy,wash*vec2(0.33,0.31));
			continue;
		}
		float run = 0.5 * h.x - dot(dir,delta);
		if (run < -6.0) { continue; }
		float v = run / h.x;
		float aft = max(0.0,run - h.x);
		float across = abs(dot(vec2(-dir.y,dir.x),delta) + h.w * aft * aft * 0.45);
		float half_beam = 0.5 * h.y;
		float edge = across - half_beam * min(1.0, min(max(0.0,v) * 3.87, 0.28 + 3.35 * max(0.0,1.0-v)));
		float side = (1.0-smoothstep(0.93,1.04,v)) * smoothstep(-0.03,0.04,v);
		w.z = max(w.z, side * exp(-max(0.0,edge) / (half_beam * 0.46)));
		float bow = exp(-abs(edge + 1.7 * chop) / 2.65) * side;
		float fan = exp(-abs(across - run * 0.29 + 2.3 * chop) / (0.85 + 0.014 * run)) * exp(-v * 2.15);
		float prop = 1.0 - smoothstep(0.1,1.0,across / (half_beam * (0.74 + 0.35 * v)));
		prop *= smoothstep(0.84,1.03,v) * (1.0 - smoothstep(0.93,3.05,v));
		w.xy = max(w.xy, h.z * vec2(bow + fan + prop * prop, prop + 0.55 * bow));
	}
	for (int i = 0; i < track_count; i++) {
		vec2 d = p - tracks[i].xy;
		if (dot(d,d) > 28000.0) { continue; }
		float span = length(tracks[i].zw);
		vec2 dir = tracks[i].zw / span;
		float aft = -dot(d,dir);
		if (aft < -1.0 || aft > span) { continue; }
		float spread = 0.9 + aft * 0.024;
		float lateral = abs(dot(d,vec2(-dir.y,dir.x)) + chop * spread * 0.51);
		float bubbles = 1.0 - smoothstep(0.0,spread,lateral);
		bubbles *= smoothstep(-1.0,3.0,aft) * (1.0-smoothstep(0.0,span,aft));
		w.xy = max(w.xy, bubbles * vec2(1.57,0.92));
	}
	for (int i = 0; i < boil_count; i++) {
		vec4 hit = boils[i];
		vec2 d = (p-hit.xy) / hit.w;
		if (dot(d,d) > 1.4) { continue; }
		// Foam left on the waves as spray falls back. The crest slows as it spreads.
		float r = length(d) + 0.044 * chop;
		float front = sqrt(hit.z);
		float crest = 1.0-smoothstep(0.0,0.092,abs(r-front));
		float pool = 1.0-smoothstep(0.0,0.10 + front*0.69,r);
		w.xy = max(w.xy, (1.0-hit.z) * (0.87*crest + pool) * vec2(1.4,0.85));
	}
	return w;
}

void fragment() {
	vec2 p = pos.xz;
	vec4 a = sea_patch(p, vec2(1,0), 1.0, 0.0);
	vec4 b = sea_patch(p, vec2(0.865,-0.502), 5.3, 0.47);
	vec4 c = quality > 0 ? sea_patch(p, vec2(0.935,0.355), 0.23, 0.13) : a;
	vec2 sl = harbour ? a.xy * 0.34 + b.xy * 0.2 + c.xy * 0.09 : a.xy + b.xy * 0.5 + c.xy * 0.67;
	float ripple = dot(sl,vec2(0.6,0.9));
	vec3 normal_ws = normalize(vec3(sl.x,1.0,sl.y));
	vec3 ray = normalize(pos - CAMERA_POSITION_WORLD);
	vec3 refl = reflect(ray, normal_ws);
	float fresnel = pow(1.0 - abs(dot(ray,normal_ws)), 3.0);
	vec3 sky = mix(vec3(0.47,0.67,0.87),vec3(0.16,0.39,0.68),clamp(refl.y,0.0,1.0));
	float dist = length(VERTEX);
	float surface = scene_z(SCREEN_UV, INV_PROJECTION_MATRIX) + VERTEX.z;
	if (quality >= 2 && dist < 2000.0 && refl.y > 0.0) {
		vec4 hit = mirror(VERTEX,mat3(VIEW_MATRIX) * refl,dist,-surface,PROJECTION_MATRIX,INV_PROJECTION_MATRIX);
		// In calm water a single reflected sample can flicker between
		// pitch black and sky blue at the edge of the hull.
		sky = mix(sky, OUTPUT_IS_SRGB ? pow(hit.rgb, vec3(2.2)) : hit.rgb, hit.a * (harbour ? 0.48 : 1.0));
	}
	vec3 w = wake(p, ripple * 3.0);
	// At a partially covered MSAA pixel, the resolved depth can belong
	// to a cable or railing in front of the sea. It is not shallow water.
	float submerged = step(0.0, surface);
	float shoal = (harbour ? 0.0 : submerged) * (1.0 - smoothstep(0.0,25.0,surface * max(0.02,-ray.y))) * (1.0-w.z);
	// A grazing ray in binoculars sees the target's submerged hull through
	// the depth buffer. Fade this near-shore color well before gun range.
	shoal *= smoothstep(0.06,0.28,-ray.y) * (1.0-smoothstep(550.0,1400.0,dist));
	vec3 blue = vec3(0.003,0.026,0.055) * (0.68 + 0.58 * b.a) + shoal * vec3(0.008,0.077,0.059);
	vec3 col = mix(blue,sky,0.012 + 0.315 * fresnel * smoothstep(-0.21,0.18,refl.y));
	col += vec3(1.0,0.85,0.67) * (harbour ? 1.25 : 8.0) * pow(max(0.0,dot(refl,sun)),380.0);
	col *= 1.0 - 0.72 * w.z;
	col += w.y * vec3(0.042,0.14,0.13);
	float white = a.b * 0.21 + b.b * 0.105 + w.x * smoothstep(-0.13,0.17,ripple + c.a - 0.5);
	white += submerged * (1.0 - smoothstep(0.0,2.5,surface)) * clamp(a.a + ripple,0.0,0.5);
	col = mix(col,vec3(0.84,1.04,1.1),min(white,0.87) * (harbour ? 0.13 : 1.0));
	if (torp_fan.x>0.0) {
		vec2 d = p-launcher.xy;
		float along = dot(d,launcher.zw);
		float edge = abs(dot(d,vec2(-launcher.w,launcher.z)))-max(0.8,along*torp_fan.y);
		float aa = max(fwidth(edge),0.12);
		float lane = 0.19*(1.0-smoothstep(-aa,aa,edge)) + 0.56*(1.0-smoothstep(0.0,2.0*aa,abs(edge)));
		float fade = smoothstep(9.0,36.0,along)*(1.0-smoothstep(torp_fan.x-20.0,torp_fan.x,length(d)));
		col = mix(col,mix(vec3(.22,.39,.64),vec3(.13,.98,.62),torp_fan.z),lane*fade);
	}
	ALBEDO = OUTPUT_IS_SRGB ? pow(max(col,vec3(0.0)),vec3(1.0/2.2)) : col;
}
