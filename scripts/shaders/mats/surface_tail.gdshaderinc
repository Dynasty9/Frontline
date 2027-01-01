#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
// (paving: the grit and dust round the buildings, the ground's wear map's
// green and blue: Mats.set_ground_wear. Not in the browser, where the
// texture units are all spoken for.)
uniform sampler2D ground_wear : hint_default_black, filter_linear, repeat_disable;
#endif
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec3 pofs = vec3(0.0);
// A vehicle's own snow (VehicleSnow.tick): how much it carries (a parked or
// wrecked hull all of it, one on the move far less), a seed so no two match
// (the fraction) and how long its engine has run (the whole part, in quarters
// of VehicleSnow.ENGINE_WARM), and where its warm engine deck lies (x, z in the
// hull's frame). A burning structure's carry falls as its fire melts the snow
// off it (Structure.melt_snow).
instance uniform vec4 snow_k = vec4(1.0, 0.0, 10000.0, 10000.0);
// (declared after tint, pofs and snow_k: see Mats.INSTANCE_SLOTS)
instance uniform float armour_section = -1.0;
// MAN_LIFT_UNIFORMS
// CLOUD_SHADOW

varying vec3 tp;
varying vec3 tn;
#ifndef MATS_LEAN
varying vec3 wpos;
#endif
varying vec3 seed;
varying float ground_y;
#ifndef MATS_LEAN
varying mat3 vehicle_normal_basis;
#endif

// STREET_SURFACE
// RAIN_DROPS
float h12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
// Value noise with one feature per unit, read from a mipmapped tileable
// texture: the GPU filters it, so fine detail averages out with distance
// instead of aliasing and crawling as the camera moves.
float tnoise(vec2 p) { return (texture(noise_tex, p * 0.0625).r - 0.467) * 1.103 + 0.5; }  // matched to the old procedural noise's spread
float tfbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * tnoise(p); p = p * 2.03 + 17.1; a *= 0.5; } return v; }
// Where on a street a point of the asphalt or the paint laid over it is, from
// the marks in its UVs (Decor.STREET_MARK): how far it is from the nearest
// kerb in metres, and how much it lies in a wheel path (`wheel`). The streets
// run on the world's axes, 2.9 m a lane, a main one with a 2.2 m parking lane
// down each side, and their kerbs turn the corners on a 1.6 m radius (TownGen).
// (On a street with no parking lanes the wheel path by the kerb is under the
// ploughed bank, so it has none to carry across: `wide`.)
float street_wheel(float across, float wide, float ahead, float behind) {
	float lane = abs(across) / 2.9 - 0.5;
	float path = 1.0 - smoothstep(0.03, 0.12, abs(abs(lane) - 0.27));
	return path * (lane > 0.0 ? wide : 1.0) * max(ahead, behind);
}
float street_plough(vec2 mark, vec3 wp, out float wheel) {
	wheel = 0.0;
	if (mark.x < -32.0) { return length(mark + 64.0) - 1.6; }
	if (mark.y < -32.0) { return mark.y + 64.0; }
	vec2 band = floor((mark + 16.0) / 32.0);
	if (band.x < 1.0) { return 100.0; }
	vec2 p = mark - band * 32.0;
	int arms = int(band.x) - 1;
	int wide = int(band.y) - 1;
	vec2 half_size = vec2(2.9) + 2.2 * vec2(float(wide & 1), float((wide >> 1) & 1));
	vec4 arm = vec4(float(arms & 1), float((arms >> 1) & 1), float((arms >> 2) & 1), float((arms >> 3) & 1));  // +x, -x, +z, -z
	// (a street's wheel paths run straight on across to the arm opposite, and
	// give out in the middle, where the traffic turns, if there is none)
	vec2 ahead = smoothstep(vec2(-2.2), vec2(0.4), p);
	vec2 behind = smoothstep(vec2(-2.2), vec2(0.4), -p);
	wheel = max(street_wheel(p.y, float((wide >> 1) & 1), ahead.x * arm.x, behind.x * arm.y), street_wheel(p.x, float(wide & 1), ahead.y * arm.z, behind.y * arm.w));
	// (where they cross and turn they churn one another to an even slush)
	vec2 in_from = half_size - abs(p);
	float churn = smoothstep(0.0, 1.8, min(in_from.x, in_from.y)) * smoothstep(0.15, 0.5, tnoise(wp.xz * 1.1 + 9.4));
	wheel = mix(wheel, 0.3 + 0.35 * tnoise(wp.xz * 2.3 + 2.2), churn * 0.8);
	// a kerb along each side no street runs off, and round the corners between two
	vec2 far = half_size - p;
	vec2 near = half_size + p;
	float kerb = min(min(far.x + arm.x * 100.0, near.x + arm.y * 100.0), min(far.y + arm.z * 100.0, near.y + arm.w * 100.0));
	vec2 side = vec2(p.x > 0.0 ? arm.x : arm.y, p.y > 0.0 ? arm.z : arm.w);
	if (side.x * side.y > 0.5) { kerb = min(kerb, length(half_size + 1.6 - abs(p)) - 1.6); }
	return kerb;
}
// How much of a feature `period` units across survives at this pixel
// footprint: 1 when it spans 5+ pixels, 0 when it's under 1.5.
float keep(float period, float px) { return smoothstep(1.5, 5.0, period / max(px, 1e-5)); }
// What the years do to a house wall (the "masonry" surfaces): x how damp it is
// from the ground up, y the line of salts the damp leaves where it dries, z
// inside a patch of newer render (`patched` its hairline round the edge), w
// which patch (0..1). `pos` is in the world, `up` its height above the ground,
// `lw` and `px` the height and length a pixel spans. All of it is the wall's
// place in the world, so every peer draws the same house the same way.
vec4 wall_wear(vec3 pos, vec3 an, float up, float lw, float px, out float patched) {
	float along = an.x > an.z ? pos.z : pos.x;
	// Water wicks up out of the ground into brick and render to a tide line
	// that wanders along the wall (higher where the ground under it holds the
	// wet), its edge ragged by a hand's breadth either way, dark below it and
	// blotchy, and where it dries the salts it carried up bloom pale along it.
	float tide = mix(0.35, 1.1, smoothstep(0.25, 0.8, tnoise(vec2(along * 0.31, 3.7))))
		+ (tnoise(vec2(along * 2.3, up * 1.1 + 7.1)) - 0.5) * 0.16;
	float damp = (1.0 - smoothstep(tide - 0.12 - lw, tide + lw, up)) * (0.5 + 0.5 * smoothstep(0.3, 0.7, tnoise(vec2(along, up) * 2.7 + 1.7)));
	float salt = (1.0 - smoothstep(0.0, 0.06 + lw * 1.5, abs(up - tide - 0.03))) * smoothstep(0.35, 0.75, tnoise(vec2(along * 4.0, up * 6.0) + 4.2));
	// Render that blew or was shot off has been made good in patches a metre
	// or so across, one in a few panels of wall: squarish, as a plasterer cuts
	// back to sound render, with a hairline where the new meets the old.
	vec2 cs = vec2(1.9, 1.3);
	vec2 q = vec2(along, pos.y) / cs;
	q.x += floor(q.y) * 0.37;
	vec2 cell = floor(q);
	float pick = h12(cell + 13.7);
	float inside = 0.0;
	patched = 0.0;
	if (pick < 0.24) {
		vec2 a = vec2(h12(cell + 2.3), h12(cell + 5.9)) * 0.3 + 0.08;
		vec2 b = 1.0 - vec2(h12(cell + 8.1), h12(cell + 1.3)) * 0.3 - 0.08;
		vec2 rag = vec2(tnoise(vec2(along, pos.y) * 5.0 + 3.0), tnoise(vec2(along, pos.y) * 5.0 + 9.0)) - 0.5;
		vec2 g = fract(q) + rag * 0.045 / cs;
		vec2 d = min(g - a, b - g) * cs;  // (metres in from its nearest edges)
		float e = min(d.x, d.y);
		float aa = px * 1.2 + 0.002;
		inside = smoothstep(-aa, aa, e);
		patched = 1.0 - smoothstep(0.002 + aa, 0.006 + aa * 2.0, abs(e));
	}
	return vec4(damp, salt, inside, pick / 0.24);
}
// CAMO_PRINT

// The distance from `q` to the box from `lo` to `hi` (negative inside).
float box_distance(vec2 q, vec2 lo, vec2 hi) {
	vec2 e = abs(q - (lo + hi) * 0.5) - (hi - lo) * 0.5;
	return length(max(e, vec2(0.0))) + min(max(e.x, e.y), 0.0);
}

// A stencilled character as the army's tactical stencil cuts it (the
// proportions of VehicleMarkings.LETTERING "tactical"): heavy square bars
// inside a cell 0.56 wide and 1 tall (`q` from its bottom left corner), each
// upright stopped short of the top and bottom bars by the strip of card the
// stencil's bridges leave, the middle joins whole. Which bars, a bit each in
// `mask`: top 1, upper right 2, lower right 4, bottom 8, lower left 16,
// upper left 32, middle 64, and 128 a 1 (the centre upright and its flag).
// The distance to the nearest bar, in the cell's units.
float stencil_figure(vec2 q, int mask) {
	const float W = 0.56;
	const float S = 0.17;
	const float B = 0.035;
	float top = (mask & 1) != 0 ? 1.0 - S - B : 1.0;
	float bottom = (mask & 8) != 0 ? S + B : 0.0;
	float d = 1000.0;
	if ((mask & 1) != 0) { d = min(d, box_distance(q, vec2(0.0, 1.0 - S), vec2(W, 1.0))); }
	if ((mask & 8) != 0) { d = min(d, box_distance(q, vec2(0.0, 0.0), vec2(W, S))); }
	if ((mask & 64) != 0) { d = min(d, box_distance(q, vec2(0.0, 0.5 - S * 0.5), vec2(W, 0.5 + S * 0.5))); }
	if ((mask & 32) != 0) { d = min(d, box_distance(q, vec2(0.0, 0.5), vec2(S, top))); }
	if ((mask & 2) != 0) { d = min(d, box_distance(q, vec2(W - S, 0.5), vec2(W, top))); }
	if ((mask & 16) != 0) { d = min(d, box_distance(q, vec2(0.0, bottom), vec2(S, 0.5))); }
	if ((mask & 4) != 0) { d = min(d, box_distance(q, vec2(W - S, bottom), vec2(W, 0.5))); }
	if ((mask & 128) != 0) {
		d = min(d, box_distance(q, vec2(W * 0.5 - S * 0.5, 0.0), vec2(W * 0.5 + S * 0.5, 1.0)));
		// (its flag, a bar down from the top to the left)
		vec2 fa = vec2(W * 0.5, 1.0 - S * 0.5);
		vec2 fb = vec2(W * 0.12 + S * 0.5, 0.72);
		vec2 fd = fb - fa;
		d = min(d, length(q - fa - fd * clamp(dot(q - fa, fd) / dot(fd, fd), 0.0, 1.0)) - S * 0.5);
	}
	return d;
}

// A forward helipad's pad number (1 to 4), in the pad's own frame, metres
// from its middle: 1 under the paint, 0 off it, `aa` a pixel's width. A
// stencilled "P" and the figure, 1 m tall, between the circle and the +z
// edge, reading from that edge (the characters 0.76 m apart, as the stencil
// spaces them).
float pad_number(vec2 p, float aa, float number) {
	int figure = number < 1.5 ? 128 : (number < 2.5 ? 91 : (number < 3.5 ? 79 : 102));
	float d = min(stencil_figure(vec2(p.x + 0.66, 4.8 - p.y), 115), stencil_figure(vec2(p.x - 0.1, 4.8 - p.y), figure));
	return 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
}

// And its markings: the circle's line 0.34 m wide on a 6.8 m circle, the H
// 3.2 m tall and 2 m across in 0.42 m strokes, its legs along z, and with
// `with_number` set its number (pad_number) as well.
float pad_mark(vec2 p, float aa, float number, float with_number) {
	float ring = abs(length(p) - 3.4) - 0.17;
	vec2 q = abs(p);
	float legs = max(abs(q.x - 0.79) - 0.21, q.y - 1.6);
	float bar = max(q.x - 0.79, q.y - 0.21);
	float d = min(ring, min(legs, bar));
	float mark = 1.0 - smoothstep(-aa * 0.5, aa * 0.5, d);
	return with_number > 0.5 ? max(mark, pad_number(p, aa, number)) : mark;
}

// The atlas contains the hull and the rotating turret in their own local frames.
vec3 armour_slice(vec2 xy, float z) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec3(0.0);
#else
	vec2 tile = vec2(mod(z,16.0),floor(z/16.0)+armour_section*16.0);
	return texture(armour_field,(tile*vec2(128.0,64.0)+xy*vec2(127.0,63.0)+0.5)/2048.0).rgb;
#endif
}

// Worn armour's patina (Compatibility: the shared noise; see the uniforms).
float armour_wear(vec2 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return texture(noise_tex, uv).r;
#else
	return texture(wear_tex, uv).r;
#endif
}

// A photograph's relief: normal (rgb) and roughness (a); flat on Compatibility.
vec4 photo_relief(vec2 uv) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	return vec4(0.5, 0.5, 1.0, 0.85);
#else
	return texture(photo_surface, uv);
#endif
}

#ifdef PROBE_LIGHT
// Is this point a pane in the wall of a house he's in or beside (the probes'
// rooms, LightProbes.light_rooms)? The panes stand 0.1 m out from the wall's
// middle line, so a mirror or a television in the room isn't one.
bool in_house_wall(vec3 p, vec4 room, vec4 at) {
	vec2 q = p.xz - room.xy;
	vec2 over = abs(vec2(at.x * q.x - at.y * q.y, at.y * q.x + at.x * q.y)) - room.zw;
	float o = max(over.x, over.y);
	return room.z > 0.0 && o > -0.1 && o < 0.3 && p.y > at.z && p.y < at.w;
}
#ifdef PANE_FADE
// How much of a pane's painted room is left, `off` metres from his eyes: all
// of it where a house first counts as near (LightProbes.ROOMS_NEAR), none by
// the time he can look in (GlassSheen has the same two distances).
float pane_painted(float off) {
	return smoothstep(5.0, 11.0, off);
}
#endif
#endif

void vertex() {
#ifdef MATS_LEAN
	vec3 wpos;
	mat3 vehicle_normal_basis;
#endif
	// (only a vehicle's own surface relief reads it: the inverse is skipped for
	// every other wall, roof and crate that draws with this shader)
	vehicle_normal_basis = vehicle_surface ? transpose(inverse(mat3(MODELVIEW_MATRIX))) : mat3(1.0);
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	ground_y = 0.0;
	if (terrain_bound && !local_space && grime > 0.0) {
		ground_y = terrain_height(crater_tex, (wpos.xz + crater_half) / (crater_half * 2.0));
	}
	if (vehicle_surface) {
		// (a vehicle is never on the ground map: it carries its own frame. For
		// one, ground_y is how high this part's pivot sits on the model instead:
		// its vertex colours' alpha (Mats._lift_groups), or pofs for a part
		// merged as a node.)
		ground_y = (1.0 - COLOR.a) * 2.55 + pofs.y;
	}
	// Moving through the world must not change camouflage or wear.
	seed = (vehicle_surface || local_space) ? vec3(0.0) : MODEL_MATRIX[3].xyz;
	if (local_space) {
		tp = VERTEX + pofs;
		tn = NORMAL;
	} else {
		tp = wpos;
		tn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	}
#ifdef PROBE_LIGHT
	// The glass is solid: a painted room on its outside (WindowRooms), a flat
	// sheet from within. Close to a house in person that hides the real room
	// and whoever is in it, and the street from inside, so its panes fold up
	// to a point. By night a lit one keeps its lamplight on the street side.
	// The painted side goes a few pixels at a time as he walks up (PANE_FADE,
	// in fragment()), all but its shadow: the daylight is in the room by then.
	bool pane_gone = true;
#ifdef PANE_FADE
	pane_gone = UV.y < 16.0 || IN_SHADOW_PASS;
#endif
	if (pane_gone && interior_rooms && !vehicle_surface && (lit <= 0.0 || window_glow < 0.05 || UV.y < 16.0)) {
		if (in_house_wall(wpos, probe_room_a, probe_room_a_at)) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(probe_room_a.x, probe_room_a_at.z, probe_room_a.y, 1.0)).xyz;
		} else if (in_house_wall(wpos, probe_room_b, probe_room_b_at)) {
			VERTEX = (inverse(MODEL_MATRIX) * vec4(probe_room_b.x, probe_room_b_at.z, probe_room_b.y, 1.0)).xyz;
		}
	}
#endif
}

void fragment() {
#ifdef MATS_LEAN
	vec3 wpos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	mat3 vehicle_normal_basis = vehicle_surface ? transpose(inverse(mat3(VIEW_MATRIX * MODEL_MATRIX))) : mat3(1.0);
#endif
	#if defined(PANE_FADE) && defined(PROBE_LIGHT)
	if (!IN_SHADOW_PASS && UV.y >= 16.0 && (lit <= 0.0 || window_glow < 0.05) && (in_house_wall(wpos, probe_room_a, probe_room_a_at) || in_house_wall(wpos, probe_room_b, probe_room_b_at))) {
		// (a pattern that moves on each frame, for the eye to blend)
		vec2 pane_px = floor(FRAGCOORD.xy) + 5.588238 * floor(mod(TIME * 60.0, 64.0));
		if (pane_painted(length(wpos - CAMERA_POSITION_WORLD)) <= fract(52.9829189 * fract(dot(pane_px, vec2(0.06711056, 0.00583715))))) { discard; }
	}
	#endif
	#ifdef CRATER_CUT
	// (paving only, Mats.cut_shader: the hole a crater or trench leaves in it)
	if (crater_cut) {
		vec2 cuv = (wpos.xz + crater_half) / (crater_half * 2.0);
		if (terrain_height(crater_tex, cuv) - terrain_geology(crater_tex, cuv) < -0.07 || texture(trench_tex, cuv).r > 0.5) {
			discard;
		}
	}
	#endif
	vec3 an = abs(tn);
	// (by the rounded shading normal, a trunk's face got its bark from the
	// wrong side, smeared across it in bands)
	if (faceted) { an = abs(normalize(cross(dFdx(wpos), dFdy(wpos)) + vec3(0.0, 1e-9, 0.0))); }
	// A vehicle's height above where it stands, in its own frame, so its dust
	// and mud ride with it and keep their line however the hull pitches and
	// rolls: the part's own height on its pivot plus how high that pivot sits
	// on the model (ground_y, for a vehicle: zero for the hull). A pivot under
	// a metre is running gear turning on its axle (x): its mud is measured out
	// from the axle, the rim and tread as low as the ground and the hub higher,
	// the same all the way round as the wheel turns.
	vec3 part = tp - pofs;
	float above = (ground_y > 0.0 && ground_y < 1.0) ? ground_y - length(part.yz) : ground_y + part.y;
	vec2 uv;
	if (an.y > an.x && an.y > an.z) { uv = tp.xz; }
	else if (an.x > an.z) { uv = vec2(tp.z, tp.y); }
	else { uv = vec2(tp.x, tp.y); }
	// World-space patterns must stay fixed when scenery moves into a spatial batch.
	vec2 off = local_space ? vec2(h12(seed.xz * 0.37), h12(seed.zx * 0.71)) * 37.0 : vec2(0.0);
	uv *= scale;
	if (grain_horizontal) { uv = uv.yx; }
	// (a sheet roof's ridges run down its slope, whichever way it faces)
	if (ridged_sheet && an.y > an.x && an.y > an.z && an.x > an.z) { uv = uv.yx; }
	// pattern units per pixel here (how fine a detail can still be drawn)
	vec2 fw = fwidth(uv);
	float px = max(fw.x, fw.y);
	// thresholds on filtered noise soften with distance rather than flicker
	float sw = clamp(px * 1.5, 0.0, 0.3);
	vec3 col = col_a;
	float h = 0.5;
	float r = rough;
	float m = metal;
	float street_tar = 0.0;
	float paint_worn = 0.0;
	float kit_chip = 0.0;  // where paint (pattern 7) is chipped through
	float film = 1.0;  // an oil stain's thickness here (OIL): what of it covers the road
	vec2 surf_uv = uv + off * 0.03;  // where a photographed surface's relief is read (a ruin's broken brick remaps it)
	float bed_rough = matte;  // (and no smoother than this: a broken bed has no sheen)
	if (pattern == 1 || pattern == 2) {
		// brick (pattern 2 = plaster with chipped areas showing brick: laid as
		// a brick wall's photograph lays its own, 14 courses to the metre and
		// the joint 12 mm up, RuinWalls.BRICK_BED, so where plaster has come
		// off a wall whose broken top is that brick the courses run on into it)
		vec2 bs = pattern == 2 ? vec2(0.2, 1.0 / 14.0) : vec2(0.25, 0.085);
		float kb = keep(bs.y, px);
		vec2 q = (pattern == 2 ? uv - vec2(0.0, 0.012) : uv) / bs;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float mx = smoothstep(0.0, 0.05, f.x) * smoothstep(1.0, 0.95, f.x);
		float my = smoothstep(0.0, 0.14, f.y) * smoothstep(1.0, 0.86, f.y);
		float b = mix(0.8, mx * my, kb);
		float rb = mix(0.5, h12(cell + off), kb);
		vec3 bc = (pattern == 1 ? mix(col_a, col_c, rb) : mix(col_c, col_c * 0.75, rb)) * (0.85 + 0.3 * tnoise(uv * 41.0));
		vec3 mortar = (pattern == 1 ? col_b : col_b * 0.9) * (0.9 + 0.2 * tnoise(uv * 27.0));
		vec3 brick = mix(mortar, bc, b);
		float bh = b * 0.7 + tnoise(uv * 35.0) * 0.15;
		if (pattern == 2 && brick_photo) {
			// (the brick wall's own photograph, laid where it lays it, so
			// what the plaster shows is the brick of a broken top over it)
			vec3 bp = texture(stone_texture, uv).rgb;
			brick = bp * col_c / max(photo_mean, vec3(0.01));
			bh = 0.35 + 0.5 * smoothstep(0.1, 0.3, dot(bp, vec3(0.333)));
		}
		if (pattern == 1) {
			col = brick; h = bh;
		} else {
			float n = tfbm(uv * 0.9 + off);
			float chip = smoothstep(0.69 - sw, 0.72 + sw, n + plaster_loss + (1.0 - smoothstep(0.0, 1.2, wpos.y - ground_y)) * 0.06);
			float lip = 0.0;
			float lip_shade = 0.0;
			float smoke = 0.0;
			if (plaster_loss > 0.0) {
				// Ruined linings: broad flakes with smaller broken chips along their edge.
				// Keep the intact finish and the brick/mortar construction untouched.
				// Where the fire and the water did most (under the break, round
				// the windows, into the corners) the wall says in its vertex
				// colours' alpha (RuinWalls.build_lining): 1 left alone. How
				// black the smoke left it is in their colour, the paint darkened.
				vec2 edge_uv = uv + vec2(tnoise(uv * 1.7 + off), tnoise(uv * 2.1 + off + 9.2)) * 0.18;
				float flakes = (tnoise(edge_uv * 5.7 + off) - 0.5) * 0.18;
				float chips = (tnoise(edge_uv * 19.3 + off + 4.7) - 0.5) * 0.065 * keep(0.052, px);
				float worse = use_vcolor ? (1.0 - COLOR.a) * 0.42 : 0.0;
				// (and the masonry it fell off as black: the paint's own light
				// is about the same whatever its colour, so the colour's light
				// says how much of it the smoke left)
				vec3 given_v = tint.rgb * (use_vcolor ? COLOR.rgb * vcolor_k : vec3(1.0));
				smoke = use_vcolor ? 1.0 - clamp(dot(given_v, vec3(0.333)) / 0.92, 0.0, 1.0) : 0.0;
				float loss = n + plaster_loss + worse + flakes + chips + (1.0 - smoothstep(0.0, 1.2, wpos.y - ground_y)) * 0.06;
				// Let the upper lining peel back in uneven tongues below the exposed courses.
				float peel_height = 1.78 + (tnoise(edge_uv * 2.7 + off + 6.4) - 0.5) * 0.7;
				loss = max(loss, 0.705 + (wpos.y - ground_y - peel_height) * 0.55 + flakes + chips);
				float edge_width = mix(0.006, 0.018, tnoise(edge_uv * 3.1 + off + 17.0));
				float edge_aa = max(fwidth(loss) * 0.7, 0.001);
				chip = smoothstep(0.705 - edge_width - edge_aa, 0.705 + edge_width + edge_aa, loss);
				// (the plaster's broken edge stands a few millimetres proud of
				// the brick: a pale ridge where its thickness catches the light,
				// and on the brick a thin line of its shadow; a band of the
				// loss's own measure, about 6 mm wide at the wall)
				float per_m = max(fwidth(loss) / max(px, 0.0004), 0.5);
				float band = per_m * 0.008;
				lip = smoothstep(0.705 - edge_width - band * 1.6, 0.705 - edge_width, loss) * (1.0 - chip) * keep(0.004, px);
				lip_shade = (1.0 - smoothstep(0.705 + edge_width, 0.705 + edge_width + band, loss)) * chip * keep(0.004, px);
			}
			vec3 pl = texture(photo_color, uv * 0.5).rgb * col_a * 1.8;
			float streak = tfbm(vec2(uv.x * 3.0, uv.y * 0.35) + off);
			pl = mix(pl, col_d, smoothstep(0.5, 0.8, streak) * 0.45);
			// (soot lies patchy and streaked, never one flat black)
			pl *= 1.0 + smoke * ((tnoise(vec2(uv.x * 1.6, uv.y * 0.9) + off + 3.1) - 0.5) * 1.3 + (tnoise(vec2(uv.x * 7.0, uv.y * 2.5) + 9.4) - 0.5) * 0.5);
			// (the brick is brick whatever was painted over it: the part's
			// tint is the paint's, so it's taken back out of the brick)
			vec3 given = tint.rgb * (use_vcolor ? COLOR.rgb * vcolor_k : vec3(1.0));
			// (and soot greys the paint as it darkens it: a charcoal, whatever
			// colour was under it; the part's tint, the paint's, taken back
			// out where it lies)
			vec3 tinted = pl * given;
			pl = mix(pl, vec3(dot(tinted, vec3(0.333))) * vec3(0.97, 0.94, 0.9) / max(given, vec3(0.05)), clamp(smoke * 1.6, 0.0, 1.0));
			col = mix(pl * (1.0 + lip * 0.32), brick / max(given, vec3(0.05)) * (1.0 - lip_shade * 0.55) * mix(vec3(1.0), vec3(0.2, 0.18, 0.16), smoke), chip);
			h = mix(0.9 + tnoise(uv * 18.0) * 0.1 + lip * 0.1, bh * 0.6 - lip_shade * 0.2, chip);
			r = mix(rough, 0.95, chip);
		}
	} else if (pattern == 18) {
		col = street_surface(photo_color, noise_tex, wpos.xz, street_tar);
		h = 0.5;
	} else if (pattern == 23) {
		// Wet-pour safety surfacing: a top coat of rubber granules a few
		// millimetres across, set in a binder over a base of black crumb,
		// trowelled in bays a few metres across. Close to, the coat is a
		// speckle of granules each its own shade, darker and paler ones mixed
		// in: a value a cell, a few centimetres across, faded to the average
		// as the cells near a pixel's size (so it holds one tone with
		// distance). Over it the years: the sun's fading, a little more in
		// some places than others (the dirt is in the vertex colours, where
		// feet and wind took it), and where rain stood and dried, a
		// darker skin of silt inside a paler tide line; the bays' joints are
		// straight, slightly darker lines.
		float grain = mix(0.5, tnoise(uv * 140.0), keep(0.007, px));
		vec2 cell_uv = uv * 36.0;
		float cell = h12(floor(cell_uv) + 17.0);
		float k_cell = smoothstep(0.8, 1.8, (1.0 / 36.0) / max(px, 1e-5));
		float speck = mix(0.5, cell, k_cell);
		col = col_a * (0.86 + 0.28 * grain);
		col *= 1.0 + (speck - 0.5) * 0.36;
		col = mix(col, col_b, step(0.88, cell) * k_cell * 0.45 + 0.12 * 0.45 * (1.0 - k_cell));
		col *= 1.0 - (step(cell, 0.08) * k_cell + 0.08 * (1.0 - k_cell)) * 0.35;
		float faded = smoothstep(0.35, 0.75, tfbm(uv * 0.3 + off));
		col = mix(col, col * 1.28 + vec3(0.03), faded * 0.35);
		// (dried puddles: where the ground's own dip holds water, a skin of
		// silt, and round it the tide line, paler, thin)
		float pool = tfbm(uv * 0.28 + 57.0);
		float pool_aa = max(fwidth(pool), 0.002);
		float silt = smoothstep(0.68 - pool_aa, 0.68 + pool_aa, pool);
		float tide = (1.0 - smoothstep(0.0, pool_aa * 2.0 + 0.006, abs(pool - 0.68))) * clamp(0.03 / max(px, 1e-5), 0.0, 1.0);
		col = mix(col, col * 0.85, silt);
		col = mix(col, col * 1.25 + vec3(0.025), tide * 0.7);
		vec2 bay = abs(fract(uv / 3.1 + vec2(tnoise(uv * 0.37), tnoise(uv * 0.37 + 7.0)) * 0.004 + 0.5) - 0.5) * 3.1;
		vec2 bay_aa = max(fwidth(bay), vec2(0.001));
		float joint = max(1.0 - smoothstep(0.012 - bay_aa.x, 0.012 + bay_aa.x, bay.x), 1.0 - smoothstep(0.012 - bay_aa.y, 0.012 + bay_aa.y, bay.y));
		col *= 1.0 - joint * 0.35 * clamp(0.024 / max(px, 1e-5), 0.0, 1.0);
		// Where feet land and drag, the coat is worn into a shallow trough:
		// round its edge abraded thin, its colour dulled and greyed with dust
		// and the black crumb showing through in flecks, then in the middle
		// through to the base, the edge crumbling unevenly rather than
		// breaking off clean. How worn is in the vertex colours' alpha
		// (1 - worn), roughened by noise a hand and a few fingers across (only
		// as close as the pixels hold it); far off it's the share of base the
		// edge averages to. The base is a dusty grey-black that takes the
		// light as the rubber round it does; the colour the vertices carry is
		// taken back out of it, since it's the same whatever the pour above.
		float worn = use_vcolor ? 1.0 - COLOR.a : 0.0;
		float crumble = (tnoise(uv * 2.1 + 5.1) - 0.5) * 0.22 + (tnoise(uv * 6.3 + 1.7) - 0.5) * 0.28 * keep(0.16, px) + (tnoise(uv * 15.0 + 8.8) - 0.5) * 0.18 * keep(0.067, px);
		float cut = worn + crumble * smoothstep(0.3, 0.7, worn);
		float abraded = smoothstep(0.2, 0.65, worn);
		col = mix(col, vec3(dot(col, vec3(0.3, 0.55, 0.15))) * 0.68, abraded * 0.75);
		float wear_aa = max(fwidth(cut) * 1.5, 0.02);
		float k_edge = keep(0.067, px);
		float through = mix(smoothstep(0.66, 0.92, worn), smoothstep(0.78 - wear_aa, 0.78 + wear_aa, cut), k_edge);
		float share = smoothstep(0.25, 0.75, worn) * 0.35 * (1.0 - through);
		float flecks = mix(share, step(1.0 - share, cell), k_cell);
		vec3 given = use_vcolor ? max(COLOR.rgb * vcolor_k, vec3(0.02)) : vec3(1.0);
		vec3 base = vec3(0.042, 0.04, 0.038) * (0.7 + 0.6 * speck);
		col = mix(col, base / given, max(through, flecks));
		r = mix(rough, rough - 0.08, joint);
		h = grain * 0.6 + speck * 0.4 - 0.35 * smoothstep(0.15, 0.95, worn);
	} else if (pattern == 25) {
		// Blister paving: a cast slab studded with flat-topped domes 25 mm
		// across in rows 67 mm apart, six by six to the 0.4 m slab (Decor
		// lays the slabs on the same grid in the world, so no joint cuts a
		// dome). Close to, each dome catches the light on one flank and has a
		// rim of grit round its foot; further off they only grain the slab.
		float pitch_px = length(fwidth(wpos.xz)) * 15.0;
		float kd = smoothstep(0.6, 0.2, pitch_px);
		vec2 f = fract(wpos.xz * 15.0) - 0.5;
		float d = length(f);
		float dome = 1.0 - smoothstep(0.1, 0.2, d);
		float foot = smoothstep(0.17, 0.21, d) * (1.0 - smoothstep(0.21, 0.3, d));
		float mottle = tfbm(wpos.xz * 1.6 + 9.0);
		col = col_a * (0.9 + 0.16 * mottle) * (0.96 + 0.08 * tnoise(wpos.xz * 37.0));
		col *= mix(0.97, 1.0 + 0.05 * dome - 0.14 * foot, kd);
		r = mix(rough, rough - 0.12 * dome, kd);
		h = mix(0.5, dome, kd);
	} else if (pattern == 26) {
		// Oil dripped from the sumps of the cars parked here, soaked into the
		// road: near black at the heart of a drip, spread at its edge into a
		// brown stain the weather has faded, the road's grain through it
		// where it's thin. The vertex alpha falls from the heart to the rim.
		float spread = tfbm(wpos.xz * 1.8 + 3.3);
		float fine = tnoise(wpos.xz * 11.0 + 1.7);
		// (a stain has an edge: oil spreads to a ragged rim and stops)
		float soak = COLOR.a * (0.5 + spread) + (fine - 0.5) * 0.2 - 0.12;
		film = smoothstep(0.0, 0.06, soak) * clamp(0.25 + soak * 1.1, 0.0, 1.0);
		col = mix(col_b, col_a, smoothstep(0.35, 0.8, film));
		h = 0.5;
	} else if (pattern == 29 || pattern == 30) {
		// A forward helipad (BuildingAirfield.helipad), drawn in the pad's own
		// frame (local_space): metres from its middle, a 10 m pad, the H's legs
		// along z. 29 (LANDING_MAT) is a regular army's AM-2 aluminium landing
		// mat, 30 (PAD_CONCRETE) a militia's old concrete slab. Both carry a touchdown circle painted
		// round an H, and what the helicopters leave on them: rubber and
		// exhaust soot over the touchdown zone, scuffed round where wheels
		// turned on the spot, oil dripped from the gearboxes, fuel spilled
		// where the hose comes on (BuildingAirfield.NOZZLE), and the dust the
		// downwash blows off the ground round about, scoured from the middle
		// and settled toward the edges and into every joint. The panels, the
		// paint and the joints are the pad's own; the stains and the dust are
		// laid by where it is, so no two pads wear alike.
		vec2 p = tp.xz;
		vec2 w = wpos.xz;
		float aa = max(px, 0.0004);
		float inward = 5.0 - max(abs(p.x), abs(p.y));
		float drift = tfbm(w * 0.42 + 4.1);
		float fine = tnoise(w * 7.3 + 1.9);
		float zone = 1.0 - smoothstep(0.7, 3.1, length(p - vec2(0.0, 0.45)));
		float dust = clamp((1.0 - smoothstep(-0.4, 1.4, inward)) * (0.12 + 0.6 * drift) + smoothstep(0.62, 0.88, drift) * 0.14 * (1.0 - zone) + (fine - 0.5) * 0.06, 0.0, 1.0);
		// (and the sun and the rain have faded it unevenly, in broad patches)
		float faded = tfbm(w * 0.17 + 2.7);
		// where the wheels (or the skids) come down, a pace either side of
		// the H's middle, a little further forward or back each landing;
		// and the soot the exhausts lay down behind
		float tracks = (1.0 - smoothstep(0.12, 0.5, abs(abs(p.x) - 1.3))) * (1.0 - smoothstep(1.4, 2.6, abs(p.y - 0.3)));
		// (each engine's exhaust turned out and down aft, so its soot lies in
		// a fan opening away behind it, streaked out along the blast)
		float soot = 0.0;
		for (int e = 0; e < 2; e++) {
			float sx = e == 0 ? -1.0 : 1.0;
			vec2 sv = p - vec2(sx * 0.55, 1.2);
			float sr = length(sv);
			float sa = atan(sv.x * sx, sv.y) - 0.35;
			float fan = (1.0 - smoothstep(0.22, 0.55, abs(sa))) * smoothstep(0.1, 0.8, sr) * (1.0 - smoothstep(1.2, 3.6, sr));
			soot = max(soot, fan * (0.55 + 0.45 * tnoise(vec2(sa * 14.0 + sx * 3.0, sr * 0.7))));
		}
		// Oil and fuel: the big stain under where the gearbox and engines
		// sit, a few drips round it, and the spill where the nozzle's laid
		// down. Each is a dark heart soaked in, its ragged edge spreading
		// out browner and fading; on each pad they lie where its own
		// helicopters sat.
		vec2 pad_seed = floor(MODEL_MATRIX[3].xz);
		float oil = 0.0;
		float rag = tnoise(p * 2.1 + 3.3) - 0.5;
		// (oil soaks out round from where it fell, its edge a darker
		// tide-line where it dried: a big stain under the gearbox, smaller
		// ones under the engines, and drips round them)
		for (int i = 0; i < 9; i++) {
			vec2 hc = pad_seed * 0.173 + vec2(float(i) * 3.7, float(i) * 1.9);
			vec2 at = i == 0 ? vec2(h12(hc) - 0.5, h12(hc + 1.0) * 0.8 + 0.1) : (i < 3 ? (vec2(h12(hc + 2.0), h12(hc + 3.0)) - 0.5) * 3.0 : vec2(h12(hc + 2.0) - 0.5, h12(hc + 3.0) - 0.3) * 2.4);
			float rad = i == 0 ? 0.6 + 0.3 * h12(hc + 4.0) : (i < 3 ? 0.2 + 0.2 * h12(hc + 4.0) : 0.03 + 0.07 * h12(hc + 4.0));
			float d = length(p - at) / rad + rag * (i < 3 ? 0.12 : 0.05);
			float td = (d - 0.86) / 0.09;
			float tide = exp(-td * td) * 0.25;
			oil = max(oil, ((1.0 - smoothstep(0.55, 1.0, d)) * (0.55 + 0.25 * (1.0 - smoothstep(0.0, 0.6, d))) + tide) * (i == 0 ? 1.0 : (i < 3 ? 0.75 : 0.9)));
		}
		float d_spill = length((p - vec2(-4.2, -1.6)) * vec2(1.0, 1.3)) / 0.7 + rag * 0.25;
		float ts = (d_spill - 0.88) / 0.08;
		oil = max(oil, (1.0 - smoothstep(0.4, 1.0, d_spill)) * 0.65 + exp(-ts * ts) * 0.2);
		float scrub = clamp(tracks * smoothstep(0.3, 0.7, tfbm(w * 1.6 + 5.5) + 0.12) + smoothstep(0.66, 0.82, tfbm(w * 1.05 + 5.5)) * zone * 0.5, 0.0, 1.0);
		float paint = 0.0;
		vec3 base = col_a;
		if (pattern == 29) {
			// AM-2 panels, 3.66 by 0.61 m, laid in rows across the pad in a
			// brick bond: each row's end joints half a panel on from the last
			float row = floor((p.y + 5.0) / 0.61);
			float fz = fract((p.y + 5.0) / 0.61);
			float qx = (p.x + 5.0) / 3.66 + mod(row, 2.0) * 0.5;
			vec2 cell = vec2(floor(qx), row);
			float fx = fract(qx);
			float dz = min(fz, 1.0 - fz) * 0.61;  // metres to the row's long joint
			float dx = min(fx, 1.0 - fx) * 3.66;  // and to the panel's end
			float shade = h12(cell + 7.7);
			float age = h12(cell + 1.9);
			// The dark olive non-skid coat, every panel a tint of its own (one
			// batch greener, one browner, one faded), and here and there a
			// single panel swapped in later from another mat: one with a
			// sandier coat, or one with its coat worn back toward the metal.
			vec3 coat = col_a * (0.965 + 0.07 * shade) * mix(vec3(0.98, 1.0, 1.02), vec3(1.02, 1.0, 0.97), h12(cell + 5.3));
			coat = age < 0.02 ? mix(coat, col_d * 0.5, 0.2) : (age > 0.985 ? mix(coat, col_c * 0.3, 0.25) : coat);
			// The non-skid: grit rolled into the coat, far finer than a pixel
			// but close to, where it fades to its tone rather than shimmer.
			float kg = keep(0.012, aa);
			float grit = mix(0.5, tnoise(p * 83.0 + cell * 3.3), kg);
			col = coat * (0.84 + 0.32 * grit);
			h = 0.55 + (grit - 0.5) * 0.5;
			// The coat worn through to the aluminium: chipped along the panel
			// edges where boots and wheels catch them, and worn off in lanes
			// where the wheels come down and the crews walk from the fuel
			// nozzle to the aircraft, broken up by the grit (its peaks go first).
			float chip = (1.0 - smoothstep(0.0, 0.045, min(dz, dx))) * smoothstep(0.55, 0.7, tnoise(p * vec2(29.0, 37.0) + 3.1)) * keep(0.03, aa);
			vec2 walk = p - vec2(-4.2, -1.6);
			vec2 path = vec2(4.2, 2.0);
			float lane = (1.0 - smoothstep(0.25, 0.75, length(walk - path * clamp(dot(walk, path) / dot(path, path), 0.0, 1.0)))) * 0.8;
			// (scuffed along the way the wheels slew as they touch down: streaks
			// along z, broken up)
			float tread = (1.0 - smoothstep(0.16, 0.3, abs(abs(p.x) - 1.3))) * (1.0 - smoothstep(1.3, 2.2, abs(p.y - 0.3)));
			// (worn through in hard-edged patches, the bright metal polished by
			// the wheels; close to, broken up by the grit, its peaks gone first)
			float worn_lane = clamp(max(tread, lane) * smoothstep(0.55, 0.575, tnoise(vec2(p.x * 5.3, p.y * 1.1) + 2.2) * 0.6 + tnoise(p * 17.0) * 0.4 + 0.04), 0.0, 1.0);
			float peaks = worn_lane * mix(1.0, smoothstep(0.25, 0.55, grit + worn_lane * 0.25), kg);
			float bare = clamp(chip + peaks, 0.0, 1.0);
			col = mix(col, col_c * (0.58 + 0.16 * grit), bare);
			m = mix(metal, 0.6, bare);
			r = mix(rough, 0.42, bare);
			// The paint goes on over the grit and wears off it as the coat
			// does: off its peaks first, so it thins to a speckle where the
			// wheels sit, and it chips off the panel edges.
			float speckle = mix(0.5, smoothstep(0.3, 0.75, tnoise(p * 61.0 + 4.4)), keep(0.016, aa));
			float thin = clamp(scrub * 0.9 + zone * 0.25 + 0.14, 0.0, 1.0);
			paint = pad_mark(p, aa, 1.0 + floor(h12(pad_seed + 7.7) * 4.0), 1.0) * (1.0 - clamp(chip * 1.4 + smoothstep(0.35, 0.9, thin * (0.6 + speckle)), 0.0, 1.0));
			col = mix(col, col_b * (0.78 + 0.24 * grit) * (0.9 + 0.12 * drift), paint);
			// The joints: a dark gap along every row with the dirt packed in
			// either side of it, a lip where one panel stands a hair proud of
			// the next; at every panel's end the locking bar slid through, a
			// strip of dull metal with a gap either side. From the air it's
			// this grid of long, narrow, staggered panels that says landing
			// mat. (A joint's line keeps its width, its strength fading as it
			// goes under a pixel; the rows fade before they could crawl.)
			float rows_k = keep(0.61, aa);
			float lj = min(0.009 / aa, 1.0) * (1.0 - smoothstep(0.0, max(aa, 0.009), dz)) * rows_k;
			float bj = min(0.007 / aa, 1.0) * (1.0 - smoothstep(0.0, max(aa, 0.007), abs(dx - 0.024))) * rows_k;
			float joint_dirt = min(0.05 / aa, 1.0) * (1.0 - smoothstep(0.0, max(aa, 0.035), min(dz, abs(dx - 0.024)))) * rows_k;
			float bar = (1.0 - smoothstep(0.02, 0.02 + aa, dx)) * keep(0.25, aa);
			col = mix(col, mix(coat, col_c * 0.5, 0.55), bar * 0.6);
			m = mix(m, 0.35, bar);
			// (dust packs along every joint, paler than the dark coat, so the
			// grid shows from the air; the gap itself stays dark, and out
			// toward the edges is packed full)
			col = mix(col, col_d * 0.42, joint_dirt * 0.4);
			vec3 gap = mix(col_a * 0.25, col_d * 0.5, smoothstep(0.3, 0.8, dust) * 0.6);
			col = mix(col, gap, clamp(lj + bj, 0.0, 1.0));
			float lip = (h12(cell + 3.7) - 0.5) * (1.0 - smoothstep(0.0, 0.02, dz)) * rows_k;
			// (every panel's edges rounded down into its joints, so the grid
			// stands in relief in a low sun)
			float bevel = (1.0 - smoothstep(0.0, 0.035, min(dz, abs(dx - 0.024)))) * keep(0.15, aa);
			h += -0.45 * clamp(lj + bj, 0.0, 1.0) - 0.1 * bar - chip * 0.06 + lip * 0.25 - 0.3 * bevel;
			// some panels hold more dirt than others (one by the fuel, one where men cross)
			dust = clamp(dust + (h12(cell + 9.1) - 0.6) * 0.1 * (1.0 - zone), 0.0, 1.0);
			base = coat;
		} else {
			// An old pad: three bays poured each way, sawn joints whose sealant
			// failed long ago, their arrises spalled; the top worn off in places
			// down to the stones; cracked right across some bays, and patched:
			// some bays cut out square and poured again, potholes filled with
			// cold asphalt.
			const float BAY = 10.0 / 3.0;
			vec3 photo = mix(vec3(1.0), texture(photo_color, p * 0.7 + vec2(0.31, 0.17)).rgb / max(photo_mean, vec3(0.01)), 0.55);
			vec2 bay = floor((p + 5.0) / BAY);
			float mottle = tfbm(p * 0.9 + bay * 7.0);
			col = col_a * photo * (0.92 + 0.12 * h12(bay + 4.4)) * (0.86 + 0.28 * mottle);
			// years of weather: grey-brown blooms where the damp lies, a bloom
			// of lichen here and there
			float damp = smoothstep(0.5, 0.8, tfbm(w * 0.33 + 13.0));
			col = mix(col, col * vec3(0.72, 0.7, 0.64), damp * 0.6);
			// and broad stains where water stood and dried, tea-brown, darker
			// at the tide-line round them
			float pool = tfbm(w * 0.19 + 51.0) + (tnoise(p * 1.3 + 7.0) - 0.5) * 0.08;
			float stood = smoothstep(0.5, 0.6, pool);
			float tide_line = stood * (1.0 - smoothstep(0.6, 0.68, pool));
			col = mix(col, col * vec3(0.76, 0.69, 0.56), stood * 0.7 + tide_line * 0.3);
			h = 0.5 + (dot(photo, vec3(0.333)) - 1.0) * 0.5;
			// the joints, at a third and two thirds across
			float jx = abs(abs(p.x) - BAY * 0.5);
			float jz = abs(abs(p.y) - BAY * 0.5);
			float jd = min(jx, jz);
			float along = jx < jz ? p.y : p.x;
			float broke = smoothstep(0.5, 0.8, tnoise(vec2(along * 2.3, jx < jz ? 3.0 : 9.0) + 11.0));
			float jw = 0.012 + broke * 0.05 * (0.4 + tnoise(vec2(along * 11.0, 4.0)));
			float spalled = 1.0 - smoothstep(jw, jw + aa, jd);
			float gapw = 0.006 + broke * 0.004;
			float joint = min(gapw / aa, 1.0) * (1.0 - smoothstep(gapw, gapw + aa, jd));
			// Damp lies longest along the joints and round the edge, where the
			// rain runs off and the grass grows up to it: dark weathering
			// there, green-black with algae in blotches.
			float algae = clamp(max(1.0 - smoothstep(0.0, 0.8, inward), (1.0 - smoothstep(0.0, 0.14, jd)) * 0.85) * smoothstep(0.3, 0.65, tfbm(w * 2.3 + 7.0) + 0.12), 0.0, 1.0);
			col = mix(col, col * vec3(0.52, 0.58, 0.46), algae * 0.8);
			// (in the joints themselves a strip of it a few centimetres wide,
			// green-black, thick where the water lies longest)
			float in_joint = (1.0 - smoothstep(0.012, 0.04 + 0.02 * tnoise(vec2(along * 1.7, 3.0)), jd)) * (0.55 + 0.45 * smoothstep(0.3, 0.6, tfbm(w * 1.6 + 3.0)));
			col = mix(col, vec3(0.032, 0.042, 0.02) * (0.8 + 0.5 * tnoise(p * 23.0)), in_joint * 0.85);
			// worn off in patches down to the stones
			// (scaled patches, rounded and ragged at the edge, not dendrites)
			float sn = tfbm(w * 0.55 + 31.0) + (tnoise(p * 2.4 + 1.1) - 0.5) * 0.1 + (tnoise(p * 9.0 + 4.1) - 0.5) * 0.04 + (1.0 - smoothstep(0.2, 1.9, length(p - vec2(-4.2, -1.6)))) * 0.1;
			float ew = clamp(aa * 1.4, 0.004, 0.12);
			// (and along the slab's edge, where it has crumbled back)
			float crumbled = (1.0 - smoothstep(0.02, 0.1 + 0.14 * tnoise(p * 3.1 + 2.0), inward)) * smoothstep(0.42, 0.56, tnoise(p * 1.7 + 5.0));
			float worn = max(max(smoothstep(0.645 - ew, 0.645 + ew, sn + (1.0 - smoothstep(0.0, 1.2, inward)) * 0.08), spalled), crumbled);
			float stones = step(0.6, tnoise(p * 47.0 + 5.3)) * keep(0.03, aa);
			vec3 agg = col_a * 0.55 * mix(vec3(0.85, 0.8, 0.72), vec3(1.35, 1.32, 1.26), stones) * (0.85 + 0.3 * tnoise(p * 19.0));
			// (the exposed stones are the concrete's own: pale grit and
			// darker pebbles in a matrix gone rough and dusty, near its tone
			// from a distance; the spalls and the broken edge are deeper and
			// darker, in shadow)
			float shallow = worn * (1.0 - max(spalled, crumbled));
			vec3 bare_agg = col * mix(vec3(0.8, 0.78, 0.74), vec3(1.12, 1.1, 1.05), mix(0.45, stones, keep(0.03, aa))) * (0.92 + 0.12 * tnoise(p * 19.0));
			col = mix(col, mix(agg, bare_agg, shallow / max(worn, 0.001)), worn);
			h = mix(h, 0.15 + stones * 0.25, worn);
			r = mix(r, 0.97, worn);
			// Cracks: across most bays a crack runs from joint to joint, near
			// straight but jagged, wider where it's old, a dirty halo either
			// side where the dust and the damp get in; and across the corner
			// of some a corner crack. They stop at the joints, as cracks do.
			vec2 bcen = (bay + 0.5) * BAY - 5.0;
			float crack = 0.0;
			float halo = 0.0;
			float chipped = 0.0;
			for (int i = 0; i < 2; i++) {
				vec2 hb = bay + vec2(21.7, 3.1) * float(i + 1) + pad_seed * 0.071;
				float has = step(h12(hb), i == 0 ? 0.6 : 0.35);
				vec2 corner = vec2(h12(hb + 1.0) < 0.5 ? -1.0 : 1.0, h12(hb + 2.0) < 0.5 ? -1.0 : 1.0);
				vec2 c0 = i == 0 ? bcen + (vec2(h12(hb + 5.1), h12(hb + 6.2)) - 0.5) * BAY * 0.4 : bcen + corner * BAY * (0.3 - 0.12 * h12(hb + 7.0));
				float ang = i == 0 ? h12(hb + 3.3) * 3.1416 : atan(corner.y, corner.x);
				vec2 nrm = vec2(cos(ang), sin(ang));
				float run = dot(p - c0, vec2(-nrm.y, nrm.x));
				float jag = (tnoise(vec2(run * 2.7, h12(hb) * 50.0)) - 0.5) * 0.16 + (tnoise(vec2(run * 11.0, 7.0 + float(i))) - 0.5) * 0.035;
				float dist = abs(dot(p - c0, nrm) + jag);
				// (as wide as a fingernail where it opened most, a hair where it
				// barely parted)
				float cn = max(tnoise(vec2(run * 2.3, 3.0 + float(i))), 0.0);
				float cw = 0.0015 + 0.014 * cn * cn;
				// (dark where it's open and full of dirt, greyer where it's
				// hairline and clean)
				crack = max(crack, has * min(cw / aa, 1.0) * (1.0 - smoothstep(cw, cw + aa, dist)) * (0.4 + 0.6 * smoothstep(0.3, 0.7, tnoise(vec2(run * 1.9, 6.0 + float(i))))));
				// and off the long crack a branch or two, tapering out
				vec2 tang = vec2(-nrm.y, nrm.x);
				for (int j = 0; j < 2; j++) {
					float sj = (h12(hb + 11.0 + float(j)) - 0.5) * BAY * 0.7;
					float jag_o = (tnoise(vec2(sj * 2.7, h12(hb) * 50.0)) - 0.5) * 0.16 + (tnoise(vec2(sj * 11.0, 7.0 + float(i))) - 0.5) * 0.035;
					vec2 o = c0 + tang * sj - nrm * jag_o;
					float ba = (j == 0 ? 1.0 : -1.0) * (0.45 + 0.45 * h12(hb + 13.0 + float(j)));
					vec2 bd = tang * cos(ba) + nrm * sin(ba);
					float bl = 0.45 + 0.8 * h12(hb + 15.0 + float(j));
					float bt = clamp(dot(p - o, bd) / bl, 0.0, 1.0);
					float bdist = abs(length(p - o - bd * bt * bl) + (tnoise(vec2(bt * 7.0, float(j) * 3.0 + hb.x)) - 0.5) * 0.025);
					float bw = 0.0012 + 0.006 * (1.0 - bt);
					crack = max(crack, has * (i == 0 ? 1.0 : 0.0) * min(bw / aa, 1.0) * (1.0 - smoothstep(bw, bw + aa, bdist)));
				}
				halo = max(halo, has * (1.0 - smoothstep(0.0, 0.025 + 0.04 * tnoise(vec2(run * 3.0, 1.0)), dist)) * smoothstep(0.35, 0.65, tnoise(vec2(run * 1.3, 4.0 + float(i)))));
				// (and here and there its arrises broken out, a few
				// centimetres of the stones showing either side)
				chipped = max(chipped, has * (1.0 - smoothstep(cw, cw + 0.04 + aa, dist)) * smoothstep(0.52, 0.6, tnoise(vec2(run * 3.7, 9.0 + float(i)))));
			}
			// (an arris broken out is fresh concrete: paler than the weathered
			// top, its stones showing)
			col = mix(col, mix(col * 1.22, agg * 1.5, 0.35), chipped * 0.85);
			h = mix(h, 0.2, chipped);
			// repairs: a bay cut out square and poured again, a hairline round it
			vec2 pq = (p + vec2(0.7, 1.9)) / 2.3;
			vec2 pc = floor(pq);
			vec2 ps = pc + pad_seed * 0.031;
			float pick = h12(ps + 13.1);
			float patched = 0.0;
			float seam = 0.0;
			if (pick < 0.2 && max(abs(p.x), abs(p.y)) < 4.6) {
				vec2 lo = vec2(h12(ps + 2.3), h12(ps + 5.9)) * 0.35 + 0.08;
				vec2 hi = 1.0 - vec2(h12(ps + 8.1), h12(ps + 1.3)) * 0.35 - 0.08;
				vec2 g = fract(pq);
				vec2 d2 = min(g - lo, hi - g) * 2.3;
				float e = min(d2.x, d2.y);
				patched = smoothstep(-aa * 0.5, aa * 0.5, e);
				seam = min(0.005 / aa, 1.0) * (1.0 - smoothstep(0.0, max(aa, 0.005), abs(e)));
			}
			// (newer, smoother, a float's arcs in it, and a tone of its own)
			vec3 fresh = col_c * mix(texture(photo_color, p * 0.9 + vec2(0.63, 0.41)).rgb / max(photo_mean, vec3(0.01)), vec3(1.0), 0.6) * (0.9 + 0.5 * (pick - 0.1)) * (0.96 + 0.08 * sin(length(p - pc * 2.3) * 9.0));
			col = mix(col, fresh, patched);
			h = mix(h, 0.55, patched);
			r = mix(r, rough - 0.05, patched);
			worn *= 1.0 - patched;
			crack *= 1.0 - patched;
			halo *= 1.0 - patched;
			// potholes filled with cold asphalt, black and coarse, pale stones in it
			float pn = tfbm(w * 0.7 + 41.0) + (tnoise(w * 4.6 + 8.0) - 0.5) * 0.14;
			float tar = smoothstep(0.745 - ew, 0.745 + ew, pn) * step(-0.2, inward);
			vec3 cold = vec3(0.045, 0.043, 0.04) * mix(1.0, 3.2, step(0.68, tnoise(p * 53.0 + 2.0)) * keep(0.03, aa)) * (0.85 + 0.3 * tnoise(p * 13.0));
			col = mix(col, cold, tar);
			h = mix(h, 0.62 + 0.15 * tnoise(p * 21.0), tar);
			r = mix(r, 0.85, tar);
			crack *= 1.0 - tar;
			halo *= 1.0 - tar;
			// The paint, rolled on by hand (its edges wander), gone thin and
			// patchy; never put back over a patch; and a ghost of the circle
			// it was first painted as, a little wider, all but gone.
			vec2 wob = (vec2(tnoise(p * 7.0), tnoise(p * 7.0 + 3.0)) - 0.5) * 0.035;
			float thin = smoothstep(0.25, 0.62, tfbm(w * 1.4 + 2.0) + 0.12);
			float flake = smoothstep(0.55, 0.7, tnoise(p * 23.0 + 1.3)) * keep(0.04, aa) * 0.6;
			float ghost = (1.0 - smoothstep(-aa, aa, abs(length(p) - 3.92) - 0.13)) * 0.2 * thin;
			paint = max(pad_mark(p + wob, aa, 1.0 + floor(h12(pad_seed + 7.7) * 4.0), 0.0) * (0.45 + 0.55 * thin) * (1.0 - flake), ghost);
			paint *= (1.0 - patched) * (1.0 - tar) * (1.0 - worn) * (1.0 - scrub * 0.8);
			// (its number stencilled on again since, the paint thinner over
			// the stones but whole, so it still reads from the air)
			paint = max(paint, pad_number(p, aa, 1.0 + floor(h12(pad_seed + 7.7) * 4.0)) * (0.78 + 0.22 * thin) * (1.0 - flake * 0.4) * (1.0 - tar) * (1.0 - worn * 0.35));
			col = mix(col, col_b * (0.8 + 0.25 * photo), paint);
			// the joints, the cracks and what grows in them
			float weed = smoothstep(0.6, 0.76, tnoise(p * 1.9 + 23.0)) * clamp(joint * 3.0 + halo, 0.0, 1.0);
			col = mix(col, col * 0.62 + col_d * 0.06, halo * 0.55);
			col = mix(col, mix(col_a * 0.06, vec3(0.03, 0.045, 0.015), weed), clamp(joint + crack + seam * 0.6, 0.0, 1.0));
			h += -0.45 * clamp(joint + crack, 0.0, 1.0) - 0.15 * seam;
			r = mix(r, 0.96, joint);
			base = col_a * photo;
		}
		// paint is smoother than what it lies on
		r = mix(r, 0.7, paint);
		m = mix(m, 0.0, paint);
		h = mix(h, 0.5 + (h - 0.5) * 0.6, paint);
		// rubber and soot over the touchdown zone, and the arcs a wheel scrubs
		// in rubber as the aircraft is turned on the spot: each a tyre's
		// width where it bit, fading and narrowing as it ran on
		float arcs = 0.0;
		for (int i = 0; i < 4; i++) {
			vec2 ha = pad_seed * 0.113 + vec2(float(i) * 5.1, 2.3);
			vec2 av = p - vec2(h12(ha) - 0.5, h12(ha + 1.0) - 0.3) * 0.8;
			float ar = 1.1 + 0.6 * h12(ha + 2.0);
			float at = mod(atan(av.y, av.x) - h12(ha + 3.0) * 6.2832, 6.2832) / (0.35 + 0.5 * h12(ha + 4.0));
			float on = smoothstep(0.0, 0.06, at) * (1.0 - smoothstep(0.7, 1.0, at));
			float aw = 0.075 * (1.0 - 0.55 * clamp(at, 0.0, 1.0));
			float band = 1.0 - smoothstep(aw, aw + aa, abs(length(av) - ar));
			arcs = max(arcs, band * on * (0.55 + 0.45 * tnoise(vec2(at * 9.0, float(i) * 3.0))) * (1.0 - 0.5 * clamp(at, 0.0, 1.0)));
		}
		float rubber = smoothstep(0.5, 0.75, tnoise(vec2(p.x * 7.0, p.y * 0.9) + 13.0)) * tracks * keep(0.1, aa);
		col *= 0.9 + 0.2 * faded;
		float grimy = pattern == 30 ? 1.6 : 1.0;  // (an old pad's had years of it)
		col *= 1.0 - (zone * 0.15 * (0.8 + 0.4 * tnoise(w * 0.55)) + soot * 0.3 * (0.8 + 0.4 * drift)) * grimy - arcs * 0.4 - rubber * 0.4;
		// oil and fuel soaked in, long since dry: dark, no sheen left on it
		col = mix(col, col * mix(vec3(0.7, 0.63, 0.54), vec3(0.32, 0.29, 0.26), smoothstep(0.4, 0.8, oil)), clamp(oil * 1.4, 0.0, 1.0));
		m = mix(m, 0.0, oil);
		// and the dust over all of it, paler on the paint
		col = mix(col, col_d * (0.84 + 0.32 * fine), dust * 0.55);
		r = mix(r, 0.96, dust * 0.8);
		m = mix(m, 0.0, dust);
		if (an.y < 0.5) {
			// (the pad's edges: its section, dusty; an old slab's broken face
			// shows the stones in it)
			float grain = tnoise(vec2(tp.x + tp.z, tp.y) * 38.0);
			col = pattern == 30 ? col_a * 0.58 * mix(vec3(0.82, 0.78, 0.72), vec3(1.3, 1.27, 1.2), step(0.58, grain)) * (0.85 + 0.3 * tnoise(vec2(tp.x + tp.z, tp.y) * 9.0)) : mix(base * 0.62, col_d * 0.8, 0.35);
			m = metal;
			r = rough;
			h = 0.5;
		}
	} else if (pattern == 22) {
		// Road paint is a thin film laid on the asphalt: it takes the stone's
		// grain, and tyres wear it through to the road beneath, most where they
		// run over it most.
		vec3 road = street_surface(photo_color, noise_tex, wpos.xz, street_tar);
		float grain = tnoise(wpos.xz * 22.0) * 0.6 + tnoise(wpos.xz * 7.0) * 0.4;
		// A line the cars run over more than the traffic does (the end of a
		// bay's line by the lane, where every car parking there drives over
		// it) says how much more in its vertex alpha (Decor "bays"); tyres
		// leave it greyed with rubber there too.
		float extra = 1.0 - (use_vcolor ? COLOR.a : tint.a);
		float wear_n = tfbm(wpos.xz * 0.7 + 3.1) + (tnoise(wpos.xz * 9.0) - 0.5) * 0.25;
		float worn = smoothstep(0.60, 0.78, wear_n);
		// (there it's worn right through in ragged patches, the stone bare
		// between islands of paint, not thinned all over)
		float through = smoothstep(0.62, 0.68, wear_n * 0.5 + extra * 0.75 + (tnoise(wpos.xz * 17.0) - 0.5) * 0.4 + (tnoise(wpos.xz * 43.0 + 2.7) - 0.5) * 0.16);
		worn = max(worn, through * smoothstep(0.0, 0.05, extra));
		// and all over it the film has chipped, a few centimetres at a time,
		// most where it has worn most: too fine to see from far off, where it
		// only greys the line as a whole
		float chip_n = tnoise(wpos.xz * 31.0) * 0.65 + tnoise(wpos.xz * 83.0 + 5.3) * 0.35;
		float chip_px = length(fwidth(wpos.xz)) * 31.0;
		float chips = smoothstep(0.66, 0.7, chip_n) * (0.4 + 0.6 * smoothstep(0.35, 0.7, tfbm(wpos.xz * 0.5 + 7.0)));
		chips = mix(chips, 0.16, smoothstep(0.4, 1.5, chip_px));
		worn = max(worn, chips * (0.85 + extra * 0.6));
		float rubber = extra * (0.5 + 0.5 * tfbm(wpos.xz * 1.9 + 4.4));
		col = mix(col_a * (0.82 + 0.26 * grain) * mix(1.0, 0.82, smoothstep(0.4, 0.8, tfbm(wpos.xz * 0.35))) * (1.0 - rubber * 0.3), road / max(tint.rgb, vec3(0.05)), worn * 0.94);
		paint_worn = worn;
		street_tar *= worn;
		h = 0.5;
	} else if (pattern == 21) {
		// Keep the photographed variation while honoring the material and instance colours.
		col = texture(photo_color, uv + off * 0.03).rgb * col_a / max(photo_mean, vec3(0.01));
		if (top_dust > 0.0) {
			// A ruin's broken brick, laid course by course on the photograph's
			// own joints (RuinWalls.crown_bond). Its long faces are the
			// photograph, as the wall's are. Where a course broke off on top,
			// the beds of the bricks under it: the photograph's own bricks at
			// their own scale, a brick deep across the wall at a time, the
			// course's perpends crossing them, the mortar in those the wall's
			// own, sunk in lengths. Where a course broke off at its end, the
			// bricks' ends: the photograph laid across the wall, a header
			// (half a brick) to each of its bricks, on the same courses. The
			// relief and roughness are read where the colour is (surf_uv).
			float along = bed_axis == 0 ? tp.x : tp.z;
			float across = bed_axis == 0 ? tp.z : tp.x;
			float facing = bed_axis == 0 ? tn.x : tn.z;
			vec3 norm = col_a / max(photo_mean, vec3(0.01));
			if (an.y > 0.7) {
				// (the beds of the bricks under it, each a brick of its own: laid
				// a stretcher long along the wall and a header wide across it,
				// each row half a brick on from the next, the joints between
				// them sunk and dark with the wall's mortar; each brick its own
				// colour, the photograph's at that brick, softened; its bed
				// broken in facets a few centimetres across, flat each and lit
				// each its own way, and gritty; the grain and relief the
				// photograph's own along the course, read from inside the row's
				// bricks across it, so none of the photograph's joints cross a
				// bed)
				float rowc = across / 0.1125;
				float crow = floor(rowc);
				float stag = mod(crow, 2.0) * 0.5;
				float alc = along / 0.225 + stag;
				vec2 cellf = vec2(fract(alc), fract(rowc));
				float cx = (floor(alc) + 0.5 - stag) * 0.225;
				// (its relief read from inside one of the photograph's bricks,
				// a brick's bed's worth of it to each cell, not drawn out across
				// the wall)
				surf_uv = vec2(cx - 0.09 + cellf.x * 0.18, wpos.y - 0.036 + (cellf.y - 0.5) * 0.04) * scale;
				// (the photograph's pale, salted bricks would read white from
				// above: each bed is the clay's own colour, a shade lighter or
				// darker brick to brick, a quarter of the photograph's there)
				vec3 bcol = mix(photo_mean * (0.78 + 0.44 * h12(vec2(floor(alc), crow) + 7.7)), textureLod(photo_color, vec2(cx, wpos.y - 0.036) * scale, 3.5).rgb, 0.25);
				float grit = mix(0.5, tnoise(uv * 41.0 + 3.3), keep(0.025, px));
				float facet = floor(tnoise(uv * 26.0 + 8.3) * 5.0) / 4.0;
				float grain = 0.82 + 0.36 * tnoise(vec2(along, across) * 38.0 + 6.1);
				// (a joint a centimetre wide, or a pixel and a bit where that's
				// narrower: a top seen low across stays a bed of bricks, never
				// one smooth slab)
				vec2 jw = max(vec2(0.045, 0.09), vec2(1.3 * px / 0.225, 1.3 * px / 0.1125));
				float inb = smoothstep(0.0, jw.x, cellf.x) * smoothstep(1.0, 1.0 - jw.x, cellf.x) * smoothstep(0.0, jw.y, cellf.y) * smoothstep(1.0, 1.0 - jw.y, cellf.y);
				// (a top faces the sky and catches the full sun: as light a clay
				// as the face's, it reads washed out, nearly white; laid a shade
				// darker it reads as the same brick)
				vec3 bed = bcol * norm * vec3(1.04, 0.97, 0.92) * (0.66 + 0.4 * facet) * (0.85 + 0.3 * grit) * grain * (0.9 + 0.2 * h12(vec2(floor(alc), crow))) * 0.68;
				bed_rough = 0.96;
				col = mix(vec3(0.349, 0.298, 0.243) * norm * 0.16 * (0.85 + 0.3 * grit), bed, inb);
				// (and the bed mortar the course above was laid in, still stuck
				// to it in thin crusts with crumbled edges, grey-buff: the
				// brick's own light, its colour taken out and the part's tint
				// allowed for, which is cooler than the photograph)
				float crust = tnoise(vec2(along, across) * 9.0 + off.xy + 2.7) + (tnoise(vec2(along, across) * 31.0 + 5.1) - 0.5) * 0.3;
				float stuck = smoothstep(0.64, 0.665, crust) * keep(0.03, px);
				float luma = dot(col, vec3(0.333));
				col = mix(col, vec3(luma) * vec3(1.8, 1.42, 0.9) * (0.72 + 0.25 * grit), stuck * 0.3);
			} else if (abs(facing) > 0.7) {
				surf_uv = vec2(across * 2.0, wpos.y) * scale;
				col = texture(photo_color, surf_uv).rgb * norm;
			}
		}
		float damp = smoothstep(0.38, 0.68, tfbm(wpos.xz * 0.15 + off));
		float streak = smoothstep(0.45, 0.72, tfbm(vec2(uv.x * 1.8, uv.y * 0.3) + off));
		col *= mix(1.0, 0.85 + 0.3 * tnoise(uv * 0.7 + off), weathering);
		col = mix(col, col * vec3(0.32, 0.38, 0.29), (damp * 0.5 + streak * 0.25) * weathering);
		if (ridged_sheet) {
			// rust runs down the sheet from its nails and laps
			float bleed = tfbm(vec2(uv.x * 2.0, uv.y * 0.4) + off) + (tnoise(uv * 11.0 + off) - 0.5) * 0.12;
			col = mix(col, col_b * (0.8 + 0.4 * tnoise(uv * 23.0 + off)), smoothstep(0.55, 0.85, bleed) * 0.8);
		}
		h = 0.5;
	} else if (pattern == 19 || pattern == 20) {
		col = texture(photo_color, uv).rgb;
		if (pattern == 20) {
			float dry = smoothstep(0.35, 0.7, tfbm(wpos.xz * 0.08));
			col *= mix(vec3(0.23, 0.39, 0.16), vec3(0.36, 0.37, 0.21), dry);
		} else {
			// The photograph is laid in stretcher bond, three slabs across and six
			// courses down, every other course shifted half a slab: give each
			// slab its own shade along its real joints, not a grid across them.
			float course = floor(uv.y * 6.0);
			vec2 slab = vec2(floor(uv.x * 3.0 + 0.5 - mod(course, 2.0) * 0.5), course);
			float pick = h12(slab + 0.37);
			col *= 0.93 + 0.12 * h12(slab);
			// Desaturate the warm scan toward plain grey concrete.
			col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))), 0.35);
			// now and then a slab relaid newer and paler, or one gone dark with oil or damp
			col = mix(col, col * vec3(1.10, 1.11, 1.13), step(0.93, pick));
			col *= 1.0 - 0.16 * step(pick, 0.04);
			float staining = smoothstep(0.53, 0.72, tfbm(wpos.xz * 0.21 + 13.0));
			col *= mix(vec3(1.0), vec3(0.70, 0.69, 0.65), staining * 0.55);
			// footfall polishes the middle of the way, grit gathers at the edges
			float trodden = smoothstep(0.45, 0.75, tfbm(wpos.xz * 0.6 + 41.0));
			col *= 1.0 - trodden * 0.06;
			// The joints between slabs fill with grit, and where it stays damp,
			// moss and the odd weed: a thin dark line, greened in patches. (Only
			// where a joint is wide enough on screen to draw.)
			vec2 in_slab = vec2(fract(uv.x * 3.0 + 0.5 - mod(course, 2.0) * 0.5), fract(uv.y * 6.0));
			vec2 to_joint = min(in_slab, 1.0 - in_slab) / vec2(3.0, 6.0);  // in pattern units
			float joint_w = 0.004;
			float joint = (1.0 - smoothstep(joint_w * 0.5, joint_w + px, min(to_joint.x, to_joint.y))) * keep(0.02, px);
			float mossy = smoothstep(0.5, 0.7, tfbm(wpos.xz * 0.35 + 7.0));
			col = mix(col, mix(col * 0.55, vec3(0.06, 0.075, 0.035), mossy * 0.8), joint * 0.7);
		}
		#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
		if (crater_cut) {
			// The grit and plaster dust a house sheds, a fallen one's spill of
			// broken brick (GroundClutter.paint), lies over its yard and the
			// pavement in front as over the open ground beside them: ragged at
			// its edge, gathered thickest where it fell, the colour of what it
			// came from.
			vec4 marks = texture(ground_wear, (wpos.xz + crater_half) / (crater_half * 2.0));
			float strewn = smoothstep(0.05, 0.42, marks.g + (tfbm(wpos.xz * 0.53 + 3.1) - 0.5) * 0.55 + (tnoise(wpos.xz * 2.1) - 0.5) * 0.25);
			if (strewn > 0.001) {
				float what = marks.b;
				vec3 db_brick = vec3(0.3, 0.13, 0.08);
				vec3 db_plaster = vec3(0.44, 0.41, 0.35);
				vec3 db_stone = vec3(0.3, 0.29, 0.27);
				vec3 db_earth = vec3(0.17, 0.135, 0.095);
				vec3 db = mix(mix(db_brick, db_plaster, smoothstep(0.0, 0.33, what)), mix(db_stone, db_earth, smoothstep(0.67, 1.0, what)), smoothstep(0.33, 0.67, what));
				// (chips and grains in it, lighter and darker, a few centimetres across)
				float grain = tnoise(wpos.xz * 13.0 + 0.7) * 0.6 + tnoise(wpos.xz * 31.0 + 5.3) * 0.4;
				db *= 0.62 + 0.75 * grain;
				col = mix(col, db, strewn * (0.55 + 0.4 * smoothstep(0.3, 0.7, grain)));
			}
		}
		#endif
		h = 0.5;
	} else if (pattern == 3) {
		col = col_a * (0.86 + 0.22 * tfbm(uv * 2.1 + off));
		float st = tfbm(uv * 0.6 + off * 0.3);
		col = mix(col, col_b, smoothstep(0.42, 0.78, st) * 0.75);
		// rain streaks running down from the top
		float rs3 = tfbm(vec2(uv.x * 4.0, uv.y * 0.3) + off * 0.5);
		col = mix(col, col_b * 0.85, smoothstep(0.55, 0.8, rs3) * 0.35);
		vec2 g = abs(fract(uv / vec2(2.0, 1.25)) - 0.5);
		float seam = smoothstep(0.485, 0.497, max(g.x, g.y)) * keep(0.1, px) * seams;
		float pits = smoothstep(0.93, 0.97, h12(floor(uv * 60.0) + off)) * keep(0.05, px) * pitting;
		col *= 1.0 - seam * 0.35 - pits * 0.1;
		h = 1.0 - seam * 0.6 - pits * 0.5 + tnoise(uv * 25.0) * 0.08;
		if (boards > 0.0 && an.y < 0.7) {
			// Cast in place against planks: every board's print a shade of its
			// own, a fine ridge where two met (the butt joints staggered course
			// to course), and the holes the form ties left, in rows.
			float bq = uv.y / 0.15;
			float course = floor(bq);
			float bx = uv.x / 2.7 + h12(vec2(course, 3.7));
			float board = h12(vec2(course, floor(bx)) + off);
			float lip = 1.0 - smoothstep(0.0, 0.07, min(fract(bq), 1.0 - fract(bq)));
			float butt = 1.0 - smoothstep(0.0, 0.012, min(fract(bx), 1.0 - fract(bx)));
			vec2 tq = (fract(uv / vec2(0.9, 0.6) + vec2(0.5, 0.25)) - 0.5) * vec2(0.9, 0.6);
			float tie = 1.0 - smoothstep(0.012, 0.022, length(tq));
			float kb = keep(0.15, px) * boards;
			col *= 1.0 + (board - 0.5) * 0.06 * kb - lip * 0.05 * kb - butt * 0.03 * kb - tie * 0.25 * keep(0.05, px) * boards;
			h += (board - 0.5) * 0.04 * kb - lip * 0.1 * kb - tie * 0.4 * boards;
		}
	} else if (pattern == 4) {
		vec2 bs = vec2(0.58, 0.2);
		vec2 q = uv / bs;
		float row = floor(q.y);
		q.x += mod(row, 2.0) * 0.5 + h12(vec2(row, off.x)) * 0.3;
		vec2 f = fract(q) - 0.5;
		float d = length(f * vec2(1.0, 1.7));
		float bulge = mix(0.6, clamp(1.0 - d * d * 2.4, 0.0, 1.0), keep(bs.y, px));
		float weave = ((sin(uv.x * 420.0) * sin(uv.y * 420.0)) * 0.5 + 0.5 - 0.5) * keep(0.015, px) + 0.5;
		col = mix(col_b, col_a, bulge * 0.7 + 0.3) * (0.88 + 0.18 * tnoise(uv * 13.0 + off) + weave * 0.04);
		// no two bags alike: filled from different stacks, some new, some a
		// season old and grey-green with weather and dirt (a wall of one
		// clean colour reads as stacked bricks)
		vec2 bag = vec2(floor(q.x), row) + off;
		float age = mix(0.5, h12(bag * 1.31 + 7.7), keep(bs.y, px));
		col *= mix(vec3(0.72, 0.72, 0.66), vec3(1.0, 0.97, 0.92), age) * mix(1.0, 0.86 + 0.2 * h12(bag + 3.3), keep(bs.y, px));
		h = bulge;
		r = 0.97;
	} else if (pattern == 5) {
		float pw = 0.19;
		float row = floor(uv.y / pw);
		float fy = fract(uv.y / pw);
		// (the gap between planks is a centimetre or so: drawn only while it
		// spans a few pixels, or it breaks up into a row of dots along every
		// board)
		float gap = mix(0.85, smoothstep(0.0, 0.06, fy) * smoothstep(1.0, 0.94, fy), keep(pw * 0.12, px));
		float grain = tfbm(vec2(uv.x * 1.3 + row * 7.3, uv.y * 30.0));
		col = mix(col_b, col_a, grain) * (0.85 + 0.25 * mix(0.5, h12(vec2(row, off.y)), keep(pw, px)));
		col *= 0.5 + 0.5 * gap;
		h = gap * (0.8 + grain * 0.2);
		// (a board's top edge is a few millimetres of end grain: no planks
		// across it, and no relief, which on a face that narrow only
		// flickers, pixel by pixel, along every lap)
		h = mix(h, 0.8, step(0.7, abs(an.y)));
	} else if (pattern == 6 && camo_style > 0) {
		// a printed pattern (Camo): in motifs, round the part's own shape
		// (each man's pattern is placed by his own pofs)
		vec3 cw = pow(abs(normalize(tn)), vec3(4.0));
		cw /= max(cw.x + cw.y + cw.z, 0.0001);
		vec3 cp = tp * scale;
		col = camo_print(cp, cw, length(fwidth(cp)) * 0.7);
		// faded unevenly, panel by panel, by sun and washing
		col *= 0.93 + 0.14 * tnoise(cp.xz * 0.35 + cp.y * 0.2 + 5.0);
		h = 0.5 + (tnoise(uv * 40.0) - 0.5) * 0.3 * keep(0.025, px);
	} else if (pattern == 6) {
		vec2 camo_uv = vehicle_surface ? uv * 2.4 : uv;
		float c1 = tfbm(camo_uv * 1.0 + off);
		float c2 = tfbm(camo_uv * 1.25 + off + 13.0);
		float c3 = tfbm(camo_uv * 1.6 + off + 29.0);
		col = col_a;
		col = mix(col, col_b, smoothstep(0.5 - sw, 0.53 + sw, c1));
		col = mix(col, col_c, smoothstep(0.56 - sw, 0.59 + sw, c2));
		col = mix(col, col_d, smoothstep(0.62 - sw, 0.65 + sw, c3));
		col *= 0.92 + 0.12 * tnoise(uv * 23.0);
		h = 0.5 + tnoise(uv * 30.0) * 0.2;
		if (worn_armour) {
			// Keep the patina attached to the moving panel. The same worn
			// patches interrupt the paint sheen and collect dirt below.
			float wear = smoothstep(0.19, 0.42, armour_wear(uv * 0.46 + off));
			float runoff = smoothstep(0.26, 0.35, armour_wear(uv * vec2(4.1,0.42) + off));
			col *= mix(1.0, mix(0.91, 1.02, runoff), 1.0-abs(tn.y));
			float recess = 1.0 - smoothstep(0.18, 0.48, wear);
			float dust = smoothstep(0.28, 0.70, wear) * (1.0 - smoothstep(0.2, 1.6, above));
			col *= mix(0.85, 1.09, wear);
			col = mix(col, vec3(0.055,0.041,0.027), recess * 0.22);
			col = mix(col, vec3(0.19,0.145,0.086), dust * 0.25);
			r = mix(0.55, 0.93, wear);
			h += wear * 0.13;
			if (armour_section >= 0.0) {
				vec3 minimum = armour_section < 0.5 ? vec3(-1.92,-0.10,-4.05) : vec3(-1.92,-0.12,-3.36);
				vec3 size = armour_section < 0.5 ? vec3(3.84,1.92,8.0) : vec3(3.84,1.92,6.72);
				vec3 uvw = clamp((tp + normalize(tn)*0.022 - minimum)/size, vec3(0.0), vec3(1.0));
				float slice = uvw.z*255.0;
				vec3 field = mix(armour_slice(uvw.xy,floor(slice)),armour_slice(uvw.xy,min(255.0,floor(slice)+1.0)),fract(slice));
				// Dust catches on upward-facing plate and collects against raised fittings.
				float shelf = smoothstep(0.22, 0.85, tn.y) * smoothstep(0.22, 0.36, armour_wear(uv * 0.69));
				col = mix(col, vec3(0.34, 0.26, 0.15), shelf * (0.21 + 0.19 * field.r));
				r = mix(r, 0.94, shelf);
				AO = 1.0 - field.r * 0.73;
				AO_LIGHT_AFFECT = 0.17;
				col *= 1.0 - field.b * 0.32;
				float chip = field.g * smoothstep(0.54,0.85,wear);
				col = mix(col,vec3(0.22,0.20,0.16),chip*0.46);
				m = mix(m,0.56,chip);
				r = mix(r,0.47,chip);
			}
		}
	} else if (pattern == 7) {
		col = col_a * (0.9 + 0.14 * tnoise(uv * 7.0 + off));
		float wear = smoothstep(0.68 - sw, 0.74 + sw, tfbm(uv * 3.5 + off));
		col = mix(col, col_b, wear);
		kit_chip = wear;
		m = mix(metal, 0.85, wear);
		r = mix(rough, 0.35, wear);
		float rs = tfbm(vec2(uv.x * 5.0, uv.y * 0.6) + off) * (0.4 + rust);
		col = mix(col, vec3(0.32, 0.17, 0.08), smoothstep(0.55, 0.8, rs) * (0.08 + rust * 0.7));
		h = 0.6 - wear * 0.3 + tnoise(uv * 50.0) * 0.05;
	} else if (pattern == 8) {
		float n = tfbm(uv * 1.7 + off);
		col = mix(col_b, col_a, n) * (0.85 + 0.25 * tnoise(uv * 19.0));
		float peb = smoothstep(0.86, 0.93, h12(floor(uv * 14.0) + off)) * keep(0.07, px);
		col = mix(col, col * 1.45 + vec3(0.015), peb * 0.6);  // stones a shade lighter than the soil
		h = n * 0.7 + peb * 0.4;
	} else if (pattern == 9) {
		float ridge = mix(0.5, 0.5 + 0.5 * sin(uv.x * 6.2831 / 0.09), keep(0.09, px));
		col = col_a * (0.82 + 0.18 * ridge) * (0.9 + 0.15 * tnoise(uv * 4.0 + off));
		float rs = tfbm(vec2(uv.x * 2.0, uv.y * 0.4) + off);
		col = mix(col, col_b, smoothstep(0.55, 0.85, rs) * 0.8);
		h = ridge;
	} else if (pattern == 10) {
		float weave = ((sin(uv.x * 380.0) * sin(uv.y * 380.0)) * 0.5) * keep(0.0165, px) + 0.5;
		float fold = tfbm(uv * 1.3 + off);
		col = mix(col_b, col_a, fold) * (0.95 + weave * 0.08);
		h = fold * 0.8 + weave * 0.1;
	} else if (pattern == 11) {
		// coursed rubble: courses of three heights in turn (a mason lays what
		// the quarry gives him), stones of their own lengths in each course,
		// each stone its own shade, bedded in pale lime mortar that the
		// stones' rounded edges stand proud of
		float kb = keep(0.22, px);
		float band3 = uv.y / 0.86;
		float set3 = floor(band3);
		float in3 = fract(band3) * 0.86;
		float row = set3 * 3.0 + step(0.34, in3) + step(0.56, in3);
		float y0 = in3 < 0.34 ? 0.0 : (in3 < 0.56 ? 0.34 : 0.56);
		float rh = in3 < 0.34 ? 0.34 : (in3 < 0.56 ? 0.22 : 0.3);
		float sl = mix(0.38, 0.72, h12(vec2(row, 1.3 + off.y)));
		vec2 q = vec2(uv.x / sl + h12(vec2(row, 3.7 + off.x)), (in3 - y0) / rh);
		vec2 cell = vec2(floor(q.x), row);
		vec2 f = vec2(fract(q.x), q.y);
		// Recessed pointing occupies centimetres, not most of a small stone.
		float kj = keep(0.06, px);
		float ex = 0.022 / sl;
		float ey = 0.018 / rh;
		float e = mix(0.86, smoothstep(0.0, ex * 1.6, f.x) * smoothstep(1.0, 1.0 - ex * 1.6, f.x) * smoothstep(0.0, ey * 1.6, f.y) * smoothstep(1.0, 1.0 - ey * 1.6, f.y), kj);
		float rb = mix(0.5, h12(cell + off), kb);
		float warm = mix(0.5, h12(cell * 1.7 + 4.1 + off), kb);
		vec3 sc = mix(col_a, col_c, rb) * mix(vec3(1.0), vec3(1.06, 1.0, 0.9), smoothstep(0.55, 0.9, warm) * kb);
		// Fade each grain band independently before it becomes subpixel.
		float grain = mix(0.5, tnoise(uv * 13.0), keep(1.0 / 13.0, px));
		float mortar_grain = mix(0.5, tnoise(uv * 31.0), keep(1.0 / 31.0, px));
		float relief = mix(0.5, tnoise(uv * 9.0 + rb * 10.0), keep(1.0 / 9.0, px));
		sc *= (0.8 + 0.3 * grain) * mix(1.0, 0.86 + 0.28 * h12(cell * 2.3 + off), kb);
		vec3 mortar = mix(col_b, col_a * 1.08, 0.55) * (0.92 + 0.12 * mortar_grain);
		col = mix(mortar, sc, e);
		// Porous lime remains matte beside the slightly smoother stone faces.
		r = mix(0.98, clamp(rough - 0.04 + 0.06 * rb, 0.8, 0.96), e);
		// About a centimetre of relief at the stone preset, not deep grooves.
		h = e * (0.25 + 0.08 * relief);
	} else if (pattern == 24 && seams < 0.5) {
		// a stone set on edge along a field-stone wall's top: the part is the
		// stone (its shade in its vertex colours), so here only what its face
		// is like: mottled, gritty, pitted, and pale crusts of lichen on the
		// faces turned up to the rain
		float g1 = tnoise(uv * 9.0);
		float g2 = mix(0.5, tnoise(uv * 31.0 + 3.1), keep(0.03, px));
		col = col_a * (0.78 + 0.3 * g1) * (0.88 + 0.2 * tnoise(uv * 2.6 + 5.0));
		float pit = smoothstep(0.58, 0.85, g2);
		col *= 1.0 - 0.16 * pit;
		float lichen = smoothstep(0.64, 0.72, tnoise(uv * 5.5 + 2.7)) * smoothstep(0.2, 0.7, tn.y) * keep(0.08, px);
		col = mix(col, col_a * vec3(1.2, 1.22, 1.08), lichen * 0.6);
		h = 0.5 + 0.3 * g1 + 0.08 * g2 - 0.05 * pit;
		r = min(rough + 0.03, 0.98);
	} else if (pattern == 24) {
		// random rubble, laid as a waller lays field stones: stones of every
		// size and shape (longer than they are tall), each its own tone,
		// pointed between with mortar sunk back from their faces
		vec2 sq = uv / vec2(0.3, 0.22);
		vec2 ic = floor(sq);
		vec2 fc = fract(sq);
		float d1 = 8.0;
		float d2 = 8.0;
		vec2 id = vec2(0.0);
		for (int j = -1; j <= 1; j++) {
			for (int i = -1; i <= 1; i++) {
				vec2 g = vec2(float(i), float(j));
				vec2 o = vec2(h12(ic + g + off), h12(ic + g + off + 17.3)) * vec2(0.84, 0.6) + vec2(0.08, 0.2);
				vec2 dv = g + o - fc;
				dv.y *= 1.6;
				float dd = dot(dv, dv);
				if (dd < d1) { d2 = d1; d1 = dd; id = ic + g; }
				else if (dd < d2) { d2 = dd; }
			}
		}
		float edge = sqrt(d2) - sqrt(d1);
		float kb = keep(0.22, px);
		// each stone rounded: its middle stands proud, its edges fall away
		// into the joint (so the mortar line wanders, thick at the corners)
		float dome = 1.0 - smoothstep(0.0, 0.7, sqrt(d1));
		float e = mix(0.84, smoothstep(0.05, 0.2, edge + dome * 0.06), kb);
		float rb = mix(0.5, h12(id + off + 3.1), kb);
		float tone = mix(0.5, h12(id + 7.7), kb);
		vec3 sc = mix(mix(col_a, col_c, rb), col_a * vec3(1.05, 0.95, 0.82), step(0.82, tone) * 0.6) * (0.8 + 0.3 * tnoise(uv * 11.0)) * mix(1.0, 0.84 + 0.3 * tone, kb);
		sc *= mix(1.0, 0.82 + 0.24 * dome, kb);
		col = mix(col_b * 0.7, sc, e);
		h = e * (0.55 + 0.45 * dome) * (0.85 + 0.15 * tnoise(uv * 7.0 + rb * 9.0));
	} else if (pattern == 12) {
		float fib = tfbm(vec2(uv.x * 9.0, uv.y * 0.8) + off);
		col = mix(col_b, col_a, fib);
		h = fib;
	} else if (pattern == 13) {
		float link = fract(uv.y / 0.16);
		float ridge = mix(0.6, smoothstep(0.1, 0.2, link) * smoothstep(0.9, 0.8, link), keep(0.08, px));
		col = mix(col_a, col_b, (1.0 - ridge) * 0.4) * (0.85 + 0.25 * tnoise(uv * 20.0));
		h = ridge;
	} else if (pattern == 15) {
		float kt = keep(0.45, px);
		vec2 q = uv / 0.45;
		vec2 cell = floor(q);
		vec2 f = fract(q);
		float e = mix(0.9, smoothstep(0.0, 0.04, f.x) * smoothstep(1.0, 0.96, f.x) * smoothstep(0.0, 0.04, f.y) * smoothstep(1.0, 0.96, f.y), keep(0.12, px));
		float rb = mix(0.5, h12(cell + off), kt);
		vec3 tc = mix(col_a, col_c, mix(0.3, step(0.5, mod(cell.x + cell.y, 2.0)) * 0.6, kt)) * (0.85 + 0.25 * rb);
		float dirt = tfbm(uv * 0.8 + off);
		tc = mix(tc, col_b, smoothstep(0.45, 0.75, dirt) * 0.6);
		col = mix(col_b * 0.7, tc, e);
		h = e * 0.8 + tnoise(uv * 40.0) * 0.05;
		r = mix(0.95, rough - dirt * 0.2, e);
	} else if (pattern == 16) {
		// (cell 0: a single cell modelled on its own - no seams, no bulge drawn in)
		float has_cell = step(0.01, cell_w);
		vec2 q = uv / max(cell_w, 0.01);
		vec2 hcell = floor(q) * has_cell;
		vec2 f = fract(q);
		vec2 c2 = f - 0.5;
		float bulge = mix(0.5, clamp(1.0 - dot(c2, c2) * 2.2, 0.0, 1.0), has_cell);
		float seam = (1.0 - smoothstep(0.0, 0.035, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)))) * keep(0.1, px) * has_cell;
		vec2 wq = fract(uv / 0.075);
		float wire = (1.0 - smoothstep(0.0, 0.12, min(min(wq.x, 1.0 - wq.x), min(wq.y, 1.0 - wq.y)))) * keep(0.04, px) + 0.15 * (1.0 - keep(0.04, px));
		float stain = tfbm(uv * 1.3 + off);
		vec3 fab = mix(col_a, col_b, smoothstep(0.35, 0.8, stain) * 0.8) * (0.85 + 0.25 * mix(0.5, h12(hcell + off), keep(max(cell_w, 0.01), px) * has_cell));
		col = mix(fab, col_c, max(wire * 0.55, seam * 0.8));
		h = bulge * 0.8 - wire * 0.1 - seam * 0.5;
		m = mix(0.0, 0.6, wire * 0.6);
	} else if (pattern == 31) {
		// a scan's own skin, where its UVs say (MaterialPresets' "scan")
		col = texture(photo_color, UV).rgb / max(photo_mean, vec3(0.02)) * col_a;
		h = 0.5;
	} else if (pattern == 14) {
		col = col_a * (0.95 + 0.08 * tnoise(uv * 30.0));
		h = 0.5;
	} else if (pattern == 27) {
		// A road sign's retroreflective sheeting: a smooth film over a layer of
		// tiny prisms, sealed in cells a few millimetres across. Up close the
		// seals quilt the face in a faint diamond lattice and each cell's
		// prisms catch the light a little differently; a few metres off they
		// are finer than a pixel and fade to the film's own colour (keep)
		// before they could shimmer.
		vec2 q = vec2(uv.x + uv.y, uv.x - uv.y) * (0.7071 / 0.007);
		vec2 f = fract(q);
		float kc = keep(0.007, px);
		float seal = (1.0 - smoothstep(0.0, 0.12, min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)))) * kc;
		float glint = (h12(floor(q)) - 0.5) * kc;
		col = col_a * (1.0 - 0.018 * seal) * (1.0 + 0.03 * glint);
		r = rough + glint * 0.12 + seal * 0.05;
		h = 0.5;
	} else if (pattern == 28) {
		// Bare metal as a sign's maker and the highways crew leave it: mill-
		// finish aluminium (a sign's blank, its rails) with its oxide grown in
		// soft mottles, duller in some and brighter where it's thin, and the
		// faint lines the rolls left along the sheet (`seams`; at 0 the
		// galvanised tube and fittings instead, spangled). No relief: the
		// sheet is flat.
		float mot = tfbm(uv * 1.8 + off + 3.3);
		float roll = (tnoise(vec2(uv.x * 0.25, uv.y * 170.0)) - 0.5) * keep(1.0 / 170.0, px) * seams;
		col = col_a * (0.88 + 0.24 * mot) * (1.0 + roll * 0.07);
		r = rough + (0.5 - mot) * 0.16 - roll * 0.08;
		h = 0.5;
		if (seams > 0.5) {
			// a sheet's years out of doors: its oxide grown in chalky pale
			// blooms, and dark tide marks where the rain dried on it in runs
			float bloom = smoothstep(0.55, 0.78, tfbm(uv * 3.2 + 7.7));
			col = mix(col, col * 1.1 + vec3(0.03), bloom * 0.6);
			r = mix(r, 0.82, bloom);
			float tide = smoothstep(0.6, 0.85, tnoise(vec2(uv.x * 14.0, uv.y * 1.6 + 2.9))) * keep(0.07, px);
			col *= 1.0 - tide * 0.2;
		}
		if (seams < 0.5) {
			// hot-dip zinc's spangle: crystals a couple of centimetres across,
			// each turned its own way to the light, so each its own sheen (gone
			// before they're small enough to sparkle)
			vec2 sq = uv * 45.0;
			vec2 ic = floor(sq);
			vec2 fc = fract(sq);
			float d1 = 8.0;
			vec2 id = ic;
			for (int j = -1; j <= 1; j++) {
				for (int i = -1; i <= 1; i++) {
					vec2 g = vec2(float(i), float(j));
					vec2 dv = g + vec2(h12(ic + g), h12(ic + g + 17.3)) - fc;
					float dd = dot(dv, dv);
					if (dd < d1) { d1 = dd; id = ic + g; }
				}
			}
			float facet = (h12(id + 3.7) - 0.5) * keep(1.0 / 45.0, px);
			col *= 1.0 + facet * 0.1;
			r += facet * 0.22;
		}
	} else {
		col = col_a * (0.92 + 0.12 * tnoise(uv * 5.0 + off));
		h = 0.5 + tnoise(uv * 20.0) * 0.1;
	}
	float corrosion = 0.0;
	float finish_film = 0.0;
	float finish_fade = 0.0;
	float paint_edge = 0.0;
	float paint_chip = 0.0;
	float paint_stain = 0.0;
	float rim = 0.0;
	float cavity = 0.0;
	float plate = 0.5;
	float grime_run = 0.0;
	if (vehicle_surface) {
		// Paint is a dielectric coating. Only the sparse exposed chips become
		// metallic; rubber, fabric and glass retain their own response.
		if (pattern == 0) { col = col_a; h = 0.5; }
		if (surface_detail) {
			vec3 weights = pow(abs(normalize(tn)), vec3(4.0));
			weights /= max(dot(weights, vec3(1.0)), 0.0001);
			vec3 q = tp * surface_scale;
			vec4 detail = texture(surface_map, q.yz) * weights.x
				+ texture(surface_map, q.xz) * weights.y
				+ texture(surface_map, q.xy) * weights.z;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
			if (surface_normal_strength > 0.0) {
				vec3 nx = texture(surface_normal_map, q.yz).rgb * 2.0 - 1.0;
				vec3 ny = texture(surface_normal_map, q.xz).rgb * 2.0 - 1.0;
				vec3 nz = texture(surface_normal_map, q.xy).rgb * 2.0 - 1.0;
				// Project tangent slopes, then remove their normal component. A flat
				// map preserves the geometric normal on every face and at blends.
				vec3 slope = vec3(0.0, nx.x, nx.y) * weights.x
					+ vec3(ny.x, 0.0, ny.y) * weights.y + vec3(nz.x, nz.y, 0.0) * weights.z;
				vec3 base = normalize(tn);
				slope -= base * dot(slope, base);
				NORMAL = normalize(vehicle_normal_basis * normalize(base + slope * surface_normal_strength));
			}
#endif
			h = (pattern == 13 || pattern == 5) ? h + (detail.r - 0.5) * 0.15 : detail.r;
			r = clamp(rough + (detail.g - 0.5) * surface_roughness, 0.06, 1.0);
			col *= 1.0 + (detail.a - 0.5) * surface_tone;
			corrosion = detail.b * surface_corrosion;
			// Broad weathering and fine relief have separate physical scales. Local
			// coordinates keep both attached to moving and rotating assemblies.
			if (surface_paint_wear > 0.0) {
				// UV belongs to the original body piece, so a baked chassis retains
				// panel edges without drawing a repeated grid across the vehicle.
				vec2 border = min(UV, vec2(1.0) - UV);
				float edge_distance = min(border.x, border.y);
				float aa = max(fwidth(edge_distance), 0.0001);
				float broken = tnoise(tp.xz * 430.0 + tp.y * 237.0);
				paint_edge = (1.0 - smoothstep(0.004, 0.022 + aa, edge_distance)) * surface_paint_wear * min(1.0, 0.022 / aa);
				paint_chip = paint_edge * smoothstep(0.51, 0.69, broken);
				paint_edge *= 0.3 + 0.7 * tnoise(tp.xz * 85.0 + tp.y * 43.0);
				// Narrow runoff, with irregular lengths, reads down upright skins.
				float runs = tnoise(vec2((tp.x + tp.z) * 100.0, tp.y * 8.0));
				paint_stain = smoothstep(0.60, 0.78, runs) * (1.0 - abs(normalize(tn).y)) * surface_paint_wear;
				r += paint_stain * 0.18;
			}
			// Edges that catch the light. Where a part's skin turns over (a
			// rolled edge, a fender's lip, a rounded turret's shoulder, a car's
			// wing line) its shading normal swings round within a few
			// centimetres; the paint there is rubbed thin and polished by
			// boots, hands and brush, and the curve throws a hard little
			// highlight. How fast the normal turns per metre across this pixel
			// is that curvature (one over the edge's radius): flat-shaded plate
			// has none, a hollow turns the other way and holds dirt instead, and
			// an edge narrower than a few pixels fades out rather than sparkle.
			vec3 sn = normalize(tn);
			vec3 dpx = dFdx(tp);
			vec3 dpy = dFdy(tp);
			float lx = max(dot(dpx, dpx), 1e-10);
			float ly = max(dot(dpy, dpy), 1e-10);
			float curve = 0.5 * (dot(dFdx(sn), dpx) / lx + dot(dFdy(sn), dpy) / ly);
			float foot = sqrt(max(lx, ly));
			// (a tube or a barrel turns over all the way round, and isn't worn
			// all over: the rubbing breaks up along it, with the map's own wear)
			rim = smoothstep(8.0, 30.0, curve) * keep(1.6 / max(curve, 0.1), foot) * smoothstep(0.3, 0.6, detail.g);
			cavity = smoothstep(4.0, 16.0, -curve) * keep(1.6 / max(-curve, 0.1), foot);
			// No two plates of a hull hold quite the same paint: each was
			// sprayed, touched up and faded on its own, so neighbouring panels
			// sit a shade apart. A flat face keeps one tone (read from its plane:
			// which way it faces and how far out from the model's middle), a
			// curved skin drifts slowly across it, and a moving turret keeps
			// its own. (A tube or a drum turns its normal right round within
			// a hand's breadth: there the tone would band like a reflection
			// down it, so anything that round keeps the one coat.)
			plate = mix(tnoise(vec2(dot(sn, vec3(2.3, 3.1, 1.7)), dot(sn, tp) * 1.9) + 7.3), 0.5, smoothstep(0.4, 2.0, abs(curve)));
			float broad = tnoise(tp.xz * 18.0 + tp.y * 3.7);
			float streak = tnoise(vec2((tp.x + tp.z) * 130.0, tp.y * 9.0));
			float upward = smoothstep(0.15, 0.8, normalize(tn).y);
			finish_film = surface_weather * (0.20 + 0.50 * broad) * (0.45 + 0.55 * upward);
			finish_fade = surface_weather * (broad - 0.45) * 0.35;
			// From the battle camera that fine film averages out to one even
			// coat. Real dust lies in drifts a hand to a metre across, thick in
			// the lee of whatever stands on a deck and swept thin where the
			// crew walk, and rain and spray run the grime down the sides in
			// streaks a few centimetres wide: sizes the camera still resolves.
			float drift = tnoise(tp.xz * 1.1 + tp.y * 0.4 + 2.9);
			finish_film *= mix(1.0, 0.2 + 1.7 * smoothstep(0.3, 0.72, drift), upward);
			float run = tnoise(vec2((tp.x + tp.z) * 9.0, tp.y * 0.8 + 1.3)) + (drift - 0.5) * 0.5;
			grime_run = surface_weather * smoothstep(0.55, 0.85, run) * (1.0 - upward);
			r += surface_weather * (streak - 0.5) * (1.0 - upward) * 0.16;
			vec2 grain_uv = an.y > an.x && an.y > an.z ? tp.xz : (an.x > an.z ? tp.zy : tp.xy);
			float pixel = max(length(dFdx(grain_uv)), length(dFdy(grain_uv)));
			float grain = tnoise(grain_uv * 260.0);
			if (surface_finish == 3) {
				// Brushing runs along the surface, with roughness rather than
				// painted bright lines. It fades before it can crawl at distance.
				grain = tnoise(grain_uv * vec2(4.0, 520.0));
				r += (grain - 0.5) * surface_grain * keep(0.025, pixel);
			} else if (surface_finish == 2) {
				float weave = sin(grain_uv.x * 1256.637) * sin(grain_uv.y * 1256.637);
				h += weave * 0.12 * surface_grain * keep(0.005, pixel);
				col *= 1.0 + (detail.a - 0.5) * 0.32;
				// Sewn panels supply UVs; ordinary cloth meshes keep their own weave.
				vec2 hem = min(UV, vec2(1.0) - UV);
				float hem_distance = min(hem.x, hem.y);
				float stitch = (1.0 - smoothstep(0.006, 0.015, abs(hem_distance - 0.035)))
					* step(0.45, fract((UV.x + UV.y) * 65.0)) * keep(0.018, pixel);
				col *= 1.0 + stitch * 0.28;
			} else if (surface_finish == 1 || surface_finish == 7 || surface_finish == 4) {
				h += (grain - 0.5) * surface_grain * keep(0.025, pixel);
				r += (grain - 0.5) * surface_grain * 0.15;
				if (surface_finish == 4) {
					// A non-skid deck wears unevenly: boots polish its grit pale
					// and smoother along the ways the crew walk, and oil, fuel
					// and spent brass stain it dark round the guns and hatches,
					// in patches a metre or two across that read from above.
					float worn_way = tnoise(tp.xz * 0.45 + 3.7) + (drift - 0.5) * 0.4;
					col *= mix(0.8, 1.2, smoothstep(0.3, 0.75, worn_way));
					r = mix(r, r * 0.82, smoothstep(0.55, 0.8, worn_way));
				}
			} else if (surface_finish == 0 && surface_paint_wear > 0.0 && pixel < 0.008) {
				// A service coat from a few steps away: sprayed thick over sand-
				// finished plate, so it's finely rough; nicked by stones and
				// boots, each nick's lip pale and its middle dark primer, in
				// scatters that thicken toward the ground; scored here and there
				// by branches; and spattered with dried mud down low. (Only close
				// by: further off all of it is finer than a pixel.)
				float close_by = 1.0 - smoothstep(0.0045, 0.008, pixel);
				float low = 1.0 - smoothstep(0.5, 1.7, above);
				float scatter = smoothstep(0.55, 0.85, tnoise(grain_uv * 2.7 + 6.1) + low * 0.12);
				float nick = tnoise(grain_uv * 88.0 + 3.3) + (tnoise(grain_uv * 210.0) - 0.5) * 0.35 - (1.0 - scatter) * 0.22;
				float lip = smoothstep(0.84, 0.88, nick) * close_by;
				float bare = smoothstep(0.89, 0.93, nick) * close_by;
				float scored = smoothstep(0.9, 0.96, tnoise(vec2(grain_uv.x * 2.2 + grain_uv.y * 0.5, grain_uv.y * 210.0 - grain_uv.x * 17.0) + 8.7))
					* smoothstep(0.55, 0.75, tnoise(grain_uv * 1.9 + 21.0)) * close_by;
				float mud = smoothstep(0.7, 0.8, tnoise(grain_uv * 74.0 + 17.0) * 0.55 + tnoise(grain_uv * 7.0 + 4.0) * 0.45 + (low - 0.7) * 0.25) * low * close_by;
				col *= 1.0 + (grain - 0.5) * 0.14 * keep(0.004, pixel);
				col = mix(col, col * 1.45 + vec3(0.03), max(lip * 0.6, scored * 0.5));
				col = mix(col, vec3(0.05, 0.042, 0.036), bare * 0.8);
				col = mix(col, vec3(0.16, 0.12, 0.078) * (0.8 + 0.4 * grain), mud * 0.6);
				r = mix(r + (grain - 0.5) * 0.12, 0.93, max(mud, bare));
				h += ((grain - 0.5) * 0.12 - lip * 0.1 - bare * 0.12 + mud * 0.22) * close_by;
			} else if (surface_finish == 5) {
				float fibres = tnoise(grain_uv * vec2(3.0, 180.0));
				h += (fibres - 0.5) * surface_grain * keep(0.04, pixel);
				col *= 0.88 + 0.24 * fibres;
			} else if (surface_finish == 6) {
				// (the colour the part was given, in its vertex colours once merged)
				vec3 given = use_vcolor ? COLOR.rgb * vcolor_k : tint.rgb;
				if (min(given.r, min(given.g, given.b)) < 0.6) {
					// Soot inside a live vehicle's exhaust or muzzle, tinted near black.
					// Char maps have no alpha channel: height supplies their ash variation.
					col *= 0.68 + 0.70 * detail.r;
					h += (grain - 0.5) * surface_grain * 0.18;
				} else {
					// A burnt-out wreck: VehicleModels leaves every part of one
					// untinted. The fire burned inside and rose, so up top the
					// paint burned right off and the bare steel went to rust,
					// dark brown shading to orange, under grey-white ash and pale
					// heat scale where it burned hottest (most on the faces turned
					// up, where the ash settles too). Lower down the fire only
					// scorched the paint, dark and blistered. Soot lies black
					// along the line between the two, where the flames licked
					// but never burned it clean again, and streaks up the sides.
					// A tyre burns away to its steel wire and grey ash, round a
					// rim that went through the hottest fire of all. All of it is
					// matte: the profile's roughness and specular stand.
					vec3 n = normalize(tn);
					// Patches a metre or so across and a third of that, their
					// edges broken by a hand's-width noise and the map's own
					// grain (a few centimetres), so none runs smooth. (Read in a
					// plane skewed through the height, so they lie as round on
					// a side as on top.)
					vec2 sk = vec2(tp.x + tp.y * 0.7, tp.z - tp.y * 0.6);
					float fine = detail.r - 0.5;
					float rag = tnoise(sk * 9.0 + 5.1) - 0.5;
					float grit = tnoise(sk * 31.0 + 9.3) - 0.5;
					float big = tnoise(sk * 1.1 + 3.7) + rag * 0.25;
					float mid = tnoise(sk * 3.1 + 11.0) + rag * 0.35;
					// (a wheel's parts are measured out from its axle: see `above`)
					bool wheel = ground_y > 0.0 && ground_y < 1.0;
					float tyre = wheel ? smoothstep(0.76, 0.82, length(part.yz) / ground_y) : 0.0;
					float heat = wheel ? 0.85 + (big - 0.5) * 0.4
						: smoothstep(0.1, surface_char_low * 2.0, above) + n.y * 0.22 + (big - 0.5) * 0.8;
					// Rust is one brown, varying slowly in shade and finely grained:
					// a crust, not a pattern of patches. Char mottles it, thickest
					// where the fire burned cooler than round about (where it was
					// hottest it burned the steel clean).
					float oxide = clamp(0.5 + (big - 0.5) * 0.5 + (mid - 0.5) * 0.3 + fine * 0.9 + rag * 0.6 + grit * 0.4 + (heat - 0.8) * 0.2, 0.0, 1.0);
					vec3 steel = mix(surface_char_rust * vec3(0.45, 0.42, 0.4), surface_char_rust, oxide);
					// (in places the steel is still grey-brown under its scale,
					// and everywhere pitted dark where flakes of it came away)
					steel = mix(steel, vec3(dot(steel, vec3(0.3, 0.5, 0.2))) * 1.15, clamp((mid - 0.45) * 1.4, 0.0, 0.5));
					steel *= 1.0 - detail.b * 0.4;
					steel = mix(steel, vec3(0.012, 0.011, 0.01), clamp((0.62 - big) * 0.9 + (0.55 - mid) * 0.5 - fine * 0.4, 0.0, 0.7) * (1.0 - upward * 0.75));
					// The ash is a powder: a film over whatever faces up, thickest
					// where it burned hottest, hardly any on the sides, and thin
					// enough everywhere that the rust shows through its grain.
					float ash = clamp(upward * (0.42 + (big - 0.5) * 0.5) + 0.04 + (heat - 1.0) * 0.12 + fine * 0.8 + rag * 0.3 + grit * 0.4, 0.0, 0.8);
					vec3 bare = mix(steel, surface_char_ash * (0.82 + 0.36 * detail.r), ash);
					// (the Abrams' own scorched camouflage, where it has one)
					vec3 scorched = (pattern == 6 ? col * 0.7 : vec3(0.05, 0.043, 0.032)) * (0.75 + 0.5 * detail.r);
					scorched = mix(scorched, steel * 0.7, smoothstep(0.6, 0.85, mid + fine * 0.3) * 0.5);
					vec3 c = mix(scorched, bare, smoothstep(0.3, 0.55, heat));
					// Soot: the tide line, streaks rising up the sides, and the
					// faces turned down, which the flames licked from below.
					float tide = 1.0 - smoothstep(0.0, 0.16, abs(heat - 0.45 + (mid - 0.5) * 0.3));
					// (`grain_uv` runs across a side face and up it; the streaks
					// gather where the fire ran cooler, as the char does)
					float rise = smoothstep(0.52, 0.8, tnoise(vec2(grain_uv.x * 4.0 + rag * 0.6 + 2.0, tp.y * 0.5 - 3.0)) + (mid - 0.5) * 0.3)
						* (1.0 - upward) * smoothstep(0.4, 0.9, heat) * smoothstep(0.7, 0.35, big);
					float under = smoothstep(-0.2, -0.7, n.y);
					float soot = clamp(tide * 0.75 + rise * 0.9 + under * 0.7, 0.0, 1.0);
					c = mix(c, vec3(0.006, 0.0055, 0.005) * (0.7 + 0.8 * detail.r), soot);
					vec3 wire = mix(vec3(0.008), surface_char_ash * 0.55, smoothstep(0.4, 0.7, mid + fine * 0.8));
					wire = mix(wire, surface_char_rust * 0.45, smoothstep(0.55, 0.75, detail.g) * 0.6);
					col = mix(c, wire, tyre);
				}
			}
			// Sparse scuffs use a threshold, not a grey metallic wash over paint.
			float worn = smoothstep(0.74, 0.91, detail.r) * surface_wear;
			col = mix(col, vec3(0.12, 0.13, 0.14), worn);
			m = mix(metal, 0.85, worn);
			r = mix(r, 0.4, worn);
		}
	}
	col *= tint.rgb;
	if (use_vcolor) { col *= COLOR.rgb * vcolor_k; }
	if (kit_weather > 0.0) {
		// Kit left out for years (a playground's frames and moulded panels),
		// in whatever colour it was painted: the sun bleaches what faces up
		// chalky and pale, in patches; where the paint's chipped through the
		// galvanising under it shows dull grey; mud and dust splash up the
		// lowest hand-spans of every leg, thickest at the bottom, where a
		// collar of wet dirt rings it at the rubber; rust blooms just above
		// that, where water stands, and here and there where the coat's
		// broken.
		float kit_h = wpos.y - ground_y;
		float kit_up = smoothstep(0.15, 0.9, tn.y);
		// (moulded plastic's swirl of the mix, a hand across)
		col *= 1.0 + (tnoise(uv * 5.5 + 9.0) - 0.5) * 0.16 * (1.0 - kit_rust) * keep(0.18, px);
		float kit_patch = tnoise(wpos.xz * 1.3 + wpos.y * 0.7 + 3.3);
		float kit_lum = dot(col, vec3(0.3, 0.55, 0.15));
		col = mix(col, vec3(kit_lum) * 1.4 + vec3(0.02), kit_weather * (0.1 + 0.6 * kit_up) * (0.55 + 0.45 * kit_patch));
		col = mix(col, vec3(0.2, 0.21, 0.21) * (0.8 + 0.4 * tnoise(uv * 23.0)) * (kit_lum > 0.25 ? 0.45 : 1.0), kit_chip * kit_weather * kit_rust);
		vec2 kit_side = vec2(wpos.x + wpos.z, wpos.y);
		float kit_reach = 0.3 + (tnoise(kit_side * vec2(7.0, 0.0)) - 0.5) * 0.14;
		float kit_spatter = smoothstep(0.4, 0.6, tnoise(kit_side * 24.0) + (1.0 - kit_h / kit_reach) * 0.5);
		float kit_low = 1.0 - smoothstep(kit_reach * 0.3, kit_reach, kit_h);
		col = mix(col, vec3(0.1, 0.078, 0.055) * (0.85 + 0.3 * kit_patch), kit_low * kit_spatter * 0.85 * kit_weather);
		float kit_collar = 1.0 - smoothstep(0.045, 0.075 + 0.03 * kit_patch, kit_h);
		// (rust: brown, in patches and runs, thickest low down; never a band)
		float kit_run = tnoise(vec2(kit_side.x * 18.0, kit_side.y * 2.2) + 41.0);
		float kit_foot = (1.0 - smoothstep(0.05, 0.3, kit_h)) * (1.0 - kit_collar) * smoothstep(0.55, 0.72, tnoise(uv * 9.0 + 3.0) * 0.6 + kit_run * 0.4);
		float kit_bloom = clamp(smoothstep(0.78, 0.86, tnoise(uv * 7.0 + 13.0) + (tnoise(uv * 23.0) - 0.5) * 0.2) * 0.75 + kit_foot, 0.0, 1.0);
		kit_bloom *= kit_rust;
		col = mix(col, vec3(0.075, 0.035, 0.015) * (0.6 + 0.8 * tnoise(uv * 31.0)), kit_bloom * kit_weather * (1.0 - kit_up * 0.6));
		col = mix(col, vec3(0.035, 0.028, 0.02), kit_collar * kit_weather);
		r = mix(r, 0.92, max(kit_low * kit_spatter, kit_bloom) * kit_weather);
		r = mix(r, 0.55, kit_collar * kit_weather);
		m *= 1.0 - max(kit_bloom, kit_collar) * kit_weather;
	}
	if (pattern == 27) {
		// A sign's years on it (after the part's colour, which they act on):
		// the sun bleaches a coloured film's dye toward a paler, pinker red (or
		// a greyer blue), in patches as its batches and the shade it had fell,
		// while white only dulls; a film of road grime settles over it all,
		// and the rain runs it down the face in faint streaks.
		float peak = max(col.r, max(col.g, col.b));
		float bleach = 0.04 * smoothstep(0.36, 0.74, tfbm(uv * 1.6 + 5.1));
		col += (vec3(peak) - col) * bleach;
		// (the runs: a few faint ones a couple of centimetres wide, down the
		// face from where the rain gathers along the top)
		float run = smoothstep(0.52, 0.8, tnoise(vec2(uv.x * 22.0, uv.y * 0.9 + 3.3)))
			* smoothstep(0.3, 0.65, tnoise(vec2(uv.x * 6.0, uv.y * 1.8 + 1.7))) * keep(0.04, px);
		float filmed = 0.03 + 0.1 * smoothstep(0.3, 0.8, tfbm(uv * 4.0 + 2.1)) + 0.3 * run;
		col = mix(col, vec3(0.04, 0.034, 0.026), filmed);
		r = mix(r, 0.6, filmed);
	}
	if (pattern == 27 || pattern == 28) {
		// What the traffic throws up thins with height, so a sign is dirtier
		// toward its lower edge than its top, face and back (its height over
		// the ground, as the grime at a wall's foot takes it); and dust settles
		// on whatever faces up: a rail's top edge, the fold along a sign's top.
		float spray = 1.0 - smoothstep(1.1, 2.8, wpos.y - ground_y);
		float settled = smoothstep(0.55, 0.9, tn.y) * (0.6 + 0.4 * tnoise(uv * 6.0 + 1.3));
		float dirtied = clamp(spray * 0.65 + settled * 0.42, 0.0, 0.65);
		// (road grime is a dark brown: it darkens and browns a red, never
		// pinks it, and browns a white)
		col = mix(col, vec3(0.05, 0.034, 0.02), dirtied);
		r = mix(r, 0.8, dirtied);
		m *= 1.0 - dirtied;
	}
	if (paint_on) {
		vec3 meant = col_a * tint.rgb * (use_vcolor ? COLOR.rgb * vcolor_k : vec3(1.0));
		col = camo_paint(col, meant, wpos, tn, wpos.y - ground_y, r, m);
	}
	// Rust is an oxide, not reflective steel tinted orange. Apply after the
	// part tint so corroded fittings retain their mineral color.
	col = mix(col, mix(vec3(0.09, 0.032, 0.012), vec3(0.28, 0.12, 0.035), corrosion), corrosion);
	m = mix(m, 0.0, corrosion);
	r = mix(r, 0.94, corrosion);
	if (vehicle_surface) {
		col *= 1.0 + finish_fade;
		col *= 1.0 - paint_stain * 0.08;
		// Rubbed paint lightens first, with small dark primer chips rather than
		// bright silver outlining every polygon. Paint stays nonmetallic.
		col = mix(col, col * 1.35 + vec3(0.025), paint_edge * 0.65);
		col = mix(col, vec3(0.075, 0.08, 0.07), paint_chip * 0.45);
		r = mix(r, 0.84, paint_chip);
		// A thin dry film softens reflections without repainting faction colours.
		col = mix(col, col * 0.72 + vec3(0.10, 0.085, 0.06), finish_film);
		r = mix(r, 0.92, finish_film);
		m *= 1.0 - finish_film;
		// Paint takes a plate's own tone (a service coat more than a car's
		// factory finish) and wears bright on its rolled edges; paint, bare
		// metal and moulded plastic polish there; dirt packs into hollows.
		float paint = surface_finish == 0 ? 1.0 : 0.0;
		col *= 1.0 + (plate - 0.5) * (0.06 + 0.1 * surface_paint_wear) * paint;
		col = mix(col, col * 1.3 + vec3(0.02), rim * paint * 0.6);
		r = mix(r, r * 0.5, (surface_finish == 0 || surface_finish == 3 || surface_finish == 7) ? rim : 0.0);
		col *= 1.0 - cavity * 0.2;
		col *= 1.0 - grime_run * 0.38;
	}
	// broad, soft variation across a surface (sun-bleached, weathered, damp
	// patches): large enough never to alias, it keeps big walls from looking flat
	vec3 weather_pos = vehicle_surface ? tp : wpos;
	float macro = tfbm(weather_pos.xz * 0.11 + weather_pos.y * 0.07 + off * 0.2);
	if (vehicle_surface) { col *= 0.96 + 0.08 * macro; }
	else if (pattern == 21) { col *= mix(1.0, 0.88 + 0.24 * macro, weathering); }
	else if (pattern == 23) { col *= 0.93 + 0.14 * macro; }
	else if (pattern != 18 && pattern != 22 && pattern != 26 && pattern != 29 && pattern != 30) { col *= 0.88 + 0.24 * macro; }
	// grime and dust toward the ground
	float dirt = 0.0;
	// (a pixel's span of the wall, for its wear's edges: taken out here, where
	// every pixel still runs the same code)
	float wear_lw = fwidth(wpos.y);
	float wear_px = max(fwidth(wpos.x), fwidth(wpos.z));
	if (vehicle_surface) {
		if (grime > 0.0 && surface_mud > 0.0) {
			// Tracks and tyres throw mud up the lower hull: a wet crust low down,
			// its edge wandering in lobes and splashes along the side, and above
			// it a drier, paler dust that thins out higher up and settles most on
			// whatever faces up. (A boat's still waterline keeps a level edge.)
			// (one noise read for the splashes; the surface's own relief, h,
			// breaks them up finer and lets mud fill its recesses first)
			float blot = tnoise(vec2(tp.x + tp.z, tp.y * 1.4) * 3.4 + 5.3);
			float fleck = clamp(h, 0.0, 1.0);
			// how far down into the mud this point is: 1 at the ground, 0 at the line
			float depth = 1.0 - above / surface_mud + (0.5 - h) * 0.25;
			float rag = ((blot - 0.5) * 1.8 + (fleck - 0.5) * 0.6) * surface_splash;
			float from = 0.35 * surface_splash;
			float mud = smoothstep(from, from + mix(0.06, 0.4, surface_splash), depth + rag) * grime * (0.7 + 0.3 * fleck);
			float dust = smoothstep(-0.8, 0.2, depth + rag * 0.6) * grime * 0.45
				* (0.65 + 0.35 * smoothstep(-0.2, 0.7, tn.y));
			col = mix(col, surface_dust_col * (0.9 + 0.2 * blot), dust);
			col = mix(col, surface_mud_col * (0.75 + 0.5 * fleck), mud * 0.7);
			dirt = max(mud, dust);
			// dried mud is matte, and hides the clear coat and bare metal under it
			r = mix(r, 0.94, dirt);
		}
		if (surface_wet > 0.0) {
			// A boat afloat is wet for a hand or two above the water all along
			// her side, where the slop alongside laps and the spray runs back
			// down, its top edge drying in uneven tongues. Wet paint goes a
			// shade darker and the stain on it darker still, and all of it
			// glossy. It's measured in the world, from the water's surface, so
			// it rides on the hull as she heaves and rolls; a boat hauled out on
			// a beach or a trailer stands clear of it and stays dry.
			float sea = wpos.y - surface_sea;
			float tongue = tnoise(vec2((tp.x + tp.z) * 1.3, tp.y * 0.2 + 4.7));
			float top = surface_wet * (0.45 + 0.9 * tongue);
			float awash = 1.0 - smoothstep(top * 0.55, top, sea);
			col *= 1.0 - awash * (0.16 + 0.3 * dirt);
			r = mix(r, 0.14, awash * 0.85);
		}
	} else {
		float low = 1.0 - smoothstep(0.0, 0.9, weather_pos.y - ground_y);
		float gn = tnoise(uv * 2.0 + off);
		dirt = low * grime * (0.6 + 0.4 * gn) * (1.0 - masonry * 0.45);
		col = mix(col, col * 0.62 + vec3(0.05, 0.04, 0.02), dirt);
		if (road_film > 0.0) {
			// Wheels throw the road's water up whatever stands by the kerb,
			// and it dries to a dull film of dust up the lowest hand-spans,
			// thick at the foot and thinning out in blotches and runs above.
			// (Grime's darkening alone doesn't show on black paint.)
			float blot = tnoise(vec2((tp.x + tp.z) * 14.0, tp.y * 3.0) + off);
			float film = (1.0 - smoothstep(0.1, 0.4, weather_pos.y - ground_y + (blot - 0.5) * 0.16)) * road_film;
			film *= 0.2 + 0.4 * tnoise(uv * 11.0 + off);
			col = mix(col, vec3(0.22, 0.2, 0.17), film);
			r = mix(r, 0.7, film);
		}
		if (masonry > 0.0 && an.y < 0.6) {
			float crack = 0.0;
			vec4 wear = wall_wear(wpos, an, wpos.y - ground_y, wear_lw, wear_px, crack);
			// patched render: bare grey cement where it was never painted
			// over, the rest the paint again but fresher; a hairline round it
			// (gone at a distance, before it could thicken into a line)
			vec3 cement = vec3(dot(col, vec3(0.3, 0.5, 0.2))) * vec3(0.78, 0.78, 0.75) * (0.9 + 0.2 * tnoise(wpos.xy * 9.0 + wpos.zy * 9.0));
			vec3 fresh = mix(col * 1.14, cement, step(0.5, fract(wear.w * 7.31)));
			col = mix(col, fresh, wear.z * patches);
			col *= 1.0 - crack * patches * 0.3 * (1.0 - smoothstep(0.003, 0.01, wear_px));
			// the damp, its salts, and green where it never dries
			float green = smoothstep(0.55, 0.8, tnoise(vec2(wpos.x + wpos.z, wpos.y * 2.5) * 1.3 + 11.0));
			col = mix(col, col * mix(vec3(0.42), vec3(0.36, 0.45, 0.27), green), wear.x * masonry);
			col = mix(col, mix(col, vec3(dot(col, vec3(0.3, 0.5, 0.2))) * 1.25, 0.7), wear.y * masonry * salts);
			r = mix(r, r * 0.86, wear.x * masonry);
		}
	}
	if (unit_shade_on) {
		col *= 1.0 - unit_shade(wpos, length(wpos - CAMERA_POSITION_WORLD));
	}
	ALBEDO = col;
	ROUGHNESS = clamp(r + (macro - 0.5) * (vehicle_surface ? 0.04 : 0.12), 0.05, 1.0);
	if ((pattern >= 18 && pattern <= 20 || pattern == 22 || pattern == 26) && an.y > 0.5) {
		vec2 puv = wpos.xz / 2.2;
		if (pattern == 19 || pattern == 20) { puv = uv; }
		vec4 surface = photo_relief(puv);
		vec3 normal = surface.rgb * 2.0 - 1.0;
		normal.xy *= pattern == 22 ? mix(0.12, 0.18, paint_worn) : 0.18;
		NORMAL = normalize((VIEW_MATRIX * vec4(ground_surface_basis(wpos) * normal, 0.0)).xyz);
		ROUGHNESS = clamp(surface.a, 0.65, 1.0);
		// tar is smoother than the aggregate; paint smoother still where it's whole
		ROUGHNESS = mix(ROUGHNESS, 0.5, street_tar * 0.7);
		if (pattern == 22) { ROUGHNESS = mix(0.58, ROUGHNESS, paint_worn); }
		// (oil is smoother than the stone it soaks: a dull sheen where it's thick)
		if (pattern == 26) { ROUGHNESS = mix(ROUGHNESS, rough, smoothstep(0.3, 0.9, film)); }
	}
	if (pattern == 21 || pattern == 2 || pattern == 31) {
		vec2 puv = pattern == 31 ? UV : (pattern == 2 ? uv * 0.5 : surf_uv);
		vec4 photo = photo_relief(puv);
		vec3 n = photo.rgb * 2.0 - 1.0;
		n.xy *= pattern == 31 ? 1.0 : 0.45;
		vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
		vec2 tx = dFdx(pattern == 31 ? vec2(UV.x, -UV.y) : uv); vec2 ty = dFdy(pattern == 31 ? vec2(UV.x, -UV.y) : uv);
		float handed = sign(tx.x * ty.y - tx.y * ty.x);
		vec3 tangent = (dx * ty.y - dy * tx.y) * handed;
		vec3 bitangent = (dy * tx.x - dx * ty.x) * handed;
		if (dot(tangent, tangent) > 0.000001 && dot(bitangent, bitangent) > 0.000001) {
			NORMAL = normalize(normalize(tangent) * n.x + normalize(bitangent) * n.y + NORMAL * n.z);
		}
		ROUGHNESS = clamp(photo.a, max(pattern == 31 ? 0.45 : 0.7, bed_rough), 1.0);
	}
	METALLIC = vehicle_surface ? m * (1.0 - dirt) : m;
	SPECULAR = vehicle_surface ? surface_specular : 0.4;
	if (wet > 0.0) {
		// as the road ribbons do it: darkened by the rain, puddles in the dips
		// (only the paving Mats.set_street_wet names is ever wet; concrete
		// flags drain better than the road and hold fewer, shallower puddles)
		bool flags = !(pattern == 18 || pattern == 22 || pattern == 26);
		vec3 soaked = ALBEDO;
		if (OUTPUT_IS_SRGB) { soaked = mix(soaked / 12.92, pow((soaked + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), soaked)); }
		vec2 rain = street_wetness(wet, street_puddle(noise_tex, wpos.xz));
		float pud = flags ? rain.y * 0.6 : rain.y;
		soaked *= 1.0 - rain.x * (flags ? 0.55 : 0.62);
		soaked = mix(soaked, soaked * 0.5, pud);
		if (OUTPUT_IS_SRGB) { soaked = mix(soaked * 12.92, 1.055 * pow(max(soaked, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), soaked)); }
		ALBEDO = soaked;
		// (the film of water smooth over the grain, as on the road ribbons:
		// the engine's screen-space reflections then mirror the street in it)
		ROUGHNESS = mix(mix(ROUGHNESS, 0.12 + 0.1 * texture(noise_tex, wpos.xz * 0.7).r, rain.x), 0.03, pud);
		SPECULAR = mix(0.4, 0.5, pud);
		// standing water lies flat over the stone, and the film half flattens it
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(ground_surface_basis(wpos)[2], 0.0)).xyz, max(pud, rain.x * 0.6)));
		// the rain rings the puddles (the film only shivers: the road ribbons')
		vec2 ring = rain_rings(wpos.xz, length(fwidth(wpos.xz)), pud);
		NORMAL = normalize(NORMAL - (VIEW_MATRIX * vec4(ring.x, 0.0, ring.y, 0.0)).xyz);
		ROUGHNESS = mix(ROUGHNESS, max(ROUGHNESS, 0.22), rain_far(length(fwidth(wpos.xz))) * pud);
		// and the lights smeared down it toward the eye (WetLights)
		EMISSION += wet_light_streaks(wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), CAMERA_POSITION_WORLD, ROUGHNESS, wet * 0.55 + pud * 0.45);
	}
	CLEARCOAT = vehicle_surface ? surface_coat * (1.0 - dirt) : 0.0;
	CLEARCOAT_ROUGHNESS = vehicle_surface ? surface_coat_roughness : 0.22;
	// lamplight in a window by dusk and night, brighter in some rooms than
	// others (a hash of where the window is, so a batch keeps each one's)
	if (lit > 1.5) {
		// a lamp that is simply on by night, steady (a helipad's edge lights)
		EMISSION = col_c * window_glow;
	} else if (lit > 0.0) {
		float room = fract(sin(dot(floor(wpos.xz * 0.6) + floor(wpos.y * 0.4), vec2(12.9898, 78.233))) * 43758.5453);
		EMISSION = col_c * lit * window_glow * (0.4 + 0.75 * room);
		// one house in seven has a fire in the grate, not a lamp: its windows
		// flicker, redder (the same integer hash of its 4 m cell as
		// WindowLights.hearth, so the light it throws outside flickers with it)
		uvec2 hc = uvec2(ivec2(floor(wpos.xz * 0.25)) + 4096);
		uint hh = (hc.x * 1597334677u) ^ (hc.y * 3812015801u);
		hh = (hh ^ (hh >> 16u)) * 2246822519u;
		hh ^= hh >> 13u;
		if ((hh & 1023u) < 140u) {
			float ph = float((hh >> 10u) & 255u) / 255.0 * 6.2832;
			EMISSION *= vec3(1.0, 0.8, 0.6) * (0.8 + 0.12 * sin(TIME * 7.3 + ph) + 0.08 * sin(TIME * 17.9 + ph * 3.0));
		}
	}
	// The room behind a house's window (interior mapping: van Dongen 2008; see
	// WindowRooms). The pane's UV says where on the window this point is and
	// how big the window and the room are; the eye's ray carries on through
	// the glass into a box that size, and whatever face of it the ray meets
	// first (floor, ceiling, back or side wall), or a piece of furniture or a
	// curtain standing in it, is what shows. By day the room takes the light
	// in at the window, dimmer toward the back; by night a room with its lamp
	// lit (the glow above, flicker and all) is lit from under its ceiling and
	// the rest stay dark. The glass mirrors the street over it as glass does,
	// more the flatter it's seen (Fresnel), so a window seen along the street
	// is still a pane of glass.
	if (interior_rooms && !vehicle_surface && UV.y >= 16.0) {
		vec3 nw = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		if (abs(nw.y) < 0.5) {
			vec3 ax = normalize(cross(vec3(0.0, 1.0, 0.0), nw));
			vec3 ay = cross(nw, ax);
			vec3 eye = normalize(wpos - CAMERA_POSITION_WORLD);
			vec3 rd = vec3(dot(eye, ax), dot(eye, ay), dot(eye, nw));
			if (rd.z < -0.02) {
				// what the UV packs (WindowRooms.pack)
				float kx = floor(UV.x / 16.0);
				float ky = floor(UV.y / 16.0);
				float qd = floor(kx / 32.0);
				vec2 at = vec2(UV.x - 16.0 * kx - 8.0, UV.y - 16.0 * ky - 8.0);
				float ww = (kx - 32.0 * qd) * 0.5;
				float wh = ky * 0.1;
				float depth = qd * 0.5;
				// which room: a hash of the window's middle (WindowRooms.room_hash)
				vec3 mid = wpos - ax * at.x - ay * at.y;
				uvec3 hc = uvec3(ivec3(floor(mid * 2.0 + 0.5)) + 65536);
				uint rh = (hc.x * 1597334677u) ^ (hc.y * 2654435761u) ^ (hc.z * 3812015801u);
				rh = (rh ^ (rh >> 16u)) * 2246822519u;
				rh ^= rh >> 13u;
				rh *= 3266489917u;
				rh ^= rh >> 16u;
				int wall_i = int(rh & 7u);
				bool stripes = ((rh >> 3u) & 1u) == 1u;
				int prop = int((rh >> 4u) & 3u);
				uint cur = (rh >> 6u) & 3u;
				float cur_k = cur < 2u ? 0.15 + 0.3 * float((rh >> 8u) & 15u) / 15.0 : 0.0;
				float shift = float((rh >> 12u) & 15u) / 15.0 - 0.5;
				// the box: wider than the window, its floor a sill's height
				// under it and its ceiling a little over the head
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
				// (a painted room is drawn a little smaller than life, so the whole of
				// it, its furniture and its fireplace, is framed by the window, as a
				// room is seen from the street at a glance)
				float hw = ww * 0.5 + 0.55;
				float sx = shift * 0.3;
				float yf = -wh * 0.5 - 0.75;
				vec3 lo = vec3(sx - hw, yf, -depth);
				vec3 hi = vec3(sx + hw, wh * 0.5 + 0.3, 0.0);
#else
				float hw = max(ww * 0.5 + 0.8, 1.7);
				float sx = shift * (hw - ww * 0.5 - 0.2);
				float yf = -wh * 0.5 - clamp(2.3 - wh, 0.3, 1.0);
				vec3 lo = vec3(sx - hw, yf, -depth);
				vec3 hi = vec3(sx + hw, max(yf + 2.6, wh * 0.5 + 0.15), 0.0);
#endif
				vec3 p0 = vec3(at, 0.0);
				vec3 rs = vec3(rd.x >= 0.0 ? max(rd.x, 1e-4) : min(rd.x, -1e-4), rd.y >= 0.0 ? max(rd.y, 1e-4) : min(rd.y, -1e-4), rd.z);
				vec3 tb = (mix(lo, hi, step(0.0, rs)) - p0) / rs;
				float t = min(tb.x, min(tb.y, tb.z));
				vec3 q = p0 + rd * t;
				// (muted, as plaster and old paper are: linear albedos)
				vec3 room_walls[8] = vec3[8](vec3(0.5, 0.44, 0.34), vec3(0.32, 0.37, 0.41), vec3(0.33, 0.37, 0.28), vec3(0.46, 0.32, 0.3),
					vec3(0.56, 0.51, 0.42), vec3(0.36, 0.36, 0.35), vec3(0.46, 0.36, 0.2), vec3(0.2, 0.28, 0.21));
				vec3 wall = room_walls[wall_i];
				// the lamp (the glass's own glow above, so its colour and flicker)
				vec3 lamp = EMISSION;
				if (OUTPUT_IS_SRGB) { lamp = pow(max(lamp, vec3(0.0)), vec3(2.2)); }
				// (a bulb's light is whiter than the glow it makes through the
				// glass: the room under it pales toward warm white)
				lamp = mix(lamp, vec3(dot(lamp, vec3(0.3, 0.55, 0.15))), 0.45) * 2.2;
				vec3 room;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
				// The room as painted (WindowRooms, tools/rooms/bake_rooms.gd): one of
				// the baked rooms, photographed from as far out as it is deep, so a
				// point on the box's faces lands on its picture at its place across
				// and up, drawn in toward the middle the deeper it is. A window picks
				// its room, which way round it is and a cast to its colours from its
				// hash; shop windows look into shops.
				vec2 bn = (q.xy - (lo.xy + hi.xy) * 0.5) / ((hi.xy - lo.xy) * 0.5);
				float zt = clamp(-q.z / depth, 0.0, 1.0);
				uint tile = depth > 4.9 ? 14u + ((rh >> 20u) & 1u) : ((rh >> 20u) & 15u) % 14u;
				if (((rh >> 24u) & 1u) == 1u) { bn.x = -bn.x; }
				vec2 tuv = clamp(vec2(0.5) + vec2(0.5, -0.5) * bn / (1.0 + zt), vec2(0.004), vec2(0.996));
				vec2 duv = (vec2(float(tile & 3u), float(tile >> 2u)) + tuv) * vec2(0.25, 0.125);
				// (the grain of the picture as this pixel covers it, not the seam's)
				vec2 gx = dFdx(duv);
				vec2 gy = dFdy(duv);
				vec3 by_day = textureGrad(room_atlas, duv, gx, gy).rgb;
				vec3 by_night = textureGrad(room_atlas, duv + vec2(0.0, 0.5), gx, gy).rgb;
				vec3 casts[8] = vec3[8](vec3(1.0), vec3(1.08, 1.0, 0.88), vec3(0.9, 0.97, 1.08), vec3(1.06, 0.94, 0.94),
					vec3(0.93, 1.04, 0.92), vec3(0.86), vec3(1.1, 1.04, 0.94), vec3(0.97, 0.95, 1.04));
				// daylight from the window, dimmer the further back (the picture
				// already has the room's own shade); by night the room as its lamp
				// lights it, as bright as this window's glow and flickering with it
				room = by_day * room_day * 4.5 * mix(1.0, 0.45, pow(zt, 0.7));
				room += by_night * dot(lamp, vec3(0.3, 0.55, 0.15)) * 3.0;
				room *= casts[(rh >> 25u) & 7u];
#else
				vec3 alb;
				float edge;
				bool upright = true;
				if (tb.z <= min(tb.x, tb.y)) {
					// the back wall
					alb = wall;
					edge = min(min(q.x - lo.x, hi.x - q.x), min(q.y - lo.y, hi.y - q.y));
					if (stripes) {
						float sw2 = max(fwidth(q.x) * 9.0, 1e-3);
						alb *= mix(0.84 + 0.16 * clamp(sin(q.x * 9.0) / sw2 + 0.5, 0.0, 1.0), 0.92, clamp(sw2 - 0.5, 0.0, 1.0));
					}
					// in half the rooms a doorway near one corner, open on a dark
					// hall: the thing the eye catches sliding across the back
					// wall as you pass, and what says the room goes back
					float door_x = sx + (((rh >> 17u) & 1u) == 1u ? 1.0 : -1.0) * (hw - 0.75);
					if (((rh >> 18u) & 1u) == 1u && abs(q.x - door_x) < 0.4 && q.y - lo.y < 2.05) {
						alb = wall * 0.3;  // (the hall beyond, lit only through the room)
						edge = 0.25;
					}
					// a picture hung on the back wall, in its frame (what the eye finds
					// first looking straight in, and sees slide as it moves)
					vec2 pic = vec2(q.x - sx + (door_x - sx) * 0.15, q.y - lo.y - 1.55);
					if (abs(pic.x) < 0.38 && abs(pic.y) < 0.27) {
						// (a landscape, dark with old varnish: a pale sky over a dark field)
						vec3 scene = mix(room_walls[(wall_i + 2) & 7] * 0.35, vec3(0.42, 0.42, 0.36), smoothstep(-0.06, 0.08, pic.y + 0.04 * sin(pic.x * 11.0)));
						alb = abs(pic.x) > 0.33 || abs(pic.y) > 0.22 ? vec3(0.08, 0.05, 0.03) : scene;
					}
				} else if (tb.x <= tb.y) {
					// a side wall, darker: the window's light skims across it
					alb = wall * 0.72;
					edge = min(min(q.y - lo.y, hi.y - q.y), q.z - lo.z);
					if (stripes) {
						float sw3 = max(fwidth(q.z) * 9.0, 1e-3);
						alb *= mix(0.84 + 0.16 * clamp(sin(q.z * 9.0) / sw3 + 0.5, 0.0, 1.0), 0.92, clamp(sw3 - 0.5, 0.0, 1.0));
					}
				} else if (rd.y < 0.0) {
					// the floor: boards, or a rug in the middle of it
					alb = ((rh >> 16u) & 1u) == 1u ? vec3(0.3, 0.18, 0.09) : vec3(0.32, 0.14, 0.1);
					// boards running back from the window, each its own shade
					float board = floor(q.x * 6.5);
					alb *= 0.7 + 0.4 * fract(sin(board * 12.9898 + float(rh & 255u)) * 43758.5453);
					alb *= 0.85 + 0.3 * tnoise(vec2(board * 3.1, q.z * 2.0));
					// and in half the rooms a rug in the middle of them
					vec2 rug = vec2(q.x - sx, q.z + depth * 0.5);
					float rw = min(hw * 0.55, 1.1);
					if (((rh >> 19u) & 1u) == 1u && abs(rug.x) < rw && abs(rug.y) < depth * 0.25) {
						bool border = abs(rug.x) > rw - 0.1 || abs(rug.y) > depth * 0.25 - 0.1;
						alb = room_walls[(wall_i + 5) & 7] * (border ? 0.35 : 0.6);
					}
					upright = false;
					edge = min(min(q.x - lo.x, hi.x - q.x), q.z - lo.z);
				} else {
					alb = vec3(0.66, 0.64, 0.6);
					upright = false;
					edge = min(min(q.x - lo.x, hi.x - q.x), q.z - lo.z);
				}
				// (skirting along the foot of the walls)
				alb *= upright && q.y - lo.y < 0.12 ? 0.55 : 1.0;
				// no wall is one flat colour: old plaster and paper are mottled,
				// faded where the light has been on them, grubby where hands go
				if (upright) {
					alb *= 0.78 + 0.44 * tnoise(vec2(q.x + q.z * 1.7, q.y * 1.3) * 7.0);
				}
				// a piece of furniture: a card standing in the room
				float fz = prop == 1 ? -depth * 0.55 : (prop == 2 ? -depth + 0.3 : -depth + 0.55);
				float tf = fz / rd.z;
				if (prop > 0 && tf < t) {
					vec3 f = p0 + rd * tf;
					float fx = f.x - sx - (prop == 1 ? 0.0 : hw * 0.3);
					float fy = f.y - yf;
					bool hit = false;
					vec3 fc = vec3(0.07, 0.04, 0.022);
					if (prop == 1) {
						// a table, a chair pushed in at it
						hit = (abs(fx) < 0.6 && fy > 0.7 && fy < 0.77) || (abs(abs(fx) - 0.54) < 0.035 && fy < 0.7)
							|| (abs(fx - 0.25) < 0.2 && fy < 0.95 && fy > 0.45);
					} else if (prop == 2) {
						// a dresser or a bookcase, things on its shelves
						hit = abs(fx) < 0.5 && fy < 1.85;
						float shelf = fract(fy * 2.6);
						fc = shelf < 0.12 || abs(fx) > 0.45 ? fc : mix(vec3(0.03, 0.025, 0.02), wall * 0.6, step(0.5, fract(f.x * 7.0)) * 0.6);
					} else {
						// a sofa: its back, its arms, its seat
						hit = (abs(fx) < 0.95 && fy < 0.85 && (fy < 0.45 || abs(fx) < 0.8 || fy < 0.62));
						fc = room_walls[(wall_i + 5) & 7] * 0.45;
					}
					if (hit) {
						q = f;
						alb = fc;
						edge = 1.0;
					}
				}
				float dd = clamp(-q.z / depth, 0.0, 1.0);
				float ao = mix(0.3, 1.0, smoothstep(0.0, 0.7, edge));
				// daylight in at the window, falling off toward the back, the
				// ceiling taking only what the floor throws back up
				// (and from the sill down onto the floor: the walls dim upward)
				float up = clamp((q.y - lo.y) / (hi.y - lo.y), 0.0, 1.0);
				// (a room is far darker than the street: the eye that sees the
				// sunlit wall outside sees only the near part of the room well)
				vec3 light = room_day * 0.8 * mix(1.0, 0.16, pow(dd, 0.6)) * mix(1.0, 0.6, up) * (q.y > hi.y - 0.01 ? 0.55 : 1.0);
				vec3 lp = vec3(sx, hi.y - 0.45, -depth * 0.5);
				vec3 lv = q - lp;
				light += lamp * (0.12 + 2.6 / (1.0 + 1.4 * dot(lv, lv)));
				room = alb * light * ao;
#endif
				// a curtain half drawn across, just inside the glass: the light
				// through it from outside by day, from the lamp behind by night
				float tc = -0.1 / rd.z;
				vec3 cp = p0 + rd * tc;
				float cedge = (cur == 0u ? -ww * 0.5 + cur_k * ww - cp.x : cp.x - ww * 0.5 + cur_k * ww);
				if (cur_k > 0.0 && cedge > 0.0 && abs(cp.y) < wh * 0.5 + 0.1) {
					vec3 cloth = room_walls[(wall_i + 3) & 7] * (0.78 + 0.22 * sin(cp.x * 38.0));
					room = cloth * (room_day * 0.6 + lamp * 0.9);
				}
				float cosv = -rd.z;
				float fres = 0.04 + 0.96 * pow(1.0 - cosv, 5.0);
				float through = room_open ? 1.0 : (1.0 - fres) * 0.75;
				room *= through;
				EMISSION = OUTPUT_IS_SRGB ? pow(room, vec3(1.0 / 2.2)) : room;
				// (the dull sheen of old glass gives way to what's behind it;
				// through a hole there is no glass, and nothing on it to light)
				ALBEDO *= mix(1.0, 0.55, through);
				if (room_open) { ALBEDO = vec3(0.0); SPECULAR = 0.0; }
			}
		}
	}
	// A room on fire seen through its windows: the glass glows with the flames
	// behind it, orange and never still, brightest at the window nearest the
	// heart of the fire. Only a fire on the inside of the glass (one burning in
	// the street just shines on it).
	if (fire_glass > 0.0 && air_light_info.x > 0.5) {
		float inside = air_fire_behind(wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz));
		if (inside > 0.01) {
			// (the flames behind it rise and shift: brighter tongues climbing the pane)
			vec2 fp = vec2(wpos.x + wpos.z, wpos.y) * vec2(2.3, 1.4);
			float tongues = tnoise(fp + vec2(0.0, -TIME * 1.6)) * 0.65 + tnoise(fp * 2.1 + vec2(TIME * 0.4, -TIME * 2.7)) * 0.35;
			float lick = 0.75 + 0.15 * sin(TIME * 9.1 + wpos.x * 1.3) + 0.1 * sin(TIME * 23.0 + wpos.z * 2.1 + wpos.y);
			float k = clamp(inside * 0.5, 0.0, 1.0) * lick;
			vec3 fire = mix(vec3(0.5, 0.06, 0.01), vec3(1.0, 0.4, 0.08), smoothstep(0.35, 0.75, tongues) * k) * k * (0.35 + 0.9 * tongues);
			EMISSION += OUTPUT_IS_SRGB ? pow(fire, vec3(1.0 / 2.2)) : fire;
		}
	}
	// bump mapping from the pattern height (surface gradient); the height is
	// band-limited above, so its screen-space slope is stable under motion
	if (bump > 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(h);
		float dhy = dFdy(h);
		vec3 r1 = cross(dpdy, NORMAL);
		vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * bump * 0.02);
	}
	if (vehicle_surface && surface_glaze > 0.0) {
		// From the commander's height a window mostly mirrors the ground beside
		// the vehicle, and read as a flat dark panel. Real panes are faintly
		// curved and laminated, and in games and photographs alike glass reads
		// by the sky in it: so its reflection leans up toward the sky, and the
		// dark cab shows through where the eye looks straight in.
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, surface_glaze, 0.0, 0.0)).xyz);
	}
	// Street paving already receives the same wetness as the road ribbons above.
	if (rain_wet > 0.0 && pattern != 18 && pattern != 22 && pattern != 26) {
		// Out in the rain everything takes a film of water (after Lagarde,
		// "Water drop 2b: dynamic rain and its effects", 2013). Rough, porous
		// stuff (cloth, timber, concrete, earth on a track) soaks it up and
		// darkens, since light now scatters inside the wet pores and less comes
		// back out; smooth paint and metal barely change colour. Either way the
		// film is smooth, so it all turns glossy, upturned faces most. Faces
		// turned down stay drier, and the water runs down walls and hulls in
		// streaks rather than evenly. Under a roof none of it reaches: a
		// house's walls stay dry but for the foot the drops splash back onto
		// (a ragged band about half a metre high), and the rooms inside stay dry.
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		float exposed = mix(0.25, 1.0, smoothstep(-0.6, 0.3, wn.y));
		float streak = smoothstep(0.35, 0.8, tnoise(vec2((wpos.x + wpos.z) * 5.0, wpos.y * 0.3)));
		vec2 reach = rain_reach(wpos, mix(0.4, 0.75, tnoise(vec2((wpos.x + wpos.z) * 2.5, 3.7))));
		float soak = rain_wet * mix(reach.y * 0.85, exposed * mix(0.55 + 0.6 * streak, 1.0, smoothstep(0.5, 0.9, abs(wn.y))), reach.x);
		float porous = clamp((ROUGHNESS - 0.35) * 1.8, 0.0, 1.0) * (1.0 - METALLIC);
		float darken = 1.0 - soak * (0.08 + 0.47 * porous);
		ALBEDO *= OUTPUT_IS_SRGB ? pow(darken, 1.0 / 2.2) : darken;
		// (water stands as a film on paint and metal; cloth and timber drink most of it)
		ROUGHNESS = mix(ROUGHNESS, mix(0.34, 0.12, smoothstep(0.4, 0.9, wn.y)), soak * mix(0.85, 0.35, porous));
		// While it's still coming down, drops burst on every roof, deck and
		// helmet near the camera out in the open, and here and there a
		// rivulet runs down a hull's side or a wall with no roof over it. A
		// vehicle carries its rivulets with it (they're laid out in its own
		// frame); the drops fall in the world's.
		if (rain_fx.y > 0.0) {
			float footprint = length(fwidth(wpos)) * 0.7;
			float near = rain_wet * reach.x * (1.0 - smoothstep(25.0, 40.0, distance(CAMERA_POSITION_WORLD, wpos)));
			float crown = rain_crowns(wpos.xz, footprint, near * smoothstep(0.55, 0.85, wn.y));
			ALBEDO = mix(ALBEDO, OUTPUT_IS_SRGB ? vec3(0.66) : vec3(0.4), crown * 0.7);
			ROUGHNESS = mix(ROUGHNESS, 0.08, crown);
			float side = 1.0 - smoothstep(0.3, 0.6, abs(wn.y));
			if (rain_fx.z > 0.0 && side * near > 0.0) {
				vec3 lp = vehicle_surface ? (wpos - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX) : wpos;
				vec2 run = rain_rivulets(lp.x + lp.z, lp.y, footprint) * side * near * mix(0.4, 1.0, streak);
				ALBEDO *= 1.0 - run.x * mix(0.1, 0.2, porous);
				ROUGHNESS = mix(ROUGHNESS, 0.04, run.x * 0.8);
				// (a bead's top turns up to the sky and catches its light)
				NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz * run.y * 0.9);
			}
		}
	}
	if (snow_cover > 0.0 && snow_hold > 0.0 && (pattern == 18 || pattern == 22)) {
		// The junctions, corners and markings laid over the streets are
		// ploughed with them: a thin grey film, the wheel paths dark slush, and
		// the snow thrown up along the kerbs, all as the road ribbons draw it
		// (ROAD_SHADER, "in snow the street has been ploughed").
		float n2 = tnoise(wpos.xz * 1.4 + 5.3);
		float n3 = tnoise(wpos.xz * 26.0 + 1.7);
		float lying = smoothstep(0.0, 0.35, snow_cover * snow_hold * 1.3 - 0.3 + (n2 - 0.5) * 0.4);
		float melted = snow_thaw_0.z > 0.0 ? surface_thaw(wpos.xz, (n2 - 0.5) * 0.3) : 0.0;
		lying *= 1.0 - smoothstep(0.1, 0.6, melted);
		float wheel;
		float kerb = street_plough(UV, wpos, wheel);
		float heap = lying * (1.0 - smoothstep(0.2, 0.85 + (n2 - 0.5) * 0.35, kerb));
		float film_snow = lying * (1.0 - wheel) * 0.45 * (1.0 - heap);
		float bank = smoothstep(0.0, 0.25, heap);
		vec3 grey = vec3(0.3, 0.31, 0.32) * (0.85 + 0.3 * n3);
		vec3 white = vec3(0.78, 0.8, 0.84) * (0.9 + 0.12 * n3);
		float slush = 0.5;
		if (OUTPUT_IS_SRGB) {
			grey = pow(grey, vec3(1.0 / 2.2));
			white = pow(white, vec3(1.0 / 2.2));
			slush = 0.73;
		}
		ALBEDO *= mix(1.0, slush, lying * wheel);
		ALBEDO = mix(mix(ALBEDO, grey, film_snow), white, bank);
		ROUGHNESS = mix(mix(ROUGHNESS, 0.32, lying * wheel), 0.85, max(film_snow, heap));
		// (the banks shaded as low ridges, as the road's are)
		vec3 ridge = bank_relief(wpos, normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz), heap * 0.24 * (0.7 + 0.6 * tnoise(wpos.xz * 5.33)));
		NORMAL = normalize((VIEW_MATRIX * vec4(ridge, 0.0)).xyz);
	} else if (snow_cover > 0.0 && snow_hold > 0.0 && pattern != 13 && pattern != 14 && !(vehicle_surface && (surface_finish == 8 || surface_finish == 6))) {
		// Snow settles on whatever faces the sky and slides off whatever doesn't:
		// a roof's pitch, the top of a sandbag wall and every sill and ledge hold
		// it, walls stay bare. It never lies as an even coat: the wind scours some
		// patches bare and heaps others into drifts, long along the wind and
		// short across it, and it lies deepest in the hollows of the surface's own
		// relief; as it falls it settles first there, then spreads. Neighbours
		// differ (one roof or wreck holds more than the next). On a vehicle only
		// the flat tops hold it, the deck, turret roof, fenders and stowage, and
		// it slides off the glacis and the sides but for their ledges; the engine
		// deck is warm and stays bare and wet, the warmth spreading the longer the
		// engine runs, and a hull on the move shakes and blows most of it off
		// (VehicleSnow.tick: snow_k). The pattern rides with the hull, so its
		// snow keeps its place. (Running gear churns it straight off, glass is
		// wiped or warm, a burnt hull is still too hot; a burning roof or wreck
		// melts its own, SnowMelt and Structure.melt_snow.)
		vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
		// (snow_k.y: a hull's seed in its fraction, how long its engine has run in quarters)
		float snow_seed = fract(snow_k.y);
		float engine_run = floor(snow_k.y) * 0.25;
		vec2 so = vec2(snow_seed * 13.7, snow_seed * 7.9);
		float carry = snow_k.x;
		if (snow_k.y == 0.0 && snow_hold > 0.5) {
			carry *= mix(0.6, 1.12, smoothstep(0.3, 0.7, tnoise(wpos.xz * 0.021 + 3.7)));
		}
		// (snow_k.y below zero: a house's roof, Structure._snow_roof: how warm
		// the house under it is in the fraction, its chimney at zw; how much
		// this roof holds, house by house, is its carry)
		float heat = snow_k.y < 0.0 ? clamp(-snow_k.y - 1.0, 0.0, 1.0) : 0.0;
		// Which way the face itself looks (not its bumps: a rough stone wall's
		// face is still a wall).
		vec3 gn = vehicle_surface ? wn : normalize(local_space ? mat3(MODEL_MATRIX) * tn : tn);
		// (Fires.WIND: drifts run with it)
		vec2 along = vec2(0.924, 0.382);
		float pitch_cos = gn.y;
		float windward = 0.0;
		if (!vehicle_surface) {
			// A slope that faces the wind is scoured and the one in its lee is
			// loaded; the one facing the sun thins first.
			windward = -dot(gn.xz, along);
			carry *= (1.0 - clamp(windward * 1.0, 0.0, 0.3)) * (1.0 + clamp(-windward * 0.8, 0.0, 0.25));
			vec3 to_sun = vec3(0.415, 0.559, 0.718);  // (the "snow" mood's sun, as SnowLie's)
			carry *= 1.0 - clamp(dot(gn.xz, normalize(to_sun.xz)) * 0.5, 0.0, 0.18);
			// Steep metal sheds it (sheet past twenty-five degrees or so, tiles
			// and slates past forty), leaving a film in streaks down the fall
			// line; it piles at the eaves (SnowRoof). A flat roof keeps a full coat.
			float shed = pattern == 9 || ridged_sheet ? smoothstep(0.9, 0.78, pitch_cos) : (pattern == 15 ? smoothstep(0.77, 0.68, pitch_cos) : 0.0);
			if (shed > 0.0) {
				vec2 fall_dir = gn.xz / max(length(gn.xz), 0.001);
				float streak = tnoise(vec2(dot(tp.xz, vec2(-fall_dir.y, fall_dir.x)) * 3.1, dot(tp.xz, fall_dir) * 0.35) + seed.xz * 0.37);
				carry *= mix(1.0, 0.45 + 0.45 * smoothstep(0.4, 0.75, streak), shed);
			}
			// a warm house thaws its own roof from below
			carry *= 1.0 - heat * 0.15;
		}
		float depth = clamp(snow_cover * carry * snow_hold, 0.0, 1.0);
		vec2 wq = vec2(dot(tp.xz, along) * 0.55, dot(tp.xz, vec2(-along.y, along.x)) * 1.9) + so;
		float drift = tnoise(wq * 0.45 + tp.y * 0.4) * 0.5 + tnoise(wq * 1.3 + tp.y * 0.9 + 2.1) * 0.38 + tnoise(tp.xz * 6.0 + tp.y * 3.0 + so.yx) * 0.12;
		float face = vehicle_surface ? smoothstep(0.8, 0.96, wn.y) : smoothstep(0.4, 0.78, mix(gn.y, wn.y, 0.25));
		// (a hull's drifts are big patches, shaken loose; on a roof or a wall top
		// a thin fall lies in the grooves between the tiles and the stones first)
		float lying = vehicle_surface
			? (drift - 0.5) * 3.8 + (0.5 - h) * 0.6 + (depth - 0.68) * 2.4
			: (drift - 0.5) * 1.5 + (0.5 - h) * 1.8 + (depth - 0.72) * 2.6;
		lying -= (1.0 - face) * 1.2;
		// (a roof under a full fall is covered, but for thin places on the slope
		// the wind strikes, where the tile edges just show)
		if (snow_k.y < 0.0) { lying += mix(0.22, 0.02, clamp(windward * 2.5, 0.0, 1.0)); }
		// (a crisp edge on a hull: snow lies or it doesn't; on anything standing
		// it thins over a few centimetres, the tiles or stones faintly through)
		float settled = (vehicle_surface ? smoothstep(0.0, 0.07, lying) : smoothstep(-0.14, 0.1, lying)) * face;
		if (vehicle_surface) {
			// (a hull that has shaken most of it off keeps a grey film between the patches)
			settled = max(settled, smoothstep(-0.5, 0.0, lying) * face * depth * 0.22);
		} else {
			// A wall stays bare but for a crust the storm has plastered on the
			// face toward the wind, in patches.
			float plaster = smoothstep(0.3, 0.85, -dot(gn.xz, along)) * (1.0 - smoothstep(0.3, 0.6, abs(gn.y)));
			settled = max(settled, plaster * smoothstep(0.66, 0.8, drift + (0.5 - h) * 0.5) * snow_cover * snow_hold * 0.75);
		}
		float warm = 0.0;
		if (vehicle_surface) {
			// The engine's warmth comes up through its deck (snow_k.zw: the
			// deck's middle on the hull's line, at the engine's end): the
			// grilles and plates over it clear first, back to the rear plate,
			// and the bare metal creeps forward along the deck the longer the
			// engine runs, a ragged edge of slush ahead of it. (No deck,
			// zw far off: none.)
			float along = (tp.z - snow_k.w) * -sign(snow_k.w);  // forward of the deck's middle
			float rag = (tnoise(tp.xz * 2.7 + so) - 0.5) * 0.4;
			float reach = mix(0.5, 2.8, engine_run);
			float wide = mix(0.9, 1.5, engine_run);
			warm = (1.0 - smoothstep(reach - 0.6, reach, along + rag))
				* (1.0 - smoothstep(wide - 0.35, wide, abs(tp.x - snow_k.z) + rag * 0.5))
				* (1.0 - smoothstep(1.6, 2.2, -along));
			settled *= 1.0 - warm;
		}
		// trodden: the pavements, paths and the square to a grey, packed crust
		// (a lane of it down the middle of a garden path); and the snow in a
		// garden worn into paths
		float trodden = 0.0;
		if (pattern == 19) {
			// (a light packing all over, and the ways people take worn to a
			// grey crust: meandering lanes a metre or two wide)
			float lane = abs(tfbm(wpos.xz * 0.045 + 11.0) - 0.5);
			trodden = max(0.3 + 0.15 * tnoise(wpos.xz * 0.3), (1.0 - smoothstep(0.025, 0.06, lane)) * 0.9);
		} else if (pattern == 20) {
			float worn = abs(tfbm(wpos.xz * 0.11 + seed.xz * 0.1) - 0.5);
			trodden = (1.0 - smoothstep(0.03, 0.07, worn)) * 0.85;
		}
		// Round a fire it thaws off everything standing there, the paving, the
		// yards and the neighbours' roofs, as off the ground (SnowMelt), and
		// leaves it wet. A warm house thaws its roof in wet patches and bare
		// round the chimney.
		float thaw_wet = 0.0;
		if (!vehicle_surface && snow_thaw_0.z > 0.0) {
			float melted = surface_thaw(wpos.xz, (drift - 0.5) * 0.3);
			settled *= 1.0 - smoothstep(0.1, 0.6, melted);
			thaw_wet = smoothstep(0.45, 0.8, melted) * face * min(1.0, snow_cover * 4.0);
		}
		float slushed = 0.0;
		float thinned = 0.0;
		float wet_tile = 0.0;
		if (warm > 0.0) {
			// (the deck's bare metal dark and glossy with the melt, a rim of
			// grey slush where it meets the snow)
			thaw_wet = warm * face * min(1.0, snow_cover * 4.0);
			slushed = smoothstep(0.15, 0.45, warm) * (1.0 - smoothstep(0.55, 0.85, warm));
		}
		if (heat > 0.0) {
			// The warmth comes through where the house is warmest: round the
			// chimney, and in a patch or two over the rooms (smooth noise, so
			// the thaw has soft edges, not the tiles' steps). Through it the
			// snow goes thin, so the tiles show faintly, then to a band of grey
			// slush, and in the middle the tiles are bare and wet.
			float rag = (tnoise(tp.xz * 2.3 + seed.zx) - 0.5) * 0.35;
			float stack = 1.0 - smoothstep(0.6, 2.4, distance(wpos.xz, snow_k.zw) + rag);
			float warmth = tnoise(tp.xz * 0.28 + seed.xz) + rag * 0.5;
			float thaw = max(stack, smoothstep(0.72, 0.95, warmth) * 0.9) * heat;
			thinned = smoothstep(0.1, 0.45, thaw);
			slushed = smoothstep(0.35, 0.6, thaw) * (1.0 - smoothstep(0.7, 0.85, thaw));
			wet_tile = smoothstep(0.7, 0.85, thaw);
			settled = mix(settled, max(settled, face * 0.6), thinned * (1.0 - wet_tile)) * (1.0 - wet_tile);
			thaw_wet = max(thaw_wet, wet_tile * face * min(1.0, snow_cover * 4.0));
		}
		if (pattern == 20) {
			// (a lawn in winter, where it shows: flattened and gone a dull brown)
			ALBEDO = mix(ALBEDO, vec3(dot(ALBEDO, vec3(0.3, 0.5, 0.2))) * vec3(1.05, 0.92, 0.72), snow_cover * 0.65);
		}
		vec3 snow = vec3(0.8, 0.83, 0.88) * (0.93 + 0.07 * drift);
		// (on a roof it follows the courses beneath it in faint ribs, and lies
		// wind-packed and a shade greyer on the slope facing the wind)
		if (snow_k.y < 0.0) {
			snow *= mix(0.9, 1.03, smoothstep(0.2, 0.8, h)) * (1.0 - clamp(windward * 2.5, 0.0, 1.0) * 0.07);
		}
		// (packed down and trodden grey, the prints in it)
		snow = mix(snow, vec3(0.36, 0.37, 0.39) * (0.85 + 0.3 * tnoise(wpos.xz * 2.7)), trodden);
		snow = mix(snow, vec3(0.42, 0.44, 0.47), slushed * 0.8);
		// (snow on a lawn or the paving, near the ground, as dim as the ground's)
		if (pattern == 19 || pattern == 20) { snow *= 0.88; }
		if (OUTPUT_IS_SRGB) { snow = pow(snow, vec3(1.0 / 2.2)); }
		// (bare tile under meltwater: darker, duller in colour and glossy)
		ALBEDO = mix(ALBEDO, mix(vec3(dot(ALBEDO, vec3(0.3, 0.5, 0.2))), ALBEDO, 0.6) * 0.55, wet_tile * face);
		// (thinned, the snow lets the tiles show faintly through)
		ALBEDO = mix(ALBEDO, snow, settled * (1.0 - thinned * 0.45 * (1.0 - slushed)));
		// (meltwater on the thawed paving and roofs, on the warm deck, and round the snow's edge)
		ALBEDO *= 1.0 - thaw_wet * 0.25;
		ROUGHNESS = mix(ROUGHNESS, 0.3, thaw_wet);
		ROUGHNESS = mix(mix(ROUGHNESS, 0.3, warm * snow_cover * 0.7), mix(0.85, 0.6, trodden), settled);
		METALLIC *= 1.0 - settled;
		SPECULAR = mix(SPECULAR, 0.3, settled);
		CLEARCOAT *= 1.0 - settled;
		// a soft blanket hides the plate seams and the bumps beneath it
		NORMAL = normalize(mix(NORMAL, (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz, settled * 0.4));
	}
	// MAN_LIFT
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
