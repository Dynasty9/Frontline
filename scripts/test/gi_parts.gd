extends RefCounted
## What the distance-field light (SDFGI) redraws when the camera moves on.
## Every strip it scrolls in is drawn again in one frame, in full detail, with
## everything that counts as still scenery, seen or not.
##   FL_GI_CENSUS=1: how much of each kind there is near the camera
##   FL_GI_WITHOUT=proxies,grass,grass:Wood,ground,scenery,rest: kinds left out,
##     to tell what each costs by difference
## Loaded only when a run asks for it: it follows game classes.

const NEAR := 128.0  # metres (the widest of the four cascades reaches this far)

var _grass: Node
var _without: PackedStringArray


func start(world: Node, camera: Camera3D) -> void:
	var atmo: Variant = world.get("atmo")
	_grass = atmo.grass if atmo != null else null
	_without = OS.get_environment("FL_GI_WITHOUT").split(",", false)
	var root := world.get_tree().root
	var nodes := root.find_children("*", "GeometryInstance3D", true, false)
	if OS.has_environment("FL_GI_CENSUS") and camera:
		_census(nodes, camera.global_position)
	if _without.is_empty():
		return
	for n in nodes:
		_leave_out(n)
	# (a node says what it is only once whoever made it has finished with it)
	world.get_tree().node_added.connect(func(n: Node) -> void:
		if n is GeometryInstance3D:
			_leave_out.call_deferred(n))
	# (what is already laid down still holds the kinds left out: lay it afresh)
	var env: Environment = atmo.env if atmo != null else null
	if env == null or not env.sdfgi_enabled:
		return
	env.sdfgi_enabled = false
	for i in 3:
		await world.get_tree().process_frame
	env.sdfgi_enabled = true


func _leave_out(n: Variant) -> void:
	if not is_instance_valid(n):
		return
	var g := n as GeometryInstance3D
	var kind := _kind(g)
	for part in _without:
		if kind == part or kind.begins_with(part + ":") or (part.contains(":") and kind.begins_with(part)):
			g.gi_mode = GeometryInstance3D.GI_MODE_DISABLED


## proxies (drawn into shadows alone), grass:<name>, ground, scenery (the
## merged blocks and the buildings) or rest.
func _kind(g: GeometryInstance3D) -> String:
	if g.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
		return "proxies"
	var n: Node = g
	while n != null:
		if n == _grass:
			return "grass:" + String(g.name).rstrip("0123456789")
		if n.has_meta(&"ground_size"):
			return "ground"
		if n.has_meta(&"scenery_block") or n is Structure:
			return "scenery"
		n = n.get_parent()
	return "rest"


func _census(nodes: Array[Node], eye: Vector3) -> void:
	var rows := {}
	for n in nodes:
		var g := n as GeometryInstance3D
		if g.gi_mode != GeometryInstance3D.GI_MODE_STATIC or not g.is_visible_in_tree():
			continue
		var mesh: Mesh = null
		var count := 1
		if g is MeshInstance3D:
			mesh = (g as MeshInstance3D).mesh
		elif g is MultiMeshInstance3D and (g as MultiMeshInstance3D).multimesh:
			var mm := (g as MultiMeshInstance3D).multimesh
			mesh = mm.mesh
			count = mm.instance_count if mm.visible_instance_count < 0 else mm.visible_instance_count
		if mesh == null:
			continue
		var box := g.global_transform * g.get_aabb()
		if not box.grow(NEAR).has_point(eye):
			continue
		var tris := 0
		for s in mesh.get_surface_count():
			var rid := mesh.get_rid()
			var info := RenderingServer.mesh_get_surface(rid, s)
			tris += int(info.get("index_count", 0) if int(info.get("index_count", 0)) > 0 else info.get("vertex_count", 0)) / 3
		var row: Array = rows.get_or_add(_kind(g), [0, 0, 0])
		row[0] += 1
		row[1] += count
		row[2] += tris * count
	var kinds := rows.keys()
	kinds.sort_custom(func(a: String, b: String) -> bool: return rows[a][2] > rows[b][2])
	print("GI CENSUS within %.0f m: kind, nodes, instances, triangles" % NEAR)
	for k: String in kinds:
		print("GI CENSUS %-24s %6d %8d %10d" % [k, rows[k][0], rows[k][1], rows[k][2]])
