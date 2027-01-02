class_name Mats
extends RefCounted
## Procedural surface materials: one uber-shader with a pattern switch
## (brick, plaster, concrete, sandbags, wood, camouflage, worn paint, ...).
## Patterns are evaluated in world space (or object space for things that
## move) and get bump-mapped relief, grime near the ground and per-object
## variation. Per-instance tint comes from an instance uniform.

## The paving the rain soaks (set_street_wet): the road's, and the stone
## people walk on beside it.
const STREET_WET: Array[String] = ["asphalt", "road_paint", "oil", "pavement", "square_paving", "curbstone", "tactile"]

## The patterns that read where on the street they are (Decor.STREET_MARK).
const STREET_MARKED := [MaterialPresets.ASPHALT, MaterialPresets.ROAD_PAINT, MaterialPresets.SCANNED]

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
	var surface: String = with_man_lift(SURFACE_SHADER.replace("// CAMO_PRINT", Camo.GLSL), false)
	# (MATS_LEAN: the world position and a vehicle's normal frame worked out in
	# the pixels, not handed on from every corner: each number a corner hands on
	# costs a tile GPU a write per corner, 0.4 ms of an M4 Pro's frame over a
	# town for these twelve. FL_MATS_LEAN=0: handed on, to compare.)
	var lean := "" if OS.get_environment("FL_MATS_LEAN") == "0" else "#define MATS_LEAN\n"
	return lean + code(TerrainTexture.shader(surface.replace("// STREET_SURFACE", ASPHALT_SHADER).replace("// RAIN_DROPS", RAIN_DROPS + RAIN_COVER + WetLights.GLSL)))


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
## snow_k (VehicleSnow.tick, Structure.melt_snow).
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
			if m and (is_surface(m.shader) or m.has_meta(&"takes_snow")):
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
static var man_lift := 0.0 if OS.get_environment("FL_DEBUG_UNIT_VIEW") == "0" else 1.0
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
	if man_lift <= 0.0 or team < 0 or team >= MAN_KEYS.size():
		return Vector3(-1, -1, -1)
	var c := MAN_KEYS[team]
	return Vector3(c.r, c.g, c.b)


## kind: a preset name (see MaterialPresets.of). Returns a shared material.
static func get_mat(kind: String) -> ShaderMaterial:
	var key := kind + "#man%d" % for_team if for_man else kind
	if _cache.has(key):
		return _cache[key]
	var m := ShaderMaterial.new()
	m.resource_name = kind
	if for_man:
		m.set_shader_parameter("man_lift", maxf(man_lift, 0.001))
		m.set_shader_parameter("man_key", man_key(for_team))
	m.shader = shader()
	m.set_shader_parameter("noise_tex", noise_tex())
	var finish := kind.get_file().trim_prefix("cast_")
	if finish in ["camo_tank", "camo_tank_rebel", "camo_ru", "camo_gulf", "abrams_olive", "abrams_sand", "abrams_scorched"]:
		m.set_shader_parameter("worn_armour", true)
		m.set_shader_parameter("wear_tex", VehicleMaterials.image(VehicleMaterials.STEEL_WEAR))
	if finish.begins_with("abrams_"):
		m.set_shader_parameter("armour_field", VehicleMaterials.image(VehicleMaterials.ARMOUR_FIELD))
	var p := MaterialPresets.of(kind)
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
		# junction; paint above both; and all of it below the smoke, dust and
		# fire, at 0, which stand in front of the road: above them, a junction's
		# paint was drawn over every cloud that drifted across it)
		m.render_priority = -3 if kind == "asphalt" else -2
	elif kind == "oil":
		# a stain soaked into the road: drawn over the road and its paint, as
		# thick as the film the pattern leaves (none at its rim)
		var sh := Shader.new()
		sh.code = m.shader.code.replace("ALBEDO = col;", "ALBEDO = col; ALPHA = film;")
		m.shader = sh
		m.render_priority = -1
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
	var b: Color = MaterialPresets.of(kind).get("col_a", Color(0.6, 0.6, 0.6))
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
		material.set_shader_parameter("leaf_warmth", 0.35 if conifer else 1.0)
		# (only a fifth of a fir's card is needles: kept that sparse at every
		# distance, a far crown came down to a few dark specks)
		if conifer:
			material.set_shader_parameter("leaf_far_cut", 0.14)
		material.set_shader_parameter("leaf_texture", Pictures.of("res://assets/foliage/fir.png") if conifer else Pictures.of("res://assets/foliage/broadleaf.png"))
		_leaf_cards[conifer] = material
	return _leaf_cards[conifer]


static var _twigs: ShaderMaterial


## A spray of bare twigs on a card (Res.twig_spray): a tree or a bush out of leaf.
static func twigs() -> ShaderMaterial:
	if _twigs == null:
		_twigs = foliage().duplicate() as ShaderMaterial
		_twigs.set_shader_parameter("leaf_cards", true)
		_twigs.set_shader_parameter("leaf_tone", 1.0)
		_twigs.set_shader_parameter("leaf_warmth", 0.16)
		_twigs.set_shader_parameter("leaf_through", 0.12)
		_twigs.set_shader_parameter("leaf_hairs", true)
		_twigs.set_shader_parameter("leaf_texture", Pictures.of("res://assets/foliage/twigs.png"))
	return _twigs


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


static func bench_note(am: ArrayMesh, arrays: Array, lods: Dictionary) -> void:
	am.set_meta(&"bench_h", hash([int(am.get_meta(&"bench_h", 0)), arrays, lods]))


static func merge_static(root: Node3D, keep: Array = [], deep := true, remerge := false, single := false) -> void:
	var groups := {}
	var victims: Array = []
	collect(root, Transform3D.IDENTITY, groups, victims, keep, deep, remerge, single)
	mark("collected")
	_emit(root, groups, single)
	_free_parts(victims)


## On a mesh merged here: its corners are its triangles' in order (_flat).
const MERGED := &"merged"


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
			var arrays2 := _group_arrays(g2)
			if keep_flat:
				flat[am2.get_surface_count()] = _flat_of(g2)
			var lods2 := _lods_of(arrays2, g2)
			SharedCorners.share(arrays2, lods2)
			pack(am2, arrays2, lods2)
			if bench:
				bench_note(am2, arrays2, lods2)
			_remember_lods(am2, am2.get_surface_count() - 1, g2)
			am2.surface_set_material(am2.get_surface_count() - 1, g2.mat if uses_vcolor(g2.mat) else vc_variant(g2.mat))
			if int(g2.shadow) != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			breathe()
		am2.set_meta(MERGED, true)
		if keep_flat:
			am2.set_meta(&"flat", flat)
			am2.set_meta(&"flat_kept", true)
		var mi2 := MeshInstance3D.new()
		mi2.mesh = am2
		mi2.cast_shadow = shadow
		root.add_child(mi2)
		# (a surface that can't go into the shadow proxy needs the whole mesh
		# casting, so then it all does, as before)
		var casters2 := ShadowProxies.casters_of(groups)
		if not casters2.is_empty() and casters2.size() == ShadowProxies.casting_count(groups):
			ShadowProxies.add_proxy(root, groups, casters2)
			ShadowProxies.cast_through_proxy(mi2, shadow)
		return
	for step: Callable in _emit_steps(root, groups):
		step.call()
		breathe()


## The most corners in one mesh, or one shadow proxy, of those made a step at a
## time (as StructureView.MESH_CAP is for a block of scenery): a town block
## with a few bays of barbed wire was one mesh of 700,000 corners, 60 ms of one
## frame wherever it's made on the main thread (the browser), and its shadow
## another.
const STEP_CAP := 65536


## _emit's work (a mesh per material) as steps to take one at a time, each a
## material's mesh and then the shadow proxy, so that whoever has a frame's
## budget to keep (decor built during a battle) can spread them over frames.
## With `spread` a material of more than STEP_CAP corners goes into several
## meshes, a step each, and so does the proxy; and each step is a MeshJob,
## which says it isn't done (false) till its mesh is made: on a worker thread
## where async_meshes, else on the main thread, over a few frames when slow.
static func _emit_steps(root: Node3D, groups: Dictionary, spread := false) -> Array[Callable]:
	var casters := ShadowProxies.casters_of(groups)
	var proxied := casters.size() >= 2
	var steps: Array[Callable] = []
	if not spread:
		for key: Variant in groups:
			steps.append(_emit_group.bind(root, groups[key], proxied and key in casters))
		if proxied:
			steps.append(ShadowProxies.add_proxy.bind(root, groups, casters))
		return steps
	var shadows: Array[Array] = []  # each proxy's cuts: [[group, first corner, end]...]
	var corners := 0
	for key: Variant in groups:
		var g: Dictionary = groups[key]
		var p: bool = proxied and key in casters
		var from := 0
		for to: int in _cut_ends(g, STEP_CAP):
			var cut := {}  # (filled as its turn comes: copying them all at once is a frame's work too)
			steps.append(MeshJob.new(_cut_arrays.bind(cut, g, from, to), _attach_group.bind(root, cut, p)).as_step())
			if p:
				if shadows.is_empty() or corners + to - from > STEP_CAP:
					shadows.append([])
					corners = 0
				shadows[-1].append([g, from, to])
				corners += to - from
			from = to
	for cuts: Array in shadows:
		steps.append(MeshJob.new(_proxy_arrays.bind(cuts), _attach_proxy.bind(root), true).as_step())
	return steps


## Where a group's corners are cut so that no piece has more than `cap`: the
## end of each piece, in order. A part with lighter versions of its own (see
## MergeLods) is never cut through, so one bigger than that stays whole.
static func _cut_ends(g: Dictionary, cap: int) -> PackedInt32Array:
	var count := (g.v as PackedVector3Array).size()
	var parts: Array = g.get("lod", [])
	var ends := PackedInt32Array()
	var whole := cap - cap % 3  # (whole triangles)
	var from := 0
	var i := 0
	while count - from > cap:
		var to := from + whole
		while i < parts.size() and int(parts[i][0]) + int(parts[i][1]) <= to:
			i += 1
		if i < parts.size() and int(parts[i][0]) < to:
			to = int(parts[i][0])
			if to <= from:
				to = from + int(parts[i][1])
		ends.append(to)
		from = to
	if from < count or ends.is_empty():
		ends.append(count)
	return ends


## The corners `from` to `to` of a group, as a group of their own (the group
## itself, if that's all of it). `shape_only`: without colours and UVs.
static func _cut_of(g: Dictionary, from: int, to: int, shape_only := false) -> Dictionary:
	if from == 0 and to == (g.v as PackedVector3Array).size():
		return g
	var out := {"mat": g.mat, "shadow": g.shadow, "v": g.v.slice(from, to), "n": g.n.slice(from, to)}
	if not shape_only:
		out["c"] = g.c.slice(from, to)
		out["uv"] = g.uv.slice(from, to)
	var parts := []
	for part: Array in g.get("lod", []):
		if int(part[0]) >= from and int(part[0]) < to:
			parts.append(part)
	MergeLods.add_lod(out, parts, -from, 1.0)
	return out


## One piece of a material's merged mesh (_cut_ends): its arrays, for a
## MeshJob; `cut` is filled with the piece, for _attach_group.
static func _cut_arrays(cut: Dictionary, g: Dictionary, from: int, to: int) -> Array:
	cut.merge(_cut_of(g, from, to))
	var arrays := _group_arrays(cut)
	return [arrays, _lods_of(arrays, cut), 0]


## The groups a proxy is made of, from its cuts ([[group, first corner, end]...]).
static func _proxy_groups(cuts: Array) -> Dictionary:
	var out := {}
	for cut: Array in cuts:
		out[out.size()] = _cut_of(cut[0], cut[1], cut[2], true)
	return out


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
## `step` is called once a frame till it says it's done. Without a worker
## (not async_meshes: the Mac, the browser, the dummy renderer) the mesh is
## made on the main thread, and a call that has taken a while
## (split_after_us) leaves the rest to the next frame: gathering (the lighter
## versions' indices) and packing each took about half of a 10-14 ms step of a
## town's street furniture, one frame's work.
class MeshJob extends RefCounted:
	var make: Callable
	var attach: Callable
	var _shadow := false  # only ever a shadow (see SharedCorners.share)
	var _shared := false
	var _arrays: Array = []
	var _lods := {}
	var _flags := 0
	var _am: ArrayMesh = null
	var _task := -1

	func _init(with_arrays: Callable, then_attach: Callable, shadow := false) -> void:
		make = with_arrays
		attach = then_attach
		_shadow = shadow

	## The job as a step (a Callable that keeps it: one made of `step` alone
	## wouldn't, and the job would be gone before its turn).
	func as_step() -> Callable:
		return Mats._job_step.bind(self)

	func step() -> bool:
		var t0 := Time.get_ticks_usec()
		if _arrays.is_empty():
			var a: Array = make.call()
			_arrays = a[0]
			_lods = a[1]
			_flags = a[2]
			if _hands_back(t0):
				return false
		# (a step of its own: a big mesh's is a few milliseconds)
		if not _shared:
			_shared = true
			SharedCorners.share(_arrays, _lods, _shadow)
			if _hands_back(t0):
				return false
		if _am == null:
			# (made here and only filled on the worker: a new mesh takes a
			# slot in the renderer's list of meshes, which on the dummy
			# renderer the tests use isn't safe from two threads at once)
			_am = ArrayMesh.new()
			if Mats.async_meshes:
				_task = ViewJobs.add(_build, "merged mesh")
				if not Mats.steps_block:
					return false
		if _task >= 0:
			if not Mats.steps_block and not ViewJobs.is_done(_task):
				return false
			ViewJobs.finish(_task)
		else:
			_build()
		if Mats.bench:
			Mats.bench_note(_am, _arrays, _lods)
		attach.call(_am)
		_arrays = []
		return true

	## Whether the rest waits for the job's next call, `t0` being when this one
	## began. Without a worker only after slow work: a step that hands back
	## waits for the next frame, and a town's street furniture filled in far
	## more slowly when every one did.
	func _hands_back(t0: int) -> bool:
		return not Mats.steps_block and (Mats.async_meshes or Time.get_ticks_usec() - t0 >= Mats.split_after_us)

	func _build() -> void:
		_am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _arrays, [], _lods, _flags)


## Without a worker, a MeshJob's call that has taken this long (in
## microseconds) leaves the rest of its mesh to the next one.
static var split_after_us := 3000


static func _job_step(job: MeshJob) -> bool:
	return job.step()


## The same surface layout for a single mesh, a mesh per material or a worker job.
static func _group_arrays(g: Dictionary) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = g.v
	arrays[Mesh.ARRAY_NORMAL] = g.n
	arrays[Mesh.ARRAY_COLOR] = g.c
	if not g.uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = g.uv
	return arrays


## _emit_group's mesh, made, put under `root`.
static func _attach_group(am: ArrayMesh, root: Node3D, g: Dictionary, proxied: bool) -> void:
	am.set_meta(MERGED, true)
	_remember_lods(am, 0, g)
	if keep_flat:
		am.set_meta(&"flat", {0: _flat_of(g)})
		am.set_meta(&"flat_kept", true)
	var mi := MeshInstance3D.new()
	mi.mesh = am
	mi.material_override = g.mat if uses_vcolor(g.mat) else vc_variant(g.mat)
	mi.cast_shadow = g.shadow
	if proxied:
		ShadowProxies.cast_through_proxy(mi, g.shadow)
	root.add_child(mi)


## One shadow proxy made of those cuts (as ShadowProxies.add_proxy makes it):
## its arrays, for a MeshJob.
static func _proxy_arrays(cuts: Array) -> Array:
	var groups := _proxy_groups(cuts)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var lod := {}
	for key: Variant in groups:
		MergeLods.add_lod(lod, groups[key].get("lod", []), v.size(), 1.0)
		v.append_array(groups[key].v)
		n.append_array(groups[key].n)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	var lods := {}
	var parts: Array = lod.get("lod", [])
	if not parts.is_empty():
		MergeLods.grow_iota(v.size())
		lods = MergeLods.lod_surface(arrays, parts, v.size(), MergeLods.iota_table)
	return [arrays, lods, 0]


## add_proxy's mesh, made, put under `root`.
static func _attach_proxy(am: ArrayMesh, root: Node3D) -> void:
	root.add_child(ShadowProxies.shadow_proxy_of(am))


## One material's merged mesh, under `root`.
static func _emit_group(root: Node3D, g: Dictionary, proxied: bool) -> void:
	var arrays := _group_arrays(g)
	mark("emit group")
	var am := ArrayMesh.new()
	var lods := _lods_of(arrays, g)
	SharedCorners.share(arrays, lods)
	pack(am, arrays, lods)
	if bench:
		bench_note(am, arrays, lods)
	_attach_group(am, root, g, proxied)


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
	MergeLods.grow_iota(count)
	mark("iota")
	return MergeLods.lod_surface(arrays, parts, count, MergeLods.iota_table)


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


## `src` with the men's lift (MAN_LIFT_GLSL) at its markers, or for a shader
## drawn only on men (the skinned riflemen's skin and camouflage, the
## procedural men's flat colours: `own`), with it on by default, its uniform
## with the cloud shadow's and its term ahead of the cloud's.
static func with_man_lift(src: String, own: bool) -> String:
	if not own:
		return src.replace("// MAN_LIFT_UNIFORMS", MAN_LIFT_UNIFORMS).replace("\t// MAN_LIFT\n", MAN_LIFT_GLSL)
	var uniforms := MAN_LIFT_UNIFORMS.replace("man_lift = 0.0", "man_lift = %.3f" % maxf(man_lift, 0.001))
	return src.replace("// CLOUD_SHADOW", uniforms + "// CLOUD_SHADOW").replace("	// CLOUD_FRAGMENT", MAN_LIFT_GLSL + "	// CLOUD_FRAGMENT")


static func man_shader(src: String) -> String:
	return with_man_lift(src, true)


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
	var arr := MeshArrays.of(mesh, si)
	mark("arrays")
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var c: Variant = arr[Mesh.ARRAY_COLOR]
	var uv: Variant = arr[Mesh.ARRAY_TEX_UV]
	var hasuv: bool = uv != null and (uv as PackedVector2Array).size() == v.size()
	var hasc: bool = c != null and (c as PackedColorArray).size() == v.size()
	var idx: Variant = arr[Mesh.ARRAY_INDEX]
	var lod: Variant = null
	# (a mesh merged here is already flat: its index is only there for its
	# levels (lod_surface) and the corners its triangles share (SharedCorners),
	# and corner k is still the list's corner k, so it needs no unpicking, a
	# loop over every corner in script)
	var identity: bool = idx != null and mesh.has_meta(MERGED) and (idx as PackedInt32Array).size() == v.size()
	if idx != null and not (idx as PackedInt32Array).is_empty() and not identity:
		var ii: PackedInt32Array = idx
		var chains: Dictionary = mesh.get_meta(&"lod_chain", {})
		if chains.has(si) and not (chains[si] as Array).is_empty():
			lod = _chain_lod(mesh, chains[si], ii, v.size())
		var flat := _unpick(ii, v, n, c, uv, hasuv, hasc)
		v = flat[0]
		n = flat[1]
		c = flat[2]
		uv = flat[3]
	if lod == null and mesh.has_meta(&"lod_parts"):
		lod = (mesh.get_meta(&"lod_parts") as Dictionary).get(si)
	var out := [v, n, c if hasc else null, uv if hasuv else null, lod]
	if cacheable:
		_flat_cache[key] = out
	else:
		own[si] = out
		mesh.set_meta(&"flat", own)
	return out



## A mesh's lighter versions (`chain`, in its indexed corners) in its flat
## corners' numbering, for an index `ii` over `count` corners.
static func _chain_lod(mesh: Mesh, chain: Variant, ii: PackedInt32Array, count: int) -> Array:
	# (its lighter versions, in its flat corners' numbering)
	var first := PackedInt32Array()
	first.resize(count)
	first.fill(-1)
	for k in ii.size():
		if first[ii[k]] < 0:
			first[ii[k]] = k
		if k & 4095 == 4095:
			breathe()  # (a big part, first merged in a slice: SlicedBuild)
	return [[0, ii.size(), MergeLods.chain_to_corners(chain, first), float(mesh.get_meta(&"lod_bias", 1.0))]]


## An indexed surface's corners laid out as a plain triangle list, by its
## index `ii`: [vertices, normals, colours, uvs].
static func _unpick(ii: PackedInt32Array, v: PackedVector3Array, n: PackedVector3Array, c: Variant, uv: Variant, hasuv: bool, hasc: bool) -> Array:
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
	return [v2, n2, c2, uv2]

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


## `distant`: gathering a distant mesh (distance_lod_parts), where a merged
## mesh may carry a surface with a shader of its own (see below).
static func collect(node: Node, xf: Transform3D, groups: Dictionary, victims: Array, keep: Array, deep := true, remerge := false, single := false, distant := false) -> void:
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
				_append(groups, mi.mesh, mats, ShadowProxies.shadow_of(mi), get_inst(mi, &"tint"), cx, single)
				victims.append(mi)
				continue
		if deep:
			collect(c, cx, groups, victims, keep, deep, remerge, single, distant)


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
		var g := _group_of(groups, sm, shadow, single)
		# plain triangle lists, so parts are appended with native array
		# ops (no index offsetting loop in script)
		breathe()
		var fa := _flat(mesh, si)
		mark("flat")
		var verts: PackedVector3Array = fa[0]
		_append_lod(g, fa, sm, mesh, cx)
		g.v.append_array(cx * verts)
		g.n.append_array(nb * (fa[1] as PackedVector3Array))
		mark("v n")
		var vehicle: bool = sm.get_shader_parameter("vehicle_surface") == true
		_append_uv(g, fa, sm, vehicle, verts.size())
		_append_colours(g, fa, sm, vehicle, col, verts.size())
		mark("appended")


## The merged mesh that surfaces drawn with `sm` (and, unless `single`, cast
## as `shadow`) go into, made on first use.
static func _group_of(groups: Dictionary, sm: ShaderMaterial, shadow: int, single: bool) -> Dictionary:
	var key := str(sm.get_instance_id()) if single else "%d|%d" % [sm.get_instance_id(), shadow]
	if not groups.has(key):
		groups[key] = {"mat": sm, "shadow": shadow, "v": PackedVector3Array(), "n": PackedVector3Array(), "c": PackedColorArray(), "uv": PackedVector2Array()}
	var g: Dictionary = groups[key]
	if shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		g.shadow = shadow
	return g


## A flattened surface's (`fa`) lighter versions onto group `g`: its own, a
## crown's cards to thin (see LOD_LADDER), or a small part's (small_part).
static func _append_lod(g: Dictionary, fa: Array, sm: ShaderMaterial, mesh: Mesh, cx: Transform3D) -> void:
	var verts: PackedVector3Array = fa[0]
	var lod: Variant = fa[4] if fa.size() > 4 else null
	if lod == null and sm.get_shader_parameter("leaf_cards") == true:
		if fa.size() < 6:
			fa.resize(6)
			var cards := MergeLods.card_chain(verts)
			fa[5] = [[0, verts.size(), cards, 1.0]] if not cards.is_empty() else []
		lod = fa[5]
	mark("cards")
	if lod == null and sm.shader == shader():
		lod = MergeLods.small_part(mesh, cx, verts.size())
		mark("small part")
		if lod != null:
			MergeLods.add_lod(g, lod, (g.v as PackedVector3Array).size(), 1.0)
			lod = null
			mark("added lod")
	if lod != null:
		var bs := cx.basis.get_scale().abs()
		MergeLods.add_lod(g, lod, (g.v as PackedVector3Array).size(), maxf(bs.x, maxf(bs.y, bs.z)))
	mark("lod")


## The UVs of a flattened surface (`fa`, `count` corners) onto group `g`, for
## the materials that read them: vehicles, photographed foliage, windows, streets.
static func _append_uv(g: Dictionary, fa: Array, sm: ShaderMaterial, vehicle: bool, count: int) -> void:
	if vehicle:
		if fa[3] != null:
			g.uv.append_array(fa[3])
		else:
			var blank := PackedVector2Array()
			blank.resize(count)
			blank.fill(Vector2(0.5, 0.5))
			g.uv.append_array(blank)
	elif sm.get_shader_parameter("leaf_cards") == true:
		assert(fa[3] != null, "Photographed foliage keeps its card coordinates through batching")
		g.uv.append_array(fa[3])
	elif sm.get_shader_parameter("interior_rooms") == true or sm.get_shader_parameter("pattern") in STREET_MARKED:
		# (a window's pane carries the room behind it on its UVs: WindowRooms;
		# any other glass has none, and shows no room. The streets' asphalt and
		# paint carry where on the street they are: Decor.STREET_MARK)
		if fa[3] != null:
			g.uv.append_array(fa[3])
		else:
			var none := PackedVector2Array()
			none.resize(count)
			g.uv.append_array(none)


## The vertex colours of a flattened surface (`fa`, `count` corners) onto
## group `g`: its own where its material reads them, else the part's tint
## (`col`) throughout.
static func _append_colours(g: Dictionary, fa: Array, sm: ShaderMaterial, vehicle: bool, col: Color, count: int) -> void:
	var vc: bool = uses_vcolor(sm)
	if vc and fa[2] != null and (fa[2] as PackedColorArray).size() == count:
		g.c.append_array(fa[2])
		if vehicle:
			g["runs"] = null  # (colours of its own: see _lift_groups)
		return
	# in the scale the merged material reads it back at (see VC_K)
	var fk := 1.0
	if vc:
		var kp: Variant = sm.get_shader_parameter("vcolor_k")
		fk = 1.0 / float(kp) if kp != null else 1.0
	elif is_surface(sm.shader):
		fk = 1.0 / VC_K
	var cols := PackedColorArray()
	cols.resize(count)
	var fill := Color(col.r * fk, col.g * fk, col.b * fk, col.a)
	cols.fill(fill)
	g.c.append_array(cols)
	if vehicle and (not g.has("runs") or g.runs is PackedInt32Array):
		# each part's colour, run by run (see _lift_groups)
		if not g.has("runs"):
			g["runs"] = PackedInt32Array()
			g["run_c"] = PackedColorArray()
		g.runs.append(count)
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
		Mats._lift_groups(groups, Mats.lift_of(root))
		Mats._emit(root, groups, single)
		groups = {}

	## commit as steps, to be called in order (one or a few a frame): the same
	## triangles in the end, in meshes of up to STEP_CAP corners. The bake is spent once they're made. A step that
	## returns false isn't done (its mesh is still being made on a worker:
	## Mats.MeshJob): call it again next frame, or with Mats.steps_block set.
	func commit_steps(root: Node3D) -> Array[Callable]:
		Mats._lift_groups(groups, Mats.lift_of(root))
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
static func lift_of(holder: Node3D) -> float:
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


## A man's kit is dull and dark on purpose, and from the command height he is
## a dozen pixels of it on grass, as dark as the shrubs round him. RTS games
## draw their men a shade lighter than life from afar so they read; so does
## this, his colours lifted toward the middle tones as the camera draws away
## (from 25 to 75 m, as Soldier.view_grow draws him larger), so a close look, the Field
## Manual or a photo shows him as he is. He is lifted only where he is drawn:
## fog of war and concealment hide the whole man, so it gives nobody away.
static var MAN_LIFT_UNIFORMS: String = preload("res://scripts/shaders/mats/man_lift_uniforms.gdshaderinc").code
static var MAN_LIFT_GLSL: String = preload("res://scripts/shaders/mats/man_lift.gdshaderinc").code


## Far off, a soldier is his colours (see DistantMeshes._bake_groups).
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
