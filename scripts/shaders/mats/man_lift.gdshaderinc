
	if (man_lift > 0.0) {
		// (a stronger lift for the darkest cloth, so black kit becomes a dark
		// grey and an olive or a tan only a little lighter: his own colours,
		// lighter, never a glow)
		float m_far = smoothstep(25.0, 75.0, length(VERTEX)) * man_lift * unit_marks;
		vec3 m_up = ALBEDO * 1.7 + vec3(0.012);
		ALBEDO = mix(ALBEDO, min(m_up, max(ALBEDO, vec3(0.35))), m_far);
		if (man_key.r >= 0.0) {
			// his side's colour, laid on as a light would be: most on what
			// faces the sky, a little on his sides, keeping his own shading
			// (the key is scaled to his cloth's brightness, so a dark strap
			// stays darker than the jacket under it)
			float m_sky = clamp((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0, 1.0);
			float m_lum = dot(ALBEDO, vec3(0.3, 0.59, 0.11));
			vec3 m_keyed = man_key * (m_lum / max(dot(man_key, vec3(0.3, 0.59, 0.11)), 0.01));
			// (no channel far above his cloth's own: under a gold evening sky the
			// Coalition's blue shone as if lit from inside)
			m_keyed = min(m_keyed, vec3(m_lum * 1.8));
			ALBEDO = mix(ALBEDO, m_keyed, m_far * (0.4 + 0.5 * m_sky));
		}
	}
