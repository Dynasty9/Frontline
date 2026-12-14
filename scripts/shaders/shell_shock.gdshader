shader_type canvas_item;
// A man stunned by a shell bursting close to him (CommanderView.blast_near):
// for a few seconds his sight swims and blurs, worst at its edges, the colour
// drains out of it and the edges darken, and he sees a little double.
// `amount` 0 (clear) .. 1 (just hit).
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float amount = 0.0;
uniform float clock = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	float edge = smoothstep(0.15, 0.75, length(c) * 1.45);
	// (his eyes don't hold still: the doubled picture drifts)
	// (his eyes don't hold still: the second picture sits off to one side of
	// the first and drifts, sharp enough to read as a ghost, not more blur)
	vec2 drift = (vec2(0.016, 0.004) + vec2(sin(clock * 2.3), cos(clock * 1.7)) * 0.008) * amount;
	float blur = amount * (0.2 + 0.8 * edge) * 4.0;
	vec3 col = textureLod(screen_tex, uv, blur).rgb;
	col = mix(col, textureLod(screen_tex, uv + drift, blur * 0.35).rgb, 0.45 * smoothstep(0.0, 0.4, amount));
	float grey = dot(col, vec3(0.299, 0.587, 0.114));
	col = mix(col, vec3(grey), amount * (0.3 + 0.5 * edge));
	col *= 1.0 - amount * edge * 0.6;
	COLOR = vec4(col, 1.0);
}
