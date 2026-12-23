shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_tex : hint_depth_texture, filter_nearest;
uniform vec3 light = vec3(0.8);
varying vec4 tint;
varying float progress;
varying float seed;
varying float hold;
varying float facing;
varying float pace;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define NDC_Z(d) ((d) * 2.0 - 1.0)
#else
#define NDC_Z(d) (d)
#endif

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	vec3 velocity = MODEL_MATRIX[0].xyz;
	vec3 params = MODEL_MATRIX[1].xyz; // width, drag, ground height
	float age = now - INSTANCE_CUSTOM.x;
	float life = INSTANCE_CUSTOM.y;
	seed = INSTANCE_CUSTOM.z;
	// (a column's sheets: how much of its life it stands before it thins,
	// and it spreads more slowly than a low jet's spray; 0 for a jet)
	hold = INSTANCE_CUSTOM.w;
	progress = clamp(age / max(life, 0.01), 0.0, 1.0);
	tint = COLOR;
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	vec3 point = cam + INV_VIEW_MATRIX[2].xyz;
	facing = 1.0;
	pace = 0.0;
	if (age >= 0.0 && age < life) {
		float along = 1.0 - UV.y;
		// The dense fast head pulls ahead of finer earth, which loses speed
		// rapidly. Subdivided strips preserve the curved trajectory.
		float t = age * mix(0.18, 1.0, along);
		float drag = params.y;
		float reach = (1.0 - exp(-drag * t)) / drag;
		point = origin + velocity * reach;
		point.y -= 4.9 * t * t;
		// The sheet is drawn flat to the eye across the way it was thrown, not
		// across its path at each point: at the top of its climb the path turns
		// over, and a sheet laid across that folded there and opened like a fan,
		// a dark star turning in the air. A column keeps the line it left the
		// ground on; a low jet's spray follows its arc, from the burst to where
		// the earth is now, which never doubles back.
		vec3 line = hold > 0.0 ? velocity : velocity * reach / max(t, 0.0001) - vec3(0.0, 4.9 * t, 0.0);
		// (how fast it runs along that line: none at the top of its climb)
		pace = dot(velocity * exp(-drag * t) - vec3(0.0, 9.8 * t, 0.0), normalize(line));
		vec3 side = cross(line, point - cam);
		// Seen end on (thrown at or over a man on foot beside it) that line
		// still swings round as it passes the eye: near him a sheet fades as it
		// turns end on, and as it comes so close that it would fill his view.
		// (not from the map's height: there a column is seen from above)
		float away = length(point - cam);
		float run = length(line) * away;
		facing = run > 0.0001 ? smoothstep(0.25, 0.6, length(side) / run) : 0.0;
		facing = mix(facing, 1.0, smoothstep(15.0, 30.0, away)) * smoothstep(1.5, 5.0, away);
		side = length(side) > 0.0001 ? normalize(side) : INV_VIEW_MATRIX[0].xyz;
		float width = params.x * (0.25 + age * mix(1.8, 0.75, step(0.001, hold))) * mix(0.9, 0.50, along);
		point += side * ((UV.x - 0.5) * width * 2.0);
		point.y = max(point.y, params.z + 0.025);
	}
	VERTEX = (VIEW_MATRIX * vec4(point, 1.0)).xyz;
}

void fragment() {
	// Earth thrown up comes in streaks along the way it flew: clods and their
	// trails of grit drawn out by the speed, not a flat sheet stippled with
	// dots. So the noise runs long along the ribbon and fine across it.
	vec2 uv = vec2(UV.x * 3.2, UV.y * 1.3) + vec2(seed * 17.0, seed * 9.0 - progress * 0.4);
	vec3 noise = texture(noise_tex, uv).rgb;
	float streak = texture(noise_tex, vec2(UV.x * 7.0, UV.y * 2.4) + vec2(seed * 5.3, seed * 3.1 - progress * 0.6)).g;
	// Break the silhouette into uneven lobes as the ribbon opens.
	float edge = abs(UV.x * 2.0 - 1.0 + (noise.b - 0.5) * 0.75);
	float shape = 1.0 - smoothstep(0.15, 0.95, edge + (noise.g - 0.5) * 0.6 + (streak - 0.5) * 0.35);
	shape *= smoothstep(0.0, 0.08, UV.y) * smoothstep(0.0, 0.22, 1.0 - UV.y);
	float breakup = smoothstep(0.1 + progress * mix(0.45, 0.3, step(0.001, hold)), 0.65, noise.r * 0.5 + streak * 0.5);
	// (a column's sheets stay solid earth most of their climb, and only
	// thin to rags as they fall; a jet's spray breaks up at once)
	float torn = hold > 0.0 ? smoothstep(0.2, 0.95, progress) : smoothstep(0.02, 0.48, progress);
	shape *= mix(0.55 + 0.45 * noise.r, breakup, torn);
	// Where the path turns over, the climbing and the falling earth lie in the
	// same few metres and the sheet is squeezed to a flat, streaked lid: it
	// thins out there instead, so a column ends in a ragged crown.
	shape *= smoothstep(0.5, 7.0, abs(pace) + (noise.b - 0.5) * 3.0);
	float opacity = facing * shape * tint.a * smoothstep(0.0, 0.035, progress) * (1.0 - smoothstep(max(0.25, hold), 1.0, progress));
	vec4 scene = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, NDC_Z(texture(depth_tex, SCREEN_UV).r), 1.0);
	opacity *= clamp((-scene.z / scene.w + VERTEX.z) / 0.15, 0.0, 1.0);
	// Thick in the middle, where the clods fly, and dark with it; thin at its
	// sides, where only fine dust is left and the light comes through it, so
	// it reads as a body of earth with depth, not a card cut out of one.
	float thick = smoothstep(0.0, 0.8, shape) * (0.6 + 0.4 * streak);
	ALBEDO = tint.rgb * light * mix(0.6, 1.15, noise.g) * mix(1.25, 0.75, thick);
	ALPHA = opacity;
}
