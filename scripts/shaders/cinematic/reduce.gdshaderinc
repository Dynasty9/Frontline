
layout(local_size_x = 16, local_size_y = 16, local_size_z = 1) in;
layout(set = 0, binding = 1) uniform sampler2D bright_tex;
layout(set = 0, binding = 2, std430) restrict buffer Adapt {
	vec4 state;  // adapted log2 luminance: quick, long-term; seconds since primed; this frame's
} A;

shared float s_sum[256];
shared float s_w[256];

void main() {
	uint t = gl_LocalInvocationIndex;
	ivec2 qs = ivec2(P.size.zw);
	float sum = 0.0;
	float wsum = 0.0;
	for (int y = int(gl_LocalInvocationID.y); y < qs.y; y += 16) {
		for (int x = int(gl_LocalInvocationID.x); x < qs.x; x += 16) {
			vec2 d = (vec2(x, y) + 0.5) / vec2(qs) * 2.0 - 1.0;
			float w = exp(-dot(d, d) * 1.5);
			sum += texelFetch(bright_tex, ivec2(x, y), 0).a * w;
			wsum += w;
		}
	}
	s_sum[t] = sum;
	s_w[t] = wsum;
	memoryBarrierShared();
	barrier();
	for (uint s = 128u; s > 0u; s >>= 1u) {
		if (t < s) {
			s_sum[t] += s_sum[t + s];
			s_w[t] += s_w[t + s];
		}
		memoryBarrierShared();
		barrier();
	}
	if (t == 0u) {
		vec4 st = A.state;
		float avg = s_sum[0] / max(s_w[0], 1e-6);
		// In a room his eyes stay as they were outside, and the lift the room
		// gives them (Atmosphere.room_lift) is all that changes: left to run
		// down to the room's own level they darkened it for as long as he
		// stood there, and the daylight glared at him on the way out. One who
		// starts in a room has the daylight's usual level to go by.
		float room = max(P.rain.w, 0.0);
		// ...and as he comes out it takes in the daylight at once, so what he last
		// saw outside, or that usual level, can't leave it glaring for long.
		float fresh = max(-P.rain.w, 0.0);
		if (A.state.z < 2.0 && room > 0.5) {
			avg = -2.8;
			room = 0.0;
		} else {
			avg -= P.rain.z;
		}
		bool bad = !(abs(st.x) < 64.0) || !(abs(st.y) < 64.0);
		if (!(abs(avg) < 64.0)) {
			avg = bad ? 0.0 : st.x;
		}
		if (st.z <= 0.0 || bad) {
			st = vec4(avg, avg, 1e-3, avg);
		} else {
			float dt = clamp(P.tone.w, 0.0, 0.25) * (1.0 - room);
			float rate = (avg > st.x ? P.adapt.x : P.adapt.y) + fresh * 10.0;
			st.x += (avg - st.x) * (1.0 - exp(-dt * rate));
			// while the view settles (a battle drawing its first frames, a new
			// mood) the long-term level goes with it, so nothing pumps
			st.y = st.z < 2.0 ? st.x : st.y + (avg - st.y) * (1.0 - exp(-dt * (P.adapt.z + fresh * 6.0)));
			st.z = min(st.z + dt, 10.0);
			st.w = avg;
		}
		A.state = st;
	}
}
