
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
// a depth read back to clip space: OpenGL's (the browser build's) runs -1..1, Vulkan's 0..1
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform float softness = 1.4;
instance uniform float heat = 0.0;
instance uniform float heat_fade = 0.3;
instance uniform float density = 1.0;
instance uniform float seed = 0.0;
instance uniform float erode = 1.0;
instance uniform vec3 albedo_tint = vec3(1.0);
instance uniform vec3 local_light = vec3(0.0);

varying float age;
varying float rnd;
varying float soft_depth;
varying float close_by;  // how much of a big puff is left as the eye comes up to it
varying vec3 lv;
varying vec2 rcs;
varying vec3 v_air;  // the battle's lights on this puff (AirLights)
varying vec3 v_al;  // and where they come from (view space)
#include "res://scripts/game/fx/air_lights.gdshaderinc"

void vertex() {
	mat4 mw = mat4(normalize(INV_VIEW_MATRIX[0]), normalize(INV_VIEW_MATRIX[1]), normalize(INV_VIEW_MATRIX[2]), MODEL_MATRIX[3]);
	float ang = INSTANCE_CUSTOM.x;
	mw = mw * mat4(vec4(cos(ang), -sin(ang), 0.0, 0.0), vec4(sin(ang), cos(ang), 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	float bs = length(MODEL_MATRIX[0].xyz);
	soft_depth = clamp(bs * 0.4, 0.035, softness);
	// (a big puff drifting over the lens thins out before it gets there: it used
	// to veil the whole picture and be gone the frame it passed)
	float off = -(VIEW_MATRIX * MODEL_MATRIX[3]).z;
	// (and the greatest, the sand under a helicopter, from further off: one
	// goes by in three frames, and its veil came and went as a flash)
	float great = clamp((bs - 6.0) / 6.0, 0.0, 1.0);
	close_by = mix(1.0, smoothstep(bs * mix(0.12, 0.6, great), bs * mix(0.8, 2.0, great), off), clamp(bs - 1.5, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * mw * mat4(vec4(bs, 0.0, 0.0, 0.0), vec4(0.0, bs, 0.0, 0.0), vec4(0.0, 0.0, bs, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	age = INSTANCE_CUSTOM.y;
	rcs = vec2(cos(ang), sin(ang));
	rnd = fract(sin(float(INSTANCE_ID) * 12.9898 + seed * 78.233) * 43758.5453);
	lv = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	v_air = vec3(0.0);
	v_al = vec3(0.0, 0.0, 1.0);
	int nl = int(air_light_info.x);
	if (nl > 0) {
		vec3 ad;
		v_air = air_light(MODEL_MATRIX[3].xyz, nl, ad) * air_light_info.w;
		vec3 av = mat3(VIEW_MATRIX) * ad;
		float al = length(av);
		v_al = al > 1e-5 ? av / al : vec3(0.0, 0.0, 1.0);
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.y = -p.y;
	float r = length(p);
	vec2 nuv = UV * 0.5 + vec2(rnd * 5.31, rnd * 9.17);
	vec3 t1 = texture(noise_tex, nuv + vec2(age * 0.07, age * 0.05)).rgb;
	vec3 t2 = texture(noise_tex, nuv * 2.03 + vec2(-age * 0.1, age * 0.08) + 0.37).rgb;
	float billow = t1.g * 0.6 + t2.g * 0.4;
	float fb = t1.r * 0.55 + t2.b * 0.45;
	float n = mix(fb, billow, 0.5);
	float edge = r + (0.5 - n) * (0.85 + age * 0.75 * erode);
	float shape = 1.0 - smoothstep(0.34, 0.99, edge);
	shape *= mix(1.0, smoothstep(0.15, 0.6, billow), clamp(age * 0.8, 0.0, 0.6));
	float a = shape * COLOR.a * density * close_by;
	// __SPRAY__
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	float scene_z = -vp.z / vp.w;
	a *= smoothstep(0.0, soft_depth, scene_z + VERTEX.z);
	float nz = sqrt(max(0.0, 1.0 - min(r * r, 1.0)));
	vec3 ns = normalize(vec3(p * 0.85 + vec2(t1.r - 0.5, t2.r - 0.5) * 0.9, nz + 0.3));
	vec3 nv = vec3(rcs.x * ns.x + rcs.y * ns.y, -rcs.y * ns.x + rcs.x * ns.y, ns.z);
	float diff = clamp(dot(nv, lv) * 0.62 + 0.38, 0.0, 1.0);
	float occl = mix(0.38, 1.0, smoothstep(0.2, 0.8, n));
	vec3 col = COLOR.rgb * albedo_tint * (sun_col * sun_energy * diff * occl + amb_col * amb_energy * (0.55 + 0.45 * n));
	// The burning flare lights its freshest smoke, even under a dark sky.
	col += COLOR.rgb * local_light * pow(1.0 - clamp(age, 0.0, 1.0), 1.5);
	// a flash, a fire or a tracer close by (AirLights): lit from its side,
	// the thick of it shading the far side
	col += COLOR.rgb * albedo_tint * v_air * (clamp(dot(nv, v_al) * 0.6 + 0.4, 0.0, 1.0) * occl + 0.15);
	float back = pow(clamp(-lv.z, 0.0, 1.0), 3.0) * (1.0 - shape) * shape * 2.0;
	col += sun_col * sun_energy * back * 0.35 * COLOR.rgb;
	float h = heat * pow(clamp(1.0 - age / max(heat_fade * (0.55 + 0.9 * rnd), 0.01), 0.0, 1.0), 1.4);
	float hn = clamp(h * (n * 1.7 - 0.35) * (1.3 - r * 0.9), 0.0, 1.4);
	vec3 fire = mix(vec3(0.22, 0.03, 0.005), vec3(0.95, 0.3, 0.04), smoothstep(0.08, 0.45, hn));
	fire = mix(fire, vec3(1.0, 0.62, 0.22), smoothstep(0.45, 0.85, hn));
	fire = mix(fire, vec3(1.0, 0.86, 0.6), smoothstep(1.0, 1.35, hn));
	fire *= 0.7 + 3.2 * hn;
	// soot: the cooling edge of the fire goes dark before it turns grey
	col *= mix(1.0, 0.45, clamp(h * 1.5, 0.0, 1.0) * (1.0 - smoothstep(0.05, 0.3, hn)));
	col = mix(col, fire, smoothstep(0.04, 0.3, hn));
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
