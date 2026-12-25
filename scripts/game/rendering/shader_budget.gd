class_name ShaderBudget
## How many textures a shader reads in the Compatibility renderer (the browser
## build, and desktops without Vulkan or Direct3D 12). WebGL 2 and most GL ES
## drivers give a fragment shader 16 texture units, and the engine takes some of
## them for itself: the sky's radiance map, two reflection probes and the shadow
## map of the light being drawn. A shader that asks for more fails to link and
## draws nothing at all (the ground white, the houses missing), with only
## "texture image units count exceeds" in the log to say so. So every scene
## shader keeps to BUDGET samplers of its own on the Compatibility path; a
## texture it can do without there sits behind
## `#if CURRENT_RENDERER != RENDERER_COMPATIBILITY`.
##
## The count runs Godot's shader preprocessor over the source as Compatibility
## would (includes, #define, #if) and counts the samplers the code left over
## still names, global ones included. A sampler named only in the vertex
## shader, or in a function nothing calls, still counts: the count errs high.

const UNITS := 16
## The scene shader's own (drivers/gles3/shaders/scene.glsl): radiance (texunit
## -2), the light's shadow (-3) and two reflection probes (-8, -9). Area lights'
## lookup tables (-10, -11) would take two more, but the game has none, nor
## lightmaps (-4, -5).
const ENGINE := 4
const BUDGET := UNITS - ENGINE
## Since Godot 4.8 Compatibility draws decals too, and on a mesh one lands on it
## binds their atlas (scene.glsl's decal_atlas, texunit -12) 12 units from the
## top: unit 4 of a browser's 16. A material's own textures take units 0, 1,
## 2... in the order they're declared, read or not, so whatever a shader
## declares fifth is swapped for the atlas wherever a mark lies (the ground lost
## its soil detail, and with it the bare earth, round every scorch). A shader
## that ground decals land on (Res.GROUND_DECAL_LAYER) declares DECAL_SLOT
## fifth: a texture nothing reads, so the atlas takes a unit nobody wants.
const DECAL_ATLAS_FROM_TOP := 12
const DECAL_SLOT_NAME := "decal_atlas_slot"
const DECAL_SLOT := """#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
uniform sampler2D decal_atlas_slot;  // never read: the decals' atlas lands here (ShaderBudget.DECAL_SLOT)
#endif
"""

## Hints for textures the engine binds itself, once however many samplers name them.
const ENGINE_HINTS: Array[String] = ["hint_screen_texture", "hint_depth_texture", "hint_normal_roughness_texture"]

const _COMPAT := 0
const _MOBILE := 1
const _FORWARD := 2

static var _decl: RegEx
static var _ident: RegEx
static var _comment: RegEx


## The shader's samplers on the Compatibility path, by name ({name: units}).
## Screen and depth textures count once each, as the engine binds them once.
static func samplers(code: String) -> Dictionary:
	_init_regex()
	var active := preprocess(code)
	var found := {}
	for line in active.split("\n"):
		var m := _decl.search(line)
		if m == null:
			continue
		var name := m.get_string(3)
		var hint := _engine_hint(m)
		found[name] = [name if hint == "" else "<%s>" % hint, _array_units(m)]
	var out := {}
	for name: String in found:
		var e: Array = found[name]
		# named anywhere besides its own declaration
		if RegEx.create_from_string("\\b%s\\b" % name).search_all(active).size() > 1:
			out[e[0]] = maxi(int(out.get(e[0], 0)), int(e[1]))
	return out


static func count(code: String) -> int:
	return _units(samplers(code))


## The texture unit the engine's decal atlas takes on a browser's 16.
static func decal_atlas_unit() -> int:
	return UNITS - DECAL_ATLAS_FROM_TOP


## The shader's own texture units on the Compatibility path, in the order Godot
## gives them out: a name for each unit, every sampler left declared, read or
## not, an array's name once for each element. (Screen and depth textures take
## none of these units; nor does anything in the ground's and the roads' first
## five, where it matters.)
static func unit_order(code: String) -> PackedStringArray:
	_init_regex()
	var out := PackedStringArray()
	for line: String in preprocess(code).split("\n"):
		var m := _decl.search(line)
		if m == null or m.get_string(1).strip_edges() == "instance":
			continue
		if _engine_hint(m) != "":
			continue
		for _i: int in _array_units(m):
			out.append(m.get_string(3))
	return out


## The engine-bound texture a sampler declaration's hints name (screen, depth or
## normal-roughness), or "" for a texture of the material's own.
static func _engine_hint(m: RegExMatch) -> String:
	for hint: String in ENGINE_HINTS:
		if m.get_string(5).contains(hint):
			return hint
	return ""


## How many units a sampler declaration takes: an array's size, else one.
static func _array_units(m: RegExMatch) -> int:
	return int(m.get_string(4)) if m.get_string(4) != "" else 1


## The texture units a samplers() result takes in all.
static func _units(s: Dictionary) -> int:
	var n := 0
	for k: String in s:
		n += int(s[k])
	return n


## Godot's shader preprocessor, as the Compatibility renderer runs it: the
## lines that survive #if, with includes pasted in and comments gone.
static func preprocess(code: String, renderer := _COMPAT) -> String:
	_init_regex()
	code = _strip_comments(_includes(code, 0))
	var defs := {"CURRENT_RENDERER": str(renderer), "RENDERER_COMPATIBILITY": str(_COMPAT),
		"RENDERER_MOBILE": str(_MOBILE), "RENDERER_FORWARD_PLUS": str(_FORWARD)}
	# a stack of [this branch is live, some branch of this #if was taken, the parent is live]
	var stack: Array = []
	var live := true
	var out := PackedStringArray()
	for raw in code.split("\n"):
		var line := raw.strip_edges()
		if line.begins_with("#"):
			var d := line.substr(1).strip_edges()
			var word := d.get_slice(" ", 0).get_slice("(", 0)
			var arg := d.substr(word.length()).strip_edges()
			match word:
				"ifdef", "ifndef", "if":
					var t := _opens_live(word, arg, defs)
					stack.append([live and t, t, live])
					live = live and t
					continue
				"elif":
					var top: Array = stack.back()
					var t: bool = not top[1] and _eval(arg, defs)
					top[0] = top[2] and t
					top[1] = top[1] or t
					live = top[0]
					continue
				"else":
					var top: Array = stack.back()
					top[0] = top[2] and not top[1]
					top[1] = true
					live = top[0]
					continue
				"endif":
					var top: Array = stack.pop_back()
					live = top[2]
					continue
				"define":
					if live:
						var name := arg.get_slice(" ", 0).get_slice("(", 0)
						defs[name] = arg.substr(name.length()).strip_edges()
					continue
				"undef":
					if live:
						defs.erase(arg)
					continue
		if live:
			out.append(raw)
	return "\n".join(out)


## Whether an #ifdef, #ifndef or #if line's condition holds.
static func _opens_live(word: String, arg: String, defs: Dictionary) -> bool:
	match word:
		"ifdef":
			return defs.has(arg)
		"ifndef":
			return not defs.has(arg)
	return _eval(arg, defs)


static func _eval(expr: String, defs: Dictionary) -> bool:
	var e := expr
	# defined(X) / defined X
	var rd := RegEx.create_from_string("defined\\s*\\(?\\s*(\\w+)\\s*\\)?")
	for m in rd.search_all(e):
		e = e.replace(m.get_string(), "1" if defs.has(m.get_string(1)) else "0")
	# names stand for their definitions, a few times over for nested ones
	for pass_i in 4:
		var changed := false
		for m in _ident.search_all(e):
			var id := m.get_string()
			if id in ["and", "or", "not"]:
				continue
			var val: String = str(defs.get(id, "0"))
			if val == "":
				val = "1"
			e = _replace_word(e, id, "(%s)" % val)
			changed = true
		if not changed:
			break
	e = e.replace("&&", " and ").replace("||", " or ").replace("!=", "#NE#").replace("!", " not ").replace("#NE#", "!=")
	var x := Expression.new()
	if x.parse(e) != OK:
		push_error("ShaderBudget: can't read #if %s" % expr)
		return true
	var v: Variant = x.execute()
	if x.has_execute_failed():
		push_error("ShaderBudget: can't work out #if %s" % expr)
		return true
	return bool(v)


static func _replace_word(s: String, word: String, with: String) -> String:
	return RegEx.create_from_string("\\b%s\\b" % word).sub(s, with, true)


static func _includes(code: String, depth: int) -> String:
	if depth > 8 or not code.contains("#include"):
		return code
	var out := PackedStringArray()
	for line in code.split("\n"):
		var t := line.strip_edges()
		if t.begins_with("#include"):
			var path := t.get_slice("\"", 1)
			out.append(_includes(FileAccess.get_file_as_string(path), depth + 1))
		else:
			out.append(line)
	return "\n".join(out)


static func _strip_comments(code: String) -> String:
	return _comment.sub(code, "", true)


static func _init_regex() -> void:
	if _decl != null:
		return
	_decl = RegEx.create_from_string("^\\s*(global\\s+|instance\\s+)?uniform\\s+(\\w+\\s+)?(?:sampler\\w+|isampler\\w+|usampler\\w+)\\s+(\\w+)\\s*(?:\\[\\s*(\\d+)\\s*\\])?(.*)$")
	_ident = RegEx.create_from_string("\\b[A-Za-z_]\\w*\\b")
	_comment = RegEx.create_from_string("//[^\\n]*|/\\*[\\s\\S]*?\\*/")


## Every ShaderMaterial drawn under root (and every shader CloudShadow.make
## built), with its Compatibility count: [[count, samplers, shader, where], ...]
## (--sampler-audit prints the ones over BUDGET).
static func audit(root: Node) -> Array:
	var shaders := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(true):
			stack.append(c)
		for m: Variant in _materials_of(n):
			var mat: Material = m
			while mat != null:
				if mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
					var sh: Shader = (mat as ShaderMaterial).shader
					if not shaders.has(sh):
						shaders[sh] = str(n.get_path())
				mat = mat.next_pass
	for e: Variant in CloudShadow._shaders:
		var sh: Shader = (e[0] as WeakRef).get_ref()
		if sh != null and not shaders.has(sh):
			shaders[sh] = "CloudShadow.make"
	var out: Array = []
	for sh: Shader in shaders:
		if sh.get_mode() != Shader.MODE_SPATIAL:
			continue
		var s := samplers(sh.code)
		out.append([_units(s), s, sh, shaders[sh]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	return out


## The materials a node draws with: its overrides and overlay, then its mesh's
## (or particles' draw passes') surfaces. Next passes are not followed here.
static func _materials_of(n: Node) -> Array:
	var mats: Array = []
	if not n is GeometryInstance3D:
		return mats
	var g := n as GeometryInstance3D
	mats.append(g.material_override)
	mats.append(g.material_overlay)
	var mesh: Mesh = null
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		mesh = mi.mesh
		for i in mi.get_surface_override_material_count():
			mats.append(mi.get_surface_override_material(i))
	elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
		mesh = (n as MultiMeshInstance3D).multimesh.mesh
	elif n is GPUParticles3D:
		var particles := n as GPUParticles3D
		for i in particles.draw_passes:
			var dp: Mesh = particles.get_draw_pass_mesh(i)
			if dp != null:
				for s in dp.get_surface_count():
					mats.append(dp.surface_get_material(s))
	if mesh != null:
		for s in mesh.get_surface_count():
			mats.append(mesh.surface_get_material(s))
	return mats


static func print_audit(root: Node) -> void:
	var rows := audit(root)
	var over := 0
	for r: Array in rows:
		if int(r[0]) > BUDGET:
			over += 1
		if int(r[0]) > BUDGET or OS.has_environment("FL_DEBUG_SAMPLERS"):
			print("SAMPLERS %d/%d %s %s" % [r[0], BUDGET, r[3], ",".join(PackedStringArray((r[1] as Dictionary).keys()))])
	print("SAMPLER AUDIT shaders=%d over=%d" % [rows.size(), over])
	if over > 0:
		push_error("%d scene shaders take more textures than Compatibility has (ShaderBudget)" % over)
