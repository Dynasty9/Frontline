class_name ShaderBook
extends RefCounted
## Writes down every material a running battle holds (`--shader-book=DIR`,
## at `--shader-book-at=SECONDS` of battle), one saved material for each
## different shader. The export's shader baker compiles only the shaders of
## materials saved as files, and this game makes most of its own in code. A
## compiled shader is found again by its text, so a saved copy serves the one
## made in code as well.

var materials: Dictionary[String, Material] = {}  # what makes its shader different -> it
var _seen: Dictionary[int, bool] = {}
var _todo: Array[Object] = []
var _names: Dictionary[String, PackedStringArray] = {}  # class or script -> what may hold a material


static func take(root: Node) -> ShaderBook:
	var book := ShaderBook.new()
	book._tree(root)
	book._statics("res://scripts")
	book._drain()
	return book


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
			_note(o as Material)
		for v in _holders(o):
			_value(o.get(v), 0)
		if o is Mesh:
			for i in (o as Mesh).get_surface_count():
				_value((o as Mesh).surface_get_material(i), 0)
		elif o is MeshInstance3D:
			for i in (o as MeshInstance3D).get_surface_override_material_count():
				_value((o as MeshInstance3D).get_surface_override_material(i), 0)


func _note(m: Material) -> void:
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
		elif int(p.type) == TYPE_OBJECT and m is ParticleProcessMaterial:
			parts.append("%s=%s" % [p.name, m.get(p.name) != null])  # (its curves are part of its shader's text)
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
		for line in FileAccess.get_file_as_string(path).split("\n"):
			if line.begins_with("static var "):
				_value(script.get(line.substr(11).get_slice(":", 0).get_slice("=", 0).get_slice(" ", 0).strip_edges()), 0)
