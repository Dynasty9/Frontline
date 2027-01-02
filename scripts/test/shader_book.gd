class_name ShaderBook
extends RefCounted
## Writes down every material a running battle holds (`--shader-book=DIR`,
## up to `--shader-book-at=SECONDS` of battle), one saved material for each
## different shader. The export's shader baker compiles only the shaders of
## materials saved as files, and this game makes most of its own in code. A
## compiled shader is found again by its text, so a saved copy serves the one
## made in code as well.

var materials: Dictionary[String, Material] = {}  # what makes its shader different -> it
var _seen: Dictionary[int, bool] = {}
var _todo: Array[Object] = []
var _names: Dictionary[String, PackedStringArray] = {}  # class or script -> what may hold a material


## Adds the shaders a battle may come to later (a nuclear strike, a fighter, the
## dust behind a column): the files its scripts name, and the texts they take
## as they stand.
func named() -> void:
	var files := RegEx.create_from_string('preload\\("(res://[^"]+\\.gdshader)"\\)')
	var texts := RegEx.create_from_string("\\.code = ([A-Z_]+)\\n")
	for path in _scripts("res://scripts/game"):
		var source := FileAccess.get_file_as_string(path)
		for found in files.search_all(source):
			_add_shader(load(found.get_string(1)) as Shader)
		for found in texts.search_all(source):
			if ResourceLoader.has_cached(path):
				var text: Variant = (load(path) as Script).get_script_constant_map().get(found.get_string(1))
				if text is String:
					var shader := Shader.new()
					shader.code = text
					_add_shader(shader)
	# ...and those their makers finish in code, which a short battle may not come
	# to: whether a machine gunner, a shell or a helicopter is near enough to be
	# made in its first seconds is down to chance.
	for m: Material in [LightProbes.skin_material(StandardMaterial3D.new()), ProjectileModels.streak_material(),
			ProjectileModels.flame_mat(0), VehicleModels._blur_mat(), VehiclePropellers.disc_material(2, 0.1),
			Camo.sleeve_material("", Color.WHITE, null, null, null)]:
		add(m)
	for shader: Shader in [FlareViews.cloth_shader(), SnowDrift.make_shader(),
			CloudShadow.make(Atmosphere.road_source(true), CloudShadow.PROBES), CloudShadow.make(Atmosphere.road_source(false), CloudShadow.PROBES)]:
		_add_shader(shader)
	for text: String in [BlowingSand.GRAIN, BlowingSand.SHEET, MuzzleBlast.FLASH_SHADER, MuzzleBlast.SMOKE_SHADER, MuzzleBlast.CASE_SHADER]:
		var shader := Shader.new()
		shader.code = text
		_add_shader(shader)


func _add_shader(shader: Shader) -> void:
	var m := ShaderMaterial.new()
	m.shader = shader
	add(m)


static func _scripts(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for sub in DirAccess.get_directories_at(folder):
		out.append_array(_scripts(folder.path_join(sub)))
	for file in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			out.append(folder.path_join(file))
	return out


## Adds the materials held just now.
func look(root: Node) -> void:
	_seen.clear()
	_tree(root)
	_statics("res://scripts")
	_drain()


## Saves the materials found, without their pictures and values.
func save(folder: String) -> int:
	DirAccess.make_dir_recursive_absolute(folder)
	var saved := 0
	for key in materials:
		var path := folder.path_join(key.sha1_text().left(16) + ".tres")
		if ResourceSaver.save(_bare(materials[key]), path) == OK:
			saved += 1
	return saved


func _tree(n: Node) -> void:
	_object(n)
	for k in n.get_children(true):
		_tree(k)


func _object(o: Object) -> void:
	var id := o.get_instance_id()
	if not _seen.has(id):
		_seen[id] = true
		_todo.append(o)


func _drain() -> void:
	while not _todo.is_empty():
		var o: Object = _todo.pop_back()
		if not is_instance_valid(o) or o is Script or o is Image:
			continue
		if o is Material:
			add(o as Material)
		for v in _holders(o):
			_value(o.get(v), 0)
		if o is Node:  # (one kept out of the scene, to be copied or used later: its parts too)
			for k in (o as Node).get_children(true):
				_object(k)
		if o is Mesh:
			for i in (o as Mesh).get_surface_count():
				_value((o as Mesh).surface_get_material(i), 0)
		elif o is MeshInstance3D:
			for i in (o as MeshInstance3D).get_surface_override_material_count():
				_value((o as MeshInstance3D).get_surface_override_material(i), 0)


## Adds one material, if its shader is a new one.
func add(m: Material) -> void:
	var key := _key(m)
	if key != "" and not materials.has(key):
		materials[key] = m


## What a material's shader is made from: its text, or the switches of one of
## the engine's own materials.
func _key(m: Material) -> String:
	if m is ShaderMaterial:
		var sh := (m as ShaderMaterial).shader
		return sh.code if sh != null else ""
	var parts := PackedStringArray([m.get_class()])
	for p in m.get_property_list():
		if int(p.usage) & PROPERTY_USAGE_STORAGE and int(p.type) in [TYPE_BOOL, TYPE_INT] and p.name != "render_priority":
			parts.append("%s=%s" % [p.name, m.get(p.name)])
		elif m is ParticleProcessMaterial and int(p.usage) & PROPERTY_USAGE_STORAGE:
			# (which curves it has, of what kind, and which numbers aren't 0
			# are part of its shader's text)
			var v: Variant = m.get(p.name)
			var held: Object = v if v is Object else null
			parts.append("%s=%s" % [p.name, held.get_class() if held != null else str(v != null and v != type_convert(0, typeof(v)))])
	return ",".join(parts)


func _bare(m: Material) -> Material:
	if m is ShaderMaterial:
		var out := ShaderMaterial.new()
		var source := (m as ShaderMaterial).shader
		out.shader = source
		if source.resource_path == "" or source.resource_path.contains("::"):
			out.shader = Shader.new()
			out.shader.code = source.code
		return out
	var copy: Material = m.duplicate()
	copy.next_pass = null
	copy.resource_path = ""
	for p in copy.get_property_list():
		if m is ParticleProcessMaterial:
			break  # (small, and which curves it has decides its shader)
		if int(p.usage) & PROPERTY_USAGE_STORAGE and int(p.type) == TYPE_OBJECT and p.name != "script":
			copy.set(p.name, null)
	return copy


## The variables of an object that may lead to a material.
func _holders(o: Object) -> PackedStringArray:
	var script: Script = o.get_script()
	var kind := o.get_class() + (":%d" % script.get_instance_id() if script != null else "")
	if not _names.has(kind):
		var out := PackedStringArray()
		for p in o.get_property_list():
			var usage := int(p.usage)
			if usage & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out.append(p.name)
			elif int(p.type) == TYPE_OBJECT and usage & PROPERTY_USAGE_STORAGE and int(p.hint) == PROPERTY_HINT_RESOURCE_TYPE:
				out.append(p.name)
		_names[kind] = out
	return _names[kind]


func _value(v: Variant, depth: int) -> void:
	if depth > 12:
		return
	if v is Array:
		var a: Array = v
		if a.is_typed() and a.get_typed_builtin() < TYPE_OBJECT:
			return
		for x: Variant in a:
			_value(x, depth + 1)
	elif v is Dictionary:
		var d: Dictionary = v
		for k: Variant in d:
			_value(k, depth + 1)
			_value(d[k], depth + 1)
	elif typeof(v) == TYPE_OBJECT and is_instance_valid(v):
		_object(v)


func _statics(folder: String) -> void:
	for sub in DirAccess.get_directories_at(folder):
		_statics(folder + "/" + sub)
	for file in DirAccess.get_files_at(folder):
		var path := folder + "/" + file
		if not file.ends_with(".gd") or not ResourceLoader.has_cached(path):
			continue
		var script: Script = load(path)
		var classes: Array[Script] = [script]
		for inner: Variant in script.get_script_constant_map().values():
			if inner is Script and (inner as Script).resource_path == "":
				classes.append(inner)
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.strip_edges().begins_with("static var "):
				var called := line.strip_edges().substr(11).get_slice(":", 0).get_slice("=", 0).get_slice(" ", 0)
				for c in classes:
					_value(c.get(called), 0)
