
global uniform sampler2D rain_cover;  // RainCover.build: the squares, then three texels a roof
global uniform vec4 rain_cover_map;  // xy the map's corner, z a square's size (m), w squares across (0: nothing covered)

// One roof over p: x how far under its cover p is (0 out in the rain, 1
// under it), y how much splashes back onto it (the foot of an outside wall,
// `foot` metres of it), z whether it's well inside (a room, not a wall).
vec3 rain_roof(float id, vec3 p, float foot) {
	int n = int(rain_cover_map.w);
	int per_row = n / 3;
	int i = int(id) - 1;
	int row = i / per_row;
	ivec2 at = ivec2((i - row * per_row) * 3, n + row);
	vec4 a = texelFetch(rain_cover, at, 0);  // the middle, the roof's x axis
	vec4 b = texelFetch(rain_cover, at + ivec2(1, 0), 0);  // the walls' half-size, the eaves, the floor
	vec2 form = texelFetch(rain_cover, at + ivec2(2, 0), 0).xy;  // tan(pitch); flat, gabled, hipped
	vec2 d = p.xz - a.xy;
	vec2 l = vec2(dot(d, a.zw), dot(d, vec2(-a.w, a.z)));
	// metres in from the walls' outer faces, either way (less than 0 outside)
	vec2 in2 = b.xy + 0.2 - abs(l);
	float inside = min(in2.x, in2.y);
	// the roof's underside (BuildingRoofs.underside): it rises from the eaves
	// along the long sides to the ridge (from every side under a hip), and
	// runs on past the walls to the eaves' and barge boards' edges
	float run = b.x >= b.y ? in2.y : in2.x;
	run = form.y > 1.5 ? inside : run;
	float ceiling = b.z + run * form.x;
	float reach = form.y > 0.5 ? 0.35 : 0.05;
	float under = smoothstep(-reach - 0.08, -reach, inside) * (1.0 - smoothstep(ceiling - 0.07, ceiling - 0.02, p.y));
	float outside = 1.0 - smoothstep(0.08, 0.28, inside);
	float splash = under * outside * (1.0 - smoothstep(foot * 0.55, foot, p.y - b.w));
	return vec3(under, splash, under * smoothstep(0.3, 0.5, inside));
}

// How the roofs keep the rain off p: x how much of it still reaches p (1 out
// in the open, 0 under cover), y how much splashes back onto it.
vec2 rain_reach(vec3 p, float foot) {
	if (rain_cover_map.w <= 0.0) { return vec2(1.0, 0.0); }
	ivec2 cell = ivec2(floor((p.xz - rain_cover_map.xy) / rain_cover_map.z));
	int n = int(rain_cover_map.w);
	if (cell.x < 0 || cell.y < 0 || cell.x >= n || cell.y >= n) { return vec2(1.0, 0.0); }
	vec4 ids = texelFetch(rain_cover, cell, 0);
	vec3 c = vec3(0.0);
	if (ids.x > 0.0) {
		c = max(c, rain_roof(ids.x, p, foot));
		if (ids.y > 0.0) {
			c = max(c, rain_roof(ids.y, p, foot));
			if (ids.z > 0.0) {
				c = max(c, rain_roof(ids.z, p, foot));
				if (ids.w > 0.0) { c = max(c, rain_roof(ids.w, p, foot)); }
			}
		}
	}
	// (a wall's foot inside a wing built on behind it is a room's, and dry)
	return vec2(1.0 - c.x, c.y * (1.0 - c.z));
}
