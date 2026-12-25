
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform float focus_d = 50.0;  // how far the camera stands from what it looks at
varying vec4 v_col;
varying float v_k;
varying vec2 v_lw;  // the streak's length behind the head, and the room left in front of it (in widths)

void vertex() {
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 span = MODEL_MATRIX[0].xyz;
	vec3 prm = MODEL_MATRIX[1].xyz;  // length lit, width, speed
	float total = length(span);
	float age = now - INSTANCE_CUSTOM.x;
	float run = prm.z * age;
	float head = min(total, run);
	float ignition = INSTANCE_CUSTOM.y;
	float tail = clamp(run - prm.x, min(ignition, total), total);
	// in the first frame or so it's drawn, back toward where it lit: what
	// the eye holds of a round leaving the gun (a fast one is already tens of
	// metres out by the first frame that shows it), but still capped, or it
	// reads as a beam
	bool leaving = age < 0.05;
	if (leaving) {
		tail = min(ignition, head);
	}
	vec3 cam = INV_VIEW_MATRIX[3].xyz;
	if (total > 0.05 && head > tail) {
		// never longer on the screen than MAX_PX: a round crossing the view
		// fast is a short comet, not a line drawn across half of it
		vec3 d0 = span / total;
		// a round coming at the camera: draw it only up to 2.5 m in front of
		// the lens (past that it's flown by), or its last stretch projects
		// across the whole view as a beam and the cap below can't see it
		float zh = -(VIEW_MATRIX * vec4(from + d0 * head, 1.0)).z;
		float zt = -(VIEW_MATRIX * vec4(from + d0 * tail, 1.0)).z;
		// (either end: a round flying away from a gun behind the camera has
		// its tail there)
		if (PROJECTION_MATRIX[3][3] < 0.5 && (zh < 2.5 || zt < 2.5)) {
			if (zh < 2.5 && zt < 2.5) {
				head = tail;  // (all of it by the camera: not drawn)
			} else if (zh < 2.5) {
				head = tail + (head - tail) * (zt - 2.5) / max(zt - zh, 1e-4);
			} else {
				tail = head - (head - tail) * (zh - 2.5) / max(zh - zt, 1e-4);
			}
		}
		vec4 ch = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(from + d0 * head, 1.0));
		vec4 ct = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(from + d0 * tail, 1.0));
		if (ch.w > 0.01 && ct.w > 0.01) {
			float lpx = length((ch.xy / ch.w - ct.xy / ct.w) * VIEWPORT_SIZE * 0.5);
			float max_px = (leaving ? 0.34 : 0.26) * VIEWPORT_SIZE.y;
			if (lpx > max_px) {
				tail = head - (head - tail) * max_px / lpx;
			}
		}
	}
	vec3 wp = cam + INV_VIEW_MATRIX[2].xyz;
	v_col = COLOR;
	v_k = 0.0;
	v_lw = vec2(1.0);
	if (age >= 0.0 && run > ignition && tail < total - 0.01 && total > 0.05) {
		vec3 dir = span / total;
		vec3 ph = from + dir * head;
		// never so thin that its line falls between pixels and breaks into dots,
		// however far off: it dims instead (any wider and it's a bolt of light
		// with a bar across its tip, not a round seen for an instant)
		float depth = PROJECTION_MATRIX[3][3] > 0.5 ? 1.0 : max(-(VIEW_MATRIX * vec4(ph, 1.0)).z, 0.1);
		float px = depth * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float w = max(prm.y, px * 1.7);
		v_k = clamp(prm.y / w, 0.5, 1.0);
		// a round that has flown on past the fight toward the camera fades out
		// before the foreground: drawn there it's a long bright line across the
		// bottom of the view that ends nowhere near any strike the eye can see
		// (only from the battle camera: through a man's or a gunner's own
		// eyes focus_d is 0 and nothing fades)
		if (focus_d > 0.0 && PROJECTION_MATRIX[3][3] < 0.5) {
			v_k *= smoothstep(0.35 * focus_d, 0.7 * focus_d, depth);
		}
		// from a little in front of the head (room for its glow) back to the
		// end of the tail
		float ahead = 2.5 * w;
		float len = head - tail;
		v_lw = vec2(len / w, ahead / w);
		vec3 p = ph + dir * mix(ahead, -len, UV.y);
		vec3 side = cross(dir, p - cam);
		float sl = length(side);
		side = sl > 1e-5 ? side / sl : INV_VIEW_MATRIX[0].xyz;
		// wide at the head, narrowing to the tail
		wp = p + side * (UV.x - 0.5) * w * mix(4.0, 2.0, UV.y);
	}
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
}

void fragment() {
	// a burning head, round, with a soft glow round it, and behind it the
	// streak the eye keeps of where it was a moment ago, thinning and dimming
	// to nothing: a comet, not a bar of light. Measured in widths, so the
	// head stays round however long the streak.
	float xw = (UV.x * 2.0 - 1.0) * mix(2.0, 1.0, UV.y);
	float yw = UV.y * (v_lw.x + v_lw.y) - v_lw.y;  // widths behind the head (in front of it: negative)
	float r2 = xw * xw + yw * yw;
	float t = clamp(yw / max(v_lw.x, 0.001), 0.0, 1.0);
	// (a hair-thin line, brightest just behind the head and gone by the tail;
	// the head barely wider than the line, with only a breath of glow: a big
	// ball on an even bar reads as a blaster bolt)
	float trail = exp(-xw * xw / 0.1) * (1.0 - t) * (1.0 - t) * (1.0 - t) * step(0.0, yw);
	float ball = exp(-r2 / 0.18);
	float glow = exp(-r2 / 1.5);
	vec3 c = v_col.rgb * (trail * 0.5 + ball + glow * 0.12) + vec3(1.0, 0.7, 0.4) * ball * ball * 0.2;
	ALBEDO = c * v_col.a * v_k;
	ALPHA = 1.0;
}
