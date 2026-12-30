
shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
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
uniform float sun_energy = 1.0;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.8;
varying vec4 v_col;
varying float v_u;
varying float v_seed;
varying float v_heat;
varying float wall_clearance;
varying vec3 v_ls;  // towards the sun in the sprite's own frame: across it, and (z) towards the camera
varying vec3 v_air;  // the battle's lights on this puff (AirLights)
varying vec3 v_al;  // and where they come from, in the sprite's own frame
#include "res://scripts/game/fx/air_lights.gdshaderinc"

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec3 v0 = MODEL_MATRIX[0].xyz;
	vec3 sz = MODEL_MATRIX[1].xyz;  // radius at birth, radius at the end, drag
	vec3 mo = MODEL_MATRIX[2].xyz;  // rise, wind share, seconds it's still burning gas
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_seed = INSTANCE_CUSTOM.z;
	v_u = 1.0;
	v_heat = 0.0;
	wall_clearance = 1.0;
	v_ls = vec3(0.0, 0.0, 1.0);
	v_air = vec3(0.0);
	v_al = vec3(0.0, 0.0, 1.0);
	if (age >= 0.0 && age < life) {
		float u = age / life;
		float k = max(sz.z, 0.05);
		vec3 p = o + v0 * ((1.0 - exp(-k * age)) / k) + wind * (mo.y * age);
		vec2 wall_normal = vec2(cos(-mo.z), sin(-mo.z));
		if (mo.z < 0.0) {
			// A skirt puff uses the heat slot for its wall angle, gravity for
			// clearance. Lose wall-normal movement on contact, retain the slide.
			p.xz -= wall_normal * max(0.0, dot(p.xz - o.xz, wall_normal) - INSTANCE_CUSTOM.w);
		}
		p.y += mo.x * age - (mo.z < 0.0 ? 0.0 : 0.5 * INSTANCE_CUSTOM.w * age * age);
		// it opens out fast, then slows as the air takes it
		float s = mix(sz.x, sz.y, 1.0 - pow(1.0 - u, 3.0));
		p.y = max(p.y, o.y - 0.3 + s * 0.3);
		float a = v_seed * 6.2831 + (v_seed - 0.5) * 1.4 * age;
		vec2 rc = vec2(cos(a), sin(a));
		vec2 q = vec2(UV.x - 0.5, 0.5 - UV.y) * 2.0 * s;
		q = vec2(q.x * rc.x - q.y * rc.y, q.x * rc.y + q.y * rc.x);
		wp = p + INV_VIEW_MATRIX[0].xyz * q.x + INV_VIEW_MATRIX[1].xyz * q.y;
		if (mo.z < 0.0) wall_clearance = INSTANCE_CUSTOM.w - dot(wp.xz - o.xz, wall_normal);
		v_u = u;
		v_heat = mo.z > 0.0 ? pow(clamp(1.0 - age / mo.z, 0.0, 1.0), 1.5) : 0.0;
		vec3 lv = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
		v_ls = vec3(lv.x * rc.x + lv.y * rc.y, -lv.x * rc.y + lv.y * rc.x, lv.z);
		int nl = int(air_light_info.x);
		if (nl > 0) {
			vec3 ad;
			v_air = air_light(p, nl, ad) * air_light_info.w;
			vec3 av = mat3(VIEW_MATRIX) * ad;
			float al = length(av);
			av = al > 1e-5 ? av / al : vec3(0.0, 0.0, 1.0);
			v_al = vec3(av.x * rc.x + av.y * rc.y, -av.x * rc.y + av.y * rc.x, av.z);
		}
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

// how thick the smoke is at p (-1..1 across the sprite)
float density(vec2 p, float u, float seed) {
	vec2 b = vec2(seed * 5.31, seed * 9.17);
	vec2 flow = vec2(u * 0.09, u * 0.06);
	vec3 w = texture(noise_tex, p * 0.18 + b + flow).rgb;
	// the outline itself is warped, so no two come out round
	vec2 pw = p + (w.rb - 0.5) * (0.55 + 0.35 * u);
	float n1 = texture(noise_tex, pw * 0.3 + b * 1.3 - flow).r;
	float n2 = texture(noise_tex, pw * 0.75 + b * 2.1 + flow * 1.5).g;
	float n = clamp((n1 * 0.65 + n2 * 0.35 - 0.5) * 1.8 + 0.5, 0.0, 1.0);
	float fall = 1.0 - smoothstep(0.1, 0.95, length(pw));
	// a dense heart going wispy as it spreads, eaten away from the edges in;
	// (and nothing may reach the quad's edges)
	return clamp(fall * (0.15 + 1.5 * n) - u * 0.45 * (1.0 - n), 0.0, 1.0) * (1.0 - smoothstep(0.75, 1.0, length(p)));
}

void fragment() {
	vec2 p = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y * 2.0);
	float d = density(p, v_u, v_seed);
	// the smoke between here and the sun: sampled towards it across the
	// sprite, or (the sun behind or before it) its own thickness here. Seen
	// from the sun's side it's lit all over; from the far side the thick of
	// it is in its own shadow and only the thin edges glow.
	float ds = density(p + v_ls.xy * 0.45, v_u, v_seed);
	float thick = mix(ds, d, abs(v_ls.z) * 0.6);
	float lit = exp(-thick * mix(2.4, 0.35, v_ls.z * 0.5 + 0.5));
	float rim = pow(max(-v_ls.z, 0.0), 2.0) * (1.0 - smoothstep(0.0, 0.45, d)) * 0.6;
	// (the thick of it a little darker: it shades itself from the sky too)
	vec3 col = v_col.rgb * (sun_col * sun_energy * (lit * 0.9 + rim) + amb_col * amb_energy) * (1.0 - 0.22 * d * d);
	if (v_air.r + v_air.g + v_air.b > 1e-3) {
		// a flash, a fire or a tracer close by: lit through from its side, the
		// thin edges glowing where it's behind
		float da = density(p + v_al.xy * 0.45, v_u, v_seed);
		float la = exp(-mix(da, d, abs(v_al.z) * 0.6) * mix(2.0, 0.4, v_al.z * 0.5 + 0.5));
		col += v_col.rgb * v_air * (0.35 + la);
	}
	float fade = smoothstep(0.0, 0.03, v_u) * (1.0 - smoothstep(0.25, 1.0, v_u));
	float a = smoothstep(0.0, 0.85, d) * v_col.a * fade * smoothstep(0.0, 0.18, wall_clearance);
	if (v_heat > 0.0) {
		// burning gas: hottest in the thick of it, going sooty as it cools. The
		// fire in it runs in torn threads with dark gas between them: all of one
		// heat, it was a flat orange shape seen from close by
		vec2 run = p * 0.55 + vec2(v_seed * 7.7, v_seed * 3.1) + (texture(noise_tex, p * 0.4 + v_seed * 11.0 - v_u * 0.5).rb - 0.5) * 0.5;
		float threads = texture(noise_tex, run).g * 0.6 + texture(noise_tex, run * 2.7 + 0.37).r * 0.4;
		threads = smoothstep(0.3, 0.72, threads);
		float h = v_heat * smoothstep(0.02, 0.8, d) * mix(threads, 1.0, 0.25 + 0.45 * v_heat * v_heat);
		vec3 fire = mix(vec3(0.16, 0.022, 0.004), vec3(1.1, 0.24, 0.03), smoothstep(0.04, 0.3, h));
		fire = mix(fire, vec3(2.6, 1.0, 0.2), smoothstep(0.25, 0.6, h));
		fire = mix(fire, vec3(6.5, 4.6, 2.3), smoothstep(0.6, 1.0, h));
		col = mix(col * mix(1.0, 0.45, v_heat), fire, smoothstep(0.03, 0.2, h));
		a = clamp(a * mix(1.0, 0.4 + 0.6 * threads, v_heat) + h * 0.4 * v_col.a, 0.0, 1.0);
	}
	float dz = texture(depth_tex, SCREEN_UV).r;
	vec4 vp = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(dz), 1.0);
	a *= clamp((-vp.z / vp.w + VERTEX.z) / 0.35, 0.0, 1.0);
	ALBEDO = col;
	ALPHA = clamp(a, 0.0, 1.0);
}
