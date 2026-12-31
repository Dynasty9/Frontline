class_name SoldierGear
extends RefCounted
## What the animated soldiers wear. The character they share came with one
## helmet, one vest and a powered frame on his back, arms and legs, all part of
## his body: here he is cut down to his uniform, gloves, boots, belt and knee
## pads (body_of), and each man is dressed in items of his side's and his trade's
## (outfit) that hang on his bones as his uniform does. How he's dressed
## changes nothing about how he fights.
##
## The items come from tools/generated/bake_gear.py and pack_gear.gd (which
## says where each sits on him). An outfit is one mesh and one draw, made once
## for all the men dressed alike.

const ITEMS := "res://assets/gear/gear.res"

## The character's corners kept, by what they are: the surface, then the first
## and last corner of each stretch. The rest of him is the frame and the kit
## that came with him.
const BODY := {
	"trousers": [0, 214, 307, 624, 661, 1085, 1239, 1937, 2313, 3215, 3997, 5963, 6846],
	"sleeve_r": [0, 100, 155, 606, 608, 1036, 1062, 1788, 1860, 2886, 3048, 5157, 5560],
	"sleeve_l": [0, 156, 213, 609, 610, 1063, 1084, 1861, 1936, 3049, 3214, 5561, 5962],
	"collar": [0, 529, 605, 1028, 1035, 1773, 1787, 2833, 2885, 4937, 5156],
	"belt": [0, 525, 528, 611, 623, 989, 1027, 1722, 1772, 2779, 2832, 4868, 4936],
	"glove_r": [1, 1562, 1606, 4448, 4511, 9275, 9472, 15474, 16013],
	"glove_l": [1, 821, 840, 1460, 1482, 4158, 4225, 9004, 9199, 14769, 15308],
	"boot_l": [1, 0, 23, 54, 59, 811, 817, 1326, 1357, 1429, 1459, 3476, 3515, 3622, 3718, 8211, 8466, 8582, 8682, 13923, 14053, 14252, 14470],
	"boot_r": [1, 24, 53, 818, 820, 1358, 1428, 3434, 3475, 3516, 3621, 7994, 8210, 8467, 8581, 13762, 13922, 14054, 14251],
	"cuff_l": [1, 4991, 5057, 10149, 10223, 16615, 16770],
	"cuff_r": [1, 5278, 5345, 10277, 10346, 16898, 17057],
	"pad_r": [0, 364, 443, 974, 982, 1665, 1691, 2393, 2449, 4182, 4364],
	"pad_l": [0, 444, 524, 983, 988, 1692, 1721, 2450, 2503, 4365, 4548],
	"strap_a": [1, 1857, 1924, 4917, 4934, 9991, 10045, 16519, 16560],
	"strap_b": [1, 1720, 1781, 4842, 4863, 9829, 9883, 16421, 16462],
	"strap_c": [1, 652, 730, 1325, 1325, 3408, 3420, 7932, 7962, 13698, 13729],
	"strap_d": [1, 731, 810, 3421, 3433, 7963, 7993, 13730, 13761],
	"strap_e": [1, 1932, 2001, 4971, 4990, 10122, 10148, 16576, 16614],
	"strap_f": [1, 1789, 1856, 4899, 4916, 9962, 9990, 16478, 16518],
}

## How many ways each trade is dressed: men in the same outfit share its mesh.
const WAYS := 6
## Slate, for olive and tan pouches on the Coalition's grey.
const GREY := Color(0.33, 0.4, 0.6)
## The Coalition's helmets, as dark as their vests.
const STEEL := Color(0.45, 0.48, 0.53)
## Its plate carriers and packs, grey already: no paler than the uniform.
const SHADED := Color(0.52, 0.55, 0.53)
const PLAIN := Color.WHITE
const EARTH := Color(1.0, 0.86, 0.60)  # (a taken Coalition carrier, dulled with mud)
const FACES := ["head_a", "head_c", "head_a", "head_c", "head_b"]
const REBEL_FACES := ["head_b", "shemagh", "head_a", "balaclava", "head_b", "head_c"]
const REBEL_HATS := ["watch_cap", "", "steel_helmet", "patrol_cap", "netted_helmet", ""]

## How far off (m) each lighter version of an outfit may be.
const STEPS: Array[float] = [0.004, 0.01, 0.02, 0.05]
const SHADER := """
shader_type spatial;
render_mode specular_schlick_ggx, cull_disabled;  // (brims, straps and flaps are single sheets)
uniform sampler2D color_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D surface_tex : hint_default_white, filter_linear_mipmap_anisotropic;  // normal, roughness
// CLOUD_SHADOW

void fragment() {
	vec4 surface = texture(surface_tex, UV);
	ALBEDO = texture(color_tex, UV).rgb * COLOR.rgb;
	NORMAL_MAP = surface.rgb;
	ROUGHNESS = clamp(surface.a, 0.45, 1.0);
	SPECULAR = 0.3;
	// CLOUD_FRAGMENT cloud_sun((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)
}
"""

static var _items := {}
static var _bodies := {}  # the character's mesh -> what's kept of him
static var _worn := {}  # the outfit -> its mesh
static var _materials := {}  # a side's key colour from afar -> the items' material
static var _shader: Shader


## Whether the items are there to be worn (the website's small build leaves
## them out with the character).
static func ready() -> bool:
	return ResourceLoader.exists(ITEMS)


## What a man of this trade wears: item -> the tint it's dyed.
## `armour`: what a player chose for his own man (Loadout.GEAR).
static func outfit(utype: String, team: int, rng_seed: int, armour := "standard") -> Dictionary:
	var way := posmod(rng_seed, WAYS)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%s/%d/%d" % [utype, team, way])
	if PeriodDress.on != "" and team >= 0 and team <= 1:
		return PeriodDress.outfit(utype, team, way, rng)
	var u: Dictionary = Defs.UNITS.get(utype, {})
	var on := _coalition(u, way, rng) if team == 0 else _rebel(u, way, rng)
	return on if armour == "standard" else _armoured(on, team, armour == "heavy")


## An outfit with its armour changed: a rig of pouches and nothing under it, or
## plates and a helmet.
static func _armoured(on: Dictionary, team: int, heavy: bool) -> Dictionary:
	for off: String in ["carrier", "flak_vest", "chest_rig", "mag_pouch"]:
		on.erase(off)
	if not heavy:
		on["chest_rig"] = GREY if team == 0 else PLAIN
		return on
	for off: String in ["patrol_cap", "beret", "watch_cap", "boonie"]:
		on.erase(off)
	on["carrier"] = SHADED if team == 0 else EARTH
	on["mag_pouch"] = GREY if team == 0 else PLAIN
	# (the netted one: the bare steel helmet's strap hangs across his face, which
	# nobody sees on the field and he does in the barracks)
	on["helmet" if team == 0 else "netted_helmet"] = STEEL if team == 0 else PLAIN
	if team == 0:
		on["goggles"] = PLAIN
	return on


## Whether his back is free for a pack: launchers, mortars, spades and the
## medic's bag are carried there.
static func _back_free(u: Dictionary) -> bool:
	for load_there: String in ["rockets", "manpads", "mortar", "engineer", "medic", "crew"]:
		if u.has(load_there):
			return false
	return true


static func _coalition(u: Dictionary, way: int, rng: RandomNumberGenerator) -> Dictionary:
	var on := {FACES[way % FACES.size()]: PLAIN}
	if u.get("bearer", false):
		on["patrol_cap"] = GREY
		on["flak_vest"] = GREY
		on["aid_pouch"] = GREY
		on["canteen"] = GREY
		return on
	if u.get("crew", false):
		# (no plates: they would never go through a hatch)
		on["helmet"] = STEEL
		on["goggles"] = PLAIN
		on["flak_vest"] = GREY
		on["holster"] = PLAIN
		return on
	var scout: bool = u.get("ghillie", false)
	if scout:
		on["boonie"] = GREY
	elif u.get("commander", false):
		on["patrol_cap"] = GREY
		on["radio"] = PLAIN
	else:
		on["helmet"] = STEEL
		if way % 3 == 0:
			on["goggles"] = PLAIN
	on["carrier"] = SHADED
	on["holster"] = PLAIN
	on["aid_pouch"] = GREY
	if u.get("mg", false):
		on["dump_pouch"] = GREY
	else:
		on["mag_pouch"] = GREY
	if rng.randf() < 0.5:
		on["canteen"] = GREY
	if _back_free(u) and (u.get("ag", false) or scout or rng.randf() < 0.4):
		on["pack"] = SHADED
	return on


static func _rebel(u: Dictionary, way: int, rng: RandomNumberGenerator) -> Dictionary:
	var face: String = REBEL_FACES[way % REBEL_FACES.size()]
	var on := {face: PLAIN}
	var hat: String = REBEL_HATS[way % REBEL_HATS.size()]
	if u.get("bearer", false):
		on["patrol_cap" if way % 2 == 0 else "watch_cap"] = PLAIN
		on["flak_vest"] = PLAIN
		on["aid_pouch"] = PLAIN
		on["canteen"] = PLAIN
		return on
	if u.get("commander", false):
		face = "head_b"
		on = {face: PLAIN}
		hat = "beret"
	elif u.get("ghillie", false):
		hat = "boonie"
	elif face == "shemagh":
		hat = ""  # (he has it wound round his head)
	if hat != "":
		on[hat] = PLAIN
	# (none of it matches: every rig has seen a different sun)
	var faded := Color(rng.randf_range(0.8, 1.05), rng.randf_range(0.8, 1.02), rng.randf_range(0.75, 1.0))
	on["flak_vest" if rng.randf() < 0.35 or u.get("mg", false) else "chest_rig"] = faded
	on["canteen"] = PLAIN
	if rng.randf() < 0.5:
		on["dump_pouch"] = faded
	if rng.randf() < 0.4:
		on["aid_pouch"] = PLAIN
	if u.get("commander", false):
		on["holster"] = PLAIN
	if _back_free(u) and (u.get("ag", false) or rng.randf() < 0.3):
		on["rucksack"] = PLAIN
	elif rng.randf() < 0.4:
		on["spade"] = PLAIN
	return on


## The character's mesh with only his uniform, gloves, boots, belt and knee pads
## left of him, and a jacket's body where his vest was (made once).
static func body_of(mesh: ArrayMesh, skin: Skin) -> ArrayMesh:
	if not _bodies.has(mesh):
		_bodies[mesh] = _cut_down(mesh, skin)
	return _bodies[mesh]


static func _cut_down(mesh: ArrayMesh, skin: Skin) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var arrays := mesh.surface_get_arrays(s)
		var from: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var moved := PackedInt32Array()
		moved.resize(from.size())
		moved.fill(-1)
		var kept := []
		kept.resize(Mesh.ARRAY_MAX)
		var count := 0
		var legs := 0  # (his trousers' corners come first)
		for stretch: Array in BODY.values():
			if int(stretch[0]) != s:
				continue
			for p in range(1, stretch.size(), 2):
				var first: int = stretch[p]
				var last: int = stretch[p + 1]
				for corner in range(first, last + 1):
					moved[corner] = count
					count += 1
				for a in Mesh.ARRAY_MAX:
					if a == Mesh.ARRAY_INDEX or arrays[a] == null:
						continue
					var each: int = len(arrays[a]) / from.size()
					var part: Variant = arrays[a].slice(first * each, (last + 1) * each)
					if kept[a] == null:
						kept[a] = part
					else:
						kept[a].append_array(part)
			if stretch == BODY["trousers"]:
				legs = count
		var levels := {}
		for level: Array in MergeLods.engine_lods(mesh, s):
			levels[level[0]] = _of_kept(level[1], moved)
		kept[Mesh.ARRAY_INDEX] = _of_kept(arrays[Mesh.ARRAY_INDEX], moved)
		if s == 0:
			_add_jacket(kept, levels, skin, count)
			# (black where he's in trousers, so a uniform's print can stop at the belt: Camo.SWAT_SHADER)
			var part := PackedColorArray()
			part.resize(len(kept[Mesh.ARRAY_VERTEX]))
			part.fill(Color.WHITE)
			for c: int in legs:
				part[c] = Color.BLACK
			kept[Mesh.ARRAY_COLOR] = part
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, kept, [], levels, mesh.surface_get_format(s))
		out.surface_set_material(s, mesh.surface_get_material(s))
	return out


## The triangles of `tris` whose corners were kept, as those are numbered now.
static func _of_kept(tris: PackedInt32Array, moved: PackedInt32Array) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, tris.size(), 3):
		if moved[tris[t]] >= 0 and moved[tris[t + 1]] >= 0 and moved[tris[t + 2]] >= 0:
			out.append(moved[tris[t]])
			out.append(moved[tris[t + 1]])
			out.append(moved[tris[t + 2]])
	return out


static func _add_jacket(kept: Array, levels: Dictionary, skin: Skin, count: int) -> void:
	var jacket: Dictionary = item("jacket", skin)
	var own: PackedVector3Array = jacket["v"]
	var each: int = len(kept[Mesh.ARRAY_BONES]) / count
	kept[Mesh.ARRAY_VERTEX].append_array(own)
	kept[Mesh.ARRAY_NORMAL].append_array(jacket["n"])
	if kept[Mesh.ARRAY_TANGENT] != null:
		kept[Mesh.ARRAY_TANGENT].append_array(jacket["t"])
	kept[Mesh.ARRAY_TEX_UV].append_array(jacket["uv"])
	for i in own.size():
		for k in each:
			kept[Mesh.ARRAY_BONES].append(jacket["b"][i * 4 + k] if k < 4 else 0)
			kept[Mesh.ARRAY_WEIGHTS].append(jacket["w"][i * 4 + k] if k < 4 else 0.0)
	kept[Mesh.ARRAY_INDEX].append_array(_from(jacket["i"], count))
	for off: float in levels:
		levels[off].append_array(_from(_level(jacket, off), count))


## An item's triangles where they are after `first` others' corners.
static func _from(tris: PackedInt32Array, first: int) -> PackedInt32Array:
	var out := tris.duplicate()
	for t in out.size():
		out[t] += first
	return out


## The lightest version of an item no further than `off` (m) from it.
static func _level(it: Dictionary, off: float) -> PackedInt32Array:
	var best: PackedInt32Array = it["i"]
	for level: Array in it["lods"]:
		if float(level[0]) <= off:
			best = level[1]
	return best


## An item as it was packed, on the bones as the character's `skin` numbers them.
static func item(called: String, skin: Skin) -> Dictionary:
	if _items.is_empty():
		var baked: Resource = load(ITEMS)
		var hung_on: Array = baked.get_meta(&"bones")
		var by_bind := PackedInt32Array()
		by_bind.resize(hung_on.size())
		for bind in skin.get_bind_count():
			var bone := hung_on.find(String(skin.get_bind_name(bind)).replace("mixamorig_", "").replace("mixamorig:", ""))
			if bone >= 0:
				by_bind[bone] = bind
		var packed: Dictionary = baked.get_meta(&"parts")
		for each: String in packed:
			var it: Dictionary = (packed[each] as Dictionary).duplicate()
			var bones: PackedInt32Array = (it["b"] as PackedInt32Array).duplicate()
			for b in bones.size():
				bones[b] = by_bind[bones[b]]
			it["b"] = bones
			_items[each] = it
	return _items[called]


## An outfit's items as one mesh on the character's bones, each in its tint,
## with lighter versions of the whole (made once).
static func mesh_of(worn: Dictionary, skin: Skin) -> ArrayMesh:
	var key := str(worn)
	if _worn.has(key):
		return _worn[key]
	var shape := []
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	shape[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	shape[Mesh.ARRAY_TANGENT] = PackedFloat32Array()
	shape[Mesh.ARRAY_COLOR] = PackedColorArray()
	shape[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	shape[Mesh.ARRAY_BONES] = PackedInt32Array()
	shape[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array()
	shape[Mesh.ARRAY_INDEX] = PackedInt32Array()
	const FROM := {Mesh.ARRAY_VERTEX: "v", Mesh.ARRAY_NORMAL: "n", Mesh.ARRAY_TANGENT: "t", Mesh.ARRAY_TEX_UV: "uv", Mesh.ARRAY_BONES: "b", Mesh.ARRAY_WEIGHTS: "w"}
	var levels := {}
	for step in STEPS:
		levels[step] = PackedInt32Array()
	for called: String in worn:
		var it := item(called, skin)
		var first: int = shape[Mesh.ARRAY_VERTEX].size()
		for a: int in FROM:
			shape[a].append_array(it[FROM[a]])
		var tint := PackedColorArray()
		tint.resize(it["v"].size())
		tint.fill(worn[called])
		shape[Mesh.ARRAY_COLOR].append_array(tint)
		shape[Mesh.ARRAY_INDEX].append_array(_from(it["i"], first))
		for step in STEPS:
			levels[step].append_array(_from(_level(it, step), first))
	# (a level no lighter than the last is none)
	var least: int = shape[Mesh.ARRAY_INDEX].size()
	for step in STEPS:
		if levels[step].size() < least:
			least = levels[step].size()
		else:
			levels.erase(step)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, shape, [], levels)
	_worn[key] = mesh
	return mesh


## The items' surface: their one picture, each corner's tint, and like the
## rest of him the light probes' shade and his side's colour from afar.
static func material(side_key: Vector3) -> ShaderMaterial:
	if _materials.has(side_key):
		return _materials[side_key]
	if _shader == null:
		_shader = CloudShadow.make(Mats.man_shader(SHADER), CloudShadow.PROBES)
	var m := ShaderMaterial.new()
	m.shader = _shader
	m.set_shader_parameter("color_tex", Pictures.of("res://assets/gear/gear_color.jpg"))
	m.set_shader_parameter("surface_tex", Pictures.of("res://assets/gear/gear_surface.png"))
	m.set_shader_parameter("man_key", side_key)
	_materials[side_key] = m
	return m


## Dresses a man whose character is `body`: the items on his skeleton beside
## him, casting their own shadow at the versions his does.
static func dress(body: MeshInstance3D, worn: Dictionary, side_key: Vector3) -> MeshInstance3D:
	var kit := MeshInstance3D.new()
	kit.name = &"Gear"
	kit.mesh = mesh_of(worn, body.skin)
	kit.skin = body.skin
	kit.skeleton = body.skeleton
	kit.transform = body.transform
	kit.material_override = material(side_key)
	body.add_sibling(kit)
	return kit
