#version 450
layout(set = 0, binding = 0, std140) uniform Params {
	vec4 size;  // full width, height; half width, height
	vec4 amb;   // the sky light a surface gets (rgb, scene units); the brightest a surface's colour can be
	vec4 gi;    // ray length (m), strength, rays, steps
	vec4 misc;  // frame, history (frames), debug view (FL_DEBUG_SSGI_VIEW), ray thickness (share of its length)
	vec4 far;   // distance (m) the far view starts and is full at; reach and strength there (multipliers)
	vec4 sun;   // towards the sun (world); how much more saturated the gathered light is laid on
	vec4 sun_col;  // the sun's light on a surface square to it (rgb, scene units)
	vec4 opt;   // share of last frame's bounce fed back; upsample search (0/1); saturation from afar; opaque picture taken (0/1)
	vec4 rim;   // towards the fill light (world)
	vec4 rim_col;  // the fill light on a surface square to it (rgb, scene units)
} P;
layout(set = 0, binding = 10, std430) restrict readonly buffer Cam {
	mat4 inv_proj;   // this frame's projection as drawn, inverted
	mat4 proj;       // and as drawn
	mat4 cam;        // camera to world
	mat4 prev_vp;    // last frame's projection x world to camera
	mat4 prev_view;  // last frame's world to camera
	vec4 info;       // last frame's history usable (0 or 1)
} C;

vec3 clean(vec3 c) {
	return (any(isnan(c)) || any(isinf(c))) ? vec3(0.0) : max(c, vec3(0.0));
}

// a point on screen (uv) at a depth from the depth buffer, in view space
vec3 view_at(vec2 uv, float d) {
	vec4 v = C.inv_proj * vec4(uv * 2.0 - 1.0, d, 1.0);
	return v.xyz / v.w;
}

// a surface's own colour, estimated from how it looks against the sky light
// on it: exact in shade; in the sun it would come out too bright, so it is
// capped (keeping its hue)
// the light a surface out of the sun gets: the sky's, and the cool fill
// light from the side away from the sun (Atmosphere's rim light), which
// lights shade as strongly as the sky does on what faces it. (Left out, a
// shaded face turned to it read twice as pale as it is.)
vec3 shade_light(vec3 wn) {
	return P.amb.rgb + P.rim_col.rgb * max(dot(wn, P.rim.xyz), 0.0);
}

vec3 albedo_of(vec3 c, vec3 wn) {
	vec3 a = c / max(shade_light(wn), vec3(1e-4));
	float m = max(a.r, max(a.g, a.b));
	return m > P.amb.a ? a * (P.amb.a / m) : a;
}

// the same, for a surface the bounce light lands on. Where ambient occlusion
// or a cast shadow has darkened a pixel, its colour against the sky light
// comes out far too dark, and the bounce light would be darkened a second
// time: there the colour is held to what a dull real surface reflects
// (a quarter of the light; asphalt and bark are darker, but little that
// stands in a street is), keeping the pixel's own hue
vec3 receiver_albedo(vec3 c, vec3 wn, float sunvis, float dull, out float sunny) {
	vec3 a = albedo_of(c, wn);
	vec3 shade = shade_light(wn);
	sunny = 0.0;
	// a pixel in the sun (nothing stands between it and the sun on screen,
	// see prep; or brighter than the shade's light alone could make it) is
	// lit by the sky and the sun together, and its colour is read against
	// both (or a dark, sunlit road or lawn would be taken for a white wall in
	// the shade, and the bounce light would lay a veil over everything in the
	// sun: brightness alone can't tell them apart).
	// How much sun it gets is read from its facing, but no less than level
	// ground of that facing gets: a grass blade's own facing often turns from
	// the sun, and against too little sun a sunlit lawn read as a yellow
	// near-white, which tinted the light laid on it orange
	vec3 raw = c / max(shade, vec3(1e-4));
	float lit = max(max(dot(wn, P.sun.xyz), 0.0), max(P.sun.y, 0.0) * clamp(wn.y, 0.0, 1.0));
	// How surely it is in the sun runs smoothly, not as a switch: across a
	// shadow's soft edge the brightness climbs, and the half-resolution sun
	// test is smeared, so either taken as yes-or-no turned the shadow map's
	// own fine steps into a sawtooth in the light laid on
	float in_sun = max(smoothstep(P.amb.a, P.amb.a * 1.6, max(raw.r, max(raw.g, raw.b))), smoothstep(0.6, 0.95, sunvis));
	if (in_sun > 0.0 && lit > 0.0) {
		vec3 b = c / max(shade + P.sun_col.rgb * lit, vec3(1e-4));
		float mb = max(b.r, max(b.g, b.b));
		a = mix(a, mb > P.amb.a ? b * (P.amb.a / mb) : b, in_sun);
		// and the share of its light that is the sun's
		vec3 lum = vec3(0.2126, 0.7152, 0.0722);
		float ls = dot(P.sun_col.rgb, lum) * lit;
		sunny = in_sun * ls / max(ls + dot(shade, lum), 1e-5);
	}
	float l = dot(a, vec3(0.2126, 0.7152, 0.0722));
	if (l >= dull) {
		return a;
	}
	vec3 hue = l > 1e-3 ? a / l : vec3(1.0);
	// (a near-black pixel has no hue to keep: it takes grey)
	hue = mix(vec3(1.0), hue, smoothstep(0.0, 0.01, l));
	return min(hue * dull, vec3(P.amb.a));
}

// how dull a surface may be taken for, at the darkest (see receiver_albedo).
// A wall or a room darkened by ambient occlusion is held to a quarter. Not
// level ground: a cast shadow there is lit by the shade's light alone, so its
// colour read against that is right, and held up to a quarter the dark grass
// under a squad's feet took twice its own share and lifted grey. Nor a man or
// a vehicle: dark gear is dark, and lifted as much as the ground round it
// read as light painted on, not reflected. Nor gloss black paint (its
// roughness, `ra`: the renderer's alpha): what shades a wall or a room is
// rough, and a dark glossy thing is dark because it is, so a black bollard on
// sunlit paving was lifted to a tan post. Kept to a narrow band round the
// bollards' paint (0.2): glass is smoother (its street reflected is what
// lights it), a parked car's paint and a rain-wet wall rougher (0.28, 0.3), and
// they keep the floor as they were.
float gloss_paint(float ra) {
	float rough = clamp((ra > 0.5 ? 1.0 - ra : ra) / (127.0 / 255.0), 0.0, 1.0);
	return smoothstep(0.14, 0.165, rough) * (1.0 - smoothstep(0.235, 0.255, rough));
}
float dull_floor(vec3 wn, bool mover, float ra) {
	return mover ? 0.0 : mix(0.25, 0.0, smoothstep(0.6, 0.85, wn.y)) * (1.0 - gloss_paint(ra));
}

// how much of the bounce light is laid on where all of a pixel's light is the sun's
#define SUNLIT 0.15
// how far the bounce light may raise a pixel above what it shows without it:
// anywhere (a doorway-lit room, a wall's foot), and on level ground in the open
#define LIFT_MAX 6.0
#define LEVEL_LIFT 0.15

// a little noise that differs from pixel to pixel and frame to frame, but is
// even across the screen (Jimenez, interleaved gradient noise, 2014)
float ign(vec2 p, float frame) {
	p += frame * 5.588238;
	return fract(52.9829189 * fract(dot(p, vec2(0.06711056, 0.00583715))));
}
