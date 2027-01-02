extends RefCounted
## FL_PERF_FRAMES=file: every measured frame on a line of its own (CSV), to
## find what a slow one has in common with the next: when, how long, the
## renderer's times (those of a frame or two before: the graphics card
## answers late), what was drawn, where from, and how many patches there were.

var _lines: PackedStringArray = []
var _lights: Array[Light3D] = []
var _views: Array[SubViewport] = []
var _added := {}  # (what joined the tree since the last frame: class or script, how many)
var _lit := {}  # (instance id: the lights shining last frame)
var _passes_read := ",,,"
var _cover_seen := {}  # (instance id: name@chunk of the ground cover in the picture last frame)


## Watches the tree from now on: its lights, its viewports and what joins it.
func watch(root: Node) -> void:
	for n in root.find_children("*", "Light3D", true, false):
		_lights.append(n as Light3D)
	for n in root.find_children("*", "SubViewport", true, false):
		_views.append(n as SubViewport)
	root.get_tree().node_added.connect(_on_added)


func _on_added(n: Node) -> void:
	if n is Light3D:
		_lights.append(n as Light3D)
	elif n is SubViewport:
		_views.append(n as SubViewport)
	var what := n.get_class()
	_added[what] = int(_added.get(what, 0)) + 1


## The lamps and flashes shining (the sun and moon apart), how many of them
## cast shadows, the ones lit since the last frame with how far off they are,
## the small viewports drawn, and what joined the tree.
func _others(cam: Camera3D) -> String:
	var lit := {}
	var casting := 0
	var fresh: PackedStringArray = []
	for i in range(_lights.size() - 1, -1, -1):
		var l: Variant = _lights[i]
		if not is_instance_valid(l):
			_lights.remove_at(i)
			continue
		var light := l as Light3D
		if light is DirectionalLight3D or not light.is_visible_in_tree() or light.light_energy <= 0.0:
			continue
		lit[light.get_instance_id()] = true
		casting += int(light.shadow_enabled)
		if not _lit.has(light.get_instance_id()) and cam:
			var reach: float = (light as OmniLight3D).omni_range if light is OmniLight3D else (light as SpotLight3D).spot_range if light is SpotLight3D else 0.0
			fresh.append("%s:%.0fm/r%.0f" % [String(light.name).rstrip("0123456789"), cam.global_position.distance_to(light.global_position), reach])
	_lit = lit
	var drawn := 0
	for i in range(_views.size() - 1, -1, -1):
		var v: Variant = _views[i]
		if not is_instance_valid(v):
			_views.remove_at(i)
			continue
		drawn += int((v as SubViewport).render_target_update_mode != SubViewport.UPDATE_DISABLED)
	var joined: PackedStringArray = []
	for what: String in _added:
		joined.append("%s*%d" % [what, int(_added[what])])
	_added.clear()
	return ",%d,%d,%s,%d,%s" % [lit.size(), casting, " ".join(fresh), drawn, " ".join(joined)]


## Where a frame's GPU time went, pass by pass, as "name=ms" (passes over
## 0.02 ms), after the engine's number for the frame. Only when the engine
## keeps the marks: run it with --gpu-profile. They are the newest frame the
## GPU has finished, a few frames back, so match them by their sum.
func _passes() -> String:
	RenderingServer.call_on_render_thread(_read_passes)
	return _passes_read


## (on the render thread, the only one allowed to ask)
func _read_passes() -> void:
	var rd := RenderingServer.get_rendering_device()
	if rd == null:
		return
	var out: PackedStringArray = []
	var sum := 0.0
	for i in rd.get_captured_timestamps_count() - 1:
		var ms := float(rd.get_captured_timestamp_gpu_time(i + 1) - rd.get_captured_timestamp_gpu_time(i)) / 1e6
		sum += ms
		if ms > 0.02:
			out.append("%s=%.2f" % [rd.get_captured_timestamp_name(i).replace(",", ";"), ms])
	_passes_read = ",%d,%.2f,%s" % [rd.get_captured_timestamps_frame(), sum, "|".join(out)]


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
		at.x, at.y, at.z, grass._built.size() if grass else 0, int(stats.get("baked", 0))] + _cover(grass, cam) + _others(cam) + _passes())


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
		f.store_string("t_ms,frame_ms,gpu_ms,render_cpu_ms,draws,prims,cam_x,cam_y,cam_z,grass_chunks,tiles_baked,built,freed,fading,came,went,lights,lights_casting,lit,viewports,joined,pass_frame,pass_sum,passes\n" + "\n".join(_lines) + "\n")
