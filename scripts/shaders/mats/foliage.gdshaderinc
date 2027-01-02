
shader_type spatial;
render_mode cull_disabled;

instance uniform vec4 tint : source_color = vec4(0.2, 0.32, 0.14, 1.0);
uniform float wind = 1.0;
uniform bool leaf_cards = false;
uniform bool vertex_lit = false;
uniform float leaf_tone = 1.0;
uniform float leaf_warmth = 1.0;  // how far a crown on dry ground yellows (a conifer's needles hardly do)
// how solid a leaf has to be to be drawn far off (close to it's 0.22, the cut
// its distant versions are prepared for): lower fills the crown in
uniform float leaf_far_cut = 0.22;
uniform bool leaf_hairs = false;  // hairlines on an empty card (bare twigs), which no one cut-off keeps at every distance
uniform float leaf_through = 1.0;  // how much light a leaf lets through (a bare twig next to none)
uniform sampler2D leaf_texture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool use_vcolor = false;
// on fire (a burning tree's own copy, see Structure._apply_char): the leaves
// shrivel brown, blacken and burn away, glowing at the edges while it burns
uniform float scorch = 0.0;
uniform float embers = 0.0;
global uniform float snow_cover;  // (see SURFACE_SHADER)
// CLOUD_SHADOW

varying vec3 lpos;
varying float shade;
varying vec2 tone;  // (leaf cards) this crown's and this stand's own shade of green

float h13(vec3 p) { p = fract(p * 0.1031); p += dot(p, p.zyx + 31.32); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) {
	vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h13(i), h13(i + vec3(1, 0, 0)), f.x), mix(h13(i + vec3(0, 1, 0)), h13(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(h13(i + vec3(0, 0, 1)), h13(i + vec3(1, 0, 1)), f.x), mix(h13(i + vec3(0, 1, 1)), h13(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

// Leaves give way to his eyes as if he brushed them aside: a spray draws in
// towards its own middle once that is nearer than SPRAY_NEAR, and is gone by
// SPRAY_GONE (m), all of it alike, so no leaf is pulled out of shape. One in a
// man's face filled a third of the picture. What of a wide spray still comes
// nearer than LEAF_NEAR_FROM is gone by LEAF_NEAR_GONE.
const float SPRAY_NEAR = 1.5;
const float SPRAY_GONE = 0.65;
const float LEAF_NEAR_FROM = 0.55;
const float LEAF_NEAR_GONE = 0.4;

// Where on its picture a pixel of a spray at `at` is, drawn in as above. The
// card is flat, so how `at` and `uv` change across the screen gives its middle.
vec2 drawn_in(vec3 at, vec3 eye, vec2 uv, vec3 at_x, vec3 at_y, vec2 uv_x, vec2 uv_y) {
	float det = uv_x.x * uv_y.y - uv_y.x * uv_x.y;
	if (abs(det) < 1e-12) { return uv; }
	vec3 along_u = (at_x * uv_y.y - at_y * uv_x.y) / det;
	vec3 along_v = (at_y * uv_x.x - at_x * uv_y.x) / det;
	vec3 middle = at + along_u * (0.5 - uv.x) + along_v * (0.5 - uv.y);
	return (uv - 0.5) / max(smoothstep(SPRAY_GONE, SPRAY_NEAR, distance(middle, eye)), 0.001) + 0.5;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (!leaf_cards) {
		float lump = n3(wp * 1.3) * 0.55 + n3(wp * 3.1) * 0.25;
		VERTEX += NORMAL * (lump - 0.4) * 0.5;
	}
	float t = TIME * 1.3 + wp.x * 0.11 + wp.z * 0.07;
	float sway = (sin(t) * 0.6 + sin(t * 2.3 + 1.7) * 0.3) * wind * 0.06 * clamp(VERTEX.y + 1.0, 0.0, 2.0);
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
	lpos = wp;
	shade = clamp(NORMAL.y * 0.35 + 0.65, 0.0, 1.0);
	// No two trees in a wood are one green, and a stand on wet ground is a
	// deeper green than one on a dry bank: a tree-sized and a stand-sized
	// blot of colour, worked out per corner (cheaper than per pixel).
	tone = vec2(0.5);
	if (leaf_cards) { tone = vec2(n3(wp * 0.16 + 3.7), n3(wp * 0.017 + 17.0)); }
	// Leaf cards keep soft canopy lighting when the browser skips fragment normals.
	if (leaf_cards && vertex_lit) {
		vec3 canopy_normal = MODEL_NORMAL_MATRIX * NORMAL;
		canopy_normal.y = abs(canopy_normal.y);
		NORMAL = normalize(inverse(MODEL_NORMAL_MATRIX) * mix(canopy_normal, vec3(0.0, 1.0, 0.0), 0.35));
	}
}

void fragment() {
	if (leaf_cards && !IN_SHADOW_PASS) {
		float near = smoothstep(LEAF_NEAR_GONE, LEAF_NEAR_FROM, length(VERTEX));
		if (near < 1.0 && near <= fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))))) { discard; }
	}
	// ragged, leafy edges: holes open up where the surface turns away from
	// the eye (and from the sun, so the shadows are dappled too)
	float rim = 1.0 - abs(dot(NORMAL, VIEW));
	// detail finer than a few pixels is replaced by its average, so the holes
	// and leaf speckle don't fizz as the camera moves
	float px = max(length(fwidth(lpos)), 1e-4);
	float k6 = smoothstep(1.5, 5.0, (1.0 / 6.0) / px);
	float k15 = smoothstep(1.5, 5.0, (1.0 / 15.0) / px);
	float holes = 0.5;
	if (!leaf_cards || scorch > 0.0) { holes = mix(0.5, n3(lpos * 6.0 + 11.0), k6) * 0.6 + mix(0.5, n3(lpos * 15.0), k15) * 0.4; }
	if (!leaf_cards && rim > 0.12 && holes < (rim - 0.12) * 1.25) {
		discard;
	}
	// (leaves burn away in whole clumps, a branch at a time, not pricked out
	// into a fine black lace: the coarse noise leads, the fine one frays it)
	float burnt = (scorch > 0.0 ? mix(n3(lpos * 1.7 + 5.0), holes, 0.35) : holes) - scorch * 1.3 + 0.3;
	if (scorch > 0.0 && burnt < 0.0) {
		discard;
	}
	float leaves = 0.5;
	float gaps = 0.5;
	if (!leaf_cards || scorch > 0.0) {
		leaves = mix(0.5, n3(lpos * 9.0), smoothstep(1.5, 5.0, (1.0 / 9.0) / px));
		gaps = mix(0.5, n3(lpos * 4.2 + 7.0), smoothstep(1.5, 5.0, (1.0 / 4.2) / px));
	}
	vec3 c = use_vcolor ? COLOR.rgb : tint.rgb;
	if (OUTPUT_IS_SRGB) { c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
	c *= 0.7 + 0.5 * leaves;
	if (leaf_cards) {
		vec2 uv = UV;
		if (!IN_SHADOW_PASS) {
			vec3 at_x = dFdx(lpos);
			vec3 at_y = dFdy(lpos);
			vec2 uv_x = dFdx(UV);
			vec2 uv_y = dFdy(UV);
			// (no spray is more than about 1.5 m from its middle to a corner)
			if (length(VERTEX) < SPRAY_NEAR * 2.0) { uv = drawn_in(lpos, CAMERA_POSITION_WORLD, UV, at_x, at_y, uv_x, uv_y); }
			if (any(greaterThan(abs(uv - 0.5), vec2(0.5)))) { discard; }
		}
		vec4 photo = texture(leaf_texture, uv);
		// (how many metres a pixel covers, the lesser way across a card, so one
		// seen edge on close by doesn't count as far)
		float reach = min(length(dFdx(lpos)), length(dFdy(lpos)));
		float cut = mix(0.22, leaf_far_cut, smoothstep(0.15, 0.45, reach));
		if (leaf_hairs) {
			// Once a twig is thinner than a pixel, what the texture gives is how
			// much of the pixel twigs cover. One cut-off turned that into solid
			// clumps, like dead leaves, or into nothing: here a pixel in six is
			// kept where a sixth is covered, always the same ones on the tree. A
			// far row keeps more, for a real crown has more twigs than its cards.
			float grid = exp2(ceil(log2(max(max(length(dFdx(lpos)), length(dFdy(lpos))), 0.0005))));
			vec3 cell = floor(lpos / grid);
			float draw = fract(52.9829189 * fract(dot(cell, vec3(0.06711056, 0.00583715, 0.0317931))));
			float texels = max(length(dFdx(uv)), length(dFdy(uv))) * float(textureSize(leaf_texture, 0).y);
			float kept = mix(0.1 + 0.85 * draw, 0.05 + 0.45 * draw, smoothstep(45.0, 120.0, texels));
			cut = mix(0.35, kept, smoothstep(1.0, 3.2, texels));
		}
		if (photo.a < cut) { discard; }
		if (OUTPUT_IS_SRGB) { photo.rgb = mix(photo.rgb / 12.92, pow((photo.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), photo.rgb)); }
		c = photo.rgb * leaf_tone * mix(vec3(0.75), vec3(1.15), clamp(c * 12.0, vec3(0.0), vec3(1.0)));
		float warm = clamp((tone.y - 0.5) * 3.4 + (tone.x - 0.5) * 2.0, -1.0, 1.0);
		c *= mix(vec3(1.0), warm > 0.0 ? mix(vec3(1.0), vec3(1.22, 1.08, 0.7), leaf_warmth) : vec3(0.78, 0.9, 0.92), abs(warm));
		c *= 0.72 + 0.56 * tone.x;
	}
	c = mix(c, c * vec3(1.15, 1.1, 0.7), smoothstep(0.55, 0.8, gaps) * 0.5);
	if (scorch > 0.0) {
		// (linear colours: a withered brown, then soot)
		vec3 dry = vec3(0.06, 0.03, 0.01) * (0.7 + 0.5 * leaves);
		c = mix(c, dry, smoothstep(0.0, 0.3, scorch + (gaps - 0.5) * 0.3));
		// (charcoal, not ink: still catching the light, grey-brown, so a burnt
		// hedge stands as twigs and clumps against its flames, not as holes)
		c = mix(c, vec3(0.05, 0.044, 0.037) * (0.7 + 0.6 * leaves), smoothstep(0.25, 0.7, scorch + (leaves - 0.5) * 0.4));
		// (and the last of a clump, just before it falls, is pale grey ash
		// round a glowing rim: burnt leaves thin out to twigs, not to blots)
		float ash = 1.0 - smoothstep(0.0, 0.16, burnt);
		c = mix(c, vec3(0.17, 0.15, 0.125), ash * 0.75);
		// (caught here and there, a few leaves at a time and cooling red: every
		// clump outlined in orange read as a tree of paper lanterns)
		float edge = 1.0 - smoothstep(0.0, 0.07, burnt);
		edge *= smoothstep(0.45, 0.7, n3(lpos * 3.1 + vec3(0.0, -TIME * 0.25, 2.0)) * 0.6 + leaves * 0.4);
		EMISSION = mix(vec3(0.7, 0.09, 0.01), vec3(1.0, 0.32, 0.05), edge) * embers * edge * (0.9 + 0.4 * sin(TIME * 7.0 + lpos.x * 3.0 + lpos.y * 5.0));
	}
	// Snow lies on the tops of the boughs and the upper leaves, in clumps the
	// branches hold, while the undersides stay dark (melting off a tree that's
	// caught fire).
	float snowed = 0.0;
	if (snow_cover > 0.0 && scorch < 0.3) {
		float up = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
		float clump = mix(0.5, n3(lpos * 2.6 + 3.1), smoothstep(1.5, 5.0, (1.0 / 2.6) / px));
		// (the boughs hold it in lumps, the green showing between, and one tree
		// in a stand has shed more of it than the next)
		float lump = smoothstep(0.36, 0.66, clump);
		float tree = n3(lpos * 0.09 + 11.0);
		snowed = smoothstep(0.0, 0.16, up * 1.1 + shade * 0.45 - (leaf_cards ? 1.12 : 0.97) + (lump - 0.5) * 1.5 + (tree - 0.5) * 0.6 - (1.0 - snow_cover) * 1.4);
		snowed *= 1.0 - scorch / 0.3;
		c = mix(c, vec3(0.74, 0.77, 0.82) * (0.92 + 0.1 * clump), snowed * 0.92);
	}
	ALBEDO = c * (0.55 + 0.45 * mix(shade, 1.0, snowed * 0.6));
	if (OUTPUT_IS_SRGB) { ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO)); }
	ROUGHNESS = 0.85;
	SPECULAR = 0.25;
	BACKLIGHT = vec3(0.35, 0.42, 0.18) * leaf_through * (1.0 - scorch) * (1.0 - snowed * 0.8);
	AO = 0.55 + 0.45 * shade;
	AO_LIGHT_AFFECT = 0.6;
	if (leaf_cards) {
		// Looked up at from below, a leaf shows the light coming through it, not
		// the sky lying on top: lit as if from above (canopy_normal), the inside
		// of a crown shone slate blue.
		float under = smoothstep(0.05, 0.4, -(INV_VIEW_MATRIX * vec4(VIEW, 0.0)).y) * (1.0 - snowed);
		ALBEDO *= mix(vec3(1.0), vec3(1.25, 1.15, 0.55), under);
		SPECULAR *= 1.0 - 0.85 * under;
		vec3 canopy_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
		canopy_normal.y = abs(canopy_normal.y);
		NORMAL = normalize((VIEW_MATRIX * vec4(mix(canopy_normal, vec3(0.0, 1.0, 0.0), 0.35), 0.0)).xyz);
	} else {
		float bh = leaves * 0.6 + gaps * 0.4;
		vec3 dpdx = dFdx(VERTEX); vec3 dpdy = dFdy(VERTEX);
		float dhx = dFdx(bh); float dhy = dFdy(bh);
		vec3 r1 = cross(dpdy, NORMAL); vec3 r2 = cross(NORMAL, dpdx);
		float det = dot(dpdx, r1);
		vec3 grad = sign(det) * (dhx * r1 + dhy * r2);
		NORMAL = normalize(abs(det) * NORMAL - grad * 0.06);
	}
	// CLOUD_FRAGMENT cloud_sun(lpos)
}
