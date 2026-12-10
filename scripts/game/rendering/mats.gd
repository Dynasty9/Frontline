class_name Mats
extends RefCounted
## Procedural surface materials: one uber-shader with a pattern switch
## (brick, plaster, concrete, sandbags, wood, camouflage, worn paint, ...).
## Patterns are evaluated in world space (or object space for things that
## move) and get bump-mapped relief, grime near the ground and per-object
## variation. Per-instance tint comes from an instance uniform.

const PLAIN := 0
const BRICK := 1
const PLASTER := 2
const CONCRETE := 3
const SANDBAG := 4
const WOOD := 5
const CAMO := 6
const PAINT := 7
const EARTH := 8
const CORRUGATED := 9
const CANVAS := 10
const STONE := 11
const BARK := 12
const TRACK := 13
const SKIN := 14
const TILES := 15
const HESCO := 16
const NATURAL_ROCK := 17
const ASPHALT := 18
const PAVEMENT := 19
const TURF := 20
const WEATHERED_PHOTO := 21
const ROAD_PAINT := 22
const RUBBER_CRUMB := 23
const FIELDSTONE := 24
const TACTILE := 25
const OIL := 26
const SHEETING := 27
const MILL := 28
const LANDING_MAT := 29
const PAD_CONCRETE := 30
const PHOTO_MEAN := preload("res://assets/town/material_means.tres")
## The paving the rain soaks (set_street_wet): the road's, and the stone
## people walk on beside it.
const STREET_WET: Array[String] = ["asphalt", "road_paint", "oil", "pavement", "square_paving", "curbstone", "tactile"]
## The common brick a wall is built of behind its render, its plaster or its
## face: what shows where the plaster has come off, and a ruin's room-side
## leaf (Structure._ruin_crown).
const COMMON_BRICK := Color(0.45, 0.29, 0.235)

# One world-space surface keeps junction overlays continuous with street ribbons.
## (On Compatibility the street's aggregate photograph gives way to the aerial
## scan it is given, keeping the building shader to its 16 textures: ShaderBudget.)
const ASPHALT_SHADER := """
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D street_detail : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
mat3 ground_surface_basis(vec3 position) {
	vec3 up = cross(dFdx(position), dFdy(position));
	up = length(up) > 0.00000001 ? normalize(up) : vec3(0.0, 1.0, 0.0);
	if (up.y < 0.0) { up = -up; }
	vec3 across = normalize(vec3(1.0, 0.0, 0.0) - up * up.x);
	return mat3(across, -normalize(cross(across, up)), up);
}

// Asphalt cracks along and across the way it was laid: town streets run on
// the world's axes, so two families of lines, each stretched along one
// axis, give long cracks down a street and shorter ones across it. They are
// drawn where value noise crosses its middle, about 3 cm wide; with distance
// a line covers less of a pixel, so it fades rather than crawl.
float street_crack_family(sampler2D noise, vec2 q, vec2 wiggle) {
	float n = texture(noise, q).r + (texture(noise, wiggle).r - 0.5) * 0.08 - 0.5;
	float w = max(fwidth(n), 0.00001);
	float half_width = 0.005;
	return (1.0 - smoothstep(half_width - w, half_width + w, abs(n))) * clamp(half_width * 2.0 / w, 0.0, 1.0);
}
float street_crack_line(sampler2D noise, vec2 p) {
	float along_x = street_crack_family(noise, p * vec2(0.006, 0.034) + 0.37, p * 0.05 + 0.71);
	float along_z = street_crack_family(noise, p * vec2(0.034, 0.006) + 0.11, p * 0.05 + 0.29);
	// each family only in stretches, so a street isn't netted all over
	along_x *= smoothstep(0.5, 0.62, texture(noise, p * vec2(0.004, 0.02) + 0.53).r);
	along_z *= smoothstep(0.5, 0.62, texture(noise, p * vec2(0.02, 0.004) + 0.17).r);
	return max(along_x, along_z);
}

// Where rain stands on a street: the dips in its surface, the same for the
// road ribbons and the paving laid over them (junctions, markings), so a
// puddle runs on across both.
float street_puddle(sampler2D noise, vec2 p) {
	return texture(noise, p * 0.012 + 0.5).r * 0.8 + (texture(noise, p * 0.05 + 0.2).r - 0.5) * 0.3;
}

// How rain lies on a street, given its puddle field (street_puddle plus
// whatever lowers the surface there): a glossy dark film everywhere, more of
// it where water runs, and standing water in the dips. Returns (film, pool).
vec2 street_wetness(float wet_amount, float field) {
	return vec2(wet_amount * (0.6 + 0.4 * smoothstep(0.25, 0.5, field)), wet_amount * smoothstep(0.52, 0.64, field));
}

// tar: how much of this point is tar (sealed cracks, the seams round patches),
// which is darker and smoother than the worn aggregate round it.
vec3 street_surface(sampler2D tex, sampler2D noise, vec2 p, out float tar) {
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec3 aggregate = texture(tex, p / 2.2).rgb;
#else
	vec3 aggregate = texture(street_detail, p / 2.2).rgb;
#endif
	if (OUTPUT_IS_SRGB) {
		aggregate = mix(aggregate / 12.92, pow((aggregate + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), aggregate));
	}
	float gray = dot(aggregate, vec3(0.2126, 0.7152, 0.0722));
	aggregate = mix(aggregate, vec3(gray), 0.9);
	// The aerial scan supplies cracks and weathering; fine aggregate stays at its surveyed scale.
	vec3 wear = texture(tex, p / 30.0).rgb;
	if (OUTPUT_IS_SRGB) {
		wear = mix(wear / 12.92, pow((wear + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), wear));
	}
	vec3 base = aggregate * mix(1.0, clamp(dot(wear, vec3(0.2126, 0.7152, 0.0722)) / 0.126, 0.5, 1.4), 0.35);
	float weather = texture(noise, p * 0.006 + 0.17).r;
	// Spills and soot soak in as soft, uneven stains, not round blots.
	float stains = smoothstep(0.58, 0.80, texture(noise, p * 0.035 + 0.63).r * 0.7 + texture(noise, p * 0.16 + 0.29).r * 0.3);
	base *= 0.80 + weather * 0.45;
	// Saw-cut repairs: rectangles of newer, darker binder, a few years apart
	// in age, each edged with a ribbon of sealant where it meets the old road.
	vec2 cell = floor(p / vec2(13.0, 9.0));
	vec2 f = fract(p / vec2(13.0, 9.0));
	vec2 variation = vec2(fract(sin(dot(cell, vec2(12.9898,78.233))) * 43758.5453), fract(sin(dot(cell, vec2(39.346,11.135))) * 23421.631));
	float chosen = step(0.62, texture(noise, cell * 0.17).r);
	vec2 center = vec2(0.3) + variation * 0.4;
	vec2 half_size = vec2(0.05, 0.07) + variation.yx * vec2(0.12, 0.14);
	vec2 off_center = abs(f - center) / half_size;
	float shape = max(off_center.x, off_center.y);
	float edge_px = max(fwidth(shape), 0.0001);
	float repair = chosen * (1.0 - smoothstep(1.0 - edge_px, 1.0 + edge_px, shape));
	// the sealant ribbon, about 6 cm, wider than a pixel or not drawn at all
	float seam_w = 0.06 / (min(half_size.x * 13.0, half_size.y * 9.0));
	float seam = chosen * (1.0 - smoothstep(seam_w * 0.5, seam_w * 0.5 + edge_px, abs(shape - 1.0))) * clamp(seam_w / edge_px, 0.0, 1.0);
	float age = fract(variation.x * 7.31);
	vec3 patched = aggregate * mix(0.74, 0.96, age) * (0.9 + 0.2 * weather);
	base = mix(base, patched, repair);
	float cracks = street_crack_line(noise, p) * (1.0 - repair);
	tar = max(seam, cracks);
	base = mix(base, aggregate * 0.42, tar * 0.6);
	base *= 1.0 - stains * 0.16;
	// Compatibility reads sRGB samples; blend in linear light, then return its expected output.
	if (OUTPUT_IS_SRGB) {
		base = mix(base * 12.92, 1.055 * pow(max(base, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), base));
	}
	return base;
}
"""

# The rain as it falls on things, shared by the ground, the roads and every
# surface here (after Lagarde, "Water drop 2a/2b: dynamic rain and its effects",
# 2012-13): rings running out where drops land in standing water, crowns of
# spray where they strike what stands in the rain, and water running down walls
# and hulls in rivulets. Each is drawn from cells laid out in the world, one
# drop to a cell each period at a spot of its own, kept clear of the cell's
# edges, so a pixel only ever looks at its own cell. Everything fades out as it
# shrinks under a pixel: from the command camera's height none of it is fine
# enough to draw, and a pattern finer than its pixels would crawl and shimmer.
const RAIN_DROPS := """
global uniform vec4 rain_fx;  // x rings, y crowns, z rivulets and the denser rain (Effects High), w the rain's clock (s); Atmosphere._rain_fx_tick
float rain_hash(vec2 p) { vec3 q = fract(vec3(p.xyx) * 0.1031); q += dot(q, q.yzx + 33.33); return fract((q.x + q.y) * q.z); }

// One layer of rings: the water's slope (dh/dx, dh/dz) at p, in metres. A drop
// lands in each 55 cm cell every period (most of them: some miss), and its ring
// runs out at a capillary wave's pace, a packet of crests 6 cm apart, dying
// away as it spreads: 10 to 21 cm and as strong as the drop was big.
vec2 rain_ring_layer(vec2 p, float t, float salt) {
	// (a drop's ring runs out a few centimetres and is gone in a fraction of
	// a second, the next one somewhere else: small, quick and many, never a
	// pattern of the same circles)
	vec2 q = p / 0.36;
	vec2 cell = floor(q);
	float phase = rain_hash(cell + salt);
	float cycle = floor(t + phase);
	float age = t + phase - cycle;
	vec2 at = vec2(rain_hash(cell + cycle * 0.37 + salt), rain_hash(cell.yx + cycle * 0.61 + 7.7));
	vec2 d = (q - cell - 0.3 - 0.4 * at) * 0.36;
	float r = length(d);
	float big = mix(0.45, 1.2, pow(rain_hash(cell.yx * 1.3 + cycle * 0.83 + salt), 1.6));
	float x = r - age * 0.11 * big;
	float fade = pow(1.0 - age, 3.0) * big * step(0.35, rain_hash(cell * 1.7 + cycle + salt));
	float env = exp(-x * x * 494.0) * fade;  // (a Gaussian packet 4.5 cm wide)
	float slope = 0.0045 * env * (104.7 * cos(104.7 * x) - 988.0 * x * sin(104.7 * x));
	return d / max(r, 0.0001) * slope;
}

// The rings at p on standing water (`amount` 0..1: how much of it), faded as
// they shrink under the pixel (`footprint`, the metres it spans).
vec2 rain_rings(vec2 p, float footprint, float amount) {
	float keep = amount * rain_fx.x * (1.0 - smoothstep(0.012, 0.03, footprint));
	if (keep <= 0.0) { return vec2(0.0); }
	float t = rain_fx.w * 2.1;
	// further layers are turned against the first, so no grid lines up
	mat2 turn = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	vec2 s = rain_ring_layer(p, t, 0.0);
	s += rain_ring_layer(turn * p + 0.29, t * 1.13 + 0.5, 11.0) * turn;
	if (rain_fx.z > 0.0) {
		s += rain_ring_layer(turn * turn * p + 0.71, t * 0.91 + 0.25, 23.0) * turn * turn * rain_fx.z;
	}
	return s * keep;
}

// How much of the rings' roughening stands in for the rings themselves, where
// they're too fine to draw (0..1).
float rain_far(float footprint) { return rain_fx.x * smoothstep(0.012, 0.03, footprint); }

// Drops striking an upturned face at p: a crown of spray bursting out to two
// or three centimetres and gone in a few hundredths of a second (0..1). Below
// a pixel a crown is spread over the pixel and dimmed to match, then fades out
// altogether.
float rain_crowns(vec2 p, float footprint, float amount) {
	float keep = amount * rain_fx.y * (1.0 - smoothstep(0.025, 0.05, footprint));
	if (keep <= 0.0) { return 0.0; }
	float t = rain_fx.w * 2.0;
	vec2 q = p / 0.14;
	vec2 cell = floor(q);
	float phase = rain_hash(cell);
	float cycle = floor(t + phase);
	float age = (t + phase - cycle) / 0.15;
	float live = step(mix(0.6, 0.45, rain_fx.z), rain_hash(cell * 1.3 + cycle * 2.9)) * step(age, 1.0);
	vec2 at = vec2(rain_hash(cell + cycle * 0.37), rain_hash(cell.yx + cycle * 0.61 + 7.7));
	float r = length((q - cell - 0.25 - 0.5 * at) * 0.14);
	float size = mix(0.008, 0.03, sqrt(age)) * mix(0.7, 1.2, rain_hash(cell.yx + cycle));
	float spread = max(size, footprint * 0.7);
	// (the spray thins from the middle out as the crown opens)
	float crown = (1.0 - smoothstep(spread * 0.5, spread, r)) * mix(1.0, smoothstep(spread * 0.2, spread * 0.75, r), age);
	return crown * live * (1.0 - age * 0.5) * keep * size * size / (spread * spread);
}

// Water running down a wall or a hull's side (u across it, y up it, metres):
// here and there a rivulet 2 to 5 cm wide (one 20 cm lane in five, about one
// a metre), a bead running down it every two metres or so at its own slow
// pace with a wet trail behind it. Returns how much water runs here (x) and
// how much of it is a bead's swollen head (y: its top bulges out to the sky).
vec2 rain_rivulets(float u, float y, float footprint) {
	float keep = rain_fx.z * (1.0 - smoothstep(0.02, 0.05, footprint));
	if (keep <= 0.0) { return vec2(0.0); }
	float lane = u * 5.0;
	float id = floor(lane);
	float across = abs(fract(lane) - 0.5) * 2.0;
	float width = mix(0.1, 0.25, rain_hash(vec2(id, 3.1)));
	float channel = 1.0 - smoothstep(width * 0.5, width, across);
	float bead = fract(y * 0.5 + rain_fx.w * mix(0.12, 0.3, rain_hash(vec2(id, 9.7))) + rain_hash(vec2(id, 1.3)) * 9.0);
	float trail = smoothstep(0.0, 0.02, bead) * (1.0 - smoothstep(0.02, 0.25, bead));
	float head = smoothstep(0.0, 0.006, bead) * (1.0 - smoothstep(0.012, 0.024, bead));
	float run = channel * step(0.8, rain_hash(vec2(id, 5.5))) * keep;
	return vec2(run * mix(0.12, 1.0, trail), run * head);
}
"""

# What keeps the rain off (RainCover): the roofs over each 4 m square of the
# map, and each roof's own lines. Rain falls near enough straight down, so
# under a roof it reaches only what stands out past the eaves; what it does
# reach is the foot of an outside wall, splashed back from the ground.
const RAIN_COVER := """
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
"""

static var _shader: Shader
static var _cache := {}


const SURFACE_FLAGS := CloudShadow.CLEARCOAT | CloudShadow.PROBES


static func shader() -> Shader:
	if _shader == null:
		_shader = CloudShadow.make(surface_source(), SURFACE_FLAGS)
	return _shader


static var _cut_shader: Shader

## The surface shader for paving (see paving()): the same, but cut away over a
## crater or trench. Only paving needs the hole, and a shader that can discard
## loses the depth-only shadow and prepass draw Godot gives every opaque one,
## so the walls, vehicles and props everywhere else are drawn with the shader
## that never discards.
static func cut_shader() -> Shader:
	if _cut_shader == null:
		_cut_shader = CloudShadow.make("#define CRATER_CUT\n" + surface_source(), SURFACE_FLAGS)
	return _cut_shader


## Whether a shader is the shared surface shader (either form).
static func is_surface(sh: Shader) -> bool:
	return sh != null and (sh == shader() or sh == _cut_shader)


## The shared surface shader as CloudShadow.make is given it (and ShaderBudget's test).
static func surface_source() -> String:
	var surface: String = _with_man_lift(SURFACE_SHADER.replace("// CAMO_PRINT", Camo.GLSL), false)
	return code(TerrainTexture.shader(surface.replace("// STREET_SURFACE", ASPHALT_SHADER).replace("// RAIN_DROPS", RAIN_DROPS + RAIN_COVER + WetLights.GLSL)))


# --- per-object values ------------------------------------------------------------------

## The browser build draws with the Compatibility renderer (WebGL 2), where
## every object's own shader values ("instance uniform": a part's tint, a
## vehicle's camouflage offset, a smoke column's density) share one uniform
## buffer with room for 4096 of them. A town, its trees and two armies need
## far more, and past the limit objects draw with garbage. So there an
## instance uniform becomes a plain material uniform, and an object given its
## own values gets a copy of its material carrying them, shared by every
## object given the same values (they're rounded so near-identical tints share).
static var per_material := RenderingServer.get_current_rendering_method() == "gl_compatibility"
static var _derived := {}  # "base id|values" -> WeakRef to the copy of the base material carrying them
static var _prune_at := 1024


## Shader source for this renderer: what every shader with instance uniforms
## is compiled from (see per_material).
static func code(src: String) -> String:
	if not per_material:
		return src
	return _slot_hint.sub(src.replace("instance uniform ", "uniform "), "", true)


## Instance uniforms of shaders that can share one object (a merged block of
## scenery, a man and his kit) share its slots by index, and Godot numbers them
## in the order they're declared: SURFACE_SHADER holds tint 0, pofs 1, snow_k 2,
## armour_section 3; the foliage, wire mesh and netting shaders tint 0; the
## netting's other colours 4-6 and camo_seed 7 are pinned with instance_index,
## snow_k on a snow cap 2. Two shaders giving one name different slots make the
## engine warn for every object that carries both, and draw one of them wrong.
const INSTANCE_SLOTS := {"tint": 0, "pofs": 1, "snow_k": 2, "armour_section": 3,
		"net_b": 4, "net_c": 5, "net_d": 6, "camo_seed": 7}
static var _slot_hint := RegEx.create_from_string("\\s*[,:]\\s*instance_index\\(\\d+\\)")


## Sets an object's own value of a shader parameter (an instance uniform).
## Give the object its material first: here the value may go into a copy of it.
static func set_inst(gi: GeometryInstance3D, param: StringName, value: Variant) -> void:
	if not per_material:
		gi.set_instance_shader_parameter(param, value)
		# (kept here too: reading it back from the renderer waits for it, and with
		# the renderer on its own thread that is a stall every time: get_inst)
		# (a copy: a duplicated node shares its original's dictionary)
		var own: Dictionary = (gi.get_meta(&"inst_own", {}) as Dictionary).duplicate()
		own[param] = value
		gi.set_meta(&"inst_own", own)
		return
	var vals: Dictionary = gi.get_meta(&"inst_vals", {})
	vals[param] = _round(value)
	gi.set_meta(&"inst_vals", vals)
	_rederive(gi)


## An object's own value of a shader parameter (null if it has none), as
## set_inst gave it.
static func get_inst(gi: GeometryInstance3D, param: StringName) -> Variant:
	if not per_material:
		return (gi.get_meta(&"inst_own", {}) as Dictionary).get(param)
	return (gi.get_meta(&"inst_vals", {}) as Dictionary).get(param)


## Gives an object a new material, keeping its own values.
static func set_material(gi: GeometryInstance3D, m: Material) -> void:
	gi.material_override = m
	if per_material and gi.has_meta(&"inst_vals"):
		_rederive(gi)


## The material a copy carrying per-object values was made from (or `m` itself).
static func base_of(m: Material) -> Material:
	if m == null:
		return null
	return m.get_meta(&"inst_base", m)


static func _rederive(gi: GeometryInstance3D) -> void:
	var vals: Dictionary = gi.get_meta(&"inst_vals", {})
	if gi.material_override != null or not (gi is MeshInstance3D):
		gi.material_override = _carrying(gi.material_override, vals)
		return
	# a merged mesh: a material per surface
	var mi := gi as MeshInstance3D
	for si in mi.get_surface_override_material_count():
		var m := mi.get_active_material(si)
		if m:
			mi.set_surface_override_material(si, _carrying(m, vals))


static func _carrying(m: Material, vals: Dictionary) -> Material:
	var base := base_of(m)
	if not (base is ShaderMaterial):
		return m
	var keys := vals.keys()
	keys.sort()
	var key := str(base.get_instance_id())
	for k in keys:
		key += "|%s=%s" % [k, vals[k]]
	var w: WeakRef = _derived.get(key)
	var d: ShaderMaterial = w.get_ref() if w else null
	if d == null:
		d = base.duplicate() as ShaderMaterial
		for k in keys:
			d.set_shader_parameter(k, vals[k])
		d.set_meta(&"inst_base", base)
		_derived[key] = weakref(d)
		# a copy lives as long as something draws with it (smoke seeds and
		# splash times are new every time): forget the ones nothing uses
		if _derived.size() > _prune_at:
			for k2 in _derived.keys():
				if (_derived[k2] as WeakRef).get_ref() == null:
					_derived.erase(k2)
			_prune_at = maxi(1024, _derived.size() * 2)
	return d


## Sets a parameter of a shared material, and of every copy of it carrying
## per-object values.
static func set_shared(m: ShaderMaterial, param: StringName, value: Variant) -> void:
	m.set_shader_parameter(param, value)
	if not per_material:
		return
	for w in _derived.values():
		var d: ShaderMaterial = (w as WeakRef).get_ref()
		if d and d.get_meta(&"inst_base") == m:
			d.set_shader_parameter(param, value)


## The thaws nearest the camera (SnowMelt) for everything drawn with the
## surface shader that holds snow: the paving and yards round a burning house,
## its neighbours' roofs, a wall top by a burning wreck. Eight of them, as
## global shader values (snow_thaw_0..7), so every material and every copy of
## one takes them at once; each x, z, reach, core (whole metres) + melt * 0.99.
const THAWS := 8


static func set_melt(spots: PackedVector4Array) -> void:
	for i in THAWS:
		RenderingServer.global_shader_parameter_set(StringName("snow_thaw_%d" % i), spots[i] if i < spots.size() else Vector4.ZERO)


## The parts of `root` drawn with the surface shader, so the ones that take its
## snow_k (Vehicle._snow_view, Structure.melt_snow).
static func snow_parts(root: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		stack.append_array(n.get_children())
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.has_meta(&"shadow_proxy"):
			continue
		for si in maxi(1, mi.get_surface_override_material_count()):
			var m := base_of(mi.material_override if mi.material_override else mi.get_active_material(si)) as ShaderMaterial
			if m and is_surface(m.shader):
				out.append(mi)
				break
	return out


## Close enough to share a material: a 1/128 step of colour, a centimetre.
static func _round(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return snappedf(v, 0.01)
		TYPE_COLOR:
			var c: Color = v
			return Color(snappedf(c.r, 1.0 / 128.0), snappedf(c.g, 1.0 / 128.0), snappedf(c.b, 1.0 / 128.0), snappedf(c.a, 1.0 / 128.0))
		TYPE_VECTOR3:
			return (v as Vector3).snapped(Vector3.ONE * 0.01)
		TYPE_VECTOR4:
			return (v as Vector4).snapped(Vector4.ONE * 0.01)
	return v


## Set while a soldier is built (SoldierModel.build): get_mat hands out the
## men's copies of its materials, which are lifted from afar (MAN_LIFT_GLSL).
static var for_man := false
## (FL_DEBUG_UNIT_VIEW=0: men at their own colours, for before/after pictures)
static var _man_lift := 0.0 if OS.get_environment("FL_DEBUG_UNIT_VIEW") == "0" else 1.0
## The side the man being built fights for (with for_man; -1: none), whose
## key colour his materials carry (man_key).
static var for_team := -1
## Each side's key colour. From the command camera both sides' kit sits close
## to the grass in hue and value (slate grey and olive on green), and which
## side a man is on was left to the markers over him. A real army can't be
## told apart that way either, but a player has to: so from afar each side's
## men take on a little of one quiet colour, most on the faces that catch
## the sky (helmet, shoulders, pack), as a cool or a warm light would lie on
## them: steel blue on the Coalition, sand on the Rebels. Close up they are
## their own colours. (FL_DEBUG_UNIT_VIEW=0: none, for before/after pictures)
const MAN_KEYS: Array[Color] = [Color(0.12, 0.25, 0.55), Color(0.64, 0.43, 0.16)]


## A side's key colour (MAN_KEYS) as the shaders take it (a vec3: a Color
## would be dropped when the material is copied), or none (negative: skipped).
static func man_key(team: int) -> Vector3:
	if _man_lift <= 0.0 or team < 0 or team >= MAN_KEYS.size():
		return Vector3(-1, -1, -1)
	var c := MAN_KEYS[team]
	return Vector3(c.r, c.g, c.b)


## kind: a preset name (see _preset). Returns a shared material.
static func get_mat(kind: String) -> ShaderMaterial:
	var key := kind + "#man%d" % for_team if for_man else kind
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.resource_name = kind
	if for_man:
		m.set_shader_parameter("man_lift", maxf(_man_lift, 0.001))
		m.set_shader_parameter("man_key", man_key(for_team))
	m.shader = shader()
	m.set_shader_parameter("noise_tex", noise_tex())
	var finish := kind.get_file().trim_prefix("cast_")
	if finish in ["camo_tank", "camo_tank_rebel", "abrams_olive", "abrams_sand", "abrams_scorched"]:
		m.set_shader_parameter("worn_armour", true)
		m.set_shader_parameter("wear_tex", load("res://assets/vehicles/steel-wear.jpg"))
	if finish.begins_with("abrams_"):
		m.set_shader_parameter("armour_field", load("res://assets/vehicles/abrams-weathering.png"))
	var p := _preset(kind)
	if p.get("interior_rooms", false) and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		m.set_shader_parameter("room_atlas", load(WindowRooms.ATLAS))
	for k in p:
		m.set_shader_parameter(k, p[k])
	if _crater_tex:
		m.set_shader_parameter("crater_tex", _crater_tex)
		m.set_shader_parameter("crater_half", MapDims.HALF)
		m.set_shader_parameter("terrain_bound", true)
	_cache[key] = m
	return m


## Whether a material (or the one it was copied from) is a man's (for_man).
static func is_man(m: Material) -> bool:
	var b := base_of(m) as ShaderMaterial
	var v: Variant = b.get_shader_parameter(&"man_lift") if b else null
	return v != null and float(v) > 0.0


## Paving - sidewalks, kerbs, the square, crossings, car parks: the material
## with holes where the ground under it has been cratered or dug out, so a
## shell hole in the square is a hole (and a man lying in it can be seen).
static var _paving := {}
static var _crater_tex: Texture2DArray = null
static var _trench_tex: Texture2D = null
static var _wear_tex: Texture2D = null


static func paving(kind: String) -> ShaderMaterial:
	if _paving.has(kind):
		return _paving[kind]
	var m := get_mat(kind).duplicate() as ShaderMaterial
	if m.shader == shader():
		m.shader = cut_shader()
	if kind == "asphalt" or kind == "road_paint":
		# Match the road ribbons' transparent lighting pass at junctions (and
		# where paint has worn through to them); markings draw over both.
		var sh := Shader.new()
		sh.code = m.shader.code.replace("ALBEDO = col;", "ALBEDO = col; ALPHA = 1.0;")
		m.shader = sh
		# (above the ribbons, so their gutters and edges never show through a
		# junction; paint above both)
		m.render_priority = 0 if kind == "asphalt" else 1
	elif kind == "oil":
		# a stain soaked into the road: drawn over the road and its paint, as
		# thick as the film the pattern leaves (none at its rim)
		var sh := Shader.new()
		sh.code = m.shader.code.replace("ALBEDO = col;", "ALBEDO = col; ALPHA = film;")
		m.shader = sh
		m.render_priority = 2
	m.set_shader_parameter("crater_cut", true)
	m.set_shader_parameter("crater_half", MapDims.HALF)
	if _crater_tex:
		m.set_shader_parameter("crater_tex", _crater_tex)
	if _trench_tex:
		m.set_shader_parameter("trench_tex", _trench_tex)
	if _wear_tex:
		m.set_shader_parameter("ground_wear", _wear_tex)
	_paving[kind] = m
	return m


## Rain on the streets: the paving laid over the road ribbons (junctions,
## markings, car parks) darkens and holds puddles just as the ribbons do, and
## so do the pavements, kerbs and the square, so a town reads wet from above.
static func set_street_wet(value: float) -> void:
	for kind in STREET_WET:
		for m in [paving(kind), get_mat(kind)]:
			set_shared(m, &"wet", value)
			set_shared(vc_variant(m), &"wet", value)


static var _street_warmed := 0


## The street's materials made while the menu is up, a kind a call: the
## paving's shaders are the surface shader over again with a line changed,
## and compiling them was a sixth of a second of the first battle's loading
## screen. They take the battle's ground maps and its rain when it comes, as
## the ones a last battle left do (set_ground_maps, set_street_wet). True
## once they're all made.
static func warm_street() -> bool:
	if _street_warmed < STREET_WET.size():
		var kind := STREET_WET[_street_warmed]
		for m: ShaderMaterial in [paving(kind), get_mat(kind)]:
			vc_variant(m)
		_street_warmed += 1
	return _street_warmed == STREET_WET.size()


## The street materials (STREET_WET's: the paving over the road ribbons, the
## pavements, kerbs and the square) with every copy drawn of them (the merged
## meshes' vertex-colour variants and, on Compatibility, the per-object
## copies): what draws the shade round men and vehicles in town (UnitShade).
static func street_mats() -> Array[ShaderMaterial]:
	var bases := {}
	for kind in STREET_WET:
		for m: ShaderMaterial in [paving(kind), get_mat(kind)]:
			bases[m] = true
			bases[vc_variant(m)] = true
	var out: Array[ShaderMaterial] = []
	for m: ShaderMaterial in bases:
		out.append(m)
	if per_material:
		for w in _derived.values():
			var d: ShaderMaterial = (w as WeakRef).get_ref()
			if d and bases.has(d.get_meta(&"inst_base")):
				out.append(d)
	return out


## The ground's deformation and trench masks (the atmosphere hands them over
## as they're made and remade); paving cuts holes and wall weathering follows
## the ground, including in merged meshes and Compatibility material copies.
## The ground's wear map (Grass.BlockedJob.wear): the yards and pavements
## draw the debris round the buildings from it as the ground does. null clears
## it (a battle without one).
static func set_ground_wear(wear: Texture2D) -> void:
	_wear_tex = wear
	var mats: Array = _paving.values()
	for v in _vc_cache.values():
		if v.get_shader_parameter("crater_cut") == true:
			mats.append(v)
	for m in mats:
		set_shared(m, &"ground_wear", wear)


static func set_ground_maps(crater: Texture2DArray, trench: Texture2D) -> void:
	if crater:
		_crater_tex = crater
	if trench:
		_trench_tex = trench
	var mats: Array = _cache.values() + _paving.values()
	for v in _vc_cache.values():
		if v.shader == shader() or v.get_shader_parameter("crater_cut") == true:
			mats.append(v)
	for m in mats:
		set_shared(m, &"crater_half", MapDims.HALF)
		if crater:
			set_shared(m, &"crater_tex", crater)
			set_shared(m, &"terrain_bound", true)
		if trench:
			set_shared(m, &"trench_tex", trench)


## Applies a material to a mesh instance with an optional per-instance tint.
static func apply(mi: GeometryInstance3D, kind: String, tint := Color(1, 1, 1)) -> GeometryInstance3D:
	breathe()  # (a model built in slices hands back here: SlicedBuild)
	set_material(mi, get_mat(kind))
	if tint != Color(1, 1, 1):
		set_inst(mi, &"tint", tint)
	return mi


## Tint that turns the preset's base colour into `c` (keeps per-part colours).
## A tint is held to 0.25-2.5 of the base (what a merged mesh's vertex colours
## can carry: see VC_K), a channel at a time. On a vehicle, a colour darker
## than that in every channel (exhaust soot, a black fitting on pale paint) is
## lifted as a whole instead, keeping its hue: clamped a channel at a time it
## came out as the paint's own hue, darkened (olive soot on a grey jet went
## blue-grey, near purple beside the camouflage). Colours partly in range, and
## buildings and kit (whose darkest parts, a roof hole's loft, want only to be
## dark), clamp as before.
static func tint_for(kind: String, c: Color) -> Color:
	var b: Color = _preset(kind).get("col_a", Color(0.6, 0.6, 0.6))
	var t := Vector3(c.r / maxf(b.r, 0.02), c.g / maxf(b.g, 0.02), c.b / maxf(b.b, 0.02))
	var lo := minf(t.x, minf(t.y, t.z))
	if lo > 0.0 and maxf(t.x, maxf(t.y, t.z)) < 0.25 and kind.begins_with("vehicle/"):
		t *= 0.25 / lo
	return Color(clampf(t.x, 0.25, 2.5), clampf(t.y, 0.25, 2.5), clampf(t.z, 0.25, 2.5))


static var _foliage: ShaderMaterial
static var _noise: ImageTexture


## A tileable value-noise texture with mipmaps (16 features across): the
## procedural surfaces read their fine noise from it, so the GPU filters it.
static func noise_tex() -> ImageTexture:
	if _noise == null:
		var n := FastNoiseLite.new()
		n.noise_type = FastNoiseLite.TYPE_VALUE_CUBIC
		n.fractal_type = FastNoiseLite.FRACTAL_NONE
		n.frequency = 1.0 / 16.0
		n.seed = 1234
		var img := n.get_seamless_image(256, 256, false, false, 0.1, true)
		img.convert(Image.FORMAT_L8)
		img.generate_mipmaps()
		_noise = ImageTexture.create_from_image(img)
	return _noise


## Lumpy, wind-swayed leaf clusters with translucency (instance uniform tint).
static func foliage() -> ShaderMaterial:
	if _foliage == null:
		_foliage = ShaderMaterial.new()
		_foliage.shader = CloudShadow.make(code(FOLIAGE_SHADER), CloudShadow.BACKLIGHT)
		_foliage.set_shader_parameter("vertex_lit", ProjectSettings.get_setting_with_override("rendering/shading/overrides/force_vertex_shading"))
	return _foliage


static var _leaf_cards := {}

static func leaf_cards(conifer: bool) -> ShaderMaterial:
	if not _leaf_cards.has(conifer):
		var material := foliage().duplicate() as ShaderMaterial
		material.set_shader_parameter("leaf_cards", true)
		material.set_shader_parameter("leaf_tone", 0.65 if conifer else 0.85)
		material.set_shader_parameter("leaf_texture", preload("res://assets/foliage/fir.png") if conifer else preload("res://assets/foliage/broadleaf.png"))
		_leaf_cards[conifer] = material
	return _leaf_cards[conifer]


static var _vc_cache := {}
## Merged parts carry their tint as vertex colour, which is stored 8 bits per
## channel and clamps at 1: a tint brighter than the material's base (a sand
## paint over an olive preset) would be lost. A 2.5 sRGB tint reaches 8.35 in
## linear light, so the packed range must cover that before the shader restores it.
const VC_K := 9.0


## A copy of a model's tree of plain nodes and meshes, made without asking
## the renderer. Node.duplicate() reads every mesh's per-object shader values
## back from it, and with the renderer on its own thread each read waits for
## it: copying a stocked vehicle model for a wreck or a parked car was some
## two hundred waits in a 2 km battle. Per-object values come from set_inst's
## own record (inst_own). A node with a script, or of any other kind, is
## still duplicated.
static func copy_tree(node: Node3D) -> Node3D:
	if node.get_script() != null or not (node.get_class() == "Node3D" or node.get_class() == "MeshInstance3D"):
		return node.duplicate() as Node3D
	var copy: Node3D
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var m := MeshInstance3D.new()
		m.mesh = mi.mesh
		m.skin = mi.skin
		m.skeleton = mi.skeleton
		m.material_override = mi.material_override
		m.material_overlay = mi.material_overlay
		for i in mi.get_surface_override_material_count():
			m.set_surface_override_material(i, mi.get_surface_override_material(i))
		m.cast_shadow = mi.cast_shadow
		m.layers = mi.layers
		m.gi_mode = mi.gi_mode
		m.lod_bias = mi.lod_bias
		m.extra_cull_margin = mi.extra_cull_margin
		m.custom_aabb = mi.custom_aabb
		m.visibility_range_begin = mi.visibility_range_begin
		m.visibility_range_begin_margin = mi.visibility_range_begin_margin
		m.visibility_range_end = mi.visibility_range_end
		m.visibility_range_end_margin = mi.visibility_range_end_margin
		m.visibility_range_fade_mode = mi.visibility_range_fade_mode
		m.transparency = mi.transparency
		m.ignore_occlusion_culling = mi.ignore_occlusion_culling
		var own: Dictionary = mi.get_meta(&"inst_own", {})
		for param: StringName in own:
			m.set_instance_shader_parameter(param, own[param])
		copy = m
	else:
		copy = Node3D.new()
	if node.name != &"":
		copy.name = node.name  # (a model's root out of the tree may have none)
	copy.transform = node.transform
	copy.visible = node.visible
	copy.top_level = node.top_level
	for k: StringName in node.get_meta_list():
		copy.set_meta(k, node.get_meta(k))
	for c in node.get_children():
		if c is Node3D:
			copy.add_child(copy_tree(c as Node3D))
		else:
			copy.add_child(c.duplicate())
	return copy


## Each shader's uniform names, asked of the renderer once (_copy_material).
static var _uniform_names := {}


## A copy of a material, made without asking the renderer: duplicate() reads
## every uniform's default back from it to tell which values to keep, and with
## the renderer on a thread of its own each read waits for it. That was some
## 1,100 waits in a 2 km battle as wrecks, cars and gunners came into view. A
## material's own values are kept on it, so only its shader's uniform names
## are needed, and those once per shader.
static func _copy_material(m: ShaderMaterial) -> ShaderMaterial:
	var v := ShaderMaterial.new()
	v.resource_name = m.resource_name
	v.render_priority = m.render_priority
	v.next_pass = m.next_pass
	v.shader = m.shader
	if m.shader:
		var sid := m.shader.get_instance_id()
		if not _uniform_names.has(sid):
			var names: Array[StringName] = []
			for u: Dictionary in m.shader.get_shader_uniform_list():
				names.append(StringName(u.name))
			_uniform_names[sid] = names
		for n: StringName in _uniform_names[sid]:
			var value: Variant = m.get_shader_parameter(n)
			if value != null:
				v.set_shader_parameter(n, value)
	for k: StringName in m.get_meta_list():
		v.set_meta(k, m.get_meta(k))
	return v


## Whether a material reads the part colour from vertex colours. Asked of
## the material itself, a parameter it was never given comes from its shader,
## and that is a question for the renderer that waits for it: with the
## renderer on its own thread, a stall for every merged part. So the answer is
## kept on the material.
static func uses_vcolor(m: Material) -> bool:
	if m == null:
		return false
	if m.has_meta(&"vc"):
		return m.get_meta(&"vc")
	var sm := m as ShaderMaterial
	var vc: bool = sm != null and sm.get_shader_parameter("use_vcolor") == true
	m.set_meta(&"vc", vc)
	return vc


## Same material, but reading the part colour from vertex colours (for merged meshes).
static func vc_variant(m: ShaderMaterial) -> ShaderMaterial:
	var id := m.get_instance_id()
	if _vc_cache.has(id):
		return _vc_cache[id]
	var v := _copy_material(m)
	v.set_shader_parameter("use_vcolor", true)
	v.set_meta(&"vc", true)
	if is_surface(v.shader):
		v.set_shader_parameter("vcolor_k", VC_K)
	_vc_cache[id] = v
	return v


## Bakes every static part under `root` that uses one of our shaders into a single
## mesh per material, carrying each part's tint as vertex colour. A ruined house
## or a tree goes from a dozen render objects to one or two.
## (ModelBench) Meshes made meanwhile note a hash of what went into them, so
## the bench can compare builds without reading meshes back from the renderer.
static var bench := false


static func _bench_note(am: ArrayMesh, arrays: Array, lods: Dictionary) -> void:
	am.set_meta(&"bench_h", hash([int(am.get_meta(&"bench_h", 0)), arrays, lods]))


static func merge_static(root: Node3D, keep: Array = [], deep := true, remerge := false, single := false) -> void:
	var groups := {}
	var victims: Array = []
	_collect(root, Transform3D.IDENTITY, groups, victims, keep, deep, remerge, single)
	_emit(root, groups, single)
	_free_parts(victims)


## The merged meshes, under `root`: one per material (and shadow setting), or
## with `single` one mesh with a surface per material.
static func _emit(root: Node3D, groups: Dictionary, single: bool) -> void:
	if single and not groups.is_empty():
		# one mesh, a surface per material: one render instance to move, not a dozen
		var am2 := ArrayMesh.new()
		var shadow := GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var flat := {}
		for key in groups:
			var g2: Dictionary = groups[key]
			var arrays2 := []
			arrays2.resize(Mesh.ARRAY_MAX)
			arrays2[Mesh.ARRAY_VERTEX] = g2.v
			arrays2[Mesh.ARRAY_NORMAL] = g2.n
			arrays2[Mesh.ARRAY_COLOR] = g2.c
			if not g2.uv.is_empty():
				arrays2[Mesh.ARRAY_TEX_UV] = g2.uv
			if keep_flat:
				flat[am2.get_surface_count()] = _flat_of(g2)
			var lods2 := _lods_of(arrays2, g2)
			am2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays2, [], lods2)
			if bench:
				_bench_note(am2, arrays2, lods2)
			_remember_lods(am2, am2.get_surface_count() - 1, g2)
			am2.surface_set_material(am2.get_surface_count() - 1, g2.mat if uses_vcolor(g2.mat) else vc_variant(g2.mat))
			if int(g2.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			breathe()
		if keep_flat:
			am2.set_meta(&"flat", flat)
			am2.set_meta(&"flat_kept", true)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = am2
		mi2.cast_shadow = shadow
		root.add_child(mi2)
		# (a surface that can't go into the shadow proxy needs the whole mesh
		# casting, so then it all does, as before)
		var casters2 := _shadow_casters(groups)
		if casters2.size() >= 2 and casters2.size() == _casting(groups):
			_shadow_proxy(root, groups, casters2)
			_cast_through_proxy(mi2, shadow)
		return
	for step: Callable in _emit_steps(root, groups):
		step.call()
		breathe()


## _emit's work (a mesh per material) as steps to take one at a time, each a
## material's mesh and then the shadow proxy, so that whoever has a frame's
## budget to keep (decor built during a battle) can spread them over frames.
## With `async` (and async_meshes) each step hands its mesh's making to a
## worker thread (see MeshJob) and says it isn't done (false) till it's made.
static func _emit_steps(root: Node3D, groups: Dictionary, async := false) -> Array[Callable]:
	var casters := _shadow_casters(groups)
	var proxied := casters.size() >= 2
	var steps: Array[Callable] = []
	async = async and async_meshes
	for key: Variant in groups:
		var p: bool = proxied and key in casters
		if async:
			steps.append(MeshJob.new(_group_arrays.bind(groups[key]), _attach_group.bind(root, groups[key], p)).as_step())
		else:
			steps.append(_emit_group.bind(root, groups[key], p))
	if proxied:
		if async:
			steps.append(MeshJob.new(_proxy_arrays.bind(groups, casters), _attach_proxy.bind(root)).as_step())
		else:
			steps.append(_shadow_proxy.bind(root, groups, casters))
	return steps


## Whether merged meshes made a step at a time (scenery's decor during a
## battle) are made on a worker thread: the engine packing a mesh for the
## graphics card (ArrayMesh.add_surface_from_arrays) was 30-45 ms on the main
## thread for a chunk's shadow proxy on the PC (Tracy). Only where the
## renderer has a thread of its own (it takes the worker's calls in turn); not
## on the browser, nor the dummy renderer (whose mesh lists aren't thread-safe).
## FL_ASYNC_MESH=0 makes them on the main thread as before.
static var async_meshes := OS.get_environment("FL_ASYNC_MESH") != "0" \
	and not OS.has_feature("web") and not OS.has_feature("nothreads") \
	and int(ProjectSettings.get_setting("rendering/driver/threads/thread_model", 1)) == 2 \
	and RenderingServer.get_current_rendering_driver_name() != "dummy"

## Set while whoever takes the steps can't wait for a frame (a chunk finished
## at once): a MeshJob then waits for its worker there and then.
static var steps_block := false


## A merged mesh made on a worker thread: its arrays gathered on the main
## thread (`make`: [arrays, lods, flags]), the ArrayMesh made on the worker,
## and then put in the scene on the main thread (`attach`, given the mesh).
## `step` is called once a frame till it says it's done.
class MeshJob extends RefCounted:
	var make: Callable
	var attach: Callable
	var _arrays: Array = []
	var _lods := {}
	var _flags := 0
	var _am: ArrayMesh = null
	var _task := -1

	func _init(with_arrays: Callable, then_attach: Callable) -> void:
		make = with_arrays
		attach = then_attach

	## The job as a step (a Callable that keeps it: one made of `step` alone
	## wouldn't, and the job would be gone before its turn).
	func as_step() -> Callable:
		return Mats._job_step.bind(self)

	func step() -> bool:
		if _task < 0:
			var a: Array = make.call()
			_arrays = a[0]
			_lods = a[1]
			_flags = a[2]
			_task = WorkerThreadPool.add_task(_build, false, "merged mesh")
			if not Mats.steps_block:
				return false
		if not Mats.steps_block and not WorkerThreadPool.is_task_completed(_task):
			return false
		WorkerThreadPool.wait_for_task_completion(_task)
		if Mats.bench:
			Mats._bench_note(_am, _arrays, _lods)
		attach.call(_am)
		_arrays = []
		return true

	func _build() -> void:
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays, [], _lods, _flags)
		_am = am


static func _job_step(job: MeshJob) -> bool:
	return job.step()


## _emit_group's arrays, for a MeshJob.
static func _group_arrays(g: Dictionary) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.v
	arrays[Mesh.ARRAY_NORMAL] = g.n
	arrays[Mesh.ARRAY_COLOR] = g.c
	if not g.uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
	return [arrays, _lods_of(arrays, g), 0]


## _emit_group's mesh, made, put under `root`.
static func _attach_group(am: ArrayMesh, root: Node3D, g: Dictionary, proxied: bool) -> void:
	_remember_lods(am, 0, g)
	if keep_flat:
		am.set_meta(&"flat", {0: _flat_of(g)})
		am.set_meta(&"flat_kept", true)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = g.mat if uses_vcolor(g.mat) else vc_variant(g.mat)
	mi.cast_shadow = g.shadow
	if proxied:
		_cast_through_proxy(mi, g.shadow)
	root.add_child(mi)


## _shadow_proxy's arrays, for a MeshJob.
static func _proxy_arrays(groups: Dictionary, keys: Array) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var lod := {}
	for key: Variant in keys:
		_add_lod(lod, groups[key].get("lod", []), v.size(), 1.0)
		v.append_array(groups[key].v)
		n.append_array(groups[key].n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var lods := {}
	var parts: Array = lod.get("lod", [])
	if not parts.is_empty():
		_grow_iota(v.size())
		lods = lod_surface(arrays, parts, v.size(), _iota)
	return [arrays, lods, 0]


## _shadow_proxy's mesh, made, put under `root`.
static func _attach_proxy(am: ArrayMesh, root: Node3D) -> void:
	root.add_child(shadow_proxy_of(am))


## One material's merged mesh, under `root`.
static func _emit_group(root: Node3D, g: Dictionary, proxied: bool) -> void:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.v
	arrays[Mesh.ARRAY_NORMAL] = g.n
	arrays[Mesh.ARRAY_COLOR] = g.c
	if not g.uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
	var am := ArrayMesh.new()
	var lods := _lods_of(arrays, g)
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods)
	if bench:
		_bench_note(am, arrays, lods)
	_remember_lods(am, 0, g)
	if keep_flat:
		am.set_meta(&"flat", {0: _flat_of(g)})
		am.set_meta(&"flat_kept", true)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = g.mat if uses_vcolor(g.mat) else vc_variant(g.mat)
	mi.cast_shadow = g.shadow
	if proxied:
		_cast_through_proxy(mi, g.shadow)
	root.add_child(mi)


## A group's levels of detail onto its arrays, made here and now (the main
## thread: the iota grown first).
static func _lods_of(arrays: Array, g: Dictionary) -> Dictionary:
	var parts: Array = g.get("lod", [])
	if parts.is_empty():
		return {}
	var count := (g.v as PackedVector3Array).size()
	_grow_iota(count)
	return lod_surface(arrays, parts, count, _iota)


## A merged mesh remembers its surfaces' lod lists, so merging it again
## (into a block) keeps them even where its triangles have to be read back
## from the renderer (whatever was built without keep_flat): its corners come
## back in the order they went in.
static func _remember_lods(am: ArrayMesh, si: int, g: Dictionary) -> void:
	var parts: Array = g.get("lod", [])
	if parts.is_empty():
		return
	var known: Dictionary = am.get_meta(&"lod_parts", {})
	known[si] = parts
	am.set_meta(&"lod_parts", known)


## Whether the merged meshes being made keep the triangles they were made of,
## already flat (see _flat), for when they're merged again: scenery merged into
## blocks as the camera comes near (StructureView). Without them each one is
## read back from the graphics card, a millisecond and more apiece with the
## frame waiting. A mesh read back once kept them the same way, so this holds
## nothing that merging didn't, only sooner. (Only where there's a view to
## merge for, a host's included: it builds the whole map's models before its
## view exists, and keeps some 200 MB more for the ones it never merges, a
## town's walls read back being the best part of a minute of merging.)
static var keep_flat := false


## A merge group's triangles as _flat gives a surface's.
static func _flat_of(g: Dictionary) -> Array:
	var v: PackedVector3Array = g.v
	var c: PackedColorArray = g.c
	var uv: PackedVector2Array = g.uv
	return [v, g.n, c if c.size() == v.size() else (null as Variant), uv if uv.size() == v.size() else (null as Variant), g.get("lod")]


# --- shadow proxies ---------------------------------------------------------------------

## The sun draws its shadow maps in four cascades, and every mesh in one is
## drawn again into it: a house merged into a mesh per material (plaster,
## brick, timber, glass, its paint and fittings) was a dozen draws a cascade,
## and a town in view several thousand a frame, more than the scene itself.
## A shadow needs only the shape, not the materials, so a model's opaque
## surfaces cast it together, from one mesh of all their triangles that is
## drawn into the shadow maps only (the meshes the eye sees cast none). Our
## surface shader moves no vertex, and writes depth for every pixel but the
## ground cut away under a crater, so the shape is exactly the one they cast;
## foliage (cut-out leaves, swaying) and anything else casts its own.
static func _proxy_eligible(g: Dictionary) -> bool:
	var m: ShaderMaterial = g.mat
	return int(g.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF and m.shader == shader() and m.get_shader_parameter("crater_cut") != true


## The groups that would cast through a proxy, by key.
static func _shadow_casters(groups: Dictionary) -> Array:
	var out := []
	for key in groups:
		if _proxy_eligible(groups[key]):
			out.append(key)
	return out


## How many groups cast a shadow at all.
static func _casting(groups: Dictionary) -> int:
	var n := 0
	for g: Dictionary in groups.values():
		if int(g.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			n += 1
	return n


## A merged mesh that now casts its shadow through the proxy beside it. It
## remembers what it cast, so merging it again (a damaged house, a block of
## houses batched) still knows.
static func _cast_through_proxy(mi: MeshInstance3D, shadow: int) -> void:
	mi.set_meta(&"shadow", shadow)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## What a mesh casts, the proxy aside.
static func shadow_of(mi: GeometryInstance3D) -> int:
	return int(mi.get_meta(&"shadow", mi.cast_shadow))


## One shadows-only mesh of the `keys` groups' triangles, under `root`.
static func _shadow_proxy(root: Node3D, groups: Dictionary, keys: Array) -> MeshInstance3D:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var lod := {}
	for key in keys:
		_add_lod(lod, groups[key].get("lod", []), v.size(), 1.0)
		v.append_array(groups[key].v)
		n.append_array(groups[key].n)
	var mi := shadow_proxy_node(v, n, false, lod.get("lod", []))
	root.add_child(mi)
	return mi


## A shadows-only mesh of these triangles (a plain list, with their normals,
## which the shadow's normal bias reads). `dynamic` lets parts be blanked out
## of it later (StructureView's batches).
static func shadow_proxy_node(v: PackedVector3Array, n: PackedVector3Array, dynamic := false, lod: Array = []) -> MeshInstance3D:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var lods := {}
	if not lod.is_empty():
		_grow_iota(v.size())
		lods = lod_surface(arrays, lod, v.size(), _iota)
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if dynamic else 0)
	if bench:
		_bench_note(am, arrays, lods)
	return shadow_proxy_of(am)


## A shadows-only instance of a mesh made for it (see shadow_proxy_node).
static func shadow_proxy_of(am: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = &"ShadowProxy"
	mi.mesh = am
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	mi.lod_bias = SHADOW_LOD_BIAS
	mi.set_meta(&"shadow_proxy", true)
	return mi


## How much sooner a shadow proxy steps down its levels of detail than the
## meshes it shadows for (GeometryInstance3D.lod_bias; 1 is the same). The sun
## draws a block's proxy into each of its four shadow maps, three times the
## triangles the view itself draws, and a shadow a few texels across shows
## none of the detail: at a quarter, a 3 km battle's shadows were some 1.6
## million triangles lighter and looked the same.
const SHADOW_LOD_BIAS := 0.25


## The parts that went into the merged meshes let go of their meshes now, and
## are deleted at the end of the frame. Laying out a battle makes and merges
## tens of thousands of them; holding their meshes, they were all deleted in
## the frame after it, and the first deletion had the renderer bring every one
## of them up to date first (each with a search through every object's shader
## values for a free place): a freeze of ten seconds and more. Deleted at once
## instead, each deletion did that for the parts of the model not merged yet.
## A part without a mesh is nothing for the renderer to bring up to date.
## (Nothing holds on to a part once it's merged: whatever a model goes on to
## use - a flag that changes colour, a door that swings - it keeps out.)
static func _free_parts(victims: Array) -> void:
	for v in victims:
		v.get_parent().remove_child(v)
		(v as MeshInstance3D).mesh = null
		v.queue_free()


static var _flat_cache := {}
static var _distant_material: ShaderMaterial


## Snapshot an articulated model without changing its joints or meshes.
static func bake_mesh(root: Node3D) -> ArrayMesh:
	var groups := {}
	var unused := []
	_collect(root, Transform3D.IDENTITY, groups, unused, [], true, true, true)
	return _bake_groups(groups)


## How far a detailed model and its distant stand-in cross-fade, dithered,
## instead of one popping into the other (Godot's visibility range fade; the
## dissolve LOD transition games use to hide the switch).
const LOD_FADE := 8.0


## Moving vehicle parts keep their pivots, but distant paint needs one surface.
static func add_distance_lod(root: Node3D, distance: float, keep: Array = []) -> void:
	var lod := distance_lod_parts(root, keep)
	if not lod.is_empty():
		attach_distance_lod(root, distance, lod[1], _bake_groups(lod[0]))


## What add_distance_lod makes the distant mesh of: [groups, the meshes it
## stands in for], or [] for nothing. (In two halves for a model made over
## several frames, its distant mesh worked out on a worker meanwhile.)
static func distance_lod_parts(root: Node3D, keep: Array = []) -> Array:
	var groups := {}
	var originals := []
	_collect(root, Transform3D.IDENTITY, groups, originals, keep, false, true, true, true)
	if groups.is_empty():
		return []
	# (how high the holder sits on its model, for the mud: see _distant_dirt)
	var lift := _lift(root)
	for group: Dictionary in groups.values():
		group["lift"] = lift
	return [groups, originals]


## The distant mesh under root, from `distance` out, where the originals end.
static func attach_distance_lod(root: Node3D, distance: float, originals: Array, mesh: ArrayMesh) -> void:
	var coarse := MeshInstance3D.new()
	coarse.mesh = mesh
	coarse.visibility_range_begin = distance
	coarse.visibility_range_begin_margin = LOD_FADE
	coarse.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	coarse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for original: MeshInstance3D in originals:
		original.visibility_range_end = distance
		original.visibility_range_end_margin = LOD_FADE
		original.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if shadow_of(original) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			coarse.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(coarse)


## Distant meshes already made, by what went into them (see _bake_groups).
static var _baked := {}
const BAKED_KEEP := 1024


## One coarse mesh of the groups (a vehicle part, a soldier's pose, seen from
## far off), with its own levels of detail. Working those out (welding the
## vertices, simplifying them three times over) took most of the time a
## vehicle's model took to build, 150 ms for a car and more than half a second
## for a tank, and every tank of a kind is built of the same parts: so each
## mesh is made once, and a part with the same triangles, colours and paint
## shares it.
static func _bake_groups(groups: Dictionary, unit_normals := false) -> ArrayMesh:
	var key := _bake_key(groups)
	var known: ArrayMesh = _baked.get(key)
	if known != null:
		return known
	var importer := ImporterMesh.new()
	_make_distant(_distant_arrays(groups), importer, distant_material(), unit_normals)
	return _keep_baked(key, importer)


## The same, started on a worker thread: welding and simplifying a car took
## 25-65 ms in one call, too long for a frame. Poll bake_done(job), then
## bake_result(job), both on the main thread. `unit_normals`: the groups'
## normals were kept as they were merged (keep_flat), still scaled by their
## parts, where read back from the renderer they'd be unit length; the worker
## makes them so, as the simplifier weighs them by angle.
static func bake_groups_later(groups: Dictionary, unit_normals := false) -> Dictionary:
	var key := _bake_key(groups)
	var known: ArrayMesh = _baked.get(key)
	if known != null:
		return {"key": key, "mesh": known}
	var importer := ImporterMesh.new()
	var arrays := _distant_arrays(groups)
	if OS.has_feature("web"):
		_make_distant(arrays, importer, distant_material(), unit_normals)  # (no threads in a browser)
		return {"key": key, "mesh": _keep_baked(key, importer)}
	# (the task touches nothing but its own arrays and importer: see AGENTS.md on workers)
	return {"key": key, "importer": importer, "task": WorkerThreadPool.add_task(_make_distant_mesh.bind(arrays, importer, distant_material(), unit_normals), false, "distant mesh")}


## _make_distant, and its mesh made there too (the importer keeps it, so
## bake_result only picks it up): made on the main thread, a tank's was 4-6 ms.
static func _make_distant_mesh(arrays: Array, importer: ImporterMesh, material: ShaderMaterial, unit_normals: bool) -> void:
	_make_distant(arrays, importer, material, unit_normals)
	importer.get_mesh()


static func bake_done(job: Dictionary) -> bool:
	return job.has("mesh") or WorkerThreadPool.is_task_completed(int(job.task))


static func bake_result(job: Dictionary) -> ArrayMesh:
	if not job.has("mesh"):
		WorkerThreadPool.wait_for_task_completion(int(job.task))
		job["mesh"] = _keep_baked(job.key, job.importer)
	return job.mesh


static func _bake_key(groups: Dictionary) -> PackedInt64Array:
	var key := PackedInt64Array()
	for group: Dictionary in groups.values():
		key.append((group.mat as ShaderMaterial).get_instance_id())
		key.append(hash((group.v as PackedVector3Array).to_byte_array()))
		key.append(hash((group.n as PackedVector3Array).to_byte_array()))
		key.append(hash((group.c as PackedColorArray).to_byte_array()))
		key.append((group.v as PackedVector3Array).size())
		breathe()
	return key


static func _keep_baked(key: PackedInt64Array, importer: ImporterMesh) -> ArrayMesh:
	var made := importer.get_mesh()
	if _baked.size() >= BAKED_KEEP:
		_baked.clear()  # (a long battle's worth of kinds and paints: start again)
	_baked[key] = made
	return made


## The groups as one surface, each in its material's own colour.
static func _distant_arrays(groups: Dictionary) -> Array:
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for group: Dictionary in groups.values():
		vertices.append_array(group.v)
		normals.append_array(group.n)
		var material: ShaderMaterial = group.mat
		var base: Color = material.get_shader_parameter("col_a")
		if int(material.get_shader_parameter("pattern")) == CAMO:
			base = base.lerp(material.get_shader_parameter("col_b"), 0.35)
			# the old two-colour camo never sets a style: unset reads back null
			var style: Variant = material.get_shader_parameter("camo_style")
			if style != null and int(style) > 0:
				base = material.get_shader_parameter("camo_mean")
		if not per_material:
			base = base.srgb_to_linear()
		var scale := VC_K
		if uses_vcolor(material):
			scale = float(material.get_shader_parameter("vcolor_k"))
		# (a vehicle part's mud and dust: the paint shows through by `keep`,
		# under what the dirt adds)
		var dirt := _distant_dirt(group, material)
		var keep: float = scale * float(dirt[0])
		var add: Color = dirt[1]
		var at := colors.size()
		var tints: PackedColorArray = group.c
		colors.resize(at + tints.size())
		for i in tints.size():
			var tint := tints[i]
			colors[at + i] = Color(base.r * tint.r * keep + add.r, base.g * tint.g * keep + add.g, base.b * tint.b * keep + add.b, 1.0)
			if i & 2047 == 2047:
				breathe()
		breathe()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	return arrays


## A vehicle part's mud and dust (see the surface shader's surface_mud) in its
## distant mesh's flat colours: how much of the part lies in the mud and the
## dust above it, from a sample of its vertices, spread over the whole part, so
## a muddy wheel or a dusty hull doesn't come clean as it crosses into the
## distance. [how much of the paint still shows, the colour the dirt adds].
static func _distant_dirt(group: Dictionary, material: ShaderMaterial) -> Array:
	if material.get_shader_parameter("vehicle_surface") != true:
		return [1.0, Color(0, 0, 0)]
	var grime := float(material.get_shader_parameter("grime"))
	var line := float(material.get_shader_parameter("surface_mud"))
	if grime <= 0.0 or line <= 0.0:
		return [1.0, Color(0, 0, 0)]
	var splash := float(material.get_shader_parameter("surface_splash"))
	var lift: float = group.get("lift", 0.0)
	var wheel := lift > 0.0 and lift < 1.0
	var v: PackedVector3Array = group.v
	var step := maxi(1, v.size() / 48)
	var dust := 0.0
	var mud := 0.0
	var n := 0
	for i in range(0, v.size(), step):
		var p := v[i]
		var above: float = lift - Vector2(p.y, p.z).length() if wheel else p.y + lift
		var depth := 1.0 - above / line
		dust += smoothstep(-0.8, 0.2, depth)
		mud += smoothstep(0.35 * splash, 0.35 * splash + lerpf(0.06, 0.4, splash), depth)
		n += 1
	# (the shader's amounts, its noise and the faces' tilt taken at their means)
	dust *= grime * 0.45 * 0.82 / n
	mud *= grime * 0.85 * 0.7 / n
	var dust_col: Color = material.get_shader_parameter("surface_dust_col")
	var mud_col: Color = material.get_shader_parameter("surface_mud_col")
	if not per_material:
		dust_col = dust_col.srgb_to_linear()
		mud_col = mud_col.srgb_to_linear()
	return [(1.0 - dust) * (1.0 - mud), dust_col * (dust * (1.0 - mud)) + mud_col * mud]


## What distant meshes are drawn with. At this distance cloth weave and metal
## wear are subpixel: the uniform, skin, equipment and vehicle paint colours
## keep to one surface.
static var _distant_man := {}  # team -> its men's material


## The distant material for the men's baked poses (SoldierViewBatch), lifted
## and keyed from afar as their own models are (MAN_LIFT_GLSL).
static func distant_man_material(team := -1) -> ShaderMaterial:
	var m: ShaderMaterial = _distant_man.get(team)
	if m == null:
		m = distant_material().duplicate() as ShaderMaterial
		m.set_shader_parameter("man_lift", maxf(_man_lift, 0.001))
		m.set_shader_parameter("man_key", man_key(team))
		_distant_man[team] = m
	return m


## `src` with the men's lift (MAN_LIFT_GLSL) at its markers, or for a shader
## drawn only on men (the skinned riflemen's skin and camouflage, the
## procedural men's flat colours: `own`), with it on by default, its uniform
## with the cloud shadow's and its term ahead of the cloud's.
static func _with_man_lift(src: String, own: bool) -> String:
	if not own:
		return src.replace("// MAN_LIFT_UNIFORMS", MAN_LIFT_UNIFORMS).replace("\t// MAN_LIFT\n", MAN_LIFT_GLSL)
	var uniforms := MAN_LIFT_UNIFORMS.replace("man_lift = 0.0", "man_lift = %.3f" % maxf(_man_lift, 0.001))
	return src.replace("// CLOUD_SHADOW", uniforms + "// CLOUD_SHADOW").replace("	// CLOUD_FRAGMENT", MAN_LIFT_GLSL + "	// CLOUD_FRAGMENT")


static func man_shader(src: String) -> String:
	return _with_man_lift(src, true)


static func distant_material() -> ShaderMaterial:
	if _distant_material == null:
		_distant_material = ShaderMaterial.new()
		_distant_material.shader = CloudShadow.make(_with_man_lift(DISTANT_SHADER, false))
	return _distant_material


## The surface welded and simplified onto `importer`. Hundreds of instances
## share the mesh, so identical vertex attributes are welded once and the GPU
## reuses transformed vertices without changing the pose. (Welded from the
## arrays themselves: a mesh read back from the graphics card waits on it.)
## Run on a worker by bake_groups_later: method calls only, on its own objects.
static func _make_distant(arrays: Array, importer: ImporterMesh, material: ShaderMaterial, unit_normals := false) -> void:
	if unit_normals:
		var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in normals.size():
			normals[i] = normals[i].normalized()
		arrays[Mesh.ARRAY_NORMAL] = normals
	var tool := SurfaceTool.new()
	tool.create_from_arrays(arrays)
	tool.index()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES, tool.commit_to_arrays(), [], {}, material)
	importer.generate_lods(25.0, 60.0, [])


## A surface as an unindexed triangle list [verts, normals, colours or null].
## The shared primitives (boxes, cylinders, spheres) are flattened once and
## kept, so building a soldier or a house only appends arrays. Any other mesh
## keeps its own flattened copy for as long as it lives (every tank of a kind
## shares its hull, every sandbag one bag).
static func _flat(mesh: Mesh, si: int) -> Array:
	var cacheable := mesh is PrimitiveMesh or mesh is BevelMesh or mesh is BodyMesh
	var key := mesh.get_instance_id() * 8 + si
	if cacheable and _flat_cache.has(key):
		return _flat_cache[key]
	var own: Dictionary = {} if cacheable else mesh.get_meta(&"flat", {})
	if own.has(si):
		return own[si]
	var arr := _arrays(mesh, si)
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c = arr[Mesh.ARRAY_COLOR]
	var uv = arr[Mesh.ARRAY_TEX_UV]
	var hasuv: bool = uv != null and (uv as PackedVector2Array).size() == v.size()
	var hasc: bool = c != null and (c as PackedColorArray).size() == v.size()
	var idx = arr[Mesh.ARRAY_INDEX]
	var lod = null
	# (a mesh merged here with levels of its own is already flat: its index
	# is only there for the levels, corner k drawn as corner k (lod_surface),
	# so it needs no unpicking, a loop over every corner in script)
	var identity: bool = idx != null and (mesh.get_meta(&"lod_parts", {}) as Dictionary).has(si) and (idx as PackedInt32Array).size() == v.size()
	if idx != null and not (idx as PackedInt32Array).is_empty() and not identity:
		var ii: PackedInt32Array = idx
		var chains: Dictionary = mesh.get_meta(&"lod_chain", {})
		if chains.has(si) and not (chains[si] as Array).is_empty():
			# (its lighter versions, in its flat corners' numbering)
			var first := PackedInt32Array()
			first.resize(v.size())
			first.fill(-1)
			for k in ii.size():
				if first[ii[k]] < 0:
					first[ii[k]] = k
			lod = [[0, ii.size(), _chain_to_corners(chains[si], first), float(mesh.get_meta(&"lod_bias", 1.0))]]
		var v2 := PackedVector3Array()
		var n2 := PackedVector3Array()
		var c2 := PackedColorArray()
		var uv2 := PackedVector2Array()
		if hasuv:
			uv2.resize(ii.size())
		v2.resize(ii.size())
		n2.resize(ii.size())
		if hasc:
			c2.resize(ii.size())
		for k in ii.size():
			var j := ii[k]
			v2[k] = v[j]
			n2[k] = n[j]
			if hasuv:
				uv2[k] = (uv as PackedVector2Array)[j]
			if hasc:
				c2[k] = (c as PackedColorArray)[j]
		v = v2
		n = n2
		c = c2
		uv = uv2
	if lod == null and mesh.has_meta(&"lod_parts"):
		lod = (mesh.get_meta(&"lod_parts") as Dictionary).get(si)
	var out := [v, n, c if hasc else null, uv if hasuv else null, lod]
	if cacheable:
		_flat_cache[key] = out
	else:
		own[si] = out
		mesh.set_meta(&"flat", own)
	return out


## Lets the meshes under `node` forget the triangles keep_flat had them keep,
## once nothing more is to be made of them.
static func drop_flat(node: Node) -> void:
	for child in node.get_children():
		var mi := child as MeshInstance3D
		# (only a merged mesh's, kept for this: a part's own mesh, shared by
		# every model of its kind, keeps the copy _flat made of it, its source
		# arrays gone, or the next model to merge it would read it back from
		# the renderer, and get its normals as the renderer packs them)
		if mi != null and mi.mesh != null and mi.mesh.has_meta(&"flat_kept"):
			mi.mesh.remove_meta(&"flat")
			mi.mesh.remove_meta(&"flat_kept")


# --- levels of detail through merges ----------------------------------------------------

## A merged mesh is drawn as one, so the engine can't pick a lighter version of
## each part in it the way it does for a model of its own: a wood merged into
## a block drew every leaf card and every scanned bough at full detail out to
## the horizon, and cast them all again into the sun's shadow maps. So merged
## meshes are given levels of detail of their own, made of their parts' own:
## a scanned trunk or bough brings the lighter versions its import baked, and
## a crown of leaf cards thins out card by card (a whole card at a time, so
## none is left a torn triangle). Each level is a list of the merged corners
## to draw, so the mesh holds its vertices once and the engine picks a level
## for the eye and the shadow maps alike, as it does for any mesh.
##
## What a group (or a part's flat triangles) carries for it, under "lod": a
## list of [first corner, corners, chain, scale], in order, where the chain
## lists the part's lighter versions as [how far off it is from the full part
## (in the part's own units), its corners (counted from its first)], lightest
## last, and scale is how much the part was scaled in the merge. A part with no
## chain is drawn whole at every level.

## The levels a merged mesh gets: how far each may stray from the full mesh,
## in metres. The engine draws a level once that much shrinks under a pixel
## or so (Settings' mesh LOD threshold): at 1080p a pixel is some 0.15 m at
## 120 m and 0.6 m at 450 m, so these are distances, not counts.
const LOD_LADDER: Array[float] = [0.12, 0.25, 0.5, 1.0, 2.0]
## A crown thinned card by card: the share of its cards each step keeps, and
## how far off that counts as, in cards' widths. A crown is a cloud of cut-out
## leaves: with a third of its cards gone at a pixel a card it reads the same
## (a lighter step taking only from the cards the one before it kept).
const CARD_KEEP: Array[float] = [0.62, 0.4, 0.24]
const CARD_ERROR: Array[float] = [0.25, 0.5, 1.0]

## FL_DEBUG_NO_LOD: merged meshes without their levels, to compare.
static var _no_lod := OS.has_environment("FL_DEBUG_NO_LOD")

## 0, 1, 2...: a run of corners drawn in order is a slice of it, made without
## a loop. Grown on the main thread only (workers only read it).
static var _iota := PackedInt32Array()


## Corners first .. first + count - 1, in order, sliced from `iota`.
static func _iota_of(iota: PackedInt32Array, first: int, count: int) -> PackedInt32Array:
	if first + count <= iota.size():
		return iota.slice(first, first + count)
	var out := PackedInt32Array()
	out.resize(count)
	for i in count:
		out[i] = first + i
	return out


## The iota long enough for merges of up to `count` corners (main thread).
static func _grow_iota(count: int) -> void:
	if _iota.size() >= count:
		return
	var n := maxi(count, 1 << 17)
	var old := _iota.size()
	_iota.resize(n)
	for i in range(old, n):
		_iota[i] = i


## The lighter versions an imported mesh's surface came with, as a chain (see
## above) in its own vertices' numbering: [[edge length, indices], ...].
static func engine_lods(mesh: Mesh, si: int, after := -1) -> Array:
	var surface: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), si)
	var lods: Array = surface.get("lods", [])
	var out := []
	if lods.is_empty():
		return out
	var full: PackedByteArray = surface.get("index_data", PackedByteArray())
	var count := int(surface.get("index_count", 0))
	var wide := count > 0 and full.size() >= count * 4
	for li in range(after + 1, lods.size()):
		var data: PackedByteArray = lods[li]["index_data"]
		var picked := PackedInt32Array()
		picked.resize(data.size() >> (2 if wide else 1))
		for i in picked.size():
			picked[i] = data.decode_u32(i * 4) if wide else data.decode_u16(i * 2)
		out.append([float(lods[li]["edge_length"]), picked])
	return out


## Has a mesh's lighter versions (engine_lods, by surface) go with its
## triangles when it's merged (see _flat). `bias` scales how far off they
## count as: below 1 for a part mostly hidden (a tree's bark under its crown),
## whose lighter versions can show sooner.
static func carry_lods(mesh: Mesh, chains: Dictionary, bias := 1.0) -> void:
	mesh.set_meta(&"lod_chain", chains)
	if bias != 1.0:
		mesh.set_meta(&"lod_bias", bias)


## A chain in a mesh's vertex numbering, as a chain of its flat corners:
## `first` holds, for each vertex, the first corner that was it.
static func _chain_to_corners(chain: Array, first: PackedInt32Array) -> Array:
	var out := []
	for entry: Array in chain:
		var src: PackedInt32Array = entry[1]
		var mapped := PackedInt32Array()
		mapped.resize(src.size())
		for i in src.size():
			mapped[i] = first[src[i]]
		out.append([entry[0], mapped])
	return out


## A crown of leaf cards (flat triangles) thinned out card by card: a chain.
## A card is the triangles that share corners; each keeps a fixed draw, so the
## cards a lighter step keeps are among those the step before it kept.
static func _card_chain(v: PackedVector3Array) -> Array:
	var tris := v.size() / 3
	if tris < 8:
		return []
	# each corner's place to the first triangle that had it, then joined
	var parent := PackedInt32Array()
	parent.resize(tris)
	for t in tris:
		parent[t] = t
	var seen := {}
	for t in tris:
		for k in 3:
			var p := v[t * 3 + k]
			if seen.has(p):
				var a := _root_of(parent, int(seen[p]))
				var b := _root_of(parent, t)
				if a != b:
					parent[maxi(a, b)] = mini(a, b)
			else:
				seen[p] = t
	var span := 0.0
	var cards := 0
	var card_of := PackedInt32Array()
	card_of.resize(tris)
	var number := {}
	for t in tris:
		var r := _root_of(parent, t)
		if not number.has(r):
			number[r] = cards
			cards += 1
		card_of[t] = int(number[r])
	if cards < 6:
		return []
	# a card's width: the mean of each triangle's longest side
	for t in tris:
		var a := v[t * 3]
		var b := v[t * 3 + 1]
		var c := v[t * 3 + 2]
		span += maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a)))
	span /= tris
	var chain := []
	for s in CARD_KEEP.size():
		var keep := CARD_KEEP[s]
		var picked := PackedInt32Array()
		for t in tris:
			# (a fixed draw for each card)
			if float(hash(card_of[t] * 7919 + 13) % 1000) / 1000.0 < keep:
				picked.append(t * 3)
				picked.append(t * 3 + 1)
				picked.append(t * 3 + 2)
		chain.append([span * CARD_ERROR[s], picked])
	return chain


static func _root_of(parent: PackedInt32Array, t: int) -> int:
	while parent[t] != t:
		t = parent[t]
	return t


## A model built of kit parts (a house's sills, gutters and window frames, a
## wreck's fittings, a fence's rails) has no lighter versions of its parts,
## but a part thinner than a fraction of a pixel adds nothing to the picture:
## it goes from the levels where that's so. Its thickness is its middle
## extent (a gutter's depth, not its length; a wall's height, not its
## thickness), doubled, so it goes at under half a pixel. A part that would
## never go (thicker than the last level allows) carries nothing.
const SMALL_PART_K := 2.0
static var _nothing := PackedInt32Array()


static func _small_part(mesh: Mesh, cx: Transform3D, corners: int) -> Variant:
	var size := mesh.get_aabb().size
	var a := cx.basis.x.length() * size.x
	var b := cx.basis.y.length() * size.y
	var c := cx.basis.z.length() * size.z
	var mid := maxf(minf(a, b), minf(maxf(a, b), c))
	var err := mid * SMALL_PART_K
	if err > LOD_LADDER[LOD_LADDER.size() - 1] or corners == 0:
		return null
	return [[0, corners, [[err, _nothing]], 1.0]]


## A part's lod list placed at `offset` corners into a group and scaled by
## `scale`, onto the group's.
static func _add_lod(g: Dictionary, parts: Array, offset: int, scale: float) -> void:
	if parts.is_empty():
		return
	var mine: Array = g.get("lod", [])
	for p: Array in parts:
		mine.append([int(p[0]) + offset, p[1], p[2], float(p[3]) * scale])
	g["lod"] = mine


## The levels of a merged surface of `count` corners from its lod list:
## `arrays` given every corner in order as its indices (levels need them), and
## the levels returned for add_surface_from_arrays ({} for none). Runs on a
## worker for StructureView's blocks: typed values and no whole-number
## division only (AGENTS.md); `iota` is the one it was handed (a copy of
## _iota taken on the main thread, which may grow it meanwhile).
static func lod_surface(arrays: Array, parts: Array, count: int, iota: PackedInt32Array) -> Dictionary:
	var lods := {}
	if parts.is_empty() or count <= 0 or _no_lod:
		return lods
	arrays[Mesh.ARRAY_INDEX] = _iota_of(iota, 0, count)
	var last := count
	for e: float in LOD_LADDER:
		var idx := PackedInt32Array()
		# (corners drawn whole are gathered into runs, appended a run at a time)
		var run := 0
		for p: Array in parts:
			var chain: Array = p[2]
			var s: float = p[3]
			var src := PackedInt32Array()
			var found := false
			for entry: Array in chain:
				var err: float = entry[0]
				if err * s <= e:
					src = entry[1]
					found = true
			if not found:
				continue
			var first: int = p[0]
			if first > run:
				idx.append_array(_iota_of(iota, run, first - run))
			if not src.is_empty():
				var shifted := PackedInt32Array()
				shifted.resize(src.size())
				for k in src.size():
					shifted[k] = src[k] + first
					if k & 4095 == 4095:
						breathe()
				idx.append_array(shifted)
			var n: int = p[1]
			run = first + n
			breathe()
		if run < count:
			idx.append_array(_iota_of(iota, run, count - run))
		# (a level only where it saves something worth a switch)
		if idx.size() < last - (last >> 4):
			# RenderingServer rejects an empty index buffer. A zero-area triangle
			# keeps the vanished level valid without drawing any surface.
			if idx.is_empty():
				idx = PackedInt32Array([0, 0, 0])
			lods[e] = idx
			last = idx.size()
	if lods.is_empty():
		arrays[Mesh.ARRAY_INDEX] = null
	return lods


## Has `mesh` (made in script from `arrays`, its one surface) remember them,
## so merging it never has to read it back from the renderer (see _arrays).
## `stored`: its normals and colours were made as the renderer stores them
## (stored_normal, stored_color), so they're given back as they are.
static func keep_arrays(mesh: ArrayMesh, arrays: Array, stored := false) -> void:
	mesh.set_meta(&"src", arrays)
	if stored:
		mesh.set_meta(&"stored", true)


## What `st`.commit() makes, keeping its arrays (keep_arrays), so merging it
## into a model never reads it back from the renderer. (With no corners, what
## commit() gives.)
static func commit(st: SurfaceTool) -> ArrayMesh:
	var arrays := st.commit_to_arrays()
	if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		return st.commit()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	keep_arrays(m, arrays)
	return m


## A plain box's arrays as the renderer gives them back: the unit box's,
## read back once, its corners scaled. Plain boxes come in thousands of sizes
## (BuildingKit.plain), each read back from the graphics card when merged,
## half a millisecond apiece with the frame waiting on it: five seconds of
## laying out a battlefield.
static var _unit_box: Array = []


static func _box_arrays(size: Vector3) -> Array:
	if _unit_box.is_empty():
		var unit := BoxMesh.new()
		_unit_box = unit.surface_get_arrays(0)
	var out := _unit_box.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (_unit_box[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A straight cylinder's arrays as the renderer gives them back: the unit
## cylinder's with as many sides, rings and caps, read back once, its corners
## scaled. A cylinder's corners are its sides' sines and cosines times its
## radius, at plus and minus half its height (and nought, with a ring), and
## its normals point straight out whatever its size, so they come out the
## same to the bit; a battlefield's posts, pipes, barrels and wheels were a
## thousand readbacks, half a millisecond each.
static var _unit_cylinders := {}


static func _cylinder_arrays(cm: CylinderMesh) -> Array:
	var key := "%d|%d|%d%d%d%d|%s" % [cm.radial_segments, cm.rings, int(cm.cap_top), int(cm.cap_bottom), int(cm.flip_faces), int(cm.add_uv2), str(cm.uv2_padding)]
	var unit: Array = _unit_cylinders.get(key, [])
	if unit.is_empty():
		var u := CylinderMesh.new()
		u.top_radius = 1.0
		u.bottom_radius = 1.0
		u.height = 1.0
		u.radial_segments = cm.radial_segments
		u.rings = cm.rings
		u.cap_top = cm.cap_top
		u.cap_bottom = cm.cap_bottom
		u.flip_faces = cm.flip_faces
		u.add_uv2 = cm.add_uv2
		u.uv2_padding = cm.uv2_padding
		unit = u.surface_get_arrays(0)
		_unit_cylinders[key] = unit
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3(cm.top_radius, cm.height, cm.top_radius)), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A prism's arrays as the renderer gives them back: the unit prism's with
## the same slope and subdivisions, read back once, its corners scaled, and
## its two sloping sides' normals (which lean with its proportions) worked out
## as the renderer stores them. Gables, roof ends and picket tips come in
## hundreds of sizes; each was a readback, a wait on the renderer, while a
## town's decor was built during a battle.
static var _unit_prisms := {}


static func _prism_arrays(pm: PrismMesh) -> Array:
	var key := "%s|%d|%d|%d" % [str(pm.left_to_right), pm.subdivide_width, pm.subdivide_height, pm.subdivide_depth]
	var unit: Array = _unit_prisms.get(key, [])
	if unit.is_empty():
		var u := PrismMesh.new()
		u.size = Vector3.ONE
		u.left_to_right = pm.left_to_right
		u.subdivide_width = pm.subdivide_width
		u.subdivide_height = pm.subdivide_height
		u.subdivide_depth = pm.subdivide_depth
		unit = u.surface_get_arrays(0)
		_unit_prisms[key] = unit
	var size := pm.size
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(size), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	# the sloping sides come after the front and back, a right and a left
	# corner in turn (PrimitiveMesh's PrismMesh::_create_mesh_array)
	var normals: PackedVector3Array = (unit[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
	var rows := pm.subdivide_height + 2
	var first := rows * (pm.subdivide_width + 2) * 2
	var right := stored_normal(Vector3(size.y, size.x * (1.0 - pm.left_to_right), 0.0).normalized())
	var left := stored_normal(Vector3(-size.y, size.x * pm.left_to_right, 0.0).normalized())
	for k: int in rows * (pm.subdivide_depth + 2):
		normals[first + k * 2] = right
		normals[first + k * 2 + 1] = left
	out[Mesh.ARRAY_NORMAL] = normals
	return out


## A round sphere's arrays as the renderer gives them back: the unit
## sphere's with as many segments and rings, read back once, its corners
## scaled (its normals point straight out whatever its size). Bolts, lamps and
## knobs on vehicles came in dozens of sizes, each a readback, a wait on the
## render thread, as a model was built.
static var _unit_spheres := {}


static func _sphere_arrays(sm: SphereMesh) -> Array:
	var key := "%d|%d|%d%d|%s" % [sm.radial_segments, sm.rings, int(sm.flip_faces), int(sm.add_uv2), str(sm.uv2_padding)]
	var unit: Array = _unit_spheres.get(key, [])
	if unit.is_empty():
		var u := SphereMesh.new()
		u.radius = 1.0
		u.height = 2.0
		u.radial_segments = sm.radial_segments
		u.rings = sm.rings
		u.flip_faces = sm.flip_faces
		u.add_uv2 = sm.add_uv2
		u.uv2_padding = sm.uv2_padding
		unit = u.surface_get_arrays(0)
		_unit_spheres[key] = unit
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = Transform3D(Basis.from_scale(Vector3.ONE * sm.radius), Vector3.ZERO) * (unit[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	return out


## A torus's arrays as the renderer gives them back: its normals, UVs,
## tangents and triangles are the unit torus's with as many rings and
## segments (they don't hang on its radii), read back once; its corners are
## worked out as TorusMesh does it, each its normal times the tube's radius
## plus the ring's direction times the tube's distance from the centre.
static var _unit_tori := {}


static func _torus_arrays(tm: TorusMesh) -> Array:
	var key := "%d|%d|%d%d|%s" % [tm.rings, tm.ring_segments, int(tm.flip_faces), int(tm.add_uv2), str(tm.uv2_padding)]
	var unit: Array = _unit_tori.get(key, [])
	if unit.is_empty():
		var u := TorusMesh.new()
		u.inner_radius = 1.0
		u.outer_radius = 2.0
		u.rings = tm.rings
		u.ring_segments = tm.ring_segments
		u.flip_faces = tm.flip_faces
		u.add_uv2 = tm.add_uv2
		u.uv2_padding = tm.uv2_padding
		unit = u.surface_get_arrays(0)
		_unit_tori[key] = unit
	var lo := minf(tm.inner_radius, tm.outer_radius)
	var tube := (maxf(tm.inner_radius, tm.outer_radius) - lo) * 0.5
	var verts := PackedVector3Array()
	for i in tm.rings + 1:
		var ang := float(i) / tm.rings * TAU
		var ni := Vector2(0.0, -1.0) if i == tm.rings else Vector2(-sin(ang), -cos(ang))
		for j in tm.ring_segments + 1:
			var angj := float(j) / tm.ring_segments * TAU
			var nj := Vector2(-1.0, 0.0) if j == tm.ring_segments else Vector2(-cos(angj), sin(angj))
			var k := nj * tube + Vector2(lo + tube, 0.0)
			verts.append(Vector3(ni.x * k.x, k.y, ni.y * k.x))
	var out := unit.duplicate()
	out[Mesh.ARRAY_VERTEX] = verts
	return out


## A tapered cylinder's arrays as the renderer gives them back. Its tangents,
## UVs and triangles are the unit cylinder's with as many sides, rings and
## caps (they don't hang on its size); its corners and normals are worked out
## as CylinderMesh does it, in single precision, the normals packed as the
## renderer packs them (stored_normal): legs, trunks, funnels and lamp posts
## were each read back from the graphics card.
static func _tapered_arrays(cm: CylinderMesh) -> Array:
	var out := _cylinder_arrays(cm).duplicate()
	var top := cm.top_radius
	var bottom := cm.bottom_radius
	var h := cm.height
	var segs := cm.radial_segments
	var rings := cm.rings
	var flip := -1.0 if cm.flip_faces else 1.0
	var f := PackedFloat32Array([0.0])  # (each sum rounded to single precision, as the engine's)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	f[0] = bottom - top
	var spread := f[0]
	f[0] = spread / h
	var side_y := f[0]
	var xs := PackedFloat32Array()
	var zs := PackedFloat32Array()
	for i in segs + 1:
		if i == segs:
			xs.append(0.0)  # (the seam closes exactly)
			zs.append(1.0)
			continue
		f[0] = float(i) / float(segs)
		var u := f[0]
		f[0] = sin(u * TAU)
		xs.append(f[0])
		f[0] = cos(u * TAU)
		zs.append(f[0])
	for j in rings + 2:
		f[0] = float(j) / float(rings + 1)
		var v := f[0]
		f[0] = spread * v
		f[0] = top + f[0]
		var radius := f[0]
		f[0] = h * v
		var y := f[0]
		f[0] = h * 0.5 - y
		y = f[0]
		for i in segs + 1:
			verts.append(Vector3(xs[i] * radius, y, zs[i] * radius))
			norms.append(stored_normal(Vector3(xs[i], side_y, zs[i]).normalized() * flip))
	for cap: Array in [[cm.cap_top, top, 0.5, 1.0], [cm.cap_bottom, bottom, -0.5, -1.0]]:
		if not cap[0]:
			continue
		f[0] = h * float(cap[2])
		var y := f[0]
		var n := stored_normal(Vector3(0.0, float(cap[3]), 0.0) * flip)
		var r: float = cap[1]
		verts.append(Vector3(0.0, y, 0.0))
		norms.append(n)
		for i in segs + 1:
			verts.append(Vector3(xs[i] * r, y, zs[i] * r))
			norms.append(n)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = norms
	return out


## FL_DEBUG_READBACK: every mesh merging still reads back from the renderer,
## counted by what it is and printed every few seconds (the slowest part of
## building a piece during a battle, in Tracy).
static var _readback_debug := OS.has_environment("FL_DEBUG_READBACK")
static var _readbacks := {}
static var readbacks := 0  # every read-back so far (PerfProbe's --hitch-log summary)
static var _readback_t := 0


static func _note_readback(mesh: Mesh, si: int) -> void:
	var what := mesh.get_class()
	if mesh is PrimitiveMesh:
		what += " " + str(mesh.get_property_list().filter(func(p: Dictionary) -> bool:
			return p.usage & PROPERTY_USAGE_STORAGE and p.name in ["size", "subdivide_width", "subdivide_depth", "subdivide_height", "is_hemisphere", "rings", "radial_segments", "add_uv2", "left_to_right"]).map(func(p: Dictionary) -> String:
			return "%s=%s" % [p.name, mesh.get(p.name)]))
	elif mesh.resource_path != "":
		what += " " + mesh.resource_path
	else:
		# (a mesh made in script without its arrays kept: who merged it)
		var shown := 0
		for f: Dictionary in get_stack().slice(2, 9):
			if not String(f.source).ends_with("mats.gd") and shown < 3:
				what += " from %s:%d %s" % [String(f.source).get_file(), f.line, f.function]
				shown += 1
		what += " (%d corners, metas %s)" % [mesh.surface_get_array_len(si), str(mesh.get_meta_list())]
	what += " surface %d" % si
	_readbacks[what] = int(_readbacks.get(what, 0)) + 1
	var now := Time.get_ticks_msec()
	if now - _readback_t > 5000:
		_readback_t = now
		var top := _readbacks.keys()
		top.sort_custom(func(a: String, b: String) -> bool: return _readbacks[a] > _readbacks[b])
		print("READBACKS %d kinds: %s" % [top.size(), ", ".join(top.slice(0, 12).map(func(k: String) -> String: return "%s x%d" % [k, _readbacks[k]]))])


## A surface's arrays as the renderer gives them back. Reading a mesh back
## from the graphics card waits on it, a millisecond or two each time, and a
## battlefield's models merged thousands (every box of a new size, every
## vehicle hull): with a window that was most of what building them cost. A
## mesh made in script keeps the arrays it was made from (keep_arrays); the
## renderer holds normals and colours packed (normals as two 16-bit octahedral
## coordinates, colours a byte a channel), so they're packed and unpacked here
## the way it does it, to come out exactly as it would give them back.
static func _arrays(mesh: Mesh, si: int) -> Array:
	if si == 0 and mesh is BoxMesh:
		var bm := mesh as BoxMesh
		if bm.subdivide_width == 0 and bm.subdivide_height == 0 and bm.subdivide_depth == 0:
			return _box_arrays(bm.size)
	if si == 0 and mesh is CylinderMesh:
		var cm := mesh as CylinderMesh
		if cm.top_radius == cm.bottom_radius and cm.top_radius > 0.0 and cm.height > 0.0 and cm.rings <= 1 and not cm.add_uv2:
			return _cylinder_arrays(cm)
		if cm.top_radius > 0.0 and cm.bottom_radius > 0.0 and cm.height > 0.0 and not cm.add_uv2:
			return _tapered_arrays(cm)
	if si == 0 and mesh is SphereMesh:
		var sm := mesh as SphereMesh
		if not sm.is_hemisphere and sm.radius > 0.0 and is_equal_approx(sm.height, sm.radius * 2.0):
			return _sphere_arrays(sm)
	if si == 0 and mesh is PrismMesh:
		var prism := mesh as PrismMesh
		if prism.size.x > 0.0 and prism.size.y > 0.0 and prism.size.z > 0.0 and not prism.add_uv2:
			return _prism_arrays(prism)
	if si == 0 and mesh is TorusMesh:
		var tm := mesh as TorusMesh
		if tm.inner_radius != tm.outer_radius:
			return _torus_arrays(tm)
	if si != 0 or not mesh.has_meta(&"src"):
		readbacks += 1
		if _readback_debug:
			_note_readback(mesh, si)
		return mesh.surface_get_arrays(si)
	var src: Array = mesh.get_meta(&"src")
	mesh.remove_meta(&"src")  # (flattened once, and kept: see _flat)
	var out := src.duplicate()
	if mesh.has_meta(&"stored"):
		mesh.remove_meta(&"stored")
		return out  # (its normals and colours made as the renderer keeps them: see keep_arrays)
	if src[Mesh.ARRAY_NORMAL] != null:
		var sn: PackedVector3Array = src[Mesh.ARRAY_NORMAL]
		var pn := PackedVector3Array()
		pn.resize(sn.size())
		# (a face's corners share its normal and a part's its colour: each is
		# worked out again only when it changes)
		var last_n := Vector3.INF
		var stored_n := Vector3.ZERO
		for i in sn.size():
			var sv := sn[i]
			if sv != last_n:
				last_n = sv
				stored_n = stored_normal(sv)
			pn[i] = stored_n
		out[Mesh.ARRAY_NORMAL] = pn
	if src[Mesh.ARRAY_COLOR] != null:
		var sc: PackedColorArray = src[Mesh.ARRAY_COLOR]
		var pc := PackedColorArray()
		pc.resize(sc.size())
		var last_c := Color(INF, INF, INF, INF)
		var stored_c := Color()
		for i in sc.size():
			var c := sc[i]
			if c != last_c:
				last_c = c
				stored_c = stored_color(c)
			pc[i] = stored_c
		out[Mesh.ARRAY_COLOR] = pc
	return out


## A normal as the renderer stores it and gives it back: scaled in single
## precision, as the renderer does, and truncated to 16 bits, which makes
## nothing of the not-a-number a zero normal gives.
static func stored_normal(n: Vector3) -> Vector3:
	var e := n.octahedron_encode() * 65535.0
	var ex := 0 if is_nan(e.x) else int(clampf(e.x, 0.0, 65535.0))
	var ey := 0 if is_nan(e.y) else int(clampf(e.y, 0.0, 65535.0))
	return Vector3.octahedron_decode(Vector2(ex / 65535.0, ey / 65535.0))


## A vertex colour as the renderer stores it and gives it back (see _byte).
static func stored_color(c: Color) -> Color:
	return Color(_byte(c.r) / 255.0, _byte(c.g) / 255.0, _byte(c.b) / 255.0, _byte(c.a) / 255.0)


## A colour channel as the renderer stores it: a byte, truncated.
static func _byte(v: float) -> int:
	return 0 if is_nan(v) else int(clampf(v * 255.0, 0.0, 255.0))


## `distant`: gathering a distant mesh (distance_lod_parts), where a merged
## mesh may carry a surface with a shader of its own (see below).
static func _collect(node: Node, xf: Transform3D, groups: Dictionary, victims: Array, keep: Array, deep := true, remerge := false, single := false, distant := false) -> void:
	for c in node.get_children():
		if c in keep or not (c is Node3D):
			continue
		if not (c is MeshInstance3D) and not (c as Node3D).visible:
			continue  # a hidden attachment (the slung rifle on a corpse) stays out of the bake
		var cx: Transform3D = xf * (c as Node3D).transform
		if c is MeshInstance3D and c.get_child_count() == 0:
			var mi := c as MeshInstance3D
			if mi.has_meta(&"shadow_proxy"):
				# merged again, its meshes cast through the new merge's proxy
				if remerge:
					victims.append(mi)
				continue
			if mi.mesh == null or not mi.visible:
				continue
			# every surface must be one of ours (the override, or each surface's own material)
			var mats := []
			var ok := true
			var foreign := 0
			for si0 in mi.mesh.get_surface_count():
				var m0 = mi.material_override if mi.material_override else mi.get_active_material(si0)
				var sm0 := base_of(m0) as ShaderMaterial
				var vc0: bool = sm0 != null and uses_vcolor(sm0)
				if sm0 == null or not (is_surface(sm0.shader) or sm0 == _foliage or (vc0 and (is_surface(sm0.shader) or sm0.shader == foliage().shader))) or (vc0 and not remerge):
					# A vehicle's merged mesh can hold one part drawn with a shader
					# of its own (a fighter's tinted canopy): far off it's a few
					# dark pixels, so the distant mesh draws it as glass, rather
					# than the whole hull staying at full detail at every range.
					if distant:
						mats.append(get_mat("glass"))
						foreign += 1
						continue
					ok = false
					break
				mats.append(sm0)
			if foreign == mats.size():
				ok = false  # (nothing of ours in it: it draws itself, near and far)
			if ok and not mats.is_empty():
				_append(groups, mi.mesh, mats, shadow_of(mi), get_inst(mi, &"tint"), cx, single)
				victims.append(mi)
				continue
		if deep:
			_collect(c, cx, groups, victims, keep, deep, remerge, single, distant)


## One part onto the merged meshes: each surface of `mesh` (under its material
## in `mats`) placed by `cx` in the root's space, its tint (an sRGB colour, or
## null for none) as vertex colour.
static func _append(groups: Dictionary, mesh: Mesh, mats: Array, shadow: int, tint: Variant, cx: Transform3D, single: bool) -> void:
	# Match source_color uniforms: Compatibility shades in sRGB, Forward+ in linear light.
	var col: Color = tint if tint is Color else Color(1, 1, 1)
	if not per_material:
		col = col.srgb_to_linear()
	var nb := Transform3D(cx.basis.inverse().transposed(), Vector3.ZERO)
	for si in mesh.get_surface_count():
		var sm: ShaderMaterial = mats[si]
		var vc: bool = uses_vcolor(sm)
		var vehicle: bool = sm.get_shader_parameter("vehicle_surface") == true
		var key := str(sm.get_instance_id()) if single else "%d|%d" % [sm.get_instance_id(), shadow]
		if not groups.has(key):
			groups[key] = {"mat": sm, "shadow": shadow, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array()}
		var g: Dictionary = groups[key]
		if shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			g.shadow = shadow
		# plain triangle lists, so parts are appended with native array
		# ops (no index offsetting loop in script)
		breathe()
		var fa := _flat(mesh, si)
		var verts: PackedVector3Array = fa[0]
		# its lighter versions, or a crown's cards to thin (see LOD_LADDER)
		var lod: Variant = fa[4] if fa.size() > 4 else null
		if lod == null and sm.get_shader_parameter("leaf_cards") == true:
			if fa.size() < 6:
				fa.resize(6)
				var cards := _card_chain(verts)
				fa[5] = [[0, verts.size(), cards, 1.0]] if not cards.is_empty() else []
			lod = fa[5]
		if lod == null and sm.shader == shader():
			lod = _small_part(mesh, cx, verts.size())
			if lod != null:
				_add_lod(g, lod, (g.v as PackedVector3Array).size(), 1.0)
				lod = null
		if lod != null:
			var bs := cx.basis.get_scale().abs()
			_add_lod(g, lod, (g.v as PackedVector3Array).size(), maxf(bs.x, maxf(bs.y, bs.z)))
		g.v.append_array(cx * verts)
		g.n.append_array(nb * (fa[1] as PackedVector3Array))
		if vehicle:
			if fa[3] != null:
				g.uv.append_array(fa[3])
			else:
				var blank := PackedVector2Array()
				blank.resize(verts.size())
				blank.fill(Vector2(0.5, 0.5))
				g.uv.append_array(blank)
		elif sm.get_shader_parameter("leaf_cards") == true:
			assert(fa[3] != null, "Photographed foliage keeps its card coordinates through batching")
			g.uv.append_array(fa[3])
		elif sm.get_shader_parameter("interior_rooms") == true:
			# (a window's pane carries the room behind it on its UVs: WindowRooms;
			# any other glass has none, and shows no room)
			if fa[3] != null:
				g.uv.append_array(fa[3])
			else:
				var none := PackedVector2Array()
				none.resize(verts.size())
				g.uv.append_array(none)
		if vc and fa[2] != null and (fa[2] as PackedColorArray).size() == verts.size():
			g.c.append_array(fa[2])
			if vehicle:
				g["runs"] = null  # (colours of its own: see _lift_groups)
		else:
			# in the scale the merged material reads it back at (see VC_K)
			var fk := 1.0
			if vc:
				var kp = sm.get_shader_parameter("vcolor_k")
				fk = 1.0 / float(kp) if kp != null else 1.0
			elif is_surface(sm.shader):
				fk = 1.0 / VC_K
			var cols := PackedColorArray()
			cols.resize(verts.size())
			var fill := Color(col.r * fk, col.g * fk, col.b * fk, col.a)
			cols.fill(fill)
			g.c.append_array(cols)
			if vehicle and (not g.has("runs") or g.runs is PackedInt32Array):
				# each part's colour, run by run (see _lift_groups)
				if not g.has("runs"):
					g["runs"] = PackedInt32Array()
					g["run_c"] = PackedColorArray()
				g.runs.append(verts.size())
				g.run_c.append(fill)


## A model built a slice at a time (VehicleModels.Sliced, SlicedBuild) while merging: the
## merging hands back to the main thread at these points once the slice's time
## is up. Only the slice's own thread ever waits here (see Sliced.check), so a
## worker merging meanwhile goes straight on.
static var slicer: Object = null
## The thread the slice runs on, set by that thread while it runs (0 between
## slices). A worker only ever reads this number, never the slice itself: one
## that read `slicer` as the main thread let go of it and freed it crashed
## the game (a worker merging a scenery block, in a battle).
static var slicer_tid := 0


static func breathe() -> void:
	if slicer_tid == 0:
		return
	var me := OS.get_thread_caller_id()
	if me != slicer_tid:
		return
	var s: Object = slicer
	if s != null:
		s.check()


## Parts written straight into merged meshes, for a model that knows as it goes
## that a part will be merged (a tree is nothing else): the same meshes
## merge_static makes of the same parts built as nodes and merged, without
## making the nodes. Building a battlefield made and threw away tens of
## thousands of those, and each one had the renderer make (and later drop) an
## object for it. Parts go in the order they're added, as children would.
class Bake:
	var groups := {}
	var single := false

	func _init(one_mesh := false) -> void:
		single = one_mesh

	## A part under one of our materials (a preset from get_mat, the foliage, a
	## paving), placed by `xf` (its node's transform: see Mats.place) in a
	## holder placed by `parent` in the model (the identity for a part of the
	## model itself, else as merge_static adds up the holders' transforms), with
	## a tint (as set_inst would give it) or none, casting a shadow or not.
	func part(mesh: Mesh, mat: ShaderMaterial, xf: Transform3D, tint: Variant = null, shadow := true, parent := Transform3D.IDENTITY) -> void:
		Mats.breathe()  # (a model built in slices hands back here: SlicedBuild)
		if Mats.per_material and tint is Color:
			tint = Mats._round(tint)  # (what get_inst gives back there)
		var mats := []
		mats.resize(mesh.get_surface_count())
		mats.fill(mat)
		Mats._append(groups, mesh, mats, GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
			tint, parent * xf, single)

	## The merged meshes, added under `root` (as merge_static adds them).
	func commit(root: Node3D) -> void:
		Mats._lift_groups(groups, Mats._lift(root))
		Mats._emit(root, groups, single)
		groups = {}

	## commit as steps, to be called in order (one or a few a frame): the same
	## meshes in the end. The bake is spent once they're made. A step that
	## returns false isn't done (its mesh is still being made on a worker:
	## Mats.MeshJob): call it again next frame, or with Mats.steps_block set.
	func commit_steps(root: Node3D) -> Array[Callable]:
		Mats._lift_groups(groups, Mats._lift(root))
		var kept := groups
		groups = {}
		if single:
			return [Mats._emit.bind(root, kept, true)]
		return Mats._emit_steps(root, kept, true)


## Set while a model that will stand in the tree is built off it (a piece of
## scenery built in slices: Structure.build_model_step), so its holders count
## as they would in it.
static var lift_flat := false


## How high a holder (a vehicle's turret, a wheel, a gun: a moving part with
## a pivot of its own) sits on its model: its position's height added up to
## the model's root, which is built off the scene tree (0 for the root itself,
## or for anything already in the tree).
static func _lift(holder: Node3D) -> float:
	if holder.is_inside_tree() or lift_flat:
		return 0.0
	var y := 0.0
	var n := holder
	while n.get_parent() != null:
		y += n.position.y
		n = n.get_parent() as Node3D
		if n == null:
			return 0.0
	return maxf(y, 0.0)


## The surface shader measures a vehicle's mud from the ground it stands on,
## so a part on a holder of its own has to know how high the holder sits. Its
## merged mesh carries that in its vertex colours' alpha, which nothing else
## uses (the tint is in the colour): 1 for the hull, a step down for every
## centimetre, 0 at 2.55 m and up (high above any mud). An object's own shader
## value would cost the browser's renderer a copy of every material for every
## wheel and turret (see per_material): two dozen vehicles drew several times
## slower there. Each part's colour is set again run by run, as _append noted
## them; a group that brought colours of its own keeps them.
static func _lift_groups(groups: Dictionary, lift: float) -> void:
	if lift <= 0.0:
		return
	var a := float(255 - clampi(roundi(lift * 100.0), 0, 255)) / 255.0
	for g: Dictionary in groups.values():
		if not (g.get("runs") is PackedInt32Array):
			continue
		var runs: PackedInt32Array = g.runs
		var run_c: PackedColorArray = g.run_c
		var c := PackedColorArray()
		var chunk := PackedColorArray()
		for i in runs.size():
			chunk.resize(runs[i])
			var rc := run_c[i]
			chunk.fill(Color(rc.r, rc.g, rc.b, a))
			c.append_array(chunk)
		if c.size() == (g.c as PackedColorArray).size():
			g.c = c
		breathe()


## A node's transform from its position, rotation and scale, worked out as
## Node3D works it out (so a baked part sits exactly where the node would).
static func place(pos: Vector3, rot := Vector3.ZERO, scl := Vector3.ONE) -> Transform3D:
	return Transform3D(Basis.from_euler(rot) * Basis.from_scale(scl), pos)


static var _netting: ShaderMaterial


## Camouflage netting: ragged holes (discard) so it throws dappled shadows.
static func netting() -> ShaderMaterial:
	if _netting == null:
		_netting = ShaderMaterial.new()
		_netting.shader = CloudShadow.make(code(NETTING_SHADER), CloudShadow.BACKLIGHT)
	return _netting


static var _netting_tent := {}


## The same netting for a net whose mesh is already shaped (pitched over a
## pole, draped to the ground): no sag of its own; its UV runs 0..1 over
## `span` metres.
static func netting_tent(span := 7.2) -> ShaderMaterial:
	if not _netting_tent.has(span):
		var m := netting().duplicate() as ShaderMaterial
		m.set_shader_parameter("sag", 0.0)
		m.set_shader_parameter("uv_m", span)
		_netting_tent[span] = m
	return _netting_tent[span]


static var _wire_mesh := {}


## Wire mesh on a fence: chain-link's diamonds or a welded panel's grid,
## drawn on a flat sheet (Res.quad) as antialiased wires, so the posts and the
## ground show through and the mesh greys into a haze with distance as it does.
static func wire_mesh(welded: bool) -> ShaderMaterial:
	if not _wire_mesh.has(welded):
		var m := ShaderMaterial.new()
		m.shader = _wire_mesh_shader()
		m.set_shader_parameter("welded", welded)
		_wire_mesh[welded] = m
	return _wire_mesh[welded]


static var _wire_mesh_sh: Shader


static func _wire_mesh_shader() -> Shader:
	if _wire_mesh_sh == null:
		_wire_mesh_sh = CloudShadow.make(code(WIRE_MESH_SHADER))
	return _wire_mesh_sh


static func _preset(kind: String) -> Dictionary:
	if kind.begins_with("vehicle/"):
		return VehicleMaterials.preset(kind)
	if kind.begins_with("camo/"):
		return Camo.cloth_preset(kind.substr(5))
	if kind.begins_with("paint") and kind.find(":") == 6:
		return Camo.paint_preset(kind, _preset(kind.substr(7)))
	match kind:
		"steel":
			return {"pattern": PAINT, "col_a": Color(0.25, 0.26, 0.27), "col_b": Color(0.4, 0.38, 0.35), "rough": 0.6, "metal": 0.6, "bump": 0.8, "grime": 0.4, "rust": 0.3}
		"floor_tiles":
			# (floors indoors: no snow on them)
			return {"pattern": TILES, "col_a": Color(0.45, 0.42, 0.38), "col_b": Color(0.3, 0.28, 0.25), "col_c": Color(0.52, 0.4, 0.32), "rough": 0.7, "bump": 0.8, "grime": 0.0, "snow_hold": 0.0}
		"car_paint":
			return {"pattern": PAINT, "col_a": Color(0.5, 0.5, 0.5), "col_b": Color(0.35, 0.33, 0.3), "rough": 0.38, "metal": 0.3, "bump": 0.4, "grime": 0.9, "rust": 0.45}
		"wood_painted":
			# (old paint on boards out in the weather: matte, no sheen)
			return {"pattern": WOOD, "col_a": Color(0.3, 0.34, 0.22), "col_b": Color(0.22, 0.25, 0.16), "rough": 0.93, "bump": 1.0, "grime": 0.7}
		"weapon":
			# a gun's phosphated steel: near black with a grey-green cast,
			# matte where it's dry and sheened where the oil lies
			return {"pattern": PAINT, "col_a": Color(0.072, 0.075, 0.07), "col_b": Color(0.16, 0.165, 0.155), "rough": 0.5, "metal": 0.5, "bump": 0.3, "grime": 0.12}
		"gunmetal_w":
			return {"pattern": PAINT, "col_a": Color(0.14, 0.14, 0.135), "col_b": Color(0.34, 0.33, 0.31), "rough": 0.52, "metal": 0.55, "bump": 0.35, "grime": 0.2}
		"ruin_render":
			# a ruin's render outside: the same, but with no patches made good
			# in cement, whose hairline squares read beside its broken edge as
			# a second, drawn break (Structure._face_surface)
			var rr := _preset("plaster")
			rr["patches"] = 0.0
			return rr
		"ruin_plaster_stone":
			# a ruined stone house's rooms: under the plaster its rubble stone,
			# squared roughly and laid in rough courses, in the stone's colour
			var ps := _preset("ruin_plaster")
			ps["brick_photo"] = false
			ps.erase("stone_texture")
			ps["col_c"] = Color(0.5, 0.47, 0.41)
			ps["col_b"] = Color(0.4, 0.38, 0.34)
			ps["scale"] = 0.45
			return ps
		"plaster", "ruin_plaster":
			# (the brick under it, where it's come off, is the brick wall's own
			# photograph in a common brick's colour)
			# (a room's plaster is never made good in cement patches as a
			# render is: a ruin's room has none)
			return {"plaster_loss": 0.04 if kind == "ruin_plaster" else 0.0, "masonry": 1.0, "salts": 1.0, "patches": 0.0 if kind == "ruin_plaster" else 1.0, "photo_color": preload("res://assets/town/plastered_wall_color.jpg"), "photo_surface": preload("res://assets/town/plastered_wall_surface.png"), "brick_photo": true, "stone_texture": preload("res://assets/town/brick_wall_001_color.jpg"), "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "pattern": PLASTER, "col_a": Color(0.74, 0.69, 0.6), "col_b": Color(0.6, 0.57, 0.5), "col_c": COMMON_BRICK, "col_d": Color(0.45, 0.42, 0.37), "rough": 0.92, "bump": 1.2, "grime": 0.7}
		"ruin_brick", "ruin_brick_z":
			# a ruin's broken brick (Structure._ruin_crown), laid on the brick
			# wall's photograph's joints: its beds and broken ends drawn from
			# the photograph's own bricks (a wall along the world's z, _z)
			var rb := _preset("brick")
			rb["top_dust"] = 1.0
			rb["bed_axis"] = 1 if kind == "ruin_brick_z" else 0
			return rb
		"brick":
			return {"masonry": 0.9, "salts": 0.8, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "col_a": Color(0.56, 0.3, 0.21), "col_b": Color(0.62, 0.58, 0.52), "col_c": Color(0.42, 0.24, 0.17), "rough": 0.9, "bump": 0.0, "grime": 0.6, "scale": 1.0, "weathering": 0.5, "photo_color": preload("res://assets/town/brick_wall_001_color.jpg"), "photo_surface": preload("res://assets/town/brick_wall_001_surface.png")}
		"concrete":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.52, 0.51, 0.48), "col_b": Color(0.36, 0.35, 0.32), "rough": 0.9, "bump": 0.0, "grime": 0.8, "scale": 0.5, "weathering": 0.5, "photo_color": preload("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": preload("res://assets/town/concrete_floor_01_surface.png")}
		"asphalt":
			return {"street_detail": preload("res://assets/town/road_damaged_clean_color.jpg"), "pattern": ASPHALT, "col_a": Color(1, 1, 1), "rough": 0.88, "bump": 0.0, "grime": 0.0, "photo_color": preload("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": preload("res://assets/town/road_damaged_clean_surface.png")}
		"turf":
			return {"pattern": TURF, "col_a": Color(1, 1, 1), "rough": 0.98, "bump": 0.0, "grime": 0.0, "scale": 0.5, "photo_color": preload("res://assets/town/leafy_grass_color.jpg"), "photo_surface": preload("res://assets/town/leafy_grass_surface.png")}
		"pavement":
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.555556, "photo_color": preload("res://assets/town/concrete_pavement_color.jpg"), "photo_surface": preload("res://assets/town/concrete_pavement_surface.png")}
		"square_paving":
			# The square: the same concrete in a larger slab, 0.9 by 0.45 m.
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.37037, "photo_color": preload("res://assets/town/concrete_pavement_color.jpg"), "photo_surface": preload("res://assets/town/concrete_pavement_surface.png")}
		"road_paint":
			# Markings on the road: a thin film over the asphalt, worn by traffic.
			return {"street_detail": preload("res://assets/town/road_damaged_clean_color.jpg"), "pattern": ROAD_PAINT, "col_a": Color(0.82, 0.82, 0.79), "rough": 0.6, "bump": 0.0, "grime": 0.0, "photo_color": preload("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": preload("res://assets/town/road_damaged_clean_surface.png")}
		"oil":
			# Oil soaked into the road under parked cars (Decor "bays"): its
			# merged mesh's vertex alpha is how thick, from the drip's heart to
			# its rim; the road's own grain shows through it (Mats.paving).
			return {"street_detail": preload("res://assets/town/road_damaged_clean_color.jpg"), "pattern": OIL, "col_a": Color(0.035, 0.032, 0.028), "col_b": Color(0.11, 0.095, 0.075), "rough": 0.45, "bump": 0.0, "grime": 0.0, "use_vcolor": true, "photo_color": preload("res://assets/town/aerial_asphalt_01_color.jpg"), "photo_surface": preload("res://assets/town/road_damaged_clean_surface.png")}
		"tactile":
			# Blister paving behind a dropped kerb: cast concrete slabs studded
			# with domes (the pattern draws them; Decor "tactile" lays the slabs).
			return {"pattern": TACTILE, "col_a": Color(0.6, 0.53, 0.4), "rough": 0.86, "bump": 0.35, "grime": 0.0}
		"curbstone":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.47, 0.465, 0.45), "col_b": Color(0.52, 0.51, 0.48), "rough": 0.94, "bump": 0.0, "grime": 0.0, "pitting": 0.1, "seams": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": preload("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": preload("res://assets/town/concrete_floor_01_surface.png")}
		"concrete_floor":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.42, 0.41, 0.38), "col_b": Color(0.3, 0.28, 0.25), "rough": 0.9, "bump": 0.0, "grime": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": preload("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": preload("res://assets/town/concrete_floor_01_surface.png")}
		"sandbag":
			return {"pattern": SANDBAG, "col_a": Color(0.62, 0.55, 0.39), "col_b": Color(0.45, 0.39, 0.26), "rough": 0.95, "bump": 2.2, "grime": 0.6}
		"wood":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.37, 0.23), "col_b": Color(0.34, 0.24, 0.14), "rough": 0.85, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": preload("res://assets/town/weathered_planks_color.jpg"), "photo_surface": preload("res://assets/town/weathered_planks_surface.png")}
		"wood_dark":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.33, 0.25, 0.17), "col_b": Color(0.22, 0.16, 0.1), "rough": 0.88, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": preload("res://assets/town/weathered_planks_color.jpg"), "photo_surface": preload("res://assets/town/weathered_planks_surface.png")}
		"bank":
			# earth thrown up and left a season: settled smooth, gone over with
			# moss and thin grass (berms, the mound over a dugout)
			return {"pattern": EARTH, "col_a": Color(0.3, 0.28, 0.18), "col_b": Color(0.2, 0.19, 0.12), "rough": 0.97, "bump": 0.45, "grime": 0.0, "scale": 0.6}
		"earth":
			return {"pattern": EARTH, "col_a": Color(0.33, 0.26, 0.17), "col_b": Color(0.22, 0.17, 0.11), "rough": 0.97, "bump": 1.6, "grime": 0.0}
		"alpine_stone":
			# Broken natural stone has grain, without the mortar joints used by masonry.
			return {"pattern": NATURAL_ROCK, "col_a": Color(0.44, 0.43, 0.39), "rough": 0.95, "bump": 2.5, "grime": 0.0, "scale": 0.75, "stone_texture": preload("res://assets/terrain/rock_face_03_color_height.png")}
		"fieldstone":
			# a dry-laid or pointed field-stone wall (a garden's, a field's):
			# random rubble, grey and brown stones, the mortar darker
			return {"pattern": FIELDSTONE, "col_a": Color(0.58, 0.55, 0.49), "col_b": Color(0.4, 0.38, 0.34), "col_c": Color(0.5, 0.45, 0.37), "rough": 0.93, "bump": 2.4, "grime": 0.7}
		"ruin_core":
			# the broken core of a ruin's wall between its leaves (Structure.
			# _ruin_core): broken brick or rubble packed in lime, smaller than
			# a field wall's stones, the dark between them the gaps it left
			return {"pattern": FIELDSTONE, "col_a": Color(0.5, 0.46, 0.41), "col_b": Color(0.42, 0.39, 0.35), "col_c": Color(0.46, 0.36, 0.3), "rough": 0.96, "bump": 2.2, "grime": 0.3, "scale": 2.6}
		"fieldstone_cap":
			# the stones on edge along a field-stone wall's top (BuildingWalls.
			# cock_and_hen): the same stone with no joints drawn on it, since
			# each part is a stone of its own, its shade in its vertex colours
			return {"pattern": FIELDSTONE, "col_a": Color(0.58, 0.55, 0.49), "col_b": Color(0.4, 0.38, 0.34), "col_c": Color(0.5, 0.45, 0.37), "rough": 0.93, "bump": 1.6, "grime": 0.7, "seams": 0.0}
		"stone":
			return {"masonry": 0.8, "salts": 0.5, "pattern": STONE, "col_a": Color(0.58, 0.55, 0.5), "col_b": Color(0.42, 0.4, 0.36), "col_c": Color(0.5, 0.46, 0.4), "rough": 0.9, "bump": 2.0, "grime": 0.7}
		"church_stone":
			# a church's walls: coursed rubble, the stones smaller and more
			# varied than a house's, a little lichen and grime in the joints
			return {"masonry": 0.7, "salts": 0.5, "pattern": STONE, "col_a": Color(0.58, 0.55, 0.5), "col_b": Color(0.47, 0.44, 0.39), "col_c": Color(0.56, 0.5, 0.42), "rough": 0.92, "bump": 2.2, "grime": 0.8, "scale": 1.6}
		"rubble":
			return {"pattern": STONE, "col_a": Color(0.55, 0.52, 0.47), "col_b": Color(0.36, 0.34, 0.3), "col_c": Color(0.5, 0.33, 0.25), "rough": 0.95, "bump": 2.4, "grime": 0.5, "scale": 2.0}
		"roof_tile":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("roof_tiles"), "col_a": Color(0.5, 0.22, 0.14), "rough": 0.9, "bump": 0.0, "grime": 0.0, "scale": 0.5, "local_space": true, "weathering": 0.7, "photo_color": preload("res://assets/town/roof_tiles_color.jpg"), "photo_surface": preload("res://assets/town/roof_tiles_surface.png")}
		"roof_concrete":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.52, 0.5, 0.47), "rough": 0.95, "bump": 0.0, "grime": 0.0, "scale": 0.5, "local_space": true, "weathering": 1.0, "photo_color": preload("res://assets/town/concrete_floor_01_color.jpg"), "photo_surface": preload("res://assets/town/concrete_floor_01_surface.png")}
		"felt":
			# a flat roof's mineral felt: dull granules too fine to see from a
			# few metres, the faint mottling of a membrane laid in rolls and
			# weathered unevenly, no aggregate flecks, no joints
			return {"pattern": CONCRETE, "col_a": Color(0.34, 0.35, 0.33), "col_b": Color(0.24, 0.25, 0.23), "rough": 0.97, "bump": 0.7, "grime": 0.4, "pitting": 0.0, "seams": 0.0, "scale": 2.2}
		"fence_wood", "fence_rail":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.43, 0.33), "rough": 0.94, "bump": 0.0, "grime": 0.0, "scale": 0.5, "grain_horizontal": kind == "fence_rail", "weathering": 0.5, "photo_color": preload("res://assets/town/weathered_planks_color.jpg"), "photo_surface": preload("res://assets/town/weathered_planks_surface.png")}
		"fence_painted":
			# boards under paint gone chalky and thin: the grain shows through
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.8, 0.79, 0.74), "rough": 0.78, "bump": 0.0, "grime": 0.7, "scale": 0.5, "weathering": 0.55, "photo_color": preload("res://assets/town/weathered_planks_color.jpg"), "photo_surface": preload("res://assets/town/weathered_planks_surface.png")}
		"galvanised":
			# hot-dip galvanised tube and wire: dull spangled zinc, white rust in spots
			return {"pattern": PAINT, "col_a": Color(0.55, 0.56, 0.55), "col_b": Color(0.68, 0.68, 0.65), "rough": 0.55, "metal": 0.35, "bump": 0.2, "grime": 0.4, "rust": 0.12, "scale": 2.5}
		"fence_metal":
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.28, 0.25, 0.21), "rough": 0.82, "metal": 0.35, "bump": 0.3, "grime": 0.65, "rust": 0.7, "scale": 1.7}
		"corrugated":
			return {"pattern": CORRUGATED, "col_a": Color(0.5, 0.51, 0.49), "col_b": Color(0.42, 0.24, 0.12), "rough": 0.55, "metal": 0.5, "bump": 1.0, "grime": 0.6}
		"canvas":
			return {"pattern": CANVAS, "col_a": Color(0.36, 0.38, 0.25), "col_b": Color(0.28, 0.3, 0.2), "rough": 0.95, "bump": 0.8, "grime": 0.5}
		"canvas_white":
			return {"pattern": CANVAS, "col_a": Color(0.85, 0.84, 0.79), "col_b": Color(0.7, 0.68, 0.62), "rough": 0.95, "bump": 0.8, "grime": 0.5}
		"charred":
			# timber the fire went through (a ruin's frame and boards,
			# Structure._ruin_timber): burned to charcoal, cracked across the
			# grain in blocks a few centimetres across, dull black with no
			# paint or metal left to shine
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.05, 0.045, 0.04), "rough": 0.97, "matte": 0.97, "bump": 0.0, "grime": 0.0, "scale": 3.2, "weathering": 0.3, "photo_color": preload("res://assets/town/tree_bark_03_color.jpg"), "photo_surface": preload("res://assets/town/tree_bark_03_surface.png")}
		"bark":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.32, 0.25, 0.18), "col_b": Color(0.18, 0.14, 0.1), "rough": 0.95, "bump": 0.0, "grime": 0.2, "scale": 0.65, "weathering": 0.5, "photo_color": preload("res://assets/town/tree_bark_03_color.jpg"), "photo_surface": preload("res://assets/town/tree_bark_03_surface.png")}
		"paint":
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.38, 0.37, 0.35), "rough": 0.45, "metal": 0.15, "bump": 0.6, "grime": 0.7}
		"aircraft":
			# clean matte low-visibility grey, the panel lines left to the light
			return {"pattern": PAINT, "col_a": Color(0.5, 0.52, 0.54), "col_b": Color(0.44, 0.46, 0.48), "rough": 0.62, "metal": 0.2, "bump": 0.25, "grime": 0.0, "rust": 0.0}
		"metal_dark":
			return {"pattern": PAINT, "col_a": Color(0.17, 0.17, 0.17), "col_b": Color(0.35, 0.33, 0.3), "rough": 0.5, "metal": 0.6, "bump": 0.5, "grime": 0.3}
		"iron_black":
			# cast iron under coats of gloss black (a street bollard): the paint
			# is what shines, not the iron, so it's no metal but smooth, the sky
			# and the sun in it, a faint orange peel; where it's chipped is the
			# bollard's own business (BuildingFittings.bollard), not a pattern's;
			# the road's dust only a faint film round its foot, black paint
			# showing through it
			return {"pattern": PLAIN, "col_a": Color(0.12, 0.12, 0.125), "rough": 0.2, "metal": 0.0, "bump": 0.15, "grime": 0.3, "road_film": 0.3}
		"reflective":
			# retroreflective sheeting (a band round a bollard): beads of glass in
			# a white film, so a silvery white with a sheen by day, grubby,
			# scuffed through to the black paint under it (kept rougher than the
			# gloss paint the bounce light leaves alone: see SsgiFx)
			return {"pattern": PAINT, "col_a": Color(0.74, 0.75, 0.76), "col_b": Color(0.46, 0.46, 0.45), "rough": 0.28, "metal": 0.45, "bump": 0.1, "grime": 0.5, "rust": 0.0, "scale": 10.0}
		"burnt":
			# (the rust is a dull brown bloom, not flecks bright enough to read as embers)
			return {"pattern": PAINT, "col_a": Color(0.085, 0.08, 0.075), "col_b": Color(0.2, 0.17, 0.15), "rough": 0.9, "metal": 0.25, "bump": 1.2, "grime": 0.2, "rust": 0.12, "scale": 1.6}
		"burnt_debris":
			# torn-off skin and kit lying round a burnt-out vehicle: charred, rust-brown at the edges
			return {"pattern": PAINT, "col_a": Color(0.05, 0.045, 0.04), "col_b": Color(0.15, 0.09, 0.055), "rough": 0.95, "metal": 0.2, "bump": 1.0, "grime": 0.3, "rust": 0.1, "scale": 2.0}
		"abrams_scorched":
			# Ash catches on the hull plates while the steel fittings and rubber stay dark.
			return {"pattern": CAMO, "col_a": Color("383530"), "col_b": Color("51483f"), "col_c": Color("262628"), "col_d": Color("62594f"), "scale": 0.86, "rough": 0.87, "metal": 0.26, "bump": 0.72, "grime": 0.38, "local_space": true}
		"plain":
			return {"pattern": PLAIN, "col_a": Color(0.55, 0.55, 0.55), "rough": 0.85, "bump": 0.2, "grime": 0.3}
		"plain_dark":
			return {"pattern": PLAIN, "col_a": Color(0.18, 0.18, 0.18), "rough": 0.8, "bump": 0.2, "grime": 0.2}
		"sheeting":
			# a road sign's retroreflective sheeting (the SHEETING pattern): a
			# satin film with no paint to wear through to bare metal in patches
			# (its base dark enough that a sign's red tints to a deep red, not a
			# coral, and a blue to a deep blue)
			# (a trace of grime only so the shader finds the ground under it,
			# which the road spray it carries is measured from)
			# (its top film is a smooth acrylic: a sheen at a glancing angle)
			return {"pattern": SHEETING, "col_a": Color(0.4, 0.4, 0.4), "rough": 0.3, "bump": 0.0, "grime": 0.01}
		"aluminium":
			# a sign's mill-finish aluminium blank and its rails (the MILL
			# pattern): dull grey metal, its oxide mottled, the rolling marks
			# faint along it; nothing to rust or chip
			return {"pattern": MILL, "col_a": Color(0.58, 0.59, 0.6), "rough": 0.52, "metal": 0.35, "bump": 0.0, "grime": 0.5, "seams": 1.0}
		"sign_post":
			# the galvanised tube a sign stands on and the clamps that hold it:
			# the zinc gone dull and spangled, splashed dark toward the pavement
			return {"pattern": MILL, "col_a": Color(0.57, 0.57, 0.55), "rough": 0.68, "metal": 0.28, "bump": 0.0, "grime": 0.75, "seams": 0.0}
		"bronze":
			# cast bronze gone green with weather (a statue, a plaque): the
			# verdigris clouded with the darker bronze where the rain doesn't
			# wash it, and runs of it down the faces (concrete's stains and
			# streaks without its joints or pits, rather than paint's chips)
			return {"pattern": CONCRETE, "col_a": Color(0.27, 0.37, 0.31), "col_b": Color(0.12, 0.14, 0.1), "rough": 0.55, "metal": 0.35, "bump": 0.15, "grime": 0.4, "seams": 0.0, "pitting": 0.0, "scale": 3.2}
		"rubber_crumb":
			# A playground's wet-pour safety surface (BuildingPlay.surfacing):
			# its vertex colours carry the pour's colours, its zones and what
			# the years did to it, and their alpha how far feet wore it through
			# to the black base, so col_a is a pale neutral they darken.
			return {"pattern": RUBBER_CRUMB, "col_a": Color(0.7, 0.7, 0.7), "col_b": Color(0.86, 0.84, 0.8), "rough": 0.92, "bump": 0.9, "grime": 0.0, "scale": 1.0, "use_vcolor": true}
		"powder_coat":
			# a playground frame's polyester powder coat over galvanised tube:
			# matte, gone chalky where the sun gets at it, chipped through to the
			# zinc where it's knocked, mud splashed up its feet and rust round
			# them (kit_weather)
			return {"pattern": PAINT, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.42, 0.41, 0.39), "rough": 0.66, "metal": 0.0, "bump": 0.35, "grime": 0.35, "rust": 0.1, "scale": 3.0, "kit_weather": 1.0}
		"galv_kit":
			# a playground frame left bare galvanised: cool grey zinc with a
			# metal's sheen, its spangle in small brighter crystals (the
			# pattern's patches, a few centimetres across), dirt at its feet
			return {"pattern": PAINT, "col_a": Color(0.55, 0.57, 0.6), "col_b": Color(0.7, 0.72, 0.75), "rough": 0.42, "metal": 0.6, "bump": 0.2, "grime": 0.2, "rust": 0.06, "scale": 7.0, "kit_weather": 0.45}
		"hdpe":
			# moulded polyethylene board (a playground's panels, roofs and
			# animals): a dull waxy sheen, the colour right through it and
			# mottled where the mix swirled in the mould, gone chalky on top,
			# splashed low down (kit_weather)
			return {"pattern": PLAIN, "col_a": Color(0.6, 0.6, 0.6), "rough": 0.52, "bump": 0.15, "grime": 0.3, "kit_weather": 0.9, "kit_rust": 0.0}
		"stainless":
			# a slide's polished stainless chute: bright, smooth, the sky in it,
			# fine lengthwise scratches dulling it a little
			return {"pattern": PLAIN, "col_a": Color(0.72, 0.73, 0.75), "rough": 0.16, "metal": 0.95, "bump": 0.05, "grime": 0.15}
		"landing_mat":
			# AM-2 aluminium landing mat under its dark olive non-skid coat, for a
			# forward helipad: the pattern lays its panels and paints the pad in
			# the pad's own frame (col_b the paint, col_c the bare metal where
			# the coat's worn through, col_d the dust blown over it, and the
			# sand coat of a panel swapped in from a desert mat)
			return {"pattern": LANDING_MAT, "col_a": Color(0.19, 0.2, 0.135), "col_b": Color(0.7, 0.69, 0.64), "col_c": Color(0.66, 0.67, 0.66), "col_d": Color(0.6, 0.53, 0.43), "rough": 0.92, "metal": 0.05, "bump": 0.85, "grime": 0.0, "local_space": true}
		"pad_concrete":
			# an old concrete helipad, cracked, spalled and patched (the same
			# pattern's other half: col_c the newer concrete of its repairs)
			return {"pattern": PAD_CONCRETE, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "photo_color": preload("res://assets/town/concrete_floor_01_color.jpg"), "col_a": Color(0.39, 0.37, 0.33), "col_b": Color(0.72, 0.7, 0.62), "col_c": Color(0.45, 0.43, 0.39), "col_d": Color(0.6, 0.53, 0.43), "rough": 0.92, "bump": 0.8, "grime": 0.0, "local_space": true}
		"gravel":
			# crushed stone graded and rolled for a pad's bed, gone dusty
			return {"pattern": EARTH, "col_a": Color(0.5, 0.46, 0.4), "col_b": Color(0.36, 0.33, 0.28), "rough": 0.96, "bump": 1.2, "grime": 0.0, "scale": 2.2}
		"beacon":
			# the lens of a lamp that is simply on by night (a helipad's edge
			# lights): amber glass by day, a steady glow as the light goes
			return {"pattern": PLAIN, "col_a": Color(0.62, 0.46, 0.12), "col_c": Color(1.3, 0.9, 0.3), "rough": 0.2, "metal": 0.0, "bump": 0.0, "grime": 0.0, "lit": 2.0, "snow_hold": 0.0}
		"bladder":
			# a collapsible fuel tank's rubberised fabric: matte, near black,
			# its folds and the dust settled on it
			return {"pattern": CANVAS, "col_a": Color(0.125, 0.13, 0.115), "col_b": Color(0.085, 0.09, 0.08), "rough": 0.84, "bump": 0.5, "grime": 0.6, "scale": 1.5}
		"tyre_paint":
			# white paint brushed over an old tyre (a militia's helipad marks its
			# edge with them): chalky, flaking off to the black rubber
			return {"pattern": PAINT, "col_a": Color(0.8, 0.8, 0.77), "col_b": Color(0.06, 0.06, 0.06), "rough": 0.82, "metal": 0.0, "bump": 0.8, "grime": 0.6, "scale": 3.0}
		"rubber":
			return {"pattern": PLAIN, "col_a": Color(0.07, 0.07, 0.07), "rough": 0.85, "bump": 0.3, "grime": 0.4}
		"straw":
			# baled straw: the fibres streaked round the roll, gold and paler
			return {"pattern": BARK, "col_a": Color(0.76, 0.64, 0.38), "col_b": Color(0.56, 0.45, 0.25), "scale": 2.2, "rough": 0.97, "bump": 1.4, "grime": 0.3, "local_space": true}
		"film":
			# stretched plastic film (silage wrap): smooth, a soft sheen
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.08, 0.08), "rough": 0.38, "bump": 0.1, "grime": 0.35}
		"glass":
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.1, 0.12), "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true}
		"glass_open", "window_open_lit":
			# where a pane has gone: the room behind it, with no glass between
			# to darken it or mirror the street (WindowRooms.opening); lit, the
			# lamp in the room shows through the hole as through the glass
			var open := {"pattern": PLAIN, "col_a": Color(0, 0, 0), "rough": 1.0, "metal": 0.0, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true, "room_open": true}
			if kind == "window_open_lit":
				open["col_c"] = Color(1.1, 0.66, 0.3)
				open["lit"] = 1.0
			return open
		"glass_blind":
			# a window with a venetian blind let down behind it: the glass's
			# sheen lying over the slats, a couple of inches apart (the wood
			# pattern's boards, scaled down: the line between each fades out
			# with distance), dimmer than a slat out in the open would be
			# (each slat a little lighter or darker than the next, as they
			# tilt and catch the light from the room a little differently;
			# one colour, so no grain: they're painted aluminium, not wood)
			return {"pattern": WOOD, "col_a": Color(0.41, 0.41, 0.39), "col_b": Color(0.41, 0.41, 0.39), "scale": 4.0, "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0, "fire_glass": 1.0}
		"armor_glass":
			# ballistic glass: laminated blocks a hand thick, green-dark through
			# their depth, scuffed and filmed with dust out in the field
			# (and, like any glass, too slick and upright to hold the snow)
			return {"pattern": PLAIN, "col_a": Color(0.05, 0.075, 0.065), "rough": 0.16, "metal": 0.0, "bump": 0.0, "grime": 0.0, "snow_hold": 0.0}
		"window_lit":
			# the same glass with a lamp on in the room behind it (see `lit`)
			# (a room lamp seen through glass and curtains: warm, and at its
			# brightest only just over the glow threshold, so a window gleams
			# rather than flares)
			return {"pattern": PLAIN, "col_a": Color(0.08, 0.1, 0.12), "col_c": Color(1.1, 0.66, 0.3), "rough": 0.08, "metal": 0.4, "bump": 0.0, "grime": 0.0, "lit": 1.0, "snow_hold": 0.0, "fire_glass": 1.0, "interior_rooms": true}
		"track":
			return {"pattern": TRACK, "col_a": Color(0.13, 0.12, 0.11), "col_b": Color(0.3, 0.27, 0.23), "rough": 0.7, "metal": 0.5, "bump": 2.0, "grime": 0.5, "local_space": true}
		"camo_army":
			return {"pattern": CAMO, "col_a": Color(0.4, 0.4, 0.3), "col_b": Color(0.33, 0.35, 0.25), "col_c": Color(0.43, 0.38, 0.28), "col_d": Color(0.25, 0.24, 0.19), "scale": 10.0, "rough": 0.92, "bump": 0.5, "grime": 0.3, "local_space": true}
		"camo_rebel":
			return {"pattern": CAMO, "col_a": Color(0.5, 0.45, 0.34), "col_b": Color(0.42, 0.36, 0.26), "col_c": Color(0.38, 0.37, 0.3), "col_d": Color(0.3, 0.26, 0.19), "scale": 8.0, "rough": 0.92, "bump": 0.5, "grime": 0.3, "local_space": true}
		"abrams_olive", "abrams_sand":
			var sand := kind == "abrams_sand"
			return {"pattern": CAMO, "col_a": Color("a29471") if sand else Color("707447"), "col_b": Color("918060") if sand else Color("514a35"), "col_c": Color("ae9d7c") if sand else Color("393e30"), "col_d": Color("978665") if sand else Color("939068"), "scale": 0.60, "rough": 0.82, "metal": 0.12, "bump": 0.52, "grime": 0.72, "local_space": true}
		"camo_tank":
			return {"pattern": CAMO, "col_a": Color(0.3, 0.32, 0.23), "col_b": Color(0.27, 0.29, 0.21), "col_c": Color(0.31, 0.29, 0.22), "col_d": Color(0.21, 0.21, 0.17), "scale": 0.7, "rough": 0.68, "metal": 0.25, "bump": 0.6, "grime": 0.9, "local_space": true}
		"camo_tank_rebel":
			return {"pattern": CAMO, "col_a": Color(0.46, 0.42, 0.32), "col_b": Color(0.41, 0.37, 0.28), "col_c": Color(0.44, 0.39, 0.29), "col_d": Color(0.32, 0.29, 0.22), "scale": 0.6, "rough": 0.68, "metal": 0.25, "bump": 0.6, "grime": 0.9, "local_space": true}
		"fabric":
			return {"pattern": CANVAS, "col_a": Color(0.6, 0.6, 0.6), "col_b": Color(0.48, 0.48, 0.48), "scale": 3.0, "rough": 0.95, "bump": 0.4, "grime": 0.2, "local_space": true}
		"hesco":
			return {"pattern": HESCO, "col_a": Color(0.6, 0.55, 0.42), "col_b": Color(0.4, 0.35, 0.26), "col_c": Color(0.22, 0.21, 0.2), "rough": 0.95, "bump": 1.6, "grime": 0.8}
		"hesco_cell":
			# one filled HESCO cell (a mesh of its own): the geotextile behind the
			# welded mesh, no cell seams (the cell's own edges are the seams)
			return {"pattern": HESCO, "col_a": Color(0.6, 0.55, 0.42), "col_b": Color(0.42, 0.37, 0.27), "col_c": Color(0.24, 0.23, 0.21), "rough": 0.95, "bump": 1.4, "grime": 1.0, "cell_w": 0.0}
		"precast":
			# precast and cast-in-place defence concrete: smooth formwork faces,
			# weathered and rain-streaked, none of the pitting of old walls
			return {"pattern": CONCRETE, "col_a": Color(0.56, 0.55, 0.52), "col_b": Color(0.38, 0.37, 0.34), "rough": 0.88, "bump": 0.7, "grime": 0.85, "pitting": 0.15, "seams": 0.0}
		"mortar_bed":
			# sand-and-cement mortar filled flush round a bollard's foot where
			# the slabs were cut for it: coarse, mottled where it dried
			# unevenly, the street's dirt worked into it
			return {"pattern": CONCRETE, "col_a": Color(0.34, 0.345, 0.35), "col_b": Color(0.22, 0.22, 0.215), "rough": 0.95, "bump": 1.0, "grime": 0.25, "pitting": 0.0, "seams": 0.0, "scale": 12.0}
		"shuttered":
			# concrete cast in place against plank formwork (a pillbox): the
			# boards' print on its walls, a warmer grey, weathered and dirtied
			return {"pattern": CONCRETE, "col_a": Color(0.58, 0.56, 0.52), "col_b": Color(0.42, 0.41, 0.37), "rough": 0.9, "bump": 0.8, "grime": 0.9, "pitting": 0.06, "seams": 0.0, "boards": 1.0}
		"rust_steel":
			return {"pattern": PAINT, "col_a": Color(0.32, 0.2, 0.12), "col_b": Color(0.22, 0.2, 0.18), "rough": 0.85, "metal": 0.35, "bump": 1.0, "grime": 0.5, "rust": 1.0}
		"wire":
			# new galvanised barbed and razor wire: bright zinc, a little dulled
			return {"pattern": PAINT, "col_a": Color(0.5, 0.51, 0.49), "col_b": Color(0.58, 0.58, 0.55), "rough": 0.58, "metal": 0.6, "bump": 0.0, "grime": 0.15, "rust": 0.06, "scale": 4.0}
		"wire_rust":
			# wire left out for years: the zinc gone, rusted through to a flaky brown
			return {"pattern": PAINT, "col_a": Color(0.25, 0.14, 0.08), "col_b": Color(0.36, 0.21, 0.11), "rough": 0.9, "metal": 0.15, "bump": 0.0, "grime": 0.3, "rust": 1.0, "scale": 4.0}
		"wire_military":
			# the armies' issue wire: dull, dark and olive-grey, no shine to give it away
			return {"pattern": PAINT, "col_a": Color(0.31, 0.32, 0.27), "col_b": Color(0.38, 0.38, 0.32), "rough": 0.72, "metal": 0.3, "bump": 0.0, "grime": 0.3, "rust": 0.18, "scale": 4.0}
		"bag":
			return {"pattern": CANVAS, "col_a": Color(0.5, 0.45, 0.33), "col_b": Color(0.4, 0.36, 0.26), "scale": 1.6, "rough": 0.97, "bump": 0.8, "grime": 0.7, "local_space": true, "use_vcolor": true}
		"canvas_l":
			return {"pattern": CANVAS, "col_a": Color(0.42, 0.4, 0.29), "col_b": Color(0.33, 0.31, 0.22), "scale": 4.0, "rough": 0.95, "bump": 0.6, "grime": 0.2, "local_space": true}
		"suit":
			# close-woven uniform cloth (a combat shirt, a field jacket): a faint
			# weave and soft folds, a little sheen
			return {"pattern": CANVAS, "col_a": Color(0.5, 0.5, 0.5), "col_b": Color(0.43, 0.43, 0.43), "scale": 5.0, "rough": 0.78, "bump": 0.35, "grime": 0.3, "local_space": true, "snow_hold": 0.3}
		"armor":
			# moulded armour and helmet shells: smooth, matte, scuffed
			return {"pattern": PLAIN, "col_a": Color(0.5, 0.5, 0.5), "rough": 0.58, "bump": 0.25, "grime": 0.25, "local_space": true, "snow_hold": 0.35}
		"webbing":
			return {"pattern": CANVAS, "col_a": Color(0.2, 0.2, 0.2), "col_b": Color(0.16, 0.16, 0.16), "scale": 6.0, "rough": 0.9, "bump": 0.5, "grime": 0.2, "local_space": true, "snow_hold": 0.3}
		"wood_l":
			return {"pattern": WOOD, "col_a": Color(0.3, 0.2, 0.12), "col_b": Color(0.2, 0.13, 0.08), "scale": 3.0, "rough": 0.6, "bump": 0.4, "grime": 0.0, "local_space": true}
		"skin":
			return {"pattern": SKIN, "col_a": Color(0.8, 0.62, 0.5), "rough": 0.6, "bump": 0.0, "grime": 0.0, "local_space": true}
		"gunmetal":
			return {"pattern": PAINT, "col_a": Color(0.15, 0.15, 0.145), "col_b": Color(0.36, 0.35, 0.33), "rough": 0.52, "metal": 0.55, "bump": 0.35, "grime": 0.0, "local_space": true, "scale": 3.0}
		"boot":
			return {"pattern": CANVAS, "col_a": Color(0.16, 0.13, 0.1), "col_b": Color(0.11, 0.09, 0.07), "scale": 6.0, "rough": 0.75, "bump": 0.4, "grime": 0.0, "local_space": true, "snow_hold": 0.0}
	return {"pattern": PLAIN, "col_a": Color(0.6, 0.6, 0.6), "rough": 0.85}


## A man's kit is dull and dark on purpose, and from the command height he is
## a dozen pixels of it on grass, as dark as the shrubs round him. RTS games
## draw their men a shade lighter than life from afar so they read; so does
## this, his colours lifted toward the middle tones as the camera draws away
## (from 25 to 75 m, as Soldier.view_grow draws him larger), so a close look, the Field
## Manual or a photo shows him as he is. He is lifted only where he is drawn:
## fog of war and concealment hide the whole man, so it gives nobody away.
const MAN_LIFT_UNIFORMS := """
uniform float man_lift = 0.0;  // a man's material (Mats.for_man)
uniform vec3 man_key = vec3(-1.0);  // his side's key colour (Mats.man_key; negative: none)
"""
const MAN_LIFT_GLSL := """
	if (man_lift > 0.0) {
		// (a stronger lift for the darkest cloth, so black kit becomes a dark
		// grey and an olive or a tan only a little lighter: his own colours,
		// lighter, never a glow)
		float m_far = smoothstep(25.0, 75.0, length(VERTEX)) * man_lift;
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
			ALBEDO = mix(ALBEDO, m_keyed, m_far * (0.4 + 0.5 * m_sky));
		}
	}
"""


## Far off, a soldier is his colours (see _bake_groups).
const DISTANT_SHADER := """
shader_type spatial;
// CLOUD_SHADOW
// MAN_LIFT_UNIFORMS
varying vec3 wpos;
void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.9;
	// MAN_LIFT
	// CLOUD_FRAGMENT cloud_sun(wpos)
}
"""


## The eight thaws nearest the camera (Mats.set_melt), as everything drawn
## with the surface shader and the roofs' snow (SnowRoof) read them:
## surface_thaw(p, rag) is how far the snow at `p` has melted, as snow_melted.
const THAW_GLSL := """
global uniform vec4 snow_thaw_0;  // (Mats.set_melt: the thaws nearest the camera)
global uniform vec4 snow_thaw_1;
global uniform vec4 snow_thaw_2;
global uniform vec4 snow_thaw_3;
global uniform vec4 snow_thaw_4;
global uniform vec4 snow_thaw_5;
global uniform vec4 snow_thaw_6;
global uniform vec4 snow_thaw_7;
float thaw_at(vec4 s, vec2 p, float rag) {
	vec2 d = p - s.xy;
	float dd = dot(d, d);
	if (dd >= s.z * s.z) { return 0.0; }
	float core = floor(s.w);
	float u = max(0.0, sqrt(dd) - core) / max(s.z - core, 0.5);
	return fract(s.w) / 0.99 * (1.0 - smoothstep(0.45, 1.0, u + rag));
}
float surface_thaw(vec2 p, float rag) {
	float m = max(max(thaw_at(snow_thaw_0, p, rag), thaw_at(snow_thaw_1, p, rag)), max(thaw_at(snow_thaw_2, p, rag), thaw_at(snow_thaw_3, p, rag)));
	return max(m, max(max(thaw_at(snow_thaw_4, p, rag), thaw_at(snow_thaw_5, p, rag)), max(thaw_at(snow_thaw_6, p, rag), thaw_at(snow_thaw_7, p, rag))));
}
"""

## The thaws of snow round fires and idling engines (SnowMelt), as the ground,
## the roads and the paving read them: snow_melted(p, rag) is how far the snow
## at `p` has melted, 0 (lying) to 1 (bare), its edge broken up by `rag`. A thaw
## is bare across its core (the fire's own size) and out from it, and softest
## at its rim.
const MELT_GLSL := """
uniform vec4 melt_spots[24];  // x, z, reach, its core (whole metres) + melt * 0.99 (SnowMelt)
uniform int melt_n = 0;
float snow_melted(vec2 p, float rag) {
	float m = 0.0;
	for (int i = 0; i < melt_n; i++) {
		vec4 s = melt_spots[i];
		vec2 d = p - s.xy;
		float dd = dot(d, d);
		if (dd < s.z * s.z) {
			// (bare across the fire's own core and out from it, slush to its reach)
			float core = floor(s.w);
			float u = max(0.0, sqrt(dd) - core) / max(s.z - core, 0.5);
			m = max(m, fract(s.w) / 0.99 * (1.0 - smoothstep(0.45, 1.0, u + rag)));
		}
	}
	return m;
}
"""


const SURFACE_SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx;

uniform int pattern = 0;
uniform float plaster_loss = 0.0; // Ruined room linings only; broad loss of the finish.
uniform bool brick_photo = false;  // plaster: the brick under it is stone_texture's photograph (photo_mean its mean), not drawn
uniform float top_dust = 0.0;  // weathered photo: a ruin's broken brick (Structure._ruin_crown): its beds and broken ends drawn from the photograph's bricks
uniform int bed_axis = 0;  // (which way the wall runs in the world: 0 along x, 1 along z)
uniform float matte = 0.0;  // weathered photo: no rougher than this (charcoal has no sheen to speak of)
uniform sampler2D photo_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
// Compatibility (the browser) gives a shader 16 textures, the engine's own
// among them (ShaderBudget), and this one would want 19. There it goes without
// the photographs' relief and roughness, the vehicles' detail normals, the
// armour's baked wear (the noise stands in for its patina) and the streets'
// aggregate photograph (ASPHALT_SHADER); a browser lights per vertex, so a
// pixel's normal does little there anyway.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D photo_surface : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform vec3 photo_mean : source_color = vec3(0.5);
uniform sampler2D stone_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 col_a : source_color = vec3(0.6);
uniform vec3 col_b : source_color = vec3(0.4);
uniform vec3 col_c : source_color = vec3(0.5);
uniform vec3 col_d : source_color = vec3(0.2);
uniform float scale = 1.0;
uniform float rough = 0.85;
uniform float metal = 0.0;
uniform float bump = 1.0;
uniform float grime = 0.5;
uniform float road_film = 0.0;  // scenery by a road (a bollard): the film of dried spray and dust thrown up its foot
uniform float wet = 0.0;  // streets in the rain (Mats.set_street_wet)
global uniform float rain_wet;  // how soaked everything out in the rain is, 0..1 (Atmosphere._rain_tick)
global uniform float snow_cover;  // how deep the snow weather lies, 0..1 (Atmosphere._snow_tick)
""" + THAW_GLSL + """#include "res://scripts/game/fx/air_lights.gdshaderinc"
uniform float snow_hold = 1.0;  // how much of it this surface holds (none on a floor indoors, little on a man)
uniform float weathering = 0.0;
uniform bool grain_horizontal = false;
uniform bool worn_armour = false;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D armour_field : filter_linear, repeat_disable;
uniform sampler2D wear_tex : filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform float rust = 0.0;
uniform float kit_weather = 0.0;  // outdoor kit left out for years: sun-bleached tops, splashed feet, rust (see below)
uniform float kit_rust = 1.0;  // how much of that is rust and chipped paint (none on plastic)
uniform float pitting = 1.0;  // concrete: how much of the old pitting shows
uniform float seams = 1.0;  // concrete: the formwork joints; fieldstone: the joints between stones (0: the part is one stone); mill finish: the rolling marks (0: zinc's spangle instead)
uniform float boards = 0.0;  // concrete: the planks of the formwork it was cast against, printed on its walls
uniform float cell_w = 1.05;  // HESCO: the width of a cell
uniform float masonry = 0.0;  // a house wall's years: damp up from the ground (wall_wear)
uniform float salts = 0.0;  // how pale the salts dry along the damp's tide line
uniform float patches = 0.0;  // render made good in patches
uniform float lit = 0.0;  // lamplight behind it (a window, a lantern): glows as the light goes
uniform float fire_glass = 0.0;  // glass: glows with a fire burning behind it (the fires' glows: AirLights)
global uniform float window_glow;  // how much lamplight shows: the time of day (Atmosphere.lamplight)
uniform bool interior_rooms = false;  // a house's glass: shows the room behind it (WindowRooms)
uniform bool room_open = false;  // where the pane has gone: the room alone, no glass over it (WindowRooms.opening)
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D room_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;  // the rooms as painted (WindowRooms.ATLAS)
#endif
global uniform vec3 room_day;  // the daylight that comes in at a window (Atmosphere.room_daylight)
uniform bool local_space = false;
// Shared vehicle maps are linear data, projected in metres without mesh UVs.
uniform bool vehicle_surface = false;
uniform bool surface_detail = false;
uniform sampler2D surface_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float surface_scale = 3.0;
uniform float surface_wear = 0.0;
uniform float surface_tone = 0.0;
uniform float surface_roughness = 0.22;
uniform float surface_corrosion = 0.0;
uniform float surface_coat = 0.0;
uniform float surface_specular = 0.4;
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
uniform sampler2D surface_normal_map : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
#endif
uniform float surface_normal_strength = 0.0;
uniform int surface_finish = 0; // coating, rubber, cloth, metal, grip, timber, char, moulded, glass
uniform float surface_weather = 0.0;
uniform float surface_paint_wear = 0.0;
uniform float surface_grain = 0.0;
uniform float surface_coat_roughness = 0.22;
// Vehicles: how high mud is thrown up the hull (metres above where it stands;
// a boat's waterline), how ragged its edge is (flung mud 1, still water 0), the
// wet mud low down and the drier dust carried above it (VehicleMaterials.preset).
uniform float surface_mud = 0.0;
uniform float surface_splash = 1.0;
uniform vec3 surface_mud_col : source_color = vec3(0.30, 0.25, 0.19);
uniform vec3 surface_dust_col : source_color = vec3(0.55, 0.49, 0.39);
// Vehicle glass: how far its reflection turns up toward the sky (see below).
uniform float surface_glaze = 0.0;
// Burnt-out wrecks (the char finish): what the bare metal burns to, the pale
// ash and heat scale where it burned hottest, and how high up the hull the
// fire only scorched the paint (VehicleMaterials.CHAR).
uniform vec3 surface_char_rust : source_color = vec3(0.36, 0.25, 0.19);
uniform vec3 surface_char_ash : source_color = vec3(0.44, 0.43, 0.41);
uniform float surface_char_low = 0.55;
// Boats: the water's surface in the world (WaterMap.LEVEL) and how high above
// it the hull is wet from the bow wave and the slop alongside (0: never
// afloat; VehicleMaterials.WET).
uniform float surface_sea = -0.45;
uniform float surface_wet = 0.0;
uniform bool use_vcolor = false;
uniform float vcolor_k = 1.0;  // merged parts: the vertex colour is stored scaled down (Mats.VC_K)
// paving (Mats.paving): a shell hole or a trench punches through it, as through the roads
uniform bool crater_cut = false;
uniform bool terrain_bound = false;
uniform sampler2DArray crater_tex : filter_linear, repeat_disable;
// TERRAIN_TEXTURE_HELPER
uniform sampler2D trench_tex : hint_default_black, filter_linear, repeat_disable;
uniform float crater_half = 256.0;
// the streets (Mats.street_mats): the shade round the men and vehicles on them
uniform bool unit_shade_on = false;
""" + UnitShade.GLSL + """#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
// (paving: the grit and dust round the buildings, the ground's wear map's
// green and blue: Mats.set_ground_wear. Not in the browser, where the
// texture units are all spoken for.)
uniform sampler2D ground_wear : hint_default_black, filter_linear, repeat_disable;
#endif
uniform sampler2D noise_tex : filter_linear_mipmap_anisotropic, repeat_enable;
instance uniform vec4 tint : source_color = vec4(1.0);
instance uniform vec3 pofs = vec3(0.0);
// A vehicle's own snow (Vehicle._snow_view): how much it carries (a parked or
// wrecked hull all of it, one on the move far less), a seed so no two match
// (the fraction) and how long its engine has run (the whole part, in quarters
// of Vehicle.ENGINE_WARM), and where its warm engine deck lies (x, z in the
// hull's frame). A burning structure's carry falls as its fire melts the snow
// off it (Structure.melt_snow).
instance uniform vec4 snow_k = vec4(1.0, 0.0, 10000.0, 10000.0);
// (declared after tint, pofs and snow_k: see Mats.INSTANCE_SLOTS)
instance uniform float armour_section = -1.0;
// MAN_LIFT_UNIFORMS
// CLOUD_SHADOW

varying vec3 tp;
varying vec3 tn;
varying vec3 wpos;
varying vec3 seed;
varying float ground_y;
varying mat3 vehicle_normal_basis;

// STREET_SURFACE
// RAIN_DROPS
float h12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
// Value noise with one feature per unit, read from a mipmapped tileable
// texture: the GPU filters it, so fine detail averages out with distance
// instead of aliasing and crawling as the camera moves.
float tnoise(vec2 p) { return (texture(noise_tex, p * 0.0625).r - 0.467) * 1.103 + 0.5; }  // matched to the old procedural noise's spread
float tfbm(vec2 p) { float v = 0.0; float a = 0.5; for (int i = 0; i < 4; i++) { v += a * tnoise(p); p = p * 2.03 + 17.1; a *= 0.5; } return v; }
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

void vertex() {
	vehicle_normal_basis = transpose(inverse(mat3(MODELVIEW_MATRIX)));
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
}

void fragment() {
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
		// the joint 12 mm up, Structure.BRICK_BED, so where plaster has come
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
				// colours' alpha (Structure._ruin_lining): 1 left alone. How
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
			// own joints (Structure._ruin_bond). Its long faces are the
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
	} else if (pattern == 17) {
		vec3 weights = pow(abs(normalize(tn)), vec3(4.0));
		weights /= weights.x + weights.y + weights.z;
		vec4 stone = texture(stone_texture, tp.zy * scale) * weights.x
			+ texture(stone_texture, tp.xz * scale) * weights.y
			+ texture(stone_texture, tp.xy * scale) * weights.z;
		col = stone.rgb * vec3(1.02, 1.06, 1.10);
		h = stone.a;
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
	if (pattern == 21 || pattern == 2) {
		vec4 photo = photo_relief(pattern == 2 ? uv * 0.5 : surf_uv);
		vec3 n = photo.rgb * 2.0 - 1.0;
		n.xy *= 0.45;
		vec3 dx = dFdx(VERTEX); vec3 dy = dFdy(VERTEX);
		vec2 tx = dFdx(uv); vec2 ty = dFdy(uv);
		float handed = sign(tx.x * ty.y - tx.y * ty.x);
		vec3 tangent = (dx * ty.y - dy * tx.y) * handed;
		vec3 bitangent = (dy * tx.x - dx * ty.x) * handed;
		if (dot(tangent, tangent) > 0.000001 && dot(bitangent, bitangent) > 0.000001) {
			NORMAL = normalize(normalize(tangent) * n.x + normalize(bitangent) * n.y + NORMAL * n.z);
		}
		ROUGHNESS = clamp(photo.a, max(0.7, bed_rough), 1.0);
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
	if (snow_cover > 0.0 && snow_hold > 0.0 && pattern != 13 && pattern != 14 && !(vehicle_surface && (surface_finish == 8 || surface_finish == 6))) {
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
		// (Vehicle._snow_view: snow_k). The pattern rides with the hull, so its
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
			float shed = pattern == 9 ? smoothstep(0.9, 0.78, pitch_cos) : (pattern == 15 ? smoothstep(0.77, 0.68, pitch_cos) : 0.0);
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
		// (a lane of it down the middle of a garden path), streets driven to
		// slush; and the snow in a garden worn into paths
		float trodden = 0.0;
		if (pattern == 18 || pattern == 22) {
			settled *= mix(0.3, 0.85, smoothstep(0.35, 0.7, tfbm(wpos.xz * 0.4 + 7.0)));
		} else if (pattern == 19) {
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
"""


const FOLIAGE_SHADER := """
shader_type spatial;
render_mode cull_disabled;

instance uniform vec4 tint : source_color = vec4(0.2, 0.32, 0.14, 1.0);
uniform float wind = 1.0;
uniform bool leaf_cards = false;
uniform bool vertex_lit = false;
uniform float leaf_tone = 1.0;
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
		vec4 photo = texture(leaf_texture, UV);
		if (photo.a < 0.22) { discard; }
		if (OUTPUT_IS_SRGB) { photo.rgb = mix(photo.rgb / 12.92, pow((photo.rgb + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), photo.rgb)); }
		c = photo.rgb * leaf_tone * mix(vec3(0.75), vec3(1.15), clamp(c * 12.0, vec3(0.0), vec3(1.0)));
		float warm = clamp((tone.y - 0.5) * 3.4 + (tone.x - 0.5) * 2.0, -1.0, 1.0);
		c *= mix(vec3(1.0), warm > 0.0 ? vec3(1.22, 1.08, 0.7) : vec3(0.78, 0.9, 0.92), abs(warm));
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
		float edge = 1.0 - smoothstep(0.0, 0.07, burnt);
		EMISSION = vec3(1.0, 0.32, 0.05) * embers * edge * (0.9 + 0.6 * sin(TIME * 7.0 + lpos.x * 3.0 + lpos.y * 5.0));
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
	BACKLIGHT = vec3(0.35, 0.42, 0.18) * (1.0 - scorch) * (1.0 - snowed * 0.8);
	AO = 0.55 + 0.45 * shade;
	AO_LIGHT_AFFECT = 0.6;
	if (leaf_cards) {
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
"""


const WIRE_MESH_SHADER := """
shader_type spatial;
render_mode cull_disabled;
instance uniform vec4 tint : source_color = vec4(0.58, 0.59, 0.58, 1.0);
uniform bool use_vcolor = false;
uniform bool welded = false;
// CLOUD_SHADOW
varying vec3 wp;
varying vec3 wn;
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
// How much of a pixel the wires at every whole x cover, `duty` the wire's
// share of the spacing: sharp lines up close, their average once they're
// finer than a pixel (so a run of fence doesn't shimmer into moire).
float wires(float x, float duty) {
	float fw = max(fwidth(x), 1e-5);
	float d = abs(fract(x + 0.5) - 0.5);
	float sharp = 1.0 - smoothstep(duty * 0.5 - fw * 0.5, duty * 0.5 + fw * 0.5, d);
	// (the far average is drawn heavier than the wire's true share: a run of
	// chain-link reads at range as a grey veil, the light caught on every wire)
	return mix(sharp, min(1.0, duty * 2.6), smoothstep(0.18, 0.5, fw));
}
void fragment() {
	vec3 along = cross(vec3(0.0, 1.0, 0.0), wn);
	along = length(along) > 0.01 ? normalize(along) : vec3(1.0, 0.0, 0.0);
	float u = dot(wp, along);
	float v = wp.y;
	float cover;
	if (welded) {
		// 4 mm wire welded on a 75 x 225 mm grid
		cover = max(wires(u / 0.075, 0.06), wires(v / 0.225, 0.02));
	} else {
		// 50 mm diamonds of 3 mm wire (drawn a little heavy to read at range)
		float a = wires((u + v) / 0.0707, 0.085);
		float b = wires((u - v) / 0.0707, 0.085);
		cover = a + b - a * b;
	}
	if (cover < 0.01) { discard; }
	vec3 c = use_vcolor ? COLOR.rgb : tint.rgb;
	if (OUTPUT_IS_SRGB) { c = mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c)); }
	ALBEDO = c;
	if (OUTPUT_IS_SRGB) { ALBEDO = mix(ALBEDO * 12.92, 1.055 * pow(max(ALBEDO, vec3(0.0)), vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), ALBEDO)); }
	ALPHA = clamp(cover, 0.0, 1.0);
	METALLIC = 0.55;
	ROUGHNESS = 0.5;
	// CLOUD_FRAGMENT cloud_sun(wp)
}
"""


const NETTING_SHADER := """
shader_type spatial;
render_mode cull_disabled;
// the garnish's four colours (Camo.NETS): the ground, then the blotches printed over it
instance uniform vec4 tint : source_color = vec4(0.3, 0.34, 0.2, 1.0);
instance uniform vec4 net_b : source_color, instance_index(4) = vec4(0.2, 0.24, 0.15, 1.0);
instance uniform vec4 net_c : source_color, instance_index(5) = vec4(0.3, 0.25, 0.17, 1.0);
instance uniform vec4 net_d : source_color, instance_index(6) = vec4(0.1, 0.1, 0.09, 1.0);
uniform float sag = 0.45;  // a flat net slung between poles sags in the middle
uniform float uv_m = 7.2;  // metres the net's UV runs 0..1 across, along its surface
global uniform float snow_cover;  // (see SURFACE_SHADER)
// CLOUD_SHADOW
varying vec3 wp;
float h12(vec2 p) { vec3 p3 = fract(vec3(p.xyx) * 0.1031); p3 += dot(p3, p3.yzx + 33.33); return fract((p3.x + p3.y) * p3.z); }
float vn(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h12(i), h12(i + vec2(1.0, 0.0)), f.x), mix(h12(i + vec2(0.0, 1.0)), h12(i + vec2(1.0, 1.0)), f.x), f.y);
}
void vertex() {
	vec2 u = UV * 2.0 - 1.0;
	VERTEX.y -= (1.0 - u.x * u.x) * (1.0 - u.y * u.y) * sag;
	VERTEX.y += sin(VERTEX.x * 0.9 + TIME * 0.7) * 0.03;
	// a net is never drawn tight: it hangs in lumps and folds where the
	// garnish bunches up on the cord
	vec2 m = UV * uv_m;
	VERTEX.y += (vn(m * 0.9 + 3.0) - 0.5) * 0.22 + (vn(m * 2.3 + 11.0) - 0.5) * 0.08;
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	// in metres along the net itself, so the garnish keeps its size where
	// the net hangs down the sides
	vec2 p = UV * uv_m;
	vec2 u = UV * 2.0 - 1.0;
	float edge = max(abs(u.x), abs(u.y));
	// The garnish: a sheet cut into leaves about 12 cm across that lift
	// and overlap, every one turned its own way, tied to a diamond cord
	// mesh. Each leaf is the nearest of a jittered scatter of points, so
	// they come out irregular, not in rows; it frays out at the edge.
	vec2 g = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * p / 0.1;
	// (pushed about, so the leaves' edges curve rather than run straight)
	g += vec2(vn(g * 0.8 + 3.1), vn(g * 0.8 + 17.3)) * 0.55 + vec2(vn(g * 2.1 + 5.5), vn(g * 2.1 + 9.1)) * 0.2;
	vec2 base = floor(g);
	vec2 cell = base;
	vec2 f = vec2(0.0);
	float d1 = 8.0;
	float d2 = 8.0;
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 c = base + vec2(float(x), float(y));
			vec2 o = c + 0.5 + (vec2(h12(c + 3.3), h12(c + 9.9)) - 0.5) * 0.8 - g;
			float d = dot(o, o);
			if (d < d1) { d2 = d1; d1 = d; cell = c; f = -o; } else if (d < d2) { d2 = d; }
		}
	}
	// how far inside its leaf this point is: 0 on the line where it meets
	// the next one
	float inside = sqrt(d2) - sqrt(d1);
	float r1 = h12(cell);
	float r2 = h12(cell + 7.1);
	float r3 = h12(cell + 13.7);
	float r4 = h12(cell + 21.3);
	float a = r1 * 6.2832;
	vec2 dir = vec2(cos(a), sin(a));
	vec2 l = vec2(dot(f, dir), dot(f, vec2(-dir.y, dir.x)));
	float thick = vn(p * 0.8) * 0.55 + vn(p * 2.6 + 5.0) * 0.45 - smoothstep(0.8, 1.0, edge) * 0.4;
	float thin = 1.0 - smoothstep(0.35, 0.7, thick);
	// a slit down the middle of some leaves, pointed at both ends, opened
	// wider where the garnish is thin
	float len = 0.22 + 0.2 * r2;
	float t = clamp(l.x / len, -1.0, 1.0);
	float wid = (0.025 + 0.08 * r3 * (0.5 + thin)) * (1.0 - t * t);
	float cut = step(abs(l.y), wid) * step(abs(l.x), len) * step(r4, 0.3 + 0.4 * thin);
	// leaves smaller than a few pixels: their cuts would only shimmer, so
	// they close up
	vec2 gw = fwidth(g);
	float near = smoothstep(0.45, 0.18, max(gw.x, gw.y));
	// whole gaps only where it frays out at the hem
	float garnish = (1.0 - cut * near) * step(0.3 * smoothstep(0.7, 0.95, edge), thick);
	vec2 weave = vec2(p.x + p.y, p.x - p.y) * 7.0;
	vec2 cord_distance = abs(fract(weave) - 0.5);
	float cord = (1.0 - smoothstep(0.015, 0.03, min(cord_distance.x, cord_distance.y))) * near;
	// through most slits there's another layer of garnish, deep in shadow
	float under = step(0.4, h12(cell + 5.7)) * step(edge, 0.85) * cut;
	if (max(max(garnish, cord), under) < 0.5) discard;
	// printed in big blotches like a uniform: the ground colour, a second
	// shade, a third, and a few near-black. A whole leaf is one colour, so
	// the blotches' edges are ragged leaf by leaf.
	vec2 pc = mat2(vec2(0.8, -0.6), vec2(0.6, 0.8)) * ((g - f) * 0.1);
	vec2 bp = mix(p, pc, near);
	float b1 = vn(bp * 0.55 + 3.0) * 0.7 + vn(bp * 1.7 + 11.0) * 0.3;
	float b2 = vn(bp * 0.62 + 17.0) * 0.7 + vn(bp * 1.9 + 3.0) * 0.3;
	float b3 = vn(bp * 0.9 + 31.0) * 0.7 + vn(bp * 2.3 + 23.0) * 0.3;
	vec3 c = tint.rgb;
	c = mix(c, net_b.rgb, step(0.5, b1));
	c = mix(c, net_c.rgb, step(0.57, b2));
	c = mix(c, net_d.rgb, step(0.66, b3));
	// each leaf faded and catching the light its own way, curling so one
	// side is lit and the other in shadow, and darker where it tucks under
	// the next leaf
	float curl = clamp(dot(f, dir) / 0.45, -1.0, 1.0);
	float dome = smoothstep(0.0, 0.35, inside);
	c *= mix(1.0, (0.86 + 0.22 * r3 + curl * 0.1) * (0.9 + 0.12 * dome), near);
	// the leaves overlap like scales, each one casting a thin shadow on the
	// one below it (down the net, away from the light) and not on the rest
	float below = smoothstep(-0.05, 0.15, dot(normalize(f + 1e-4), vec2(0.6, 0.8)));
	c *= mix(1.0, mix(0.6, 1.0, smoothstep(0.0, 0.07, inside)), near * below * step(0.35, r2));
	c = mix(tint.rgb * 0.35, c, garnish);
	c = mix(c, c * 0.3, under * (1.0 - garnish));
	// snow caught in the net lies in the sag and on the leaves, in drifts
	float snowed = 0.0;
	if (snow_cover > 0.0) {
		float lumps = vn(p * 1.9) * 0.55 + vn(p * 5.3) * 0.45;
		snowed = smoothstep(0.0, 0.3, vn(p * 0.9 + 3.0) * 0.6 + lumps * 0.5 - 0.45 - (1.0 - snow_cover) * 1.4) * 0.85 * garnish;
		vec3 snow = vec3(0.78, 0.81, 0.86);
		if (OUTPUT_IS_SRGB) { snow = pow(snow, vec3(1.0 / 2.2)); }
		c = mix(c, snow, snowed);
	}
	ALBEDO = c;
	ROUGHNESS = 0.95;
	BACKLIGHT = c * 0.45 * (1.0 - snowed);
	// the leaves curl off the cord: each one's own slant
	vec3 tilt = (vec3(r2 - 0.5, 0.0, r3 - 0.5) * 0.8 + vec3(dir.x, 0.0, dir.y) * curl * 0.25) * garnish * near;
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(tilt, 0.0)).xyz);
	// CLOUD_FRAGMENT cloud_sun(wp)
}
"""
