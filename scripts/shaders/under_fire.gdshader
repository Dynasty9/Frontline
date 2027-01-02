shader_type canvas_item;
// What being under fire does to a man's own sight (UnderFire), in one pass
// over the picture:
//  shock  a shell burst close by: everything swims, blurs and doubles
//  press  rounds passing close: his sight narrows, the edges smeared and dark
//  low    badly wounded: the colour goes and the edges close in with his pulse
//  hurt   just hit: a red blink round the edges
//  blood, earth   what has landed on the glass
// The middle of the picture stays clear of all but shock: it's what he aims by.
// Each is 0 (none) to 1.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform sampler2D spatter : filter_linear_mipmap, repeat_enable; // (tools/vfx/lens_spatter.py)
uniform float shock = 0.0;
uniform float press = 0.0;
uniform float low = 0.0;
uniform float hurt = 0.0;
uniform float pulse = 0.0; // his heart: 1 on the beat
uniform float blood = 0.0;
uniform vec4 earth_a = vec4(0.0); // where a lump of it struck (xy, in the picture), how much, which part of the spatter
uniform vec4 earth_b = vec4(0.0);
uniform vec3 earth_col = vec3(0.3, 0.24, 0.17);
uniform float clock = 0.0;

// How much earth from one strike lies at uv: thick where it hit, a few specks further off.
float earth_at(vec2 uv, vec4 e) {
	if (e.z < 0.01) {
		return 0.0;
	}
	vec3 s = textureLod(spatter, uv + vec2(e.w, e.w * 1.7), 0.9).rgb;
	float off = length((uv - e.xy) * vec2(1.6, 1.0));
	float some = e.z * (1.15 - off * 1.35);
	float film = clamp(s.g * 3.0, 0.0, 1.0) * clamp(some, 0.0, 1.0) * 0.45;
	float grit = smoothstep(0.36, 0.8, s.g) * smoothstep(s.b, s.b + 0.15, some);
	return max(film, grit) * smoothstep(0.0, 0.35, e.z);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float out_from = length(c * vec2(1.2, 1.0));
	float edge = smoothstep(0.22, 0.72, out_from);
	float clear = smoothstep(0.07, 0.24, out_from);

	// blood lies in drops that bend what's behind them
	float wet = 0.0;
	float shine = 0.0;
	if (blood > 0.01) {
		vec3 s = textureLod(spatter, uv, 1.2).rgb;
		float shown = smoothstep(s.b, s.b + 0.14, blood * 1.14) * clear;
		wet = s.r * shown;
		vec2 px = vec2(1.5 / 1024.0, 1.5 / 576.0);
		vec2 slope = vec2(textureLod(spatter, uv + vec2(px.x, 0.0), 1.2).r, textureLod(spatter, uv + vec2(0.0, px.y), 1.2).r) - s.r;
		uv += slope * shown * 0.035;
		shine = smoothstep(0.08, 0.3, dot(slope, vec2(0.5, 0.9))) * shown;
	}

	// his eyes don't hold still: the second picture sits off to one side of
	// the first and drifts, sharp enough to read as a ghost, not more blur
	vec2 drift = (vec2(0.016, 0.004) + vec2(sin(clock * 2.3), cos(clock * 1.7)) * 0.008) * shock;
	float blur = shock * (0.2 + 0.8 * edge) * 4.0 + edge * (press * 2.6 + low * 1.6 + hurt * 2.2);
	vec3 col = textureLod(screen_tex, uv, blur).rgb;
	// (pinned, the edges run outward, as if rushing past him)
	vec2 rush = c * edge * (press * 0.035 + hurt * 0.05);
	if (press + hurt > 0.01) {
		col = (col + textureLod(screen_tex, uv - rush, blur).rgb + textureLod(screen_tex, uv - rush * 2.0, blur).rgb) / 3.0;
	}
	if (shock > 0.01) {
		col = mix(col, textureLod(screen_tex, uv + drift, blur * 0.35).rgb, 0.45 * smoothstep(0.0, 0.4, shock));
	}

	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(grey), clamp(shock * (0.15 + 0.35 * edge) + press * (0.08 + 0.4 * edge) + low * (0.3 + 0.4 * edge), 0.0, 0.9));
	float shut = shock * 0.35 + press * 0.62 + low * (0.5 + 0.22 * pulse) + hurt * 0.2;
	col *= 1.0 - edge * min(shut, 0.88);
	// (the red of his own blood behind his eyes: it takes the other colours out of the light, and adds none)
	float red = edge * clamp(hurt * 0.85 + low * (0.25 + 0.3 * pulse), 0.0, 0.9);
	col = mix(col, vec3(mix(col.r, grey, 0.4) * 0.72, grey * 0.13, grey * 0.1), red);

	float mud = max(earth_at(SCREEN_UV, earth_a), earth_at(SCREEN_UV, earth_b)) * mix(0.25, 1.0, clear);
	if (wet + mud > 0.004) {
		// (lit by what's in front of him: the whole view, blurred to almost nothing)
		float light = dot(textureLod(screen_tex, mix(SCREEN_UV, vec2(0.5, 0.35), 0.5), 7.0).rgb, vec3(0.333));
		vec3 through = col * exp(-wet * vec3(1.9, 7.5, 7.0));
		col = mix(col, through + vec3(0.2, 0.008, 0.005) * light * wet, smoothstep(0.02, 0.22, wet));
		col += vec3(1.0, 0.85, 0.8) * shine * light * 0.35;
		col = mix(col, earth_col * (0.12 + 0.95 * light), mud * 0.92);
	}
	COLOR = vec4(col, 1.0);
}
