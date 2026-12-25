shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, depth_test_disabled, cull_disabled, shadows_disabled;

// RGB stores lighting from camera right/up/front and left/down/back.
// Both elevation views share each atlas; coefficients are premultiplied by opacity.
uniform sampler2D positive_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D negative_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D motion_map : filter_linear_mipmap, repeat_disable;
uniform sampler2D bounds_map : filter_nearest, repeat_disable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform float age = 0.0;
uniform float duration = 5.0;
uniform float span = 18.0;
uniform float center_height = 2.7;
uniform float shape_bias = 0.0;
uniform float heading = 0.0;
uniform float mirror = 1.0;
uniform float opacity = 1.0;
uniform float fuel = 0.0;
uniform float ground_dust = 0.0;
uniform float burn = 0.0; // a charge going off: how many seconds its fire lasts (0: as the fuel burns)
uniform float lead = 0.0; // seconds of the simulation skipped at the start
uniform float inner_glow = 0.0; // a shell's dust: how hot its heart glows from the burst inside it, for the first moments
uniform float fade_start = 0.84; // how far through its life it starts to thin away
uniform float rooted = 0.0; // a charge's smoke: how high (m) the dust it climbs out of stands round its foot
uniform float relief = 0.0; // how much its billows are picked out by the sky's light
uniform float relief_dark = 0.11;
uniform float relief_gain = 1.5;
uniform float lean = 1.0; // how far its top is carried off to one side
uniform float last_frame = 63.0; // how much of the simulation it plays
// How steeply the camera looks down (as a sine) where the cloud starts to go
// from its side view to its view from above, and where it has.
uniform vec2 top_view = vec2(0.574, 0.906);
// How far the cloud's sheet tips back to face a camera looking down on it
// (1: all the way; 0: it stands bolt upright).
uniform float tip_back = 1.0;
uniform bool interpolate = true;
uniform bool motion_enabled = false;
uniform vec3 tint : source_color = vec3(0.46, 0.40, 0.32);
uniform vec3 thin_tint : source_color = vec3(0.46, 0.40, 0.32); // its colour where it is thin (its own, or the dust's it rose through)
uniform vec3 sun_dir = vec3(0.4, 0.8, 0.3);
uniform vec3 sun_col : source_color = vec3(1.0, 0.95, 0.85);
uniform float sun_energy = 1.5;
uniform vec3 amb_col : source_color = vec3(0.5, 0.55, 0.62);
uniform float amb_energy = 0.6;
uniform vec3 wind = vec3(0.6, 0.0, 0.25);
uniform int face_count = 0;
uniform vec4 faces[8]; // horizontal normal, distance and tangent midpoint
uniform vec4 limits[8]; // half span, bottom and top relative to burst
varying vec3 relative_pos;
varying vec3 light_local;
varying vec3 sky_positive;
varying vec3 sky_negative;
varying float elevation;
varying float world_scale;
varying vec4 animation; // frame, late fade, earth shade, earth density
varying vec3 v_air; // the battle's other lights on the cloud here (AirLights)
varying vec3 v_al; // and where they come from, in the cloud's own frame
varying flat vec4 v_top; // the strongest one near the cloud: where, and how far it reaches
varying flat vec3 v_top_col; // and its colour times its strength
varying vec3 v_world; // this point of the cloud's plane, in the world
#include "res://scripts/game/fx/air_lights.gdshaderinc"

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

vec4 frame_bounds(float frame, float view) {
	vec4 a = textureLod(bounds_map, vec2((frame + view * 64.0 + 0.5) / 128.0, 0.5), 0.0);
	vec4 b = textureLod(bounds_map, vec2((min(frame + 1.0, 63.0) + view * 64.0 + 0.5) / 128.0, 0.5), 0.0);
	return vec4(min(a.xy, b.xy), max(a.zw, b.zw));
}

void vertex() {
	world_scale = length(MODEL_MATRIX[0].xyz);
	elevation = smoothstep(top_view.x, top_view.y, abs(INV_VIEW_MATRIX[2].y));
	float progress = clamp(age / duration, 0.0, 1.0);
	animation = vec4(pow(progress, 0.6666667) * last_frame,
		1.0 - smoothstep(fade_start, 1.0, progress),
		1.0 - ground_dust * 0.55 * exp(-age * 4.0),
		mix(1.0, 0.25 + 0.75 * smoothstep(0.015, 0.14, age), ground_dust));
	float frame = floor(animation.x);
	vec4 bounds = frame_bounds(frame, step(0.5, elevation));
	if (elevation > 0.0 && elevation < 1.0) {
		vec4 other = frame_bounds(frame, 1.0 - step(0.5, elevation));
		bounds = vec4(min(bounds.xy, other.xy), max(bounds.zw, other.zw));
	}
	// Trim empty pixels before rasterization. Adjacent frame bounds plus a
	// reconstruction margin retain wisps while avoiding a full empty square.
	bounds = clamp(bounds + vec4(-0.045, -0.02, 0.045, 0.02), vec4(0.0), vec4(1.0));
	if (mirror < 0.0) bounds.xz = vec2(1.0 - bounds.z, 1.0 - bounds.x);
	UV = mix(bounds.xy, bounds.zw, UV);
	VERTEX.xy = vec2(UV.x - 0.5, 0.5 - UV.y);
	// Scale about the foot of the cloud so wide, low rolls and narrow,
	// rising columns remain in contact with the same patch of ground.
	float stretch = 1.0 + 0.19 * shape_bias;
	VERTEX.xy *= vec2(1.0 - 0.15 * shape_bias, stretch);
	// Looking down, each burst can open in a different direction. At ground
	// level keep the base upright and let the upper billows lean off centre.
	float angle = heading * elevation;
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	// (turned about its foot while it stands, about its middle once it is
	// seen from above: a standing cloud swung about its middle walks its foot
	// off the burst)
	vec2 pivot = vec2(0.0, -center_height * stretch / span * (1.0 - elevation));
	VERTEX.xy = turn * (VERTEX.xy - pivot) + pivot;
	// The sheet stands on the burst and rises from it. Tipped right back to
	// face a camera high overhead, with its middle lifted straight up, its
	// foot would land metres short of the burst and half of it under the
	// ground: so it tips back only part of the way, about its foot, and goes
	// flat to the camera only as that takes the view from above.
	// (and the steeper the camera, the further back: left half upright under
	// a camera pulled right out, a column of smoke is seen nearly edge on, a
	// dark sliver lying across its dust)
	float steep = smoothstep(0.62, 0.9, abs(INV_VIEW_MATRIX[2].y));
	vec3 sheet_up = normalize(mix(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[1].xyz, mix(mix(tip_back, 1.0, steep), 1.0, elevation)));
	vec3 sheet_out = normalize(cross(INV_VIEW_MATRIX[0].xyz, sheet_up));
	// (lifted along itself while it stands, so its foot is on the burst; from
	// above, straight up, so its middle is over it)
	vec3 lift = normalize(mix(sheet_up, vec3(0.0, 1.0, 0.0), elevation));
	vec3 center = MODEL_MATRIX[3].xyz + lift * (center_height * stretch * world_scale);
	// Looser dust aloft travels with the wind while the foot stays near the impact.
	float height_above_base = max(0.0, center_height * stretch + VERTEX.y * span * sheet_up.y);
	float entrained = smoothstep(0.0, span * 0.55, height_above_base);
	center.xz += vec2(cos(heading), sin(heading)) * entrained * span * world_scale * 0.16 * lean * (1.0 - elevation) * smoothstep(0.0, 0.35, age);
	center += wind * age * smoothstep(0.0, 0.65, age) * (0.12 + 0.85 * entrained);
	mat4 billboard = mat4(INV_VIEW_MATRIX[0], vec4(sheet_up, 0.0), vec4(sheet_out, 0.0), vec4(center, 1.0));
	MODELVIEW_MATRIX = VIEW_MATRIX * billboard;
	VERTEX *= span * world_scale;
	relative_pos = (billboard * vec4(VERTEX, 1.0)).xyz - MODEL_MATRIX[3].xyz;
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
	// (the light as the sheet sees it, not as the camera does: stood up under
	// a high camera, its top is to the sky and its foot in its own shade)
	mat3 to_sheet = transpose(mat3(INV_VIEW_MATRIX[0].xyz, sheet_up, sheet_out));
	light_local = normalize(to_sheet * sun_dir);
	light_local.xy = light_local.xy * turn;
	light_local.x *= mirror;
	vec3 sky_local = normalize(to_sheet * vec3(0.0, 1.0, 0.0));
	sky_local.xy = sky_local.xy * turn;
	sky_local.x *= mirror;
	// Sky and ground stay in world space. Their weights are constant across
	// the billboard, so resolve them here instead of at every smoke pixel.
	vec3 sky_weights = sky_local * sky_local;
	vec3 sky_sign = step(vec3(0.0), sky_local);
	vec3 horizon = (vec3(1.0) - sky_weights) * 0.09;
	sky_positive = (vec3(0.25) + sky_sign * 0.75) * sky_weights + horizon;
	sky_negative = (vec3(1.0) - sky_sign * 0.75) * sky_weights + horizon;
	// A burst inside the cloud, or another close by, lights it from that side:
	// the strongest one per pixel (see fragment), the rest here.
	v_air = vec3(0.0);
	v_al = vec3(0.0, 0.0, 1.0);
	v_top = vec4(0.0, 0.0, 0.0, 1.0);
	v_top_col = vec3(0.0);
	v_world = (billboard * vec4(VERTEX, 1.0)).xyz;
	int nl = int(air_light_info.x);
	if (nl > 0) {
		vec3 ad;
		air_light_top(center, nl, v_top, v_top_col);
		vec3 tw = v_top.xyz - v_world;
		v_air = max(air_light(v_world, nl, ad) - v_top_col * air_light_falloff(dot(tw, tw), v_top.w * v_top.w), vec3(0.0)) * air_light_info.w;
		v_top_col *= air_light_info.w;
		vec3 av = to_sheet * ad;
		float al = length(av);
		av = al > 1e-5 ? av / al : vec3(0.0, 0.0, 1.0);
		av.xy = av.xy * turn;
		av.x *= mirror;
		v_al = av;
	}
}

vec2 cell_uv(vec2 uv, float frame, float view) {
	vec2 cell = vec2(mod(frame, 8.0) + view * 8.0, floor(frame / 8.0));
	// Stay inside each tile even at the edge of a small mip level.
	return (cell + clamp(uv, vec2(0.008), vec2(0.992))) / vec2(16.0, 8.0);
}

void sample_frame(vec2 uv, float frame, float view, float blend, out vec4 positive, out vec4 negative) {
	vec2 uv0 = cell_uv(uv, frame, view);
	vec2 uv1 = cell_uv(uv, min(frame + 1.0, 63.0), view);
	if (motion_enabled && interpolate) {
		vec4 flow = texture(motion_map, uv0);
		// Forward and backward displacements are measured in tile UVs.
		uv0 = cell_uv(uv - (flow.rg * 2.0 - 1.0) * 0.125 * blend, frame, view);
		uv1 = cell_uv(uv - (flow.ba * 2.0 - 1.0) * 0.125 * (1.0 - blend), min(frame + 1.0, 63.0), view);
	}
	positive = texture(positive_map, uv0);
	negative = texture(negative_map, uv0);
	if (interpolate) {
		positive = mix(positive, texture(positive_map, uv1), blend);
		negative = mix(negative, texture(negative_map, uv1), blend);
	}
}

void fragment() {
	float depth = texture(depth_tex, SCREEN_UV).r;
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(depth), 1.0);
	float separation = -scene.z / scene.w + VERTEX.z;
	// Reject foreground cover before fetching the animated lighting maps.
	if (separation <= -world_scale * 1.8) discard;
	float frame = animation.x;
	vec2 uv = vec2(mirror < 0.0 ? 1.0 - UV.x : UV.x, UV.y);
	// Bend successive lobes differently without sliding the whole texture.
	uv.x += 0.023 * shape_bias * sin(uv.y * 16.0 + shape_bias * 2.0);
	vec4 p; vec4 n;
	// Outside the transition, fetch only the view the camera can see. Every
	// fragment of this surface takes the same branch, including on WebGL.
	if (elevation <= 0.0 || elevation >= 1.0) {
		sample_frame(uv, floor(frame), step(0.5, elevation), fract(frame), p, n);
	} else {
		vec4 p1; vec4 n1;
		sample_frame(uv, floor(frame), 0.0, fract(frame), p, n);
		sample_frame(uv, floor(frame), 1.0, fract(frame), p1, n1);
		p = mix(p, p1, elevation);
		n = mix(n, n1, elevation);
	}
	float alpha = p.a;
	if (alpha < 0.003) discard;
	vec3 weights = light_local * light_local;
	vec3 lobes = mix(n.rgb, p.rgb, step(vec3(0.0), light_local));
	float sunlight = dot(lobes, weights) / max(alpha, 0.003);
	float sky = (dot(p.rgb, sky_positive) + dot(n.rgb, sky_negative)) / max(alpha, 0.003);
	// (a charge's smoke thins into the dust it went off in: dark through its
	// thick, the dust's own colour at its edges, not a dark shape laid on a pale one)
	// (only its thin rim, and only while it is still in the dust: old smoke is
	// thin all through, and took the dust's pale colour as it rose)
	vec3 body_tint = mix(thin_tint, tint, max(smoothstep(0.05, 0.5, alpha), smoothstep(0.5, 1.5, age - lead)));
	// (and its foot stands in that dust: seen through it, the smoke there takes
	// its colour and thins into it, up to a ragged line its billows make. Laid
	// whole on top of the dust it was a dark shape cut out and stuck on a pale one)
	float sunk = 0.0;
	if (rooted > 0.0) {
		float billow = clamp(p.g / max(alpha, 0.003), 0.0, 1.0);
		sunk = 1.0 - smoothstep(0.1, 1.0, relative_pos.y / rooted + (billow - 0.4) * 0.6);
		// (the dust settles before a big shell's smoke has gone: its foot comes
		// back as it does, or the column would hang over its crater)
		sunk *= mix(1.0, 0.45, smoothstep(1.8, 3.4, age - lead));
		body_tint = mix(body_tint, thin_tint, 0.75 * sunk);
	}
	// (relief: seen from above, a dark cloud in its own shade is a flat stain.
	// Its billows' tops take the sky and the folds between them go dark, so
	// it has a shape whichever side the sun is on. Not black, though: light
	// scatters on through a cloud of dust and smoke many times over, and the
	// sunlit ground and the dust round it light its folds from below, so they
	// are a softer shade of the cloud, not soot in the cracks of a cauliflower)
	float sky_lit = mix(0.16 + sky * 0.55, min(relief_dark + sky * sky * relief_gain, 0.9), relief);
	vec3 color = body_tint * (sun_col * sun_energy * sunlight + amb_col * amb_energy * sky_lit);
	// The dense earth core stays darker than dust at the sunlit perimeter.
	color *= animation.z * (1.0 - 0.26 * ground_dust * alpha * (1.0 - clamp(sunlight, 0.0, 1.0)));
	if (v_top_col.r + v_top_col.g + v_top_col.b > 1e-3) {
		// the strongest light near the cloud (a burst inside it, often): hot
		// close to it, dim at the edges, through the baked lobes from its side,
		// and shaded by the thick of the cloud between here and it
		vec3 to = v_top.xyz - v_world;
		float d2 = dot(to, to);
		float f = air_light_falloff(d2, v_top.w * v_top.w);
		if (f > 0.0) {
			vec3 lv = normalize(mat3(VIEW_MATRIX) * to);
			float a = heading * elevation;
			lv.xy = lv.xy * mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
			lv.x *= mirror;
			float lobe = dot(mix(n.rgb, p.rgb, step(vec3(0.0), lv)), lv * lv) / max(alpha, 0.003);
			float shade = exp(-alpha * 2.5 * sqrt(d2) / max(v_top.w * 0.35, 1.0));
			color += tint * v_top_col * f * (0.2 + lobe) * shade * animation.z;
		}
	}
	if (v_air.r + v_air.g + v_air.b > 1e-3) {
		float air_lit = dot(mix(n.rgb, p.rgb, step(vec3(0.0), v_al)), v_al * v_al) / max(alpha, 0.003);
		color += tint * v_air * (0.2 + air_lit) * animation.z;
	}
	if (inner_glow > 0.0) {
		// For a breath after the burst the dust round it is lit through from
		// inside by the fireball it hides. The dust stays opaque right to its
		// edge, so its thickness can't shape the glow: the light falls off with
		// distance from the heart of the burst and comes through the cloud's
		// baked lobes from the inside, so the billows facing the fire catch it
		// and the folds and far edges stay dark, as with any light in the cloud.
		float t = max(age - lead, 0.0);
		// (it rises as the flash dies and fades as the fire goes out)
		float k = inner_glow * exp(-t * 3.5) * smoothstep(0.06, 0.3, t);
		if (k > 0.01) {
			float reach = span * world_scale * 0.3;
			vec3 heart = vec3(0.0, reach * 0.35, 0.0);
			vec3 from_heart = relative_pos - heart;
			float r2 = dot(from_heart, from_heart) / (reach * reach);
			float near = exp(-r2 * 2.2);
			vec3 lv = normalize(mat3(VIEW_MATRIX) * -from_heart + vec3(0.0, 0.0, 1e-4));
			float a = heading * elevation;
			lv.xy = lv.xy * mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a)));
			lv.x *= mirror;
			float lobe = dot(mix(n.rgb, p.rgb, step(vec3(0.0), lv)), lv * lv) / max(alpha, 0.003);
			float hot = k * near * clamp(0.15 + lobe, 0.0, 1.5);
			// (three times over: any less and it can't be told from the flash's own
			// light on the cloud; at five the dust itself looks alight)
			color += mix(vec3(0.85, 0.22, 0.04), vec3(1.0, 0.5, 0.16), clamp(hot, 0.0, 1.0)) * hot * 3.0 * animation.z;
		}
	}
	// (a charge: how much of this point is fire, and how much of its smoke shows yet)
	float fire_k = 0.0;
	float smoke_k = 1.0;
	if (fuel > 0.0) {
		float heat = clamp(n.a / max(alpha, 0.003), 0.0, 1.0) * fuel;
		float burning = 1.0;
		float glare = 2.2;
		if (burn > 0.0) {
			// High explosive is all fire the instant it goes off and none a
			// moment later. It does not cool through orange to red as burning
			// fuel does: it is white-hot, and then it is smoke, the fire going
			// out of the cloud from its thin edges in.
			float lit = age - lead;
			smoke_k = smoothstep(burn * 0.45, burn * 0.45 + 0.4, lit);
			// The fire is a ball round where the charge went off, not the whole
			// of the cloud painted one colour: its billows burn yellow where
			// they swell toward the eye and deep orange in the folds between
			// them, white only at its heart in the first instant, and the
			// smoke thrown clear of it is dark from the start.
			float reach = world_scale * min(2.7 + 5.0 * lit, 4.2);
			float rim = length(relative_pos - vec3(0.0, 0.25 * reach, 0.0)) / reach;
			float ball = 1.0 - smoothstep(0.4, 1.15, rim);
			// (its billows read through the baked lobes from one fixed side and
			// from above, not from the sun: the fire shows its shape by its own
			// light, the same by day and by night)
			const vec3 key = vec3(0.49, 0.6, 0.63);
			float keyed = dot(mix(n.rgb, p.rgb, step(vec3(0.0), key)), key * key) / max(alpha, 0.003);
			float body = clamp(keyed * 0.9 + p.g / max(alpha, 0.003) * 0.3, 0.0, 1.0);
			float first = 1.0 - smoothstep(0.0, burn * 0.3, lit);
			float folds = mix(0.42, 1.05, body) + 0.4 * first * (1.0 - rim);
			heat = max(heat * 1.5, ball * smoothstep(0.03, 0.6, alpha) * folds);
			// (it goes out from its rim in, its folds first, and reddens as it does)
			burning = 1.0 - smoothstep(burn * 0.3, burn, lit + rim * burn * 0.35 + (1.0 - body) * burn * 0.25);
			heat *= mix(0.3, 1.0, burning);
			glare = 2.6;
			// The fire is seen at once, soft at its rim. The smoke it leaves
			// comes up out of the dust as the fire goes: in its first moments
			// it is a smooth cap with no billows in it yet, and shown then it
			// lay on the dust as a flat grey film.
			fire_k = smoothstep(0.09, 0.57, heat) * burning * smoothstep(1.2, 0.55, rim);
		}
		vec3 fire_color = mix(vec3(0.55, 0.045, 0.004), vec3(1.0, 0.3, 0.025), smoothstep(0.02, 0.35, heat));
		fire_color = mix(fire_color, vec3(1.0, 0.82, 0.42), smoothstep(0.35, 0.95, heat));
		float fire_share = smoothstep(0.09, 0.57, heat) * burning;
		if (burn > 0.0) {
			// (while its smoke is not yet seen, what shows is all fire: dim
			// flame is thin flame, not grey smoke)
			fire_share = fire_share / max(fire_share + smoke_k * (1.0 - fire_share), 0.001);
		}
		color = mix(color, fire_color * (1.0 + glare * heat), fire_share);
	}
	// The quad is the cloud's middle, not its front surface. Hardware depth
	// testing here cuts a straight line through smoke intersecting armor or
	// cover. Instead integrate a bounded, soft density profile up to the
	// opaque surface. Cover in front of the entire profile still hides it.
	float half_depth = world_scale * (0.4 + 1.4 * sqrt(alpha));
	float visible_density = smoothstep(-half_depth, half_depth, separation);
	if (visible_density <= 0.0) discard;
	for (int i = 0; i < face_count; i++) {
		vec4 face = faces[i];
		float along = dot(relative_pos.xz, face.xy);
		if (along <= face.z) continue;
		float across = dot(relative_pos.xz, vec2(-face.y, face.x)) * face.z / max(along, 0.0001);
		float edge = limits[i].x - abs(across - face.w);
		float h = max(relative_pos.y, 0.05);
		float blocked = smoothstep(-0.12, 0.12, edge) * smoothstep(0.0, 0.18, along - face.z)
			* smoothstep(limits[i].y - 0.12, limits[i].y, h)
			* (1.0 - smoothstep(limits[i].z - 0.12, limits[i].z + 0.22, h));
		visible_density *= 1.0 - blocked;
	}
	ALBEDO = color;
	// Opacity represents integrated density: reduce optical depth, not the
	// final alpha. Clamp opaque texels so their front edge can fade as well.
	// Quantized opaque dust texels otherwise stay solid even after reducing
	// density. Preserve a little transmission through soil, while fuel smoke
	// keeps its denser core. Density scales extinction, not final coverage.
	float transmission_floor = mix(0.0001, 0.008, ground_dust);
	float dense_alpha = 1.0 - pow(max(1.0 - alpha, transmission_floor), opacity * (1.0 - 0.85 * sunk) * animation.w * visible_density);
	ALPHA = mix(dense_alpha * smoke_k, max(dense_alpha, alpha * 0.9), fire_k) * animation.y;
}
