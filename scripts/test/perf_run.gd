class_name PerfRun
extends RefCounted
## --perf-at=S: a measured stretch of a battle (tools/perf_ab.py, the benchmark
## runs and the hitch guard). S seconds after the battle has loaded it clears
## the counters and starts sampling every frame (and the render thread's and
## the simulation's times); --perf-duration seconds later it prints the
## BENCHMARK report (and --perf-json writes it), then the diagnostics asked
## for: --draw-census, --ground-profile, FL_DEBUG_NODES, FL_DEBUG_HIDE.
## Like main.gd it names none of the game's classes (GameScripts): the world is
## reached by name.

## The root (main.gd): its command line and its battle.
var main: Node
var args: Dictionary:
	get:
		return main.get(&"args")
var world: Variant:
	get:
		return main.get(&"world")

# the measured stretch: when it began (ms, 0 before and after it), the frames
# drawn by then, and every frame's length and times since
var _t0 := 0
var _frames := 0
var _started := false
var _ready_ms := -1
var _frame_us := 0
var _frame_samples: Array[float] = []
var _physics: Array[float] = []
var _render_cpu: Array[float] = []
var _render_gpu: Array[float] = []
var _process_ms: Array[float] = []
var _trace_on := OS.has_environment("FL_PERF_FRAMES")
var _trace: PackedStringArray = []
var _cover_seen := {}  # (instance id: name@chunk of the ground cover in the picture last frame)
var _anatomy: Node = null  # frame_anatomy.gd: the frame split by the engine's phases


func _init(root: Node) -> void:
	main = root


static func sample_report(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {"count": 0}
	var sorted := values.duplicate()
	sorted.sort()
	# how many frames miss 60 FPS (and by how much): a steady frame rate is
	# judged by its slow frames, not its median
	var over := {"16.7": 0, "20": 0, "33.3": 0, "50": 0}
	for v: float in sorted:
		for limit: String in over:
			if v > float(limit):
				over[limit] += 1
	return {"count": sorted.size(), "p50_ms": sorted[sorted.size() / 2],
		"p95_ms": sorted[mini(sorted.size() - 1, ceili(sorted.size() * 0.95) - 1)],
		"p99_ms": sorted[mini(sorted.size() - 1, ceili(sorted.size() * 0.99) - 1)], "max_ms": sorted.back(), "over_ms": over}


## FL_DEBUG_HIDE=shadows,ground,grass,grass:<kind>,scenery,forest,wildlife: what a measured
## run leaves out of the picture (every frame, since the view keeps building),
## to tell what each costs the renderer by difference.
func _debug_hide(what: PackedStringArray) -> void:
	var atmo: Variant = world.get("atmo")
	if atmo == null:
		return
	if "shadows" in what and atmo.sun:
		atmo.sun.shadow_enabled = false
	if "grass" in what and atmo.grass:
		atmo.grass.visible = false
	# (grass:Blades, grass:Bushes, grass:Wood...: only the grass's patches of
	# that kind, by their names: Blades, Reeds, Bushes, Stones, Clutter, Shore,
	# Lilies, Wood<n>_)
	for part in what:
		if part.begins_with("grass:") and atmo.grass:
			var kind := part.substr(6)
			for child: Node in atmo.grass.get_children():
				if child is GeometryInstance3D and String(child.name).begins_with(kind):
					(child as GeometryInstance3D).visible = false
	if "forest" in what and atmo.forest:
		atmo.forest.visible = false
	if "wildlife" in what and atmo.wildlife:
		atmo.wildlife.visible = false
	if "ground" in what:
		for child: Variant in atmo.get_children():
			if child.has_meta(&"ground_size"):
				child.visible = false
	if "scenery" in what:
		for child: Node in world.get_children():
			if child.has_meta(&"scenery_block"):
				child.visible = false
		for st: Variant in world.structures:
			if is_instance_valid(st):
				st.visible = false


## FL_DEBUG_GRASS_KINDS: the grass's patches by kind (their names up to the
## number: Blades, Bushes, Wood13_...) as they stand when measuring starts:
## nodes, instances, and of those how many in nodes the camera can see.
func _grass_kinds() -> void:
	var atmo: Variant = world.get("atmo")
	if atmo == null or atmo.grass == null:
		return
	var cam := main.get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam else ([] as Array[Plane])
	var out := {}
	for child: Node in atmo.grass.get_children():
		if not child is MultiMeshInstance3D:
			continue
		var mi := child as MultiMeshInstance3D
		var kind := String(mi.name).rstrip("0123456789")
		var row: Array = out.get(kind, [0, 0, 0, 0])
		var n := mi.multimesh.instance_count if mi.multimesh else 0
		row[0] += 1
		row[1] += n
		var box := mi.global_transform * mi.get_aabb()
		var seen := cam != null and cam.global_position.distance_to(box.get_center()) < mi.visibility_range_end + box.size.length() * 0.5
		for plane in planes:
			if not seen:
				break
			var far_corner := box.get_support(-plane.normal)
			seen = plane.distance_to(far_corner) <= 0.0
		if seen:
			row[2] += 1
			row[3] += n
		out[kind] = row
	print("grass kinds [nodes, instances, nodes seen, instances seen]: ", JSON.stringify(out))


## FL_DEBUG_SCENERY: the triangles of the scenery that's built, by kind (the
## full-detail meshes, before any level of detail): [pieces, triangles, of
## which in shadow casters, in view of the camera].
func _scenery_triangles() -> Dictionary:
	var out := {}
	var cam := main.get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam else ([] as Array[Plane])
	for st: Variant in world.structures:
		if not is_instance_valid(st) or st.model == null or not st.view_active:
			continue
		var row: Array = out.get(st.skind, [0, 0, 0, 0])
		row[0] += 1
		var seen := true
		for plane in planes:
			if plane.distance_to(st.global_position) > 30.0:
				seen = false
				break
		for mi: Variant in st.model.find_children("*", "MeshInstance3D", true, false):
			var mesh := (mi as MeshInstance3D).mesh as ArrayMesh
			if mesh == null:
				continue
			var tris := 0
			for i in mesh.get_surface_count():
				var n := mesh.surface_get_array_index_len(i)
				tris += (n if n > 0 else mesh.surface_get_array_len(i)) / 3
			row[1] += tris
			if (mi as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				row[2] += tris
			if seen:
				row[3] += tris
		out[st.skind] = row
	return out


## The last frame's objects, triangles and draw calls, for the scene, the
## shadow maps and the interface apart: which of them a change saves on.
func _render_passes() -> Dictionary:
	var rid := main.get_viewport().get_viewport_rid()
	var passes := {}
	for row: Array in [["scene", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE], ["shadows", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW],
			["canvas", RenderingServer.VIEWPORT_RENDER_INFO_TYPE_CANVAS]]:
		passes[row[0]] = {
			"objects": RenderingServer.viewport_get_render_info(rid, row[1], RenderingServer.VIEWPORT_RENDER_INFO_OBJECTS_IN_FRAME),
			"primitives": RenderingServer.viewport_get_render_info(rid, row[1], RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME),
			"draw_calls": RenderingServer.viewport_get_render_info(rid, row[1], RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)}
	return passes


## --draw-census: which parts of the scene the draw calls go on. After the
## benchmark's report, hides the drawn instances of one owner (the nearest
## script above them: soldier batches, trees, buildings...) at a time for a few
## frames and writes how many scene and shadow draw calls each was worth,
## and how much of the graphics card's time (gpu_ms; FL_CENSUS_BY_GPU sorts
## by it, FL_CENSUS_SHADOWS takes away only the owner's shadows).
## Diagnostic only: the battle carries on underneath, so it is approximate.
func _draw_census(path: String) -> void:
	await main.get_tree().create_timer(4.0).timeout  # (after the benchmark's screenshot)
	if world == null:
		return
	var by_owner := {}
	var stack: Array[Node] = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is GeometryInstance3D and (n as GeometryInstance3D).is_visible_in_tree():
			var o: Node = n.get_parent()
			while o and o.get_script() == null:
				o = o.get_parent()
			var key := (o.get_script() as Script).resource_path.get_file() if o else "?"
			if o and key == "structure.gd":
				key += ":" + String(o.get("skind"))  # (scenery by kind: trees, roofs, walls...)
			# (FL_CENSUS_DETAIL=owner splits one owner by node: structure.gd:roof
			# for a kind of scenery)
			if o and o != world and OS.get_environment("FL_CENSUS_DETAIL") == key:
				var parts := PackedStringArray()
				for part: String in str(o.get_path_to(n)).replace("@", "").split("/"):
					parts.append(part.rstrip("0123456789"))
				key += ":" + "/".join(parts) + ":" + n.get_class() \
					+ (":shadow_proxy" if n.has_meta(&"shadow_proxy") else "") + (":vr%d" % int((n as GeometryInstance3D).visibility_range_end) if (n as GeometryInstance3D).visibility_range_end > 0.0 else "")
			elif o == world:
				# (the world's own children: merged scenery blocks, roads, craters...)
				var top: Node = n
				while top.get_parent() != world:
					top = top.get_parent()
				key += ":" + ("scenery_block" if top.has_meta(&"scenery_block") else String(top.name).rstrip("0123456789@").lstrip("@"))
			if not by_owner.has(key):
				by_owner[key] = []
			(by_owner[key] as Array).append(n)
		for c in n.get_children():
			stack.append(c)
	# FL_CENSUS_SHADOWS: take away only an owner's shadows (what its casting
	# costs), not the owner itself
	var shadows_only := OS.has_environment("FL_CENSUS_SHADOWS")
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
	for i in 3:
		await main.get_tree().process_frame
	var all := _render_passes()
	var rows := []
	# (and what each owner would draw by our own reckoning: the surfaces of its
	# instances inside the camera's view and visibility range, for a renderer
	# that counts nothing, such as a dummy one)
	var cam := main.get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam else []
	var eye := cam.global_position if cam else Vector3.ZERO
	for key: String in by_owner:
		var nodes: Array = by_owner[key]
		var in_view := 0
		var surfaces := 0
		var casters := 0
		for n: Variant in nodes:
			if not is_instance_valid(n) or not (n as Node).is_inside_tree():
				continue
			var gi := n as GeometryInstance3D
			var box := gi.global_transform * gi.get_aabb()
			var seen := true
			for plane: Plane in planes:
				var c := box.get_center()
				if plane.distance_to(c) > plane.normal.abs().dot(box.size * 0.5):
					seen = false
					break
			if seen and gi.visibility_range_end > 0.0 and eye.distance_to(box.get_center()) > gi.visibility_range_end + gi.visibility_range_end_margin:
				seen = false
			if not seen:
				continue
			in_view += 1
			var mesh: Mesh = null
			if gi is MeshInstance3D:
				mesh = (gi as MeshInstance3D).mesh
			elif gi is MultiMeshInstance3D and (gi as MultiMeshInstance3D).multimesh:
				mesh = (gi as MultiMeshInstance3D).multimesh.mesh
			var k := mesh.get_surface_count() if mesh else 1
			surfaces += k
			if gi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				casters += k
		# (each owner against a frame of its own just before: the battle goes on
		# underneath, and one total taken at the start drifts)
		var gpu_with := await _census_frames()
		all = _render_passes()
		var was := {}
		for n: Variant in nodes:
			if is_instance_valid(n):
				if shadows_only:
					was[n] = (n as GeometryInstance3D).cast_shadow
				else:
					was[n] = (n as Node3D).visible
				if shadows_only:
					(n as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				else:
					(n as Node3D).visible = false
		var gpu_without := await _census_frames()
		var without := _render_passes()
		for n: Variant in was:
			if is_instance_valid(n):
				if shadows_only:
					(n as GeometryInstance3D).cast_shadow = was[n]
				else:
					(n as Node3D).visible = was[n]
		rows.append({"owner": key, "instances": nodes.size(), "in_view": in_view, "surfaces_in_view": surfaces, "casting_surfaces": casters,
			"scene_draws": int(all.scene.draw_calls) - int(without.scene.draw_calls),
			"shadow_draws": int(all.shadows.draw_calls) - int(without.shadows.draw_calls),
			"scene_primitives": int(all.scene.primitives) - int(without.scene.primitives),
			"shadow_primitives": int(all.shadows.primitives) - int(without.shadows.primitives),
			"gpu_ms": snappedf(gpu_with - gpu_without, 0.01)})
		for i in 2:
			await main.get_tree().process_frame
	var by_shadow := OS.has_environment("FL_CENSUS_BY_SHADOW")  # (the shadow pass's triangles first: what to give lighter shadows)
	var by_gpu := OS.has_environment("FL_CENSUS_BY_GPU")  # (the graphics card's time first: what the frame waits on)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if by_gpu:
			return float(a.gpu_ms) > float(b.gpu_ms)
		if by_shadow:
			return int(a.shadow_primitives) > int(b.shadow_primitives)
		return int(a.scene_draws) + int(a.shadow_draws) + int(a.surfaces_in_view) > int(b.scene_draws) + int(b.shadow_draws) + int(b.surfaces_in_view))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		var sv: Object = world.get("structure_view")
		var merging := {}
		if sv:
			for k: String in ["_draw_batches", "_draw_broken", "_draw_waiting", "_batch_jobs", "_draw_members", "pending", "_pending_cells"]:
				merging[k] = (sv.get(k) as Dictionary).size()
			if sv.has_method("unmerged_reasons"):
				merging["unmerged"] = sv.call("unmerged_reasons")
		f.store_string(JSON.stringify({"all": all, "owners": rows, "scenery_merging": merging}, "\t"))
	print("DRAW CENSUS ", JSON.stringify(rows.slice(0, 12)))


## --ground-profile (with FL_GROUND_PROFILE set, so the ground shader has its
## parts behind bits: the atmosphere's GROUND_PARTS): what each part of the ground
## shader costs the graphics card. Each part is switched off for a few frames,
## against the frames just before with it on, over a few rounds; the median
## difference is written out. Diagnostic only: the battle goes on underneath.
func _ground_profile(path: String) -> void:
	await main.get_tree().create_timer(4.0).timeout
	if world == null or world.atmo == null or world.atmo.ground_mat == null:
		return
	var mat: ShaderMaterial = world.atmo.ground_mat
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
	var diffs := {}
	for _pass in GROUND_PROFILE_ROUNDS:
		# (named through the world: the menu's scripts mustn't name the game's classes, GameScripts)
		var bits: Array = world.atmo.call(&"ground_profile_bits")
		for b: Array in bits:
			mat.set_shader_parameter("ground_skip", 0)
			var with := await _census_frames()
			mat.set_shader_parameter("ground_skip", 1 << int(b[1]))
			var without := await _census_frames()
			var part: String = b[0]
			if not diffs.has(part):
				diffs[part] = []
			(diffs[part] as Array).append(with - without)
	mat.set_shader_parameter("ground_skip", 0)
	# and the mesh under it: how much of the cost is the grid's small far
	# triangles (shaded in whole 2x2 quads) and its shadow casting
	var atmo: Node = world.atmo
	# (the grids' reaches against the built ones: less is cheaper)
	# (no further than 220 m: past that a chunk can be in a block, GROUND_GROUP_LOD)
	var trials := [["grids to 40/80/150 m", Vector3(40, 80, 150)], ["grids to 80/140/200 m", Vector3(80, 140, 200)],
		["grids to 110/160/220 m", Vector3(110, 160, 220)], ["no ground shadows", Vector3(-1, 0, 0)]]
	var casters: Variant = world.atmo.trench_net.casters
	for _pass in GROUND_PROFILE_ROUNDS:
		for t: Array in trials:
			var with := await _census_frames()
			var ranges: Vector3 = t[1]
			if ranges.x < 0.0:
				atmo.call(&"ground_shadow_trial", false)
				if casters != null:
					casters.hold(true)
			else:
				atmo.call(&"ground_grid_trial", ranges)
			var without := await _census_frames()
			atmo.call(&"ground_shadow_trial", true)
			if casters != null:
				casters.hold(false)
			atmo.call(&"ground_grid_trial", Vector3.ZERO)
			var part: String = t[0]
			if not diffs.has(part):
				diffs[part] = []
			(diffs[part] as Array).append(with - without)
	var rows := []
	for part: String in diffs:
		var d: Array = diffs[part]
		d.sort()
		rows.append({"part": part, "gpu_ms": snappedf(float(d[d.size() / 2]), 0.01), "rounds": d.map(func(x: float) -> float: return snappedf(x, 0.01))})
	# (in the order they were taken: the cuts read down the shader)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"gpu_ms_with_all": await _census_frames(), "measured": "frame time (no GPU timer)" if _census_by_frame else "GPU time", "parts": rows}, "\t"))
	print("GROUND PROFILE ", JSON.stringify(rows))


const GROUND_PROFILE_ROUNDS := 3


## --settings-profile: what each graphics setting costs the graphics card in
## this battle: each is turned down (SETTINGS_TRIALS) and back, a few rounds,
## and the difference timed as _census_frames does. Never saved: the player's
## settings file is left as it was (Settings.set_v would write it).
func _settings_profile(path: String) -> void:
	await main.get_tree().create_timer(4.0).timeout
	RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
	var diffs := {}
	for _pass in GROUND_PROFILE_ROUNDS:
		for t: Array in SETTINGS_TRIALS:
			var key: String = t[0]
			var was: Variant = Settings.v.get(key)
			if was == t[1]:
				continue
			var with := await _census_frames()
			Settings.v[key] = t[1]
			Settings.apply_global()
			Settings.changed.emit()
			var without := await _census_frames()
			Settings.v[key] = was
			Settings.apply_global()
			Settings.changed.emit()
			var label := "%s %s -> %s" % [key, str(was), str(t[1])]
			if not diffs.has(label):
				diffs[label] = []
			(diffs[label] as Array).append(with - without)
	var rows := []
	for label: String in diffs:
		var d: Array = diffs[label]
		d.sort()
		rows.append({"setting": label, "gpu_ms": snappedf(float(d[d.size() / 2]), 0.01), "rounds": d.map(func(x: float) -> float: return snappedf(x, 0.01))})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.gpu_ms) > float(b.gpu_ms))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"gpu_ms_with_all": await _census_frames(), "measured": "frame time (no GPU timer)" if _census_by_frame else "GPU time", "settings": rows}, "\t"))
	print("SETTINGS PROFILE ", JSON.stringify(rows))


## [setting, the value it's turned down to] (--settings-profile)
const SETTINGS_TRIALS := [["aa", 0], ["ssao", false], ["ssil", false], ["ssgi", 0], ["ssr", false],
	["vol_fog", false], ["glow", false], ["shadows", 1], ["contact_shadows", false], ["cloud_shadows", false],
	["alpine_haze", false], ["water", 1], ["post", false], ["mountain_clouds", 1], ["aniso", 1],
	["effects", 1], ["decals", false]]


## A few frames let pass for a change to reach the renderer, then the
## graphics card's mean time a frame over the next few (ms).
func _census_frames() -> float:
	for i in 3:
		await main.get_tree().process_frame
	var sum := 0.0
	var frames := CENSUS_WALL_FRAMES if _census_by_frame else CENSUS_GPU_FRAMES
	var began := Time.get_ticks_usec()
	for i in frames:
		await main.get_tree().process_frame
		sum += RenderingServer.viewport_get_measured_render_time_gpu(main.get_viewport().get_viewport_rid())
	if sum <= 0.0:
		# Metal (a Mac) has no GPU timer: there the game waits on the graphics
		# card, so the whole frame's time stands in for it, over more frames
		# for its noise
		if not _census_by_frame:
			_census_by_frame = true
			return await _census_frames()
		return (Time.get_ticks_usec() - began) / 1000.0 / frames
	return sum / frames


const CENSUS_GPU_FRAMES := 8
const CENSUS_WALL_FRAMES := 40
var _census_by_frame := false


static func frame_change_report(values: Array[float]) -> Dictionary:
	var changes: Array[float] = []
	for i in range(1, values.size()):
		changes.append(absf(values[i] - values[i - 1]))
	return sample_report(changes)


## --perf-at: the benchmark report, once the view has settled.
func tick() -> void:
	if not args.has("perf-at"):
		return
	# Both processes warm up by wall time after loading, even if simulation
	# is too slow to keep up; otherwise the client exits before the report.
	if _ready_ms < 0 and not world.client_loading() and not world._local_loading:
		_ready_ms = Time.get_ticks_msec()
	if _t0 > 0:
		_sample_frame()
	if _started and OS.has_environment("FL_DEBUG_HIDE"):
		_debug_hide(OS.get_environment("FL_DEBUG_HIDE").split(","))
	var pt := float(args["perf-at"])
	# A standalone host at --fixed-fps 30 can measure the same ticks on
	# every machine. Separate server and client processes share wall time.
	var ticks := int(args.get("perf-ticks", 0)) if world.srv and not LocalServer.child else 0
	if _ready_ms >= 0 and not _started:
		var warm: bool = world.time >= pt if ticks > 0 else Time.get_ticks_msec() - _ready_ms >= pt * 1000.0
		if warm:
			_start()
	elif _t0 > 0:
		var duration := maxf(1.0, float(args.get("perf-duration", 10)))
		var done: bool = world.measured_ticks.size() >= ticks if ticks > 0 else Time.get_ticks_msec() - _t0 > duration * 1000.0
		if done:
			_report()


## One frame of the measured stretch: its length, and every few frames the
## renderer's and the engine's own times.
func _sample_frame() -> void:
	var frame_now := Time.get_ticks_usec()
	if _frame_us > 0:
		_frame_samples.append((frame_now - _frame_us) / 1000.0)
		if world.has_view and Engine.get_process_frames() % PerfProbe.RENDER_TIME_EVERY == 0:
			var viewport := main.get_viewport().get_viewport_rid()
			_render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
			_render_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
			_process_ms.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
			_physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
		if _trace_on and world.has_view:
			_trace_frame((frame_now - _frame_us) / 1000.0)
	_frame_us = frame_now


## FL_PERF_FRAMES=file: every measured frame on a line of its own (CSV), to
## find what a slow one has in common with the next: when, how long, the
## renderer's times (those of a frame or two before: the graphics card
## answers late), what was drawn, where from, and how many patches there were.
func _trace_frame(ms: float) -> void:
	var viewport := main.get_viewport().get_viewport_rid()
	var cam := main.get_viewport().get_camera_3d()
	var at := cam.global_position if cam else Vector3.ZERO
	# (by name: GroundCache itself isn't in the browser's build)
	var stats: Dictionary = world.atmo.ground_cache.get(&"_stats") if world.atmo.ground_cache else {}
	var grass: Grass = world.atmo.grass
	_trace.append("%d,%.2f,%.2f,%.2f,%d,%d,%.1f,%.1f,%.1f,%d,%d" % [Time.get_ticks_msec() - _t0, ms,
		RenderingServer.viewport_get_measured_render_time_gpu(viewport), RenderingServer.viewport_get_measured_render_time_cpu(viewport),
		int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)),
		at.x, at.y, at.z, grass._built.size() if grass else 0, int(stats.get("baked", 0))] + _trace_cover(grass, cam))


## What of the ground cover came into the picture and left it since the last
## frame, as the engine tells: by a patch's middle against its reach, and by
## its bounds against the view. Names without the number the tree gave them.
func _trace_cover(grass: Grass, cam: Camera3D) -> String:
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


func _write_trace() -> void:
	var f := FileAccess.open(OS.get_environment("FL_PERF_FRAMES"), FileAccess.WRITE)
	if f:
		f.store_string("t_ms,frame_ms,gpu_ms,render_cpu_ms,draws,prims,cam_x,cam_y,cam_z,grass_chunks,tiles_baked,built,freed,fading,came,went\n" + "\n".join(_trace) + "\n")


## The measured stretch begins: every counter cleared, the world and the
## frame anatomy recording.
func _start() -> void:
	_started = true
	if OS.has_environment("FL_DEBUG_GRASS_KINDS"):
		_grass_kinds()
	Engine.time_scale = 1.0
	_t0 = Time.get_ticks_msec()
	_frames = Engine.get_frames_drawn()
	_frame_us = Time.get_ticks_usec()
	_frame_samples.clear()
	_render_cpu.clear()
	_render_gpu.clear()
	_process_ms.clear()
	_physics.clear()
	if world.has_view:
		RenderingServer.viewport_set_measure_render_time(main.get_viewport().get_viewport_rid(), true)
		if _anatomy == null:
			_anatomy = preload("res://scripts/ui/debug/frame_anatomy.gd").new()
			_anatomy.world = world
			main.add_child(_anatomy)
		_anatomy.clear()
		_anatomy.recording = true
	world.measured_ticks.clear()
	world.measured_systems.clear()
	world.measured_worst_tick.clear()
	world.measured_details.clear()
	world.measured_detail_max.clear()
	world.measured_views.clear()
	world.measure_ticks = true
	world.measure_details = args.has("perf-details")
	world.replication.measuring = args.has("perf-snapshots") and world.srv
	if world.nav:
		world.nav.profile_paths = true


## The measured stretch is over: the report, the diagnostics asked for, and
## (a test run on its own) the end of the run.
func _report() -> void:
	var fps := float(Engine.get_frames_drawn() - _frames) / ((Time.get_ticks_msec() - _t0) / 1000.0)
	# report once: with the clock cleared, a failure below can't repeat
	# all of this every frame until something kills the run
	_t0 = 0
	var alive := 0
	for s: Variant in world.soldiers:
		if s.life != s.Life.DEAD:
			alive += 1
	if _trace_on and world.has_view:
		_write_trace()
	print("PERF fps=%.1f server_tick_ms=%.2f entities=%d soldiers_alive=%d total_soldiers=%d vehicles=%d" % [fps, world.tick_ms, world.entities.size(), alive, world.soldiers.size(), world.vehicles.size()])
	print("PERF systems_ms=", JSON.stringify(world.prof))
	print("PERF nested_total_ms=", JSON.stringify(world.measured_details))
	var report := {"rendered": DisplayServer.get_name() != "headless", "fps": fps,
		"worker_threads": ProjectSettings.get_setting("threading/worker_pool/max_threads"),
		"render_thread_mode": ProjectSettings.get_setting("rendering/driver/threads/thread_model"),
		"detailed_timing": world.measure_details, "frames": sample_report(_frame_samples),
		"frame_changes": frame_change_report(_frame_samples), "ticks": sample_report(world.measured_ticks),
		"render_cpu": sample_report(_render_cpu), "render_gpu": sample_report(_render_gpu), "process_cpu": sample_report(_process_ms), "physics_cpu": sample_report(_physics),
		"anatomy_ms": _anatomy.report() if _anatomy != null else {},
		"worst_frames": _anatomy.worst if _anatomy != null else [],
		"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
		"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "map_m": int(world.settings.get("map_size", 1024)),
		"loading_ms": world.loading_ms.duplicate(),
		"path_queue_peak": world.nav.path_queue_peak if world.nav else 0,
		"path_cache_hits": world.nav.path_cache_hits if world.nav else 0,
		"path_wait_max_ms": world.nav.path_wait_max_ms if world.nav else 0,
		"path_wait_max_ticks": world.nav.path_wait_max_ticks if world.nav else 0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"render_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
		"render_primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
		"render_passes": _render_passes(),
		"scenery_triangles": _scenery_triangles() if OS.has_environment("FL_DEBUG_SCENERY") else {},
		"soldiers_alive": alive, "systems_total_ms": world.measured_systems.duplicate(), "worst_tick": world.measured_worst_tick.duplicate(true),
		"nested_total_ms": world.measured_details.duplicate(), "nested_max_ms": world.measured_detail_max.duplicate(), "views_total_ms": world.measured_views.duplicate(),
		"snapshots": {"sent": world.replication.measured_snapshots, "mean_bytes": float(world.replication.measured_bytes) / maxi(1, world.replication.measured_snapshots)},
		"events_since_start": world.stats.duplicate()}
	print("BENCHMARK ", JSON.stringify(report))
	if args.has("memory-census"):
		MemoryCensus.take(main.get_tree().root).print_out()
	if args.has("perf-json"):
		var report_file := FileAccess.open(String(args["perf-json"]), FileAccess.WRITE)
		if report_file:
			report_file.store_string(JSON.stringify(report, "\t"))
		if args.has("draw-census") and world.has_view:
			_draw_census(String(args["perf-json"]).get_basename() + ".draws.json")
		elif args.has("ground-profile") and world.has_view:
			_ground_profile(String(args["perf-json"]).get_basename() + ".ground.json")
		elif args.has("settings-profile") and world.has_view:
			_settings_profile(String(args["perf-json"]).get_basename() + ".settings.json")
	var samples: Array[float] = world.measured_ticks
	if not samples.is_empty():
		samples.sort()
		var means := {}
		for key: Variant in world.measured_systems:
			means[key] = float(world.measured_systems[key]) / samples.size()
		print("PERF ticks=%d p50_ms=%.2f p95_ms=%.2f max_ms=%.2f means_ms=%s" % [samples.size(), samples[samples.size() / 2], samples[mini(samples.size() - 1, ceili(samples.size() * 0.95) - 1)], samples.back(), JSON.stringify(means)])
	if world.nav:
		print("PERF paths=%d total_path_ms=%.2f max_path_ms=%.2f grid_searches=%d" % [world.nav.path_calls, world.nav.path_usec / 1000.0, world.nav.path_max_usec / 1000.0, world.nav.path_fallbacks])
	if OS.has_environment("FL_DEBUG_NODES"):
		_print_visible_census()
	# a headless run draws nothing, so there's no picture to keep (asking
	# for one only gets an error), just the numbers above
	var img: Image = main.get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
	if img:
		img.save_png(String(args.get("perf-shot", "user://perf.png")))
	world.measure_ticks = false
	world.measure_details = false
	if world.nav:
		world.nav.profile_paths = false
	# (a hosted battle's simulation, measured, carries on: its players
	# are still in it and measuring their own frames)
	if not LocalServer.child and not LocalServer.relay and not args.has("quit-after"):
		TestRun.quit(main.get_tree())


## FL_DEBUG_NODES: the visible instances by class and by owning script, and
## the dead men's models that still draw unbaked, and why.
func _print_visible_census() -> void:
	var counts := {}
	var owners := {}
	var stack: Array = [world]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		var cls := n.get_class()
		if n is VisualInstance3D and (n as VisualInstance3D).is_visible_in_tree():
			counts[cls] = int(counts.get(cls, 0)) + 1
			# who owns it: the nearest ancestor with a script
			var o: Node = n.get_parent()
			while o and o.get_script() == null:
				o = o.get_parent()
			var on := (o.get_script() as Script).resource_path.get_file() if o else "?"
			owners[on] = int(owners.get(on, 0)) + 1
		for c in n.get_children():
			stack.append(c)
	print("VISIBLE INSTANCES ", counts)
	var dead_mi := 0
	var dead_n := 0
	var baked := 0
	for so: Variant in world.soldiers:
		if so.life == so.Life.DEAD and so.model:
			dead_n += 1
			if so.model._baked:
				baked += 1
			var st2: Array = [so.model]
			while not st2.is_empty():
				var nn: Node = st2.pop_back()
				if nn is MeshInstance3D and (nn as MeshInstance3D).is_visible_in_tree():
					dead_mi += 1
				for cc in nn.get_children():
					st2.append(cc)
	print("CORPSES n=%d baked=%d meshes=%d" % [dead_n, baked, dead_mi])
	var why := {}
	for so: Variant in world.soldiers:
		if so.life == so.Life.DEAD and so.model and not so.model._baked:
			var k := "act=%s rag=%s done=%s vis=%s still=%d" % [so.Act.keys()[so.act], str(so.model.ragdoll != null), str(so.model.ragdoll_done), str(so.visible), so.model._still]
			why[k] = int(why.get(k, 0)) + 1
	print("UNBAKED ", why)
	print("BY OWNER ", owners)
