class_name ModelLod
extends Node
## Levels of detail for every model the battle shows, by default.
##
## The game makes its models in code, in dozens of places, and each kept its
## own levels of detail: a vehicle's distant stand-in (Mats.attach_distance_lod),
## merged scenery's lighter versions (Mats.LOD_LADDER), the grass's and the
## riprap's distances, the far-off men drawn as one batch. Anything new had to
## remember to do the same, and what forgot drew every triangle out to the
## horizon. So the world watches everything put into it (watch): a mesh with no
## level of detail of its own gets a distance it stops being drawn at once it
## is under about a pixel across on screen (default_range), where it would show
## nothing anyway. The renderer culls it there like anything out of view, its
## shadow too, so it costs neither triangles nor the work of drawing it.
##
## A model that must be seen farther than its size (a flare, a beacon, a map
## marker in the world) says so: exempt(node), for it and everything under it.
## One that has levels of its own (a visibility range, a distant stand-in, a
## visibility parent) is left as it is, and so are MultiMeshes (their bounds
## grow as they fill; each keeps its own distances).
##
## `--lod-audit` prints, at --shot-at, what each script's models draw and how
## much of it has a level of detail; FL_MODEL_LOD=0 turns the default off, to
## measure it.


## How far, in its own radii, a model is still drawn, by the graphics setting's
## level of detail (Near, Medium, Far). At the widest view (48 degrees) and
## 1080 lines a model of radius r is r * 1080 / (d * tan 24) = 2400 r / d
## pixels across: Medium stops drawing it at about a pixel, Near at two, Far
## at half of one.
const RADII := [1200.0, 2400.0, 4800.0]

## Nothing nearer than this is ever cut, however small (a bullet casing at the
## camera's feet in the pilot's view, a rifle in a close-up).
const NEAREST := 60.0

## Meta on a node: it and everything under it keep their own drawing distance.
const EXEMPT := &"lod_exempt"

var _root: Node
var _pending: Array[GeometryInstance3D] = []
var _radii := RADII[1]
var _on := true

## How many models had a distance given, and how many were left (for the audit).
var given := 0
var left := 0
var _given: Array = []  # [model, its distance], for measuring with it off (FL_LOD_AB)
var _keep_given := OS.has_environment("FL_LOD_AB")


## Starts giving everything put under `root` a level of detail; the watcher
## lives under root and stops with it.
static func watch(root: Node) -> ModelLod:
	var w := ModelLod.new()
	w.name = &"ModelLod"
	w._root = root
	root.add_child(w)
	return w


## Keeps `node` and everything under it out of the default distance.
static func exempt(node: Node) -> void:
	node.set_meta(EXEMPT, true)


func _ready() -> void:
	_on = OS.get_environment("FL_MODEL_LOD") != "0"
	var lod: int = clampi(int(Settings.get_v("lod")), 0, RADII.size() - 1)
	_radii = RADII[lod]
	process_priority = 1000  # (after the frame's other scripts put their models in)
	get_tree().node_added.connect(_added)


func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_added):
		get_tree().node_added.disconnect(_added)


func _added(n: Node) -> void:
	# (every node anywhere comes through here, the parts of a house about to be
	# merged among them: only note it now, and look at it once the frame's done)
	if _on and n is GeometryInstance3D and not n is MultiMeshInstance3D:
		_pending.append(n)


func _process(_dt: float) -> void:
	flush()


## Gives what was put in since the last call its distance.
func flush() -> void:
	if _pending.is_empty():
		return
	var batch := _pending
	_pending = []
	for g in batch:
		if is_instance_valid(g) and g.is_inside_tree():
			if apply(g, _radii, _root):
				given += 1
				if _keep_given:
					_given.append([g, g.visibility_range_end])
			else:
				left += 1


## Gives one model its default distance, unless it has levels of its own, is
## exempt, or isn't under `root`: whether it did.
static func apply(g: GeometryInstance3D, radii: float, root: Node = null) -> bool:
	if g.visibility_range_end > 0.0 or g.visibility_range_begin > 0.0 or not g.visibility_parent.is_empty():
		return false
	if g is MeshInstance3D and (g as MeshInstance3D).mesh == null:
		return false
	if g is MultiMeshInstance3D:
		return false
	if (g is Label3D and (g as Label3D).fixed_size) or (g is SpriteBase3D and (g as SpriteBase3D).fixed_size):
		return false  # (as big on screen however far: a marker, a label)
	if g is GPUParticles3D or g is CPUParticles3D:
		return false  # (an effect: smoke, sparks, its own bounds and its own short life)
	if glows(g):
		return false
	var at: Node = g
	var under := root == null
	while at != null:
		if at.has_meta(EXEMPT):
			return false
		if at == root:
			under = true
			break
		if at is Viewport:
			break
		at = at.get_parent()
	if not under:
		return false
	var end := default_range(g, radii)
	if end <= 0.0:
		return false
	g.visibility_range_end = end
	g.visibility_range_end_margin = 0.0
	g.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	return true


## Whether a model gives light rather than takes it (a flare, a tracer, a
## muzzle flash, a lit window, a headlight's glare): a point of light shows
## from much farther than its size, its bloom bigger than it is.
static func glows(g: GeometryInstance3D) -> bool:
	var m: Material = g.material_override
	if m == null and g is MeshInstance3D:
		var mi := g as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			m = mi.get_active_material(0)
	if m is BaseMaterial3D:
		var b := m as BaseMaterial3D
		return b.emission_enabled or b.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or b.blend_mode == BaseMaterial3D.BLEND_MODE_ADD
	if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
		var sh := (m as ShaderMaterial).shader
		var known: Variant = _glowing.get(sh)
		if known == null:
			var code := sh.code
			known = code.contains("unshaded") or code.contains("blend_add")  # (not EMISSION: the surface shader writes it for burning)
			_glowing[sh] = known
		return known
	return false


static var _glowing := {}


## The distance a model is about a pixel across from (see RADII), by its
## bounds as placed; 0 for one with no bounds to go by.
static func default_range(g: GeometryInstance3D, radii: float) -> float:
	var box := g.get_aabb()
	if box.size == Vector3.ZERO:
		return 0.0
	var scale := g.global_transform.basis.get_scale()
	var r := (box.size * scale.abs()).length() * 0.5
	return maxf(NEAREST, r * radii)


## [instances, triangles, shadow triangles] by kind of cover, by owner.
static func audit(root: Node) -> Dictionary:
	var owners := {}
	var lods := {}  # mesh RID -> whether it has levels of its own
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Node3D and not (n as Node3D).visible:
			continue
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		for c in n.get_children(true):
			stack.append(c)
		if not n is GeometryInstance3D:
			continue
		var g := n as GeometryInstance3D
		var mesh: Mesh = null
		var copies := 1
		if n is MeshInstance3D:
			mesh = (n as MeshInstance3D).mesh
		elif n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh != null:
			var mm := (n as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			copies = mm.visible_instance_count if mm.visible_instance_count >= 0 else mm.instance_count
		if mesh == null or copies <= 0:
			continue
		var tris := _triangles(mesh)
		tris *= copies
		var rid := mesh.get_rid()
		if not lods.has(rid):
			var has := false
			for s in mesh.get_surface_count():
				if not (RenderingServer.mesh_get_surface(rid, s).get("lods", []) as Array).is_empty():
					has = true
					break
			lods[rid] = has
		var cover := "none"
		if _exempt(n):
			cover = "exempt"
		elif g.visibility_range_begin > 0.0:
			cover = "distant"
		elif g.visibility_range_end > 0.0:
			cover = "range+mesh" if lods[rid] else "range"
		elif lods[rid]:
			cover = "mesh"
		var who := _owner_of(n)
		var row: Dictionary = owners.get(who, {})
		owners[who] = row
		var cell: Array = row.get(cover, [0, 0, 0])
		row[cover] = cell
		cell[0] += 1 if copies == 1 else copies
		cell[1] += tris
		if g.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			cell[2] += tris
	return owners


static func _triangles(mesh: Mesh) -> int:
	if not mesh is ArrayMesh:
		return mesh.get_faces().size() / 3
	var am := mesh as ArrayMesh
	var tris := 0
	for s in am.get_surface_count():
		var idx: int = am.surface_get_array_index_len(s)
		tris += (idx if idx > 0 else am.surface_get_array_len(s)) / 3
	return tris


static func _exempt(n: Node) -> bool:
	var at := n
	while at != null:
		if at.has_meta(EXEMPT):
			return true
		at = at.get_parent()
	return false


## The script that made a node: the nearest one up its parents with a script
## of its own (a merged block of a building is the building's).
static func _owner_of(n: Node) -> String:
	var at := n
	while at != null:
		var s: Script = at.get_script()
		if s != null and s.resource_path != "":
			var name := s.resource_path.get_file().get_basename()
			if name in OS.get_environment("FL_LOD_AUDIT_DETAIL").split(","):
				return "%s/%s" % [name, String(n.name).rstrip("0123456789").trim_prefix("@").get_slice("@", 0)]
			return name
		at = at.get_parent()
	return "(none)"


## How many nodes run a script every frame, by script: the CPU side of a model.
static func processing(root: Node) -> Dictionary:
	var out := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children(true):
			stack.append(c)
		if n.get_script() == null or not (n.is_processing() or n.is_physics_processing()):
			continue
		var name: String = (n.get_script() as Script).resource_path.get_file().get_basename()
		out[name] = int(out.get(name, 0)) + 1
	return out


## The default distances off or on again, everywhere they were given.
func set_given(on: bool) -> void:
	for e: Array in _given:
		if is_instance_valid(e[0]):
			(e[0] as GeometryInstance3D).visibility_range_end = float(e[1]) if on else 0.0


## FL_LOD_AB: what the frame draws with the default distances on and off, in
## turn, the same battle in the same view; then quits.
func measure_ab(blocks := 6, frames := 8) -> void:
	var vp := get_viewport().get_viewport_rid()
	var sums := {true: [0, 0, 0, 0, 0, 0, 0], false: [0, 0, 0, 0, 0, 0, 0]}
	for b in blocks:
		var on := b % 2 == 0
		set_given(on)
		for i in 3:
			await get_tree().process_frame
		for i in frames:
			await get_tree().process_frame
			var row: Array = sums[on]
			var k := 0
			for type in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
				for info in [RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME]:
					row[k] += RenderingServer.viewport_get_render_info(vp, type, info)
					k += 1
			row[6] += 1
	set_given(true)
	for on: bool in [false, true]:
		var row: Array = sums[on]
		var n := maxi(1, int(row[6]))
		print("LOD AB %s scene: objects=%d primitives=%dk draws=%d | shadow: objects=%d primitives=%dk draws=%d | frames=%d" % ["on " if on else "off", row[0] / n, row[1] / n / 1000, row[2] / n, row[3] / n, row[4] / n / 1000, row[5] / n, n])
	get_tree().quit()


static func print_audit(root: Node) -> void:
	var owners := audit(root)
	var rows: Array = []
	var total := [0, 0, 0]
	var bare := [0, 0, 0]
	for who: String in owners:
		var row: Dictionary = owners[who]
		var sum := [0, 0, 0]
		for cover: String in row:
			for i in 3:
				sum[i] += int(row[cover][i])
				total[i] += int(row[cover][i])
				if cover == "none":
					bare[i] += int(row[cover][i])
		rows.append([sum[1], who, sum, row])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows:
		var parts := PackedStringArray()
		for cover: String in r[3]:
			var c: Array = r[3][cover]
			parts.append("%s %d/%dk/%dk" % [cover, c[0], c[1] / 1000, c[2] / 1000])
		print("LOD %-24s inst=%d tris=%dk shadow=%dk | %s" % [r[1], r[2][0], r[2][1] / 1000, r[2][2] / 1000, "  ".join(parts)])
	print("LOD AUDIT inst=%d tris=%dk shadow=%dk without_lod: inst=%d tris=%dk shadow=%dk" % [total[0], total[1] / 1000, total[2] / 1000, bare[0], bare[1] / 1000, bare[2] / 1000])
	for w in root.find_children("ModelLod", "ModelLod", true, false):
		print("LOD DEFAULT given=%d left=%d on=%s" % [(w as ModelLod).given, (w as ModelLod).left, (w as ModelLod)._on])
		if OS.has_environment("FL_LOD_AB"):
			(w as ModelLod).measure_ab()
	print("LOD FRAME objects=%d primitives=%dk draws=%d" % [
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
		RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	var procs := processing(root)
	var names: Array = procs.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return procs[a] > procs[b])
	var line := PackedStringArray()
	for nm: String in names.slice(0, 25):
		line.append("%s=%d" % [nm, procs[nm]])
	print("LOD PROCESSING ", " ".join(line))
