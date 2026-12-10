probe_fill = 1.0;
	probe_room = 0.0;
	if (probe_grid.z > 0.5) {
		float probe_m0;
		vec4 probe_sh;
		vec3 probe_lb;
		vec3 probe_n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float probe_leaf;
		vec4 probe_k = probe_light((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, probe_n, probe_m0, probe_sh, probe_lb, probe_leaf);
		probe_fill = probe_k.x;
		ALBEDO *= probe_canopy(probe_k.x, probe_leaf);
		probe_room = smoothstep(0.3, 0.12, probe_m0) * probe_mix.x;
		AO *= probe_k.x;
		EMISSION += ALBEDO * probe_k.yzw;
		// Specular occlusion: a reflection shows the sky only where the sky can be
		// seen in the direction it's reflected. Godot works it out itself, after the
		// battlefield's reflection probe has had its say (Jimenez et al. 2016, the
		// cone the sky is seen through against the reflection's cone), from AO (how
		// wide that cone is: the probes' share of sky is in it, above) and a bent
		// normal (which way it points): the probes' own, handed over in the
		// surface's tangent space. A reflection written straight into RADIANCE
		// would come before the reflection probe, which paints over it. So a hull
		// under the eaves, wet cobbles in an alley and a window across it mirror the
		// walls round them, not the bright sky over the roofs.
		{
			float probe_bl = length(probe_sh.xyz);
			vec3 probe_bw = probe_bl > 1e-4 ? probe_sh.xyz / probe_bl : probe_n;
			// (above the surface, and leaning back to its normal where the probes
			// see the sky nearly all round and their bent normal says little)
			probe_bw = normalize(mix(probe_bw, probe_n, clamp(probe_sh.w * 1.25 - 0.25, 0.0, 1.0)));
			probe_bw = normalize(probe_bw + probe_n * max(0.15 - dot(probe_bw, probe_n), 0.0));
			if (probe_grid.w > 0.5) {
				probe_bw = probe_n;  // (debug: the bent normal off)
			}
			vec3 probe_bv = (VIEW_MATRIX * vec4(probe_bw, 0.0)).xyz;
			BENT_NORMAL_MAP = vec3(dot(probe_bv, TANGENT), dot(probe_bv, BINORMAL), dot(probe_bv, NORMAL)) * 0.5 + 0.5;
		}
		if (probe_mix.z > 0.5) {
			// FL_DEBUG_PROBES_VIEW=1: the probes' own term on grey, the share of sky each
			// surface sees (grey) and the bounce it gets (colour, amplified); =2: the raw
			// heights block (one flat colour on flat ground); =3: the bent normal, the way
			// the sky it sees lies (x red, y green, z blue; open sky reads mid-grey)
			vec3 probe_w = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
			ALBEDO = vec3(0.0);
			EMISSION = vec3(probe_k.x) * 0.18 + probe_k.yzw * 0.8;
			if (probe_mix.z > 3.5) {
				// =4: the share of sky alone, brighter (light leaks show as bright seams)
				EMISSION = vec3(probe_k.x) * 0.3;
			} else if (probe_mix.z > 2.5) {
				vec3 probe_p = probe_w + normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz) * probe_grid.y * 0.6;
				vec2 probe_c = (probe_p.xz + probe_grid.x) / probe_grid.y;
				vec4 probe_b = probe_read(probe_c, 0.0, 2.0);
				float probe_l = (probe_p.y - ((probe_b.r * 65280.0 + probe_b.g * 255.0) * 0.05 - 200.0)) / probe_grid.y - 0.5;
				vec4 probe_a = probe_read(probe_c, clamp(floor(probe_l + 0.5), 0.0, 7.0), 0.0);
				vec3 probe_bent = clamp((probe_a.rgb * 2.0 - 1.0) / max(probe_a.a, 0.05), -1.0, 1.0);
				EMISSION = clamp(probe_bent * 0.8 + 0.5, 0.0, 1.0) * 0.3;
			} else if (probe_mix.z > 1.5) {
				EMISSION = probe_read((probe_w.xz + probe_grid.x) / probe_grid.y, 0.0, 2.0).rgb * 0.3;
			}
		}
	}
