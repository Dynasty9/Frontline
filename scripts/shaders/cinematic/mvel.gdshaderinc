
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D vel_tex;
layout(set = 0, binding = 2) uniform sampler2D depth_tex;
layout(rgba16f, set = 0, binding = 3) uniform restrict writeonly image2D mvel_img;

// the engine's velocity buffer holds where each pixel was last frame less where
// it is now, in uv: turned round, the move since last frame (measured: on still
// ground while the camera pans, -velocity matches the camera's reprojection)
const float VELOCITY_SCALE = -1.0;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	if (p.x >= int(P.size.x) || p.y >= int(P.size.y)) {
		return;
	}
	vec2 uv = (vec2(p) + 0.5) / P.size.xy;
	float d = texelFetch(depth_tex, p, 0).r;
	bool sky = d <= 1e-7;
	vec4 v = M.inv_proj * vec4(uv * 2.0 - 1.0, sky ? 1e-6 : d, 1.0);
	vec3 view = v.xyz / v.w;
	// where this point was on screen last frame, had only the camera moved
	vec4 was = M.prev_vp * (M.cam * vec4(view, 1.0));
	vec2 cam = uv - (was.xy / max(was.w, 1e-6) * 0.5 + 0.5);
	// the engine's movement is the camera's and the thing's own together
	vec2 raw = texelFetch(vel_tex, p, 0).xy;
	vec2 moved = raw * VELOCITY_SCALE;
	vec2 own = sky ? vec2(0.0) : moved - cam;
	// With FSR 2 (Ultra's and Cinematic's upscaler) the engine draws velocities in a pass of
	// their own for the things that move, and clears the rest of the buffer to
	// (-1, -1): "nothing of its own here, only the camera moved". Read as a
	// velocity that is the whole screen's diagonal every frame (~2200 px at
	// 1080p), which smeared every still house and field. Such a pixel has no
	// movement of its own; real ones keep theirs.
	if (all(lessThan(abs(raw + 1.0), vec2(1e-3)))) {
		own = vec2(0.0);
	}
	// Nothing is smeared further than it went across the picture: what travels
	// with the camera (the cab round a driver, the car a camera follows) has the
	// camera's whole movement as its own, and stands still in front of the eye.
	vec2 seen = own + cam;
	own *= min(1.0, length(seen) / max(length(own), 1e-6));
	vec2 b = mix(own, seen, M.info.y) * M.info.x * P.size.xy * 0.5;
	if (P.film.w > 6.5) {
		// debug view 7: red the engine's movement less the camera's (~0 on still ground), green plus it
		b = vec2(length(moved - cam), length(moved + cam)) * P.size.y;
	}
	float l = length(b);
	if (l > M.info.z) {
		b *= M.info.z / l;
	}
	if (any(isnan(b)) || any(isinf(b))) {
		b = vec2(0.0);
	}
	imageStore(mvel_img, p, vec4(b, -view.z, 0.0));
}
