shader_type canvas_item;
// The view with a scope at his eye (ScopeView), made from the one picture that's
// drawn anyway, already as close as the scope brings it. In the eyepiece it's
// sharp, with what real glass does to it: a breath of tint, straight lines bowed
// and colours parting towards the rim, the black edge of the field, the shadow
// that slides in when his eye is off the line, and a haze with the sun ahead.
// Round it, as the eye that looks through sees them, all out of focus: the back
// of the scope and the rifle under it, photographed beforehand, and the world.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D back_tex : source_color, hint_default_transparent, filter_linear_mipmap, repeat_disable;
uniform float back_margin = 1.25;  // how much more than the screen's height it covers
uniform float aspect = 1.7778;
uniform float clear = 0.38;  // the glass's radius, of the screen's height (as all lengths here)
uniform vec2 at = vec2(0.0);  // where the eyepiece has moved to from the middle
uniform float turned = 0.0;  // and how far it has rolled
uniform vec2 eye_off = vec2(0.0);  // how far his eye is off its line, of the glass's radius
uniform float pupil = 1.16;  // how big the patch of light is that his eye has to be in, in the same
uniform vec3 coating = vec3(0.95, 1.0, 0.965);  // what its glass lets through
uniform vec2 sun_at = vec2(0.0, 1.0);  // which way the sun lies on the screen
uniform float sun_in = 0.0;  // how much of it gets into the tube

vec3 soft(vec2 uv, float lod, float wide) {
	// (one step of the blurred picture is a square, and shows: several, overlapping)
	vec3 sum = textureLod(screen_tex, uv, lod).rgb * 2.0;
	for (int i = 0; i < 8; i++) {
		float a = 0.3927 + 0.7854 * float(i);
		float r = (i & 1) == 0 ? wide : wide * 0.55;
		sum += textureLod(screen_tex, uv + vec2(cos(a) / aspect, sin(a)) * r, lod).rgb;
	}
	return sum / 10.0;
}

vec4 back(vec2 p, float wide) {
	vec2 uv = p / (vec2(1.7778, 1.0) * back_margin) + 0.5;
	vec4 sum = vec4(0.0);
	for (int i = 0; i < 6; i++) {
		float a = 1.0472 * float(i);
		vec4 c = textureLod(back_tex, uv + vec2(cos(a) * 0.5625, sin(a)) * wide, 1.0);
		sum += vec4(c.rgb * c.a, c.a);
	}
	return sum / 6.0;
}

void fragment() {
	vec2 p = (SCREEN_UV - 0.5) * vec2(aspect, 1.0);
	vec2 q = p - at;
	float cs = cos(turned);
	float sn = sin(turned);
	q = vec2(q.x * cs + q.y * sn, q.y * cs - q.x * sn);
	float r = length(q) / clear;
	float px = fwidth(r);
	vec3 col = vec3(0.0);
	// how light it is round him: what the scope's back is lit by
	vec3 around = textureLod(screen_tex, vec2(0.5, 0.35), 8.0).rgb;
	if (r < 1.02) {
		float rim = r * r * r;
		vec2 bowed = p * (1.0 + 0.035 * rim * r);
		vec2 part = p * 0.0055 * rim;
		float lod = 1.8 * smoothstep(0.78, 1.0, r);
		vec2 to_uv = vec2(1.0 / aspect, 1.0);
		col.r = textureLod(screen_tex, (bowed + part) * to_uv + 0.5, lod).r;
		col.g = textureLod(screen_tex, bowed * to_uv + 0.5, lod).g;
		col.b = textureLod(screen_tex, (bowed - part) * to_uv + 0.5, lod).b;
		col *= coating * (1.0 - 0.16 * smoothstep(0.55, 1.0, r));
		// light from a sun ahead, scattered in the tube: a veil over all of it,
		// and a bright sickle inside the rim on the far side
		float toward = dot(q / max(length(q), 0.0001), -sun_at);
		float sickle = smoothstep(0.80, 0.97, r) * smoothstep(0.25, 1.0, toward);
		col += vec3(1.0, 0.9, 0.72) * sun_in * (0.10 + 0.16 * (0.5 - 0.5 * toward * r) + 0.45 * sickle);
		// his eye off the line: the round patch of light the scope throws on it
		// slides away, and the rest of the picture is black
		float dark = smoothstep(pupil - 0.20, pupil + 0.02, length(q / clear - eye_off));
		col *= 1.0 - dark;
	}
	// the edge of the field, with the inside of the tube catching a little light
	float field = smoothstep(0.985 - px, 0.985 + px, r);
	float lip = smoothstep(0.985, 1.0, r) * (1.0 - smoothstep(1.0, 1.035, r));
	vec3 tube = around * lip * (0.05 + 0.10 * max(0.0, q.y / clear));
	col = mix(col, tube, field);
	if (r > 0.99) {
		vec3 far = soft(SCREEN_UV, 3.6, 0.03) * 0.72;
		// (its rim is nearer his eye than anything else he sees: softest)
		vec4 near = back(q, 0.007);
		vec3 lit = near.rgb * (around * 2.1 + 0.02);
		vec3 rest = far * (1.0 - near.a) + lit;
		col = mix(col, rest, smoothstep(1.0, 1.10, r));
	}
	// (and the corners of his eye darker yet)
	col *= 1.0 - 0.45 * smoothstep(0.45, 1.05, length(p));
	COLOR = vec4(col, 1.0);
}
