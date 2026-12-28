shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform sampler2D positive_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D negative_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D motion_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D bounds_map : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
// how much of the light it's given a cloud sends back: the bakes' light
// reaches deep into a cloud, so pale dust needs less than dark smoke
uniform float albedo_gain = 1.0;
instance uniform vec3 local_light = vec3(0.0);
// (w > 0) local_light comes from a point (xyz) rather than from the puff's own
// heat: a star shell's charge lighting the smoke it trails, w the distance at
// which its light has halved, falling away as the square of the distance
// beyond. A puff beside the charge blazes; one ten metres up is dim.
instance uniform vec4 local_at = vec4(0.0);
instance uniform float smoke_density = 1.0;
instance uniform float grille_heat = 0.0;
// (a fire's smoke, Vfx.SMOKE_LOOKS) the colour it pales to as its fire dies
// down and it only smoulders (rgb), and how far it has (a)
instance uniform vec4 smoulder_col = vec4(0.0);
// (a fire's smoke, Vfx.SMOKE_LOOKS) how sooty it is: 0 pale smoke and steam,
// 1 the black smoke off burning fuel and tyres. Soot absorbs: its shaded side
// goes near black and only the sunlit crests of its billows show grey, and it
// is opaque, its billows edged crisply rather than thinning off softly.
instance uniform float soot = 0.0;
// which stretch of the baked simulation a puff plays over its life: the fuel
// bake's dense billows by default; the dust bake's from a full cloud to the
// wisps it thins into
instance uniform float frame_start = 19.0;
instance uniform float frame_end = 49.0;
varying float age;
varying float animation_frame;
varying float soft_depth;
varying vec3 light_local;
varying vec3 sky_positive;
varying vec3 sky_negative;
varying vec3 v_air;  // the battle's lights on this puff (AirLights)
varying vec3 v_al;  // and where they come from, in the puff's own frame
varying float v_local;  // the share of local_light reaching this puff
#include "res://scripts/game/fx/air_lights.gdshaderinc"
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

void vertex() {
	age = INSTANCE_CUSTOM.y;
	if (local_at.w > 0.0) {
		vec3 dl = MODEL_MATRIX[3].xyz - local_at.xyz;
		v_local = local_at.w * local_at.w / (local_at.w * local_at.w + dot(dl, dl));
	} else {
		// (black smoke shows the flames' glow only where it leaves them: soot
		// soaks it up within a metre or two)
		v_local = pow(1.0 - clamp(age, 0.0, 1.0), mix(4.0, 14.0, soot));
	}
	float start = mix(frame_start, 11.5, smoothstep(0.0, 0.25, grille_heat));
	animation_frame = min(mix(start, frame_end, age) + 5.0 * fract(float(INSTANCE_ID) * 0.618034), 62.0);
	vec4 a = textureLod(bounds_map, vec2((floor(animation_frame) + 0.5) / 128.0, 0.5), 0.0);
	vec4 b = textureLod(bounds_map, vec2((floor(animation_frame) + 1.5) / 128.0, 0.5), 0.0);
	vec4 bounds = clamp(vec4(min(a.xy, b.xy) - 0.01, max(a.zw, b.zw) + 0.01), vec4(0.0), vec4(1.0));
	UV = mix(bounds.xy, bounds.zw, UV);
	// The baked cloud rises within its tile. Keep it centred on the
	// simulated particle so that the two motions do not add together.
	vec2 centre = (bounds.xy + bounds.zw) * 0.5;
	VERTEX.xy = (UV - centre) * vec2(1.0, -1.0);
	float angle = INSTANCE_CUSTOM.x;
	float c = cos(angle); float s = sin(angle);
	mat4 billboard = mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	mat4 turn = mat4(vec4(c, -s, 0.0, 0.0), vec4(s, c, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard * turn;
	float width = length(MODEL_MATRIX[0].xyz);
	VERTEX *= width;
	// (a big puff sat on the ground fades into it over a metre or so, not
	// along a hard line where its square cuts the grass)
	soft_depth = clamp(width * 0.22, 0.035, 1.6);
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	vec3 sun = normalize((VIEW_MATRIX * vec4(sun_dir, 0.0)).xyz);
	light_local = vec3(c * sun.x - s * sun.y, s * sun.x + c * sun.y, sun.z);
	vec3 sky = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 sky_local = vec3(c * sky.x - s * sky.y, s * sky.x + c * sky.y, sky.z);
	vec3 sky_weights = sky_local * sky_local;
	vec3 sky_sign = step(vec3(0.0), sky_local);
	sky_positive = (vec3(0.25) + sky_sign * 0.75) * sky_weights;
	sky_negative = (vec3(1.0) - sky_sign * 0.75) * sky_weights;
	v_air = vec3(0.0);
	v_al = vec3(0.0, 0.0, 1.0);
	int nl = int(air_light_info.x);
	if (nl > 0) {
		vec3 ad;
		v_air = air_light((billboard * turn * vec4(VERTEX, 1.0)).xyz, nl, ad) * air_light_info.w;
		vec3 av = mat3(VIEW_MATRIX) * ad;
		float al = length(av);
		av = al > 1e-5 ? av / al : vec3(0.0, 0.0, 1.0);
		v_al = vec3(c * av.x - s * av.y, s * av.x + c * av.y, av.z);
	}
}

vec2 cell_uv(vec2 uv, float frame) {
	return (vec2(mod(frame, 8.0), floor(frame / 8.0)) + clamp(uv, vec2(0.008), vec2(0.992))) / vec2(16.0, 8.0);
}

void fragment() {
	// Density and emission follow the same optical flow between frames.
	float frame = animation_frame;
	vec2 uv0 = cell_uv(UV, floor(frame));
	vec2 uv1 = cell_uv(UV, floor(frame) + 1.0);
	// Match the moving density between successive frames for close observers.
	if (-VERTEX.z < 48.0) {
		vec4 flow = texture(motion_map, uv0) * 2.0 - 1.0;
		uv0 = cell_uv(UV - flow.rg * 0.125 * fract(frame), floor(frame));
		uv1 = cell_uv(UV - flow.ba * 0.125 * (1.0 - fract(frame)), floor(frame) + 1.0);
	}
	vec4 p = mix(texture(positive_map, uv0), texture(positive_map, uv1), fract(frame));
	if (p.a < 0.003) discard;
	vec4 n = mix(texture(negative_map, uv0), texture(negative_map, uv1), fract(frame));
	float lit = dot(mix(n.rgb, p.rgb, step(vec3(0.0), light_local)), light_local * light_local) / max(p.a, 0.003);
	float sky = (dot(p.rgb, sky_positive) + dot(n.rgb, sky_negative)) / max(p.a, 0.003);
	vec3 tint = mix(COLOR.rgb, smoulder_col.rgb, smoulder_col.a);
	float sooty = soot * (1.0 - smoulder_col.a);
	lit = mix(lit, pow(max(lit, 0.0), 2.2) * 1.3, sooty);
	vec3 color = tint * (sun_col * sun_energy * lit + amb_col * amb_energy * (0.2 + sky * 0.6) * (1.0 - 0.8 * sooty));
	// (the flames' glow on soot is light scattered back off its underside:
	// black smoke still shows orange where it leaves the fire)
	color += mix(tint, vec3(0.12), sooty * 0.7) * local_light * v_local;
	if (v_air.r + v_air.g + v_air.b > 1e-3) {
		// a flash, a fire or a tracer close by (AirLights), through the same
		// baked lobes as the sun's light
		float air_lit = dot(mix(n.rgb, p.rgb, step(vec3(0.0), v_al)), v_al * v_al) / max(p.a, 0.003);
		color += tint * v_air * (0.3 + air_lit);
	}
	// In the fuel bake, negative alpha carries emission integrated through
	// the same soot. Keep the glow near the opening as each eddy rises.
	if (grille_heat > 0.0) {
		float heat = n.a / max(p.a, 0.02) * smoothstep(0.0, 0.48, grille_heat)
			* (1.0 - smoothstep(0.075, 0.30, age));
		vec3 glow = mix(vec3(1.10, 0.14, 0.012), vec3(3.1, 1.12, 0.18), smoothstep(0.16, 0.52, heat));
		color = mix(color, glow, smoothstep(0.045, 0.28, heat));
	}
	color *= albedo_gain;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(texture(depth_tex, SCREEN_UV).r), 1.0);
	float fade = smoothstep(0.0, soft_depth, -scene.z / scene.w + VERTEX.z);
	ALBEDO = color;
	// (denser through its body, but its billows' edges still feather off:
	// fully hardened they read as cut-out discs)
	float dense = mix(p.a, (1.0 - pow(1.0 - p.a, 2.0)) * smoothstep(0.0, 0.35, p.a), sooty * 0.6);
	// (a density over one thickens the thin of it: past fully opaque, the blend
	// takes away more of what is behind than is there, and a flame turns blue)
	ALPHA = min(dense * COLOR.a * smoke_density, 1.0) * fade;
}
