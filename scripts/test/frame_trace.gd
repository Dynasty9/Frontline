extends RefCounted
## FL_PERF_FRAMES=file: every measured frame on a line of its own (CSV), to
## find what a slow one has in common with the next: when, how long, the
## renderer's times (those of a frame or two before: the graphics card
## answers late), what was drawn, where from, and how many patches there were.

var _lines: PackedStringArray = []
var _cover_seen := {}  # (instance id: name@chunk of the ground cover in the picture last frame)


func frame(world: World, view: Viewport, at_ms: int, ms: float) -> void:
	var viewport := view.get_viewport_rid()
	var cam := view.get_camera_3d()
	var at := cam.global_position if cam else Vector3.ZERO
	# (by name: GroundCache itself isn't in the browser's build)
	var stats: Dictionary = world.atmo.ground_cache.get(&"_stats") if world.atmo.ground_cache else {}
	var grass: Grass = world.atmo.grass
	_lines.append("%d,%.2f,%.2f,%.2f,%d,%d,%.1f,%.1f,%.1f,%d,%d" % [at_ms, ms,
		RenderingServer.viewport_get_measured_render_time_gpu(viewport), RenderingServer.viewport_get_measured_render_time_cpu(viewport),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		at.x, at.y, at.z, grass._built.size() if grass else 0, int(stats.get("baked", 0))] + _cover(grass, cam))


## What of the ground cover came into the picture and left it since the last
## frame, as the engine tells: by a patch's middle against its reach, and by
## its bounds against the view. Names without the number the tree gave them.
func _cover(grass: Grass, cam: Camera3D) -> String:
	if grass == null or cam == null:
		return ",0,0,0,,"
	var planes := cam.get_frustum()
	var now := {}
	var fading := 0
	for key: Vector2i in grass._built:
		for node: Variant in grass._built[key]:
			var mi := node as MultiMeshInstance3D
			if mi == null or not mi.visible or mi.multimesh == null:
				continue
			var box := mi.multimesh.custom_aabb
			var far := cam.global_position.distance_to(mi.global_transform * box.get_center())
			if mi.visibility_range_end > 0.0 and far > mi.visibility_range_end + mi.visibility_range_end_margin:
				continue
			if not StructureView.intersects_view(mi.global_transform * box.get_center(), box.size * 0.5, planes):
				continue
			now[mi.get_instance_id()] = String(mi.name).rstrip("0123456789") + "@%d:%d" % [key.x, key.y]
			if mi.visibility_range_end > 0.0 and far > mi.visibility_range_end - mi.visibility_range_end_margin:
				fading += 1
	var came: PackedStringArray = []
	var went: PackedStringArray = []
	for id: int in now:
		if not _cover_seen.has(id):
			came.append(now[id])
	for id: int in _cover_seen:
		if not now.has(id):
			went.append(_cover_seen[id])
	_cover_seen = now
	return ",%d,%d,%d,%s,%s" % [grass.built_total, grass.freed_total, fading, " ".join(came), " ".join(went)]


func write(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("t_ms,frame_ms,gpu_ms,render_cpu_ms,draws,prims,cam_x,cam_y,cam_z,grass_chunks,tiles_baked,built,freed,fading,came,went\n" + "\n".join(_lines) + "\n")
