class_name Mats
extends RefCounted
## Procedural surface materials: one uber-shader with a pattern switch
## (brick, plaster, concrete, sandbags, wood, camouflage, worn paint, ...).
## Patterns are evaluated in world space (or object space for things that
## move) and get bump-mapped relief, grime near the ground and per-object
## variation. Per-instance tint comes from an instance uniform.

const AERIAL_ASPHALT_01_COLOR := preload("res://assets/town/aerial_asphalt_01_color.jpg")
const BRICK_WALL_001_COLOR := preload("res://assets/town/brick_wall_001_color.jpg")
const CONCRETE_FLOOR_01_COLOR := preload("res://assets/town/concrete_floor_01_color.jpg")
const CONCRETE_FLOOR_01_SURFACE := preload("res://assets/town/concrete_floor_01_surface.png")
const CONCRETE_PAVEMENT_COLOR := preload("res://assets/town/concrete_pavement_color.jpg")
const CONCRETE_PAVEMENT_SURFACE := preload("res://assets/town/concrete_pavement_surface.png")
const ROAD_DAMAGED_CLEAN_COLOR := preload("res://assets/town/road_damaged_clean_color.jpg")
const ROAD_DAMAGED_CLEAN_SURFACE := preload("res://assets/town/road_damaged_clean_surface.png")
const TREE_BARK_03_COLOR := preload("res://assets/town/tree_bark_03_color.jpg")
const TREE_BARK_03_SURFACE := preload("res://assets/town/tree_bark_03_surface.png")
const WEATHERED_PLANKS_COLOR := preload("res://assets/town/weathered_planks_color.jpg")
const WEATHERED_PLANKS_SURFACE := preload("res://assets/town/weathered_planks_surface.png")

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
static var ASPHALT_SHADER: String = preload("res://scripts/shaders/mats/asphalt.gdshaderinc").code

# The rain as it falls on things, shared by the ground, the roads and every
# surface here (after Lagarde, "Water drop 2a/2b: dynamic rain and its effects",
# 2012-13): rings running out where drops land in standing water, crowns of
# spray where they strike what stands in the rain, and water running down walls
# and hulls in rivulets. Each is drawn from cells laid out in the world, one
# drop to a cell each period at a spot of its own, kept clear of the cell's
# edges, so a pixel only ever looks at its own cell. Everything fades out as it
# shrinks under a pixel: from the command camera's height none of it is fine
# enough to draw, and a pattern finer than its pixels would crawl and shimmer.
static var RAIN_DROPS: String = preload("res://scripts/shaders/mats/rain_drops.gdshaderinc").code

# What keeps the rain off (RainCover): the roofs over each 4 m square of the
# map, and each roof's own lines. Rain falls near enough straight down, so
# under a roof it reaches only what stands out past the eaves; what it does
# reach is the foot of an outside wall, splashed back from the ground.
static var RAIN_COVER: String = preload("res://scripts/shaders/mats/rain_cover.gdshaderinc").code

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
	for k: Variant in keys:
		key += "|%s=%s" % [k, vals[k]]
	var w: WeakRef = _derived.get(key)
	var d: ShaderMaterial = w.get_ref() if w else null
	if d == null:
		d = base.duplicate() as ShaderMaterial
		for k: Variant in keys:
			d.set_shader_parameter(k, vals[k])
		d.set_meta(&"inst_base", base)
		_derived[key] = weakref(d)
		# a copy lives as long as something draws with it (smoke seeds and
		# splash times are new every time): forget the ones nothing uses
		if _derived.size() > _prune_at:
			for k2: Variant in _derived.keys():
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
	for w: Variant in _derived.values():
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
	if finish in ["camo_tank", "camo_tank_rebel", "camo_ru", "abrams_olive", "abrams_sand", "abrams_scorched"]:
		m.set_shader_parameter("worn_armour", true)
		m.set_shader_parameter("wear_tex", load("res://assets/vehicles/steel-wear.jpg"))
	if finish.begins_with("abrams_"):
		m.set_shader_parameter("armour_field", load("res://assets/vehicles/abrams-weathering.png"))
	var p := _preset(kind)
	if p.get("interior_rooms", false) and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		m.set_shader_parameter("room_atlas", load(WindowRooms.ATLAS))
	for k: Variant in p:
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
		for m: Variant in [paving(kind), get_mat(kind)]:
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
		for w: Variant in _derived.values():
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
	for v: Variant in _vc_cache.values():
		if v.get_shader_parameter("crater_cut") == true:
			mats.append(v)
	for m: Variant in mats:
		set_shared(m, &"ground_wear", wear)


static func set_ground_maps(crater: Texture2DArray, trench: Texture2D) -> void:
	if crater:
		_crater_tex = crater
	if trench:
		_trench_tex = trench
	var mats: Array = _cache.values() + _paving.values()
	for v: Variant in _vc_cache.values():
		if v.shader == shader() or v.get_shader_parameter("crater_cut") == true:
			mats.append(v)
	for m: Variant in mats:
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
	mark("collected")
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
		for key: Variant in groups:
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
			pack(am2, arrays2, lods2)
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
		if not casters2.is_empty() and casters2.size() == _casting(groups):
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
			# (made here and only filled on the worker: a new mesh takes a
			# slot in the renderer's list of meshes, which on the dummy
			# renderer the tests use isn't safe from two threads at once)
			_am = ArrayMesh.new()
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
		_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays, [], _lods, _flags)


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
	mark("emit group")
	var am := ArrayMesh.new()
	var lods := _lods_of(arrays, g)
	pack(am, arrays, lods)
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


## `arrays` (and their levels of detail) packed into `am` for the renderer.
## A big mesh built in slices (SlicedBuild) is packed with the main thread let
## go, its slice over: the packing reads nothing shared, and on the MacBook a
## barricade's was a 33 ms frame. Only where meshes may be made off the main
## thread at all (async_meshes: not the dummy renderer, nor the browser).
const PACK_APART := 2048  # corners, below which packing is too quick to bother


## `work` done with the main thread let go, when it's done in a slice (on
## the slice's thread, where meshes may be made off the main thread): for
## a wait on the renderer that touches nothing the main thread may change.
static func apart(work: Callable) -> Variant:
	var s: Object = slicer if slicer_tid != 0 and async_meshes and OS.get_thread_caller_id() == slicer_tid else null
	if s == null or not s.has_method(&"let_go"):
		return work.call()
	s.call(&"let_go")
	var out: Variant = work.call()
	s.call(&"take_back")
	return out


static func pack(am: ArrayMesh, arrays: Array, lods: Dictionary, flags := 0) -> void:
	var s: Object = slicer if slicer_tid != 0 and async_meshes and OS.get_thread_caller_id() == slicer_tid else null
	if s == null or not s.has_method(&"let_go") or (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() < PACK_APART:
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
		return
	s.call(&"let_go")
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], lods, flags)
	s.call(&"take_back")


## A group's levels of detail onto its arrays, made here and now (the main
## thread: the iota grown first).
static func _lods_of(arrays: Array, g: Dictionary) -> Dictionary:
	var parts: Array = g.get("lod", [])
	if parts.is_empty():
		return {}
	var count := (g.v as PackedVector3Array).size()
	_grow_iota(count)
	mark("iota")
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
	for key: Variant in groups:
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
	for key: Variant in keys:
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
	pack(am, arrays, lods, Mesh.ARRAY_FLAG_USE_DYNAMIC_UPDATE if dynamic else 0)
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
## The same for a distant mesh's shadow (attach_distance_lod): from 100 m
## out a cascade's texel is wider than the detail its first levels keep.
const DISTANT_SHADOW_LOD_BIAS := 0.1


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
	for v: Variant in victims:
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
	var casts := false
	for original: MeshInstance3D in originals:
		original.visibility_range_end = distance
		original.visibility_range_end_margin = LOD_FADE
		original.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		if shadow_of(original) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			casts = true
	root.add_child(coarse)
	if casts:
		# Its shadow from the same mesh, shadows only, stepping down its levels
		# of detail sooner (as a shadow proxy does): cast by the distant mesh
		# itself, a vehicle 100 to 600 m off drew its finest level, some ten
		# thousand triangles, into each cascade, when a few hundred cast the
		# same shadow. Most vehicles in a battle are that far off.
		var shade := shadow_proxy_of(mesh)
		shade.name = &"DistantShadow"
		shade.lod_bias = DISTANT_SHADOW_LOD_BIAS
		shade.visibility_range_begin = distance
		shade.visibility_range_begin_margin = LOD_FADE
		root.add_child(shade)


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
	# (its mesh made here and only filled on the worker, as MeshJob's)
	return {"key": key, "importer": importer, "task": WorkerThreadPool.add_task(_make_distant_mesh.bind(arrays, importer, distant_material(), unit_normals, ArrayMesh.new()), false, "distant mesh")}


## _make_distant, and its mesh made there too (the importer keeps it, so
## bake_result only picks it up): made on the main thread, a tank's was 4-6 ms.
static func _make_distant_mesh(arrays: Array, importer: ImporterMesh, material: ShaderMaterial, unit_normals: bool, into: ArrayMesh) -> void:
	_make_distant(arrays, importer, material, unit_normals)
	importer.get_mesh(into)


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
	mark("arrays")
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: Variant = arr[Mesh.ARRAY_COLOR]
	var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
	var hasuv: bool = uv != null and (uv as PackedVector2Array).size() == v.size()
	var hasc: bool = c != null and (c as PackedColorArray).size() == v.size()
	var idx: Variant = arr[Mesh.ARRAY_INDEX]
	var lod: Variant = null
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
				if k & 4095 == 4095:
					breathe()  # (a big part, first merged in a slice: SlicedBuild)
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
			if k & 4095 == 4095:
				breathe()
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
	mark("lod index")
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


## The meshes of `pieces` ([mesh, Transform3D] each: one-surface triangle
## lists, unindexed, made in script) joined into one, as SurfaceTool's
## append_from and commit() join them, but from the arrays they keep
## (keep_arrays) rather than read back from the renderer. A read-back waits
## for the render thread: on a graphics card already behind (the MacBook) a
## few of them were a 75-120 ms frame each time a tractor came into view.
## A piece that kept none is read back as before.
static func joined(pieces: Array) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var with_uv := false
	for piece: Array in pieces:
		var mesh: Mesh = piece[0]
		if mesh.get_surface_count() == 0:
			continue
		var src: Array = mesh.get_meta(&"src") if mesh.has_meta(&"src") else _read_back(mesh)
		var xf: Transform3D = piece[1]
		var pv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		var pn: Variant = src[Mesh.ARRAY_NORMAL]
		var pu: Variant = src[Mesh.ARRAY_TEX_UV]
		if src[Mesh.ARRAY_INDEX] != null:
			var idx: PackedInt32Array = src[Mesh.ARRAY_INDEX]
			var flat := PackedVector3Array()
			var flat_n := PackedVector3Array()
			var flat_u := PackedVector2Array()
			for i in idx:
				flat.append(pv[i])
				if pn != null:
					flat_n.append((pn as PackedVector3Array)[i])
				if pu != null:
					flat_u.append((pu as PackedVector2Array)[i])
			pv = flat
			if pn != null:
				pn = flat_n
			if pu != null:
				pu = flat_u
		var from := vs.size()
		vs.append_array(xf * pv)
		if pn != null:
			for n in (pn as PackedVector3Array):
				ns.append(xf.basis * n)
		else:
			ns.resize(vs.size())
		if pu != null:
			if not with_uv:
				uvs.resize(from)
				with_uv = true
			uvs.append_array(pu as PackedVector2Array)
		elif with_uv:
			uvs.resize(vs.size())
	if vs.is_empty():
		return ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	if with_uv:
		uvs.resize(vs.size())
		arrays[Mesh.ARRAY_TEX_UV] = uvs
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	keep_arrays(out, arrays)
	return out


static func _read_back(mesh: Mesh) -> Array:
	readbacks += 1
	if _readback_debug:
		_note_readback(mesh, 0)
	return mesh.surface_get_arrays(0)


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


## A primitive mesh's arrays as the renderer gives them back, worked out
## here: PrimitiveMesh makes them on the CPU (get_mesh_arrays), and the
## renderer keeps normals and tangents octahedron-packed in 16 bits a channel,
## so they're packed and unpacked here the same way. Reading them back waited
## on the render thread: on the MacBook, a frame behind, up to a frame each
## time a new shape first went into a model.
static func stored_arrays(pm: PrimitiveMesh) -> Array:
	# (get_mesh_arrays is the renderer's copy, read back: it waits for the
	# render thread, up to a frame on the MacBook. A slice lets the main
	# thread go on meanwhile, as packing does: see apart)
	var arrays: Array = apart(pm.get_mesh_arrays)
	if arrays.size() != Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_VERTEX] == null:
		readbacks += 1
		return pm.surface_get_arrays(0)
	if arrays[Mesh.ARRAY_NORMAL] != null:
		var ns: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		for i in ns.size():
			# (a primitive's normals come back rounded to the 16-bit step, not
			# truncated as an ArrayMesh's do: stored_normal)
			var e := ns[i].octahedron_encode() * 65535.0
			ns[i] = Vector3.octahedron_decode(Vector2(roundi(clampf(e.x, 0.0, 65535.0)) / 65535.0, roundi(clampf(e.y, 0.0, 65535.0)) / 65535.0))
		arrays[Mesh.ARRAY_NORMAL] = ns
	if arrays[Mesh.ARRAY_TANGENT] != null:
		var ts: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT]
		for i in range(0, ts.size(), 4):
			var t := stored_tangent(Vector3(ts[i], ts[i + 1], ts[i + 2]), ts[i + 3])
			ts[i] = t.x
			ts[i + 1] = t.y
			ts[i + 2] = t.z
			ts[i + 3] = t.w
		arrays[Mesh.ARRAY_TANGENT] = ts
	return arrays


## A primitive's tangent (and its sign) as the renderer stores it and gives
## it back: as Vector3.octahedron_tangent_encode packs it, 16 bits a
## channel (the first rounded, the second, which carries the sign, truncated:
## that's what reads back, checked against every primitive's in
## tests/unit/primitive_arrays.gd).
static func stored_tangent(t: Vector3, sign_w: float) -> Vector4:
	var e := t.octahedron_encode()
	e.y = maxf(e.y, 1.0 / 32767.0) * 0.5 + 0.5
	if sign_w < 0.0:
		e.y = 1.0 - e.y
	e *= 65535.0
	var ex := 0 if is_nan(e.x) else roundi(clampf(e.x, 0.0, 65535.0))
	var ey := 0 if is_nan(e.y) else int(clampf(e.y, 0.0, 65535.0))
	var oy := ey / 65535.0 * 2.0 - 1.0
	var d := Vector3.octahedron_decode(Vector2(ex / 65535.0, absf(oy)))
	return Vector4(d.x, d.y, d.z, 1.0 if oy >= 0.0 else -1.0)


## A plain box's arrays as the renderer gives them back: the unit box's,
## read back once, its corners scaled. Plain boxes come in thousands of sizes
## (BuildingKit.plain), each read back from the graphics card when merged,
## half a millisecond apiece with the frame waiting on it: five seconds of
## laying out a battlefield.
static var _unit_box: Array = []


static func _box_arrays(size: Vector3) -> Array:
	if _unit_box.is_empty():
		var unit := BoxMesh.new()
		_unit_box = stored_arrays(unit)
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
		unit = stored_arrays(u)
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
		unit = stored_arrays(u)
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
		unit = stored_arrays(u)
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
		unit = stored_arrays(u)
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
	if si == 0 and mesh is PrimitiveMesh and not mesh.has_meta(&"src"):
		return stored_arrays(mesh as PrimitiveMesh)
	if si != 0 or not mesh.has_meta(&"src"):
		readbacks += 1
		if _readback_debug:
			_note_readback(mesh, si)
		return mesh.surface_get_arrays(si)
	var src: Array = mesh.get_meta(&"src")
	var out := src.duplicate()
	if mesh.has_meta(&"stored"):
		mesh.remove_meta(&"src")  # (flattened once, and kept: see _flat)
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
			if i & 2047 == 2047:
				breathe()  # (a big part first merged in a slice: SlicedBuild)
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
			if i & 2047 == 2047:
				breathe()
		out[Mesh.ARRAY_COLOR] = pc
	# (flattened once, and kept: see _flat; let go of only now, as the main
	# thread may merge the same part while a slice hands back above)
	mesh.remove_meta(&"src")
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
				var m0 := mi.material_override if mi.material_override else mi.get_active_material(si0)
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
		mark("flat")
		var verts: PackedVector3Array = fa[0]
		# its lighter versions, or a crown's cards to thin (see LOD_LADDER)
		var lod: Variant = fa[4] if fa.size() > 4 else null
		if lod == null and sm.get_shader_parameter("leaf_cards") == true:
			if fa.size() < 6:
				fa.resize(6)
				var cards := _card_chain(verts)
				fa[5] = [[0, verts.size(), cards, 1.0]] if not cards.is_empty() else []
			lod = fa[5]
		mark("cards")
		if lod == null and sm.shader == shader():
			lod = _small_part(mesh, cx, verts.size())
			mark("small part")
			if lod != null:
				_add_lod(g, lod, (g.v as PackedVector3Array).size(), 1.0)
				lod = null
				mark("added lod")
		if lod != null:
			var bs := cx.basis.get_scale().abs()
			_add_lod(g, lod, (g.v as PackedVector3Array).size(), maxf(bs.x, maxf(bs.y, bs.z)))
		mark("lod")
		g.v.append_array(cx * verts)
		g.n.append_array(nb * (fa[1] as PackedVector3Array))
		mark("v n")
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
				var kp: Variant = sm.get_shader_parameter("vcolor_k")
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
		mark("appended")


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


## FL_DEBUG_SLOW_BUILD: a waypoint inside a slice, so a slice that overran
## (SlicedBuild's SLICE GAP) says which stretch of it took the time.
static func mark(tag: String) -> void:
	if slicer_tid == 0 or not SlicedBuild._debug_gaps or OS.get_thread_caller_id() != slicer_tid:
		return
	var s: Object = slicer
	if s != null and s.has_method(&"mark"):
		s.call(&"mark", tag)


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
		Mats.mark("baked")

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
			return {"plaster_loss": 0.04 if kind == "ruin_plaster" else 0.0, "masonry": 1.0, "salts": 1.0, "patches": 0.0 if kind == "ruin_plaster" else 1.0, "photo_color": preload("res://assets/town/plastered_wall_color.jpg"), "photo_surface": preload("res://assets/town/plastered_wall_surface.png"), "brick_photo": true, "stone_texture": BRICK_WALL_001_COLOR, "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "pattern": PLASTER, "col_a": Color(0.74, 0.69, 0.6), "col_b": Color(0.6, 0.57, 0.5), "col_c": COMMON_BRICK, "col_d": Color(0.45, 0.42, 0.37), "rough": 0.92, "bump": 1.2, "grime": 0.7}
		"ruin_brick", "ruin_brick_z":
			# a ruin's broken brick (Structure._ruin_crown), laid on the brick
			# wall's photograph's joints: its beds and broken ends drawn from
			# the photograph's own bricks (a wall along the world's z, _z)
			var rb := _preset("brick")
			rb["top_dust"] = 1.0
			rb["bed_axis"] = 1 if kind == "ruin_brick_z" else 0
			return rb
		"brick":
			return {"masonry": 0.9, "salts": 0.8, "pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("brick_wall_001"), "col_a": Color(0.56, 0.3, 0.21), "col_b": Color(0.62, 0.58, 0.52), "col_c": Color(0.42, 0.24, 0.17), "rough": 0.9, "bump": 0.0, "grime": 0.6, "scale": 1.0, "weathering": 0.5, "photo_color": BRICK_WALL_001_COLOR, "photo_surface": preload("res://assets/town/brick_wall_001_surface.png")}
		"concrete":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.52, 0.51, 0.48), "col_b": Color(0.36, 0.35, 0.32), "rough": 0.9, "bump": 0.0, "grime": 0.8, "scale": 0.5, "weathering": 0.5, "photo_color": CONCRETE_FLOOR_01_COLOR, "photo_surface": CONCRETE_FLOOR_01_SURFACE}
		"asphalt":
			return {"street_detail": ROAD_DAMAGED_CLEAN_COLOR, "pattern": ASPHALT, "col_a": Color(1, 1, 1), "rough": 0.88, "bump": 0.0, "grime": 0.0, "photo_color": AERIAL_ASPHALT_01_COLOR, "photo_surface": ROAD_DAMAGED_CLEAN_SURFACE}
		"turf":
			return {"pattern": TURF, "col_a": Color(1, 1, 1), "rough": 0.98, "bump": 0.0, "grime": 0.0, "scale": 0.5, "photo_color": preload("res://assets/town/leafy_grass_color.jpg"), "photo_surface": preload("res://assets/town/leafy_grass_surface.png")}
		"pavement":
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.555556, "photo_color": CONCRETE_PAVEMENT_COLOR, "photo_surface": CONCRETE_PAVEMENT_SURFACE}
		"square_paving":
			# The square: the same concrete in a larger slab, 0.9 by 0.45 m.
			return {"pattern": PAVEMENT, "col_a": Color(0.52, 0.51, 0.48), "rough": 0.93, "bump": 0.0, "grime": 0.0, "scale": 0.37037, "photo_color": CONCRETE_PAVEMENT_COLOR, "photo_surface": CONCRETE_PAVEMENT_SURFACE}
		"road_paint":
			# Markings on the road: a thin film over the asphalt, worn by traffic.
			return {"street_detail": ROAD_DAMAGED_CLEAN_COLOR, "pattern": ROAD_PAINT, "col_a": Color(0.82, 0.82, 0.79), "rough": 0.6, "bump": 0.0, "grime": 0.0, "photo_color": AERIAL_ASPHALT_01_COLOR, "photo_surface": ROAD_DAMAGED_CLEAN_SURFACE}
		"oil":
			# Oil soaked into the road under parked cars (Decor "bays"): its
			# merged mesh's vertex alpha is how thick, from the drip's heart to
			# its rim; the road's own grain shows through it (Mats.paving).
			return {"street_detail": ROAD_DAMAGED_CLEAN_COLOR, "pattern": OIL, "col_a": Color(0.035, 0.032, 0.028), "col_b": Color(0.11, 0.095, 0.075), "rough": 0.45, "bump": 0.0, "grime": 0.0, "use_vcolor": true, "photo_color": AERIAL_ASPHALT_01_COLOR, "photo_surface": ROAD_DAMAGED_CLEAN_SURFACE}
		"tactile":
			# Blister paving behind a dropped kerb: cast concrete slabs studded
			# with domes (the pattern draws them; Decor "tactile" lays the slabs).
			return {"pattern": TACTILE, "col_a": Color(0.6, 0.53, 0.4), "rough": 0.86, "bump": 0.35, "grime": 0.0}
		"curbstone":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.47, 0.465, 0.45), "col_b": Color(0.52, 0.51, 0.48), "rough": 0.94, "bump": 0.0, "grime": 0.0, "pitting": 0.1, "seams": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": CONCRETE_FLOOR_01_COLOR, "photo_surface": CONCRETE_FLOOR_01_SURFACE}
		"concrete_floor":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.42, 0.41, 0.38), "col_b": Color(0.3, 0.28, 0.25), "rough": 0.9, "bump": 0.0, "grime": 0.0, "scale": 0.5, "weathering": 0.5, "photo_color": CONCRETE_FLOOR_01_COLOR, "photo_surface": CONCRETE_FLOOR_01_SURFACE}
		"sandbag":
			return {"pattern": SANDBAG, "col_a": Color(0.62, 0.55, 0.39), "col_b": Color(0.45, 0.39, 0.26), "rough": 0.95, "bump": 2.2, "grime": 0.6}
		"wood":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.37, 0.23), "col_b": Color(0.34, 0.24, 0.14), "rough": 0.85, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": WEATHERED_PLANKS_COLOR, "photo_surface": WEATHERED_PLANKS_SURFACE}
		"wood_dark":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.33, 0.25, 0.17), "col_b": Color(0.22, 0.16, 0.1), "rough": 0.88, "bump": 0.0, "grime": 0.5, "scale": 0.5, "weathering": 0.5, "photo_color": WEATHERED_PLANKS_COLOR, "photo_surface": WEATHERED_PLANKS_SURFACE}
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
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "col_a": Color(0.52, 0.5, 0.47), "rough": 0.95, "bump": 0.0, "grime": 0.0, "scale": 0.5, "local_space": true, "weathering": 1.0, "photo_color": CONCRETE_FLOOR_01_COLOR, "photo_surface": CONCRETE_FLOOR_01_SURFACE}
		"felt":
			# a flat roof's mineral felt: dull granules too fine to see from a
			# few metres, the faint mottling of a membrane laid in rolls and
			# weathered unevenly, no aggregate flecks, no joints
			return {"pattern": CONCRETE, "col_a": Color(0.34, 0.35, 0.33), "col_b": Color(0.24, 0.25, 0.23), "rough": 0.97, "bump": 0.7, "grime": 0.4, "pitting": 0.0, "seams": 0.0, "scale": 2.2}
		"fence_wood", "fence_rail":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.5, 0.43, 0.33), "rough": 0.94, "bump": 0.0, "grime": 0.0, "scale": 0.5, "grain_horizontal": kind == "fence_rail", "weathering": 0.5, "photo_color": WEATHERED_PLANKS_COLOR, "photo_surface": WEATHERED_PLANKS_SURFACE}
		"fence_painted":
			# boards under paint gone chalky and thin: the grain shows through
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("weathered_planks"), "col_a": Color(0.8, 0.79, 0.74), "rough": 0.78, "bump": 0.0, "grime": 0.7, "scale": 0.5, "weathering": 0.55, "photo_color": WEATHERED_PLANKS_COLOR, "photo_surface": WEATHERED_PLANKS_SURFACE}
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
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.05, 0.045, 0.04), "rough": 0.97, "matte": 0.97, "bump": 0.0, "grime": 0.0, "scale": 3.2, "weathering": 0.3, "photo_color": TREE_BARK_03_COLOR, "photo_surface": TREE_BARK_03_SURFACE}
		"bark":
			return {"pattern": WEATHERED_PHOTO, "photo_mean": PHOTO_MEAN.get_meta("tree_bark_03"), "col_a": Color(0.32, 0.25, 0.18), "col_b": Color(0.18, 0.14, 0.1), "rough": 0.95, "bump": 0.0, "grime": 0.2, "scale": 0.65, "weathering": 0.5, "photo_color": TREE_BARK_03_COLOR, "photo_surface": TREE_BARK_03_SURFACE}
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
			return {"pattern": PAD_CONCRETE, "photo_mean": PHOTO_MEAN.get_meta("concrete_floor_01"), "photo_color": CONCRETE_FLOOR_01_COLOR, "col_a": Color(0.39, 0.37, 0.33), "col_b": Color(0.72, 0.7, 0.62), "col_c": Color(0.45, 0.43, 0.39), "col_d": Color(0.6, 0.53, 0.43), "rough": 0.92, "bump": 0.8, "grime": 0.0, "local_space": true}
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
		"camo_ru":
			# the Russian Army's protective green (4BO): one flat colour from
			# the factory, the mottling only fading and touch-up paint
			return {"pattern": CAMO, "col_a": Color(0.25, 0.3, 0.18), "col_b": Color(0.24, 0.29, 0.175), "col_c": Color(0.26, 0.305, 0.185), "col_d": Color(0.23, 0.275, 0.165), "scale": 0.7, "rough": 0.7, "metal": 0.22, "bump": 0.6, "grime": 0.9, "local_space": true}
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
static var MAN_LIFT_UNIFORMS: String = preload("res://scripts/shaders/mats/man_lift_uniforms.gdshaderinc").code
static var MAN_LIFT_GLSL: String = preload("res://scripts/shaders/mats/man_lift.gdshaderinc").code


## Far off, a soldier is his colours (see _bake_groups).
static var DISTANT_SHADER: String = preload("res://scripts/shaders/mats/distant.gdshaderinc").code


## The eight thaws nearest the camera (Mats.set_melt), as everything drawn
## with the surface shader and the roofs' snow (SnowRoof) read them:
## surface_thaw(p, rag) is how far the snow at `p` has melted, as snow_melted.
static var THAW_GLSL: String = preload("res://scripts/shaders/mats/thaw.gdshaderinc").code

## The thaws of snow round fires and idling engines (SnowMelt), as the ground,
## the roads and the paving read them: snow_melted(p, rag) is how far the snow
## at `p` has melted, 0 (lying) to 1 (bare), its edge broken up by `rag`. A thaw
## is bare across its core (the fire's own size) and out from it, and softest
## at its rim.
static var MELT_GLSL: String = preload("res://scripts/shaders/mats/melt.gdshaderinc").code


static var SURFACE_SHADER: String = preload("res://scripts/shaders/mats/surface_head.gdshaderinc").code + THAW_GLSL + preload("res://scripts/shaders/mats/surface_body.gdshaderinc").code + UnitShade.GLSL + preload("res://scripts/shaders/mats/surface_tail.gdshaderinc").code


static var FOLIAGE_SHADER: String = preload("res://scripts/shaders/mats/foliage.gdshaderinc").code


static var WIRE_MESH_SHADER: String = preload("res://scripts/shaders/mats/wire_mesh.gdshaderinc").code


static var NETTING_SHADER: String = preload("res://scripts/shaders/mats/netting.gdshaderinc").code
