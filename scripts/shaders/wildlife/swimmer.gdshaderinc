
shader_type spatial;
render_mode cull_disabled;

// Hares, rats, fish and dolphins: a modelled animal with its skin painted on
// (PaintedBeasts). A wave runs down whatever of it bends: a rat's tail, a
// fish's back half, a dolphin's flukes. Its corners' second UV says
//   x   how far each sways with it
//   y   which of the two fish that share the mesh it belongs to
uniform sampler2D skin : source_color, filter_linear_mipmap, repeat_disable;
// how many waves to the metre run down its body
uniform float wave = 8.0;
// how it shines: fur is rough, a dolphin wet, a fish silvered
uniform float rough = 0.9;
uniform float silver = 0.0;
// (the level of detail this material draws: the same at every one)
uniform int detail = 2;

void vertex() {
	float bend = sin(INSTANCE_CUSTOM.r * TAU - VERTEX.z * wave) * INSTANCE_CUSTOM.b * UV2.x;
	// (1 in the last place: it beats up and down, as a dolphin does)
	if (INSTANCE_CUSTOM.a > 0.5) {
		VERTEX.y += bend;
	} else {
		VERTEX.x += bend;
	}
	// a mackerel where it's the sea's fish (Wildlife.C_SEAFISH), else a perch:
	// the other is folded away
	float sea = int(INSTANCE_CUSTOM.g * 8.0 + 0.5) == 4 ? 1.0 : 0.0;
	if (abs(UV2.y - sea) > 0.5) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	// (the pictures are of animals in a studio's light: they're darker than that)
	ALBEDO = texture(skin, UV).rgb * 0.55;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.2, rough);
	METALLIC = silver;
	RIM = 0.35 * rough;
	RIM_TINT = 0.6;
}
