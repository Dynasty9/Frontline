shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;
// Cord too thin for the screen: a parachute's lines, a flare's. A cord thinner
// than a pixel is caught by some pixels and missed by the next, and shows as a
// row of dots that crawls as it swings. So it's drawn never thinner than a
// pixel and a bit, and see-through by as much as it was widened: the same
// amount of cord, spread evenly along the line.
// For a cylinder standing along its own Y, stretched to length by its node; or,
// with `laid` its radius, for cord of any shape whose normals point out of it.
uniform float laid = 0.0; // (m)
uniform vec3 colour : source_color = vec3(0.8, 0.79, 0.74);
uniform float own_light = 0.0; // how much of its colour it shows whatever the light (1: all of it)
uniform float widest = 0.6; // half the least width it's drawn at (pixels)
varying flat float cover;

void vertex() {
	float thick = laid > 0.0 ? laid : length(VERTEX.xz) * length(MODEL_MATRIX[0].xyz);
	float depth = max(-(MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).z, 0.01);
	float pixel = 2.0 * depth / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float wider = max(1.0, widest * pixel / max(thick, 1e-5));
	if (laid > 0.0) {
		// (and lifted as it widens, or its lower half would be in the ground)
		VERTEX += (NORMAL + vec3(0.0, 1.5, 0.0)) * laid * (wider - 1.0);
	} else {
		VERTEX.xz *= wider;
	}
	// (not all the way: the eye picks out a line against the sky long after
	// it's too thin to see the width of)
	cover = pow(1.0 / wider, 0.8);
}

void fragment() {
	ALBEDO = colour * (1.0 - own_light);
	EMISSION = colour * own_light;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	ALPHA = cover;
}
