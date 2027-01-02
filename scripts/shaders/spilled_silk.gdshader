shader_type spatial;
render_mode cull_disabled;
// A parachute's silk from the moment its air's let out to the heap it lies in,
// as one piece of cloth: the mesh is the heap (tools/parachute_heap.py), and
// where each bit of it was on the open canopy is read off its place on the
// cloth (UV), so it comes down crumpling instead of changing from one shape to
// the other. The open shape is FlareViews.canopy's.
uniform sampler2D gores : source_color, repeat_disable, filter_linear_mipmap_anisotropic;
uniform vec3 colour : source_color = vec3(0.2, 0.23, 0.15);
uniform vec3 sunlit : source_color = vec3(0.12, 0.14, 0.09); // what the sun shows through it
uniform float wide = 3.667; // the open canopy's size over FlareViews.canopy's
uniform vec3 near_zenith = vec3(0.45, 0.5, 0.58); // the sky's light from overhead (linear: NearLight.follow)
instance uniform float spilt = 1.0; // 0 open .. 1 lying as it will
varying float limp;

void vertex() {
	vec2 flat_at = (UV - 0.5) / 0.495;
	float r = min(length(flat_at), 1.0);
	float round_it = atan(flat_at.y, flat_at.x);
	// the crown goes last: the rim's what lets the air out. And no two gores together
	// (at the very crown every gore meets: anything that goes round it dies away there, or it tears)
	float round_out = smoothstep(0.02, 0.35, r);
	float uneven = 0.5 + (0.28 * sin(round_it * 3.0 + 1.0) + 0.22 * sin(round_it * 7.0 + 2.6)) * round_out;
	limp = smoothstep(0.0, 1.0, clamp(spilt * 1.7 - 0.42 * (1.0 - r * r) - 0.28 * uneven, 0.0, 1.0));
	if (limp < 1.0) {
		float up = r * 1.5708;
		float seam = pow(abs(sin(round_it * 6.0)), 2.0);
		float out_r = 0.9 * sin(up) * (1.0 - 0.035 * seam);
		vec3 open = vec3(cos(round_it) * out_r, 0.48 * cos(up) + 0.045 * pow(sin(up), 6.0) * seam, sin(round_it) * out_r);
		vec3 faces = normalize(vec3(open.x, max(open.y, 0.0) * 3.5 + 0.02, open.z));
		open *= wide * vec3(0.84, 0.8, 0.84);
		// folds run in from the rim as it slackens, and shake
		float slack = limp * (1.0 - limp) * 4.0 * round_out;
		float fold = sin(round_it * 12.0 + sin(r * 5.0 + round_it * 3.0) * 1.6 + TIME * 3.0);
		open += faces * fold * slack * (0.08 + 0.16 * r);
		open.y += sin(flat_at.x * 5.0 - TIME * 9.0) * slack * 0.1;
		vec3 around = vec3(-sin(round_it), 0.0, cos(round_it));
		faces = normalize(faces - around * cos(round_it * 12.0 + sin(r * 5.0 + round_it * 3.0) * 1.6 + TIME * 3.0) * slack * 0.7);
		VERTEX = mix(open, VERTEX, limp);
		NORMAL = normalize(mix(faces, NORMAL, limp));
	}
}

void fragment() {
	ALBEDO = colour * texture(gores, UV).rgb;
	ROUGHNESS = mix(0.95, 0.68, limp); // (nylon: a dull sheen along its folds)
	if (!FRONT_FACING) {
		// Its underside is lit by the sky glowing through the nylon. The engine has
		// it in the cloth's own shadow, with nothing but the green off the grass.
		float grey = dot(sunlit, vec3(0.2126, 0.7152, 0.0722));
		EMISSION = near_zenith * mix(vec3(grey), sunlit, 0.5) * texture(gores, UV).rgb * mix(9.0, 2.5, limp);
		ALBEDO *= 0.35;
		AO = 0.1;
	}
	BACKLIGHT = sunlit;
}
