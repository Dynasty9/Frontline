extends Node
## Root: owns the menu and the World. Also understands a few command-line
## switches (after `--`) used for automated testing:
##   --aivai               host as spectator, both sides AI
##     --ai-difficulty=LEVEL or 0:LEVEL,1:LEVEL   recruit, regular, veteran or adaptive (every AI, or per side)
##   --play-orders=FILE [--check-replay=FOLDER]   play a battle again from its orders (a .flr file
##                         BattleOrders kept, or --record-orders'), checking it against a recording
##   --watch=FILE          watch a battle again from its orders, as the menu's Replays does
##   --bot-api=PORT [--bot-sides=0,1]   programs command those sides over a local
##                         socket instead of the AI (BotApi; FL_BOT_TOKENS seats them)
##   --host [--players=N]  host and start (when N players have joined; the
##                         lobby shows meanwhile)
##     --battle-name=NAME --coop --max-players=N --password=PW   the lobby's settings
##   --join=IP [--password=PW]   join a host
##   --team=N              the side to play (-1 spectator); a client registers with it
##   --ready [--say=TEXT]  once in the lobby: press Ready (and say something)
##   --drop-at=S [--rejoin-after=S2]   a client leaves the battle S seconds in, then
##                         presses Rejoin Battle S2 (default 5) seconds later
##   --rejoin              press Rejoin Battle (with --rejoin-file=PATH: the record a
##                         run with the same --rejoin-file left, as after a crash)
##   --list                with --host: list the battle on the matchmaker
##   --no-drop-in          with --host: nobody new may join once the battle runs
##   --find-match          press Find Match (joins a listed battle, or hosts one)
##   --login=EMAIL:PASSWORD [--signup=CALLSIGN]   sign in (or create the account) first
##   (and Online's own: --matchmaker=URL --account=PATH --no-stun)
##   --timescale=X --quit-after=SECONDS --stats=SECONDS --verbose
##   --screenshot=PATH --shot-at=SECONDS --focus=X,Z --zoom=D
##   --god=KIND:KEY        god mode open with that unit picked and one put down (squad:fighter_cell, vehicle:tank)
##   --sampler-audit       at --shot-at: check every scene shader drawn keeps to Compatibility's textures (ShaderBudget)
##   --lod-audit           at --shot-at: print what each script's models draw and how much has a level of detail (ModelLod)
##   --sound-dump=DIR      write every synthesised sound and music sample to DIR as WAVs, then quit
##   --insignia-dump=DIR   write the insignia art and catalog for the website (DIR = web), then quit
##   --insignia-sheet=PATH the whole collection of insignia on one image, then quit

var menu: Control
## The battle (World). This file names none of the game's classes, so loading
## it doesn't compile them: they compile behind the title (GameScripts).
var world: Node3D
var probe: PerfProbe
var console: Console
var args := {}
var _quit_at := -1.0
var _rematch := {}  # --rematch: the battle's options, until it has been started again
## How much longer than --quit-after a test client waits for the host's world
## before it gives up and quits anyway (its summary then says waited=-1).
const CLIENT_WAIT := 300.0
var _stats_every := 0.0
var _stats_t := 0.0
var _shot_done := false
var _selected_near := false  # (--select-near done)
var _god_opened := false  # (--god done)
var _shot_i := 0
var _perf_t0 := 0
var _perf_frames := 0
var _perf_started := false
var _perf_ready_ms := -1
var _perf_frame_us := 0
var _perf_frame_samples: Array[float] = []
var _perf_physics: Array[float] = []
var _perf_render_cpu: Array[float] = []
var _perf_render_gpu: Array[float] = []
var _perf_process: Array[float] = []
var _anatomy: Node = null  # frame_anatomy.gd: the frame split by the engine's phases
var _battle_pending := false  # the rank's battle clock starts once the world is running
var _curtains := false  # intro and loading screens (normal launches; tests skip them)
## While the menu is up, what any battle's view needs is got ready behind it
## (GameScripts.warm_view), this much of a frame at a time.
var _warm_view := false
const WARM_VIEW_US := 2000
var _curtain_layer: CanvasLayer
var _model_callback: JavaScriptObject


func _sample_report(values: Array[float]) -> Dictionary:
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


## FL_DEBUG_HIDE=shadows,ground,grass,scenery,forest,wildlife: what a measured
## run leaves out of the picture (every frame, since the view keeps building),
## to tell what each costs the renderer by difference.
func _debug_hide(what: PackedStringArray) -> void:
	var atmo = world.get("atmo")
	if atmo == null:
		return
	if "shadows" in what and atmo.sun:
		atmo.sun.shadow_enabled = false
	if "grass" in what and atmo.grass:
		atmo.grass.visible = false
	if "forest" in what and atmo.forest:
		atmo.forest.visible = false
	if "wildlife" in what and atmo.wildlife:
		atmo.wildlife.visible = false
	if "ground" in what:
		for child in atmo.get_children():
			if child.has_meta(&"ground_size"):
				child.visible = false
	if "scenery" in what:
		for child in world.get_children():
			if child.has_meta(&"scenery_block"):
				child.visible = false
		for st in world.structures:
			if is_instance_valid(st):
				st.visible = false


## FL_DEBUG_SCENERY: the triangles of the scenery that's built, by kind (the
## full-detail meshes, before any level of detail): [pieces, triangles, of
## which in shadow casters, in view of the camera].
func _scenery_triangles() -> Dictionary:
	var out := {}
	var cam := get_viewport().get_camera_3d()
	var planes: Array[Plane] = cam.get_frustum() if cam else ([] as Array[Plane])
	for st in world.structures:
		if not is_instance_valid(st) or st.model == null or not st.view_active:
			continue
		var row: Array = out.get(st.skind, [0, 0, 0, 0])
		row[0] += 1
		var seen := true
		for plane in planes:
			if plane.distance_to(st.global_position) > 30.0:
				seen = false
				break
		for mi in st.model.find_children("*", "MeshInstance3D", true, false):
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
	var rid := get_viewport().get_viewport_rid()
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
	await get_tree().create_timer(4.0).timeout  # (after the benchmark's screenshot)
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
			elif o and OS.get_environment("FL_CENSUS_DETAIL") == key:
				key += ":" + str(o.get_path_to(n)).replace("@", "").rstrip("0123456789") + ":" + n.get_class()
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
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
	for i in 3:
		await get_tree().process_frame
	var all := _render_passes()
	var rows := []
	# (and what each owner would draw by our own reckoning: the surfaces of its
	# instances inside the camera's view and visibility range, for a renderer
	# that counts nothing, such as a dummy one)
	var cam := get_viewport().get_camera_3d()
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
			await get_tree().process_frame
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
	await get_tree().create_timer(4.0).timeout
	if world == null or world.atmo == null or world.atmo.ground_mat == null:
		return
	var mat: ShaderMaterial = world.atmo.ground_mat
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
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
	for _pass in GROUND_PROFILE_ROUNDS:
		for t: Array in trials:
			var with := await _census_frames()
			var ranges: Vector3 = t[1]
			if ranges.x < 0.0:
				atmo.call(&"ground_shadow_trial", false)
			else:
				atmo.call(&"ground_grid_trial", ranges)
			var without := await _census_frames()
			atmo.call(&"ground_shadow_trial", true)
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
	await get_tree().create_timer(4.0).timeout
	RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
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
		rows.append({"setting": label, "ms": snappedf(float(d[d.size() / 2]), 0.01), "rounds": d.map(func(x: float) -> float: return snappedf(x, 0.01))})
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a.ms) > float(b.ms))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"ms_with_all": await _census_frames(), "measured": "frame time (no GPU timer)" if _census_by_frame else "GPU time", "settings": rows}, "\t"))
	print("SETTINGS PROFILE ", JSON.stringify(rows))


## [setting, the value it's turned down to] (--settings-profile)
const SETTINGS_TRIALS := [["aa", 5], ["aa", 0], ["ssao", false], ["ssil", false], ["ssgi", 0], ["ssr", false],
	["vol_fog", false], ["glow", false], ["shadows", 1], ["contact_shadows", false], ["cloud_shadows", false],
	["alpine_haze", false], ["water", 1], ["post", false], ["mountain_clouds", 1], ["aniso", 1],
	["effects", 1], ["decals", false]]


## A few frames let pass for a change to reach the renderer, then the
## graphics card's mean time a frame over the next few (ms).
func _census_frames() -> float:
	for i in 3:
		await get_tree().process_frame
	var sum := 0.0
	var frames := CENSUS_GPU_FRAMES if not _census_by_frame else CENSUS_WALL_FRAMES
	var began := Time.get_ticks_usec()
	for i in frames:
		await get_tree().process_frame
		sum += RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())
	if sum <= 0.0:
		# Metal (a Mac) gives no GPU timer: there the game is bound by the
		# graphics card, so the whole frame's time stands in for it, taken
		# over more frames for its noise
		if not _census_by_frame:
			_census_by_frame = true
			return await _census_frames()
		return (Time.get_ticks_usec() - began) / 1000.0 / frames
	return sum / frames


const CENSUS_GPU_FRAMES := 8
const CENSUS_WALL_FRAMES := 40
var _census_by_frame := false


func _frame_change_report(values: Array[float]) -> Dictionary:
	var changes: Array[float] = []
	for i in range(1, values.size()):
		changes.append(absf(values[i] - values[i - 1]))
	return _sample_report(changes)


func _ready() -> void:
	if Links.handed_on:
		# The other copy owns the link. Skip menu setup and its background compile.
		set_process(false)
		return
	if "--startup-trace" in OS.get_cmdline_user_args():
		print("STARTUP main._ready at %d ms" % Time.get_ticks_msec())
	for a in OS.get_cmdline_user_args():
		var s := String(a)
		if s.begins_with("--"):
			var kv := s.substr(2).split("=", true, 1)
			args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	if args.has("play-orders"):
		# (the battle is set up as it was: its seed, map, sides and levels come from the file)
		var head: Variant = JSON.parse_string(FileAccess.open(String(args["play-orders"]), FileAccess.READ).get_line()) if FileAccess.file_exists(String(args["play-orders"])) else null
		if head is Dictionary and head.get("settings") is String:
			_replay_head = head  # (started from its start settings: _start_replayed)
		elif head is Dictionary and head.get("args") is Dictionary:
			args.merge(head.args, true)
		else:
			push_error("not a battle's orders: " + String(args["play-orders"]))
	if args.has("skinned-units") or args.has("swat-units") or args.has("swat") or (DisplayServer.get_name() != "headless" and not InfantryAssets.gameplay_model.is_empty()):
		Engine.physics_ticks_per_second = 120
		Engine.max_physics_steps_per_frame = 12
		if OS.has_environment("FL_PHYSICS_HZ"):
			Engine.physics_ticks_per_second = int(OS.get_environment("FL_PHYSICS_HZ"))
	if OS.has_feature("web"):
		var manual_key = JavaScriptBridge.eval("new URLSearchParams(location.search).get('manual') || ''")
		if manual_key is String and not manual_key.is_empty():
			args["web-manual"] = manual_key
	if args.has("web-manual"):
		# The website reuses the manual's model stage, with its own HTML roster and details.
		Settings.no_save = true
		var manual_layer := CanvasLayer.new()
		add_child(manual_layer)
		var field_manual: Control = GameScripts.load_script(GameScripts.FIELD_MANUAL).new()
		field_manual.set("embedded", true)
		manual_layer.add_child(field_manual)
		field_manual.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		# The iframe sizes its model stage directly; desktop UI scaling fights that on resize.
		get_tree().root.size_changed.disconnect(Settings.apply_ui_scale)
		get_tree().root.content_scale_factor = 1.0
		await get_tree().process_frame
		if OS.has_feature("web"):
			_model_callback = JavaScriptBridge.create_callback(func(values: Array) -> void:
				if values.is_empty() or not values[0] is String:
					return
				if values[0] == "select" and values.size() > 1 and values[1] is String:
					var key: String = values[1]
					await field_manual.stop_support()
					field_manual.open("entry", key)
					await RenderingServer.frame_post_draw
					JavaScriptBridge.eval("parent.postMessage({type: 'frontline-model-ready', key: %s}, location.origin)" % JSON.stringify(key))
				elif values[0] == "demo" and values.size() > 1 and values[1] is String:
					var key: String = values[1]
					if await field_manual.play_support(key):
						JavaScriptBridge.eval("parent.postMessage({type: 'frontline-demo-ready', key: %s}, location.origin)" % JSON.stringify(key))
				else:
					field_manual.control_model(String(values[0])))
			JavaScriptBridge.get_interface("window").frontlineModelControl = _model_callback
			JavaScriptBridge.eval("window.addEventListener('message', function(e) { if (e.origin === location.origin && e.source === parent && e.data && e.data.type === 'frontline-model') window.frontlineModelControl(e.data.action, e.data.key); });")
			JavaScriptBridge.eval("const motion = matchMedia('(prefers-reduced-motion: reduce)'); const syncMotion = () => window.frontlineModelControl(motion.matches ? 'reduce-motion' : 'allow-motion'); motion.addEventListener('change', syncMotion); syncMotion();")
			JavaScriptBridge.eval("parent.postMessage({type: 'frontline-model-loaded'}, location.origin)")
			field_manual.demo_finished.connect(func() -> void: JavaScriptBridge.eval("parent.postMessage({type: 'frontline-demo-ended'}, location.origin)"))
		else:
			field_manual.open("entry", String(args["web-manual"]))
		set_process(false)
		return
	if not args.is_empty():
		# a test run: script errors fail it (its exit code; see TestRun)
		TestRun.watch()
	if args.has("perf-at"):
		Engine.max_fps = 0
		if DisplayServer.get_name() != "headless":
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	if args.has("managed-server"):
		Net.game_start.connect(_on_game_start)
		LocalServer.ahead_wanted.connect(_lay_out_ahead)
		LocalServer.recycled.connect(_stand_by_again)
		if args.has("standby"):
			LocalServer.wait_child(String(args["managed-server"]))
		else:
			LocalServer.start_child(String(args["managed-server"]))
		return
	if args.has("offscreen") and DisplayServer.get_name() != "headless":
		# renders for tooling (model sheets): the window starts minimized (the
		# render copy's override.cfg) and is moved far off-screen before it's
		# restored, so it never appears over the desktop or takes the focus
		DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
		DisplayServer.window_set_position(Vector2i(-12000, -12000))
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_position(Vector2i(-12000, -12000))
	if args.has("sound-dump"):
		Sfx.dump(String(args["sound-dump"]))
		await Music.dump(String(args["sound-dump"]))
		TestRun.quit(get_tree())
		return
	if args.has("insignia-dump") or args.has("insignia-sheet"):
		if args.has("insignia-dump"):
			Insignia.dump(String(args["insignia-dump"]))
		if args.has("insignia-sheet"):
			var only := PackedStringArray() if not args.has("only") else String(args.only).split(",")
			Insignia.sheet(String(args["insignia-sheet"]), int(args.get("px", 96)), 16, only)
		TestRun.quit(get_tree())
		return
	if args.has("platform-test"):
		# installing an update and reading links, as each system does it (offline, no game)
		var pt := _test_script("res://scripts/test/platform_test.gd")
		if pt:
			pt.run()
		TestRun.quit(get_tree())
		return
	if args.has("ui-gallery"):
		# every interface component in each of its states, saved as an image (docs/UI.md)
		var gl := CanvasLayer.new()
		add_child(gl)
		var gal: Control = preload("res://scripts/test/ui_gallery.gd").new()
		gal.set("args", args)
		gl.add_child(gal)
		return
	if args.has("soldier-sheet"):
		# a lineup of every kind of soldier, saved as an image (no menu, no game)
		var ss := _test_script("res://scripts/ui/soldier_sheet.gd")
		if ss == null:
			TestRun.quit(get_tree())
			return
		var sheet: Node3D = ss.new()
		sheet.set("args", args)
		add_child(sheet)
		return
	# every frame measured, for the performance overlay (F3) and the console (`)
	probe = PerfProbe.new()
	probe.name = "PerfProbe"
	probe.main = self
	if args.has("hitch-log"):
		# every stutter, each with the view systems it went on (docs/DEVELOPMENT.md)
		probe.log_file = FileAccess.open(String(args["hitch-log"]), FileAccess.WRITE)
		probe.detail = true
		probe.hitch_ms = float(args.get("hitch-ms", 50.0))
	add_child(probe)
	# the last minutes of that, kept on disk for a crash report (and sent after a battle)
	var record: Node = preload("res://scripts/ui/run_record.gd").new()
	record.name = "RunRecord"
	record.probe = probe
	record.main = self
	add_child(record)
	var tuner := GraphicsTuner.new()
	tuner.name = "GraphicsTuner"
	tuner.probe = probe
	tuner.main = self
	add_child(tuner)
	var overlay: CanvasLayer = preload("res://scripts/ui/perf_overlay.gd").new()
	overlay.name = "PerfOverlay"  # (photo mode puts it away while it's on)
	overlay.probe = probe
	add_child(overlay)
	console = Console.new()
	console.name = "Console"
	console.main = self
	console.probe = probe
	add_child(console)
	# a test driving the game through its port never sees the menu, so it
	# isn't built: the menu and the screens it opens are a second or more of
	# compiling and building at every start, and a test run starts many games
	# (loaded, not preloaded, so this file doesn't compile them either)
	if not args.has("test-port"):
		menu = load("res://scripts/ui/menu.gd").new()
		var layer := CanvasLayer.new()
		layer.layer = 10
		add_child(layer)
		layer.add_child(menu)
		# the rest of the game compiles while the title plays, and then a
		# battle's simulation is started, ready for when one is (not in a
		# test run unless it asks: --prewarm)
		GameScripts.compile_in_background()
		if args.is_empty() or args.has("prewarm"):
			LocalServer.want_standby()
			_warm_view = DisplayServer.get_name() != "headless"
	# --menu-cursor=X,Y: hold the cursor there, the map leaning after it (fractions of the screen; screenshots)
	if args.has("menu-cursor"):
		var mc := String(args["menu-cursor"]).split(",")
		TopoBackdrop.pin_cursor(Vector2(float(mc[0]), float(mc[1])))
	# --menu-clock=SECONDS: start the map that far into its drift and its colours
	if args.has("menu-clock"):
		TopoBackdrop.start_at(float(args["menu-clock"]))
	_curtains = args.is_empty() or args.has("curtain")
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.layer = 120
	add_child(_curtain_layer)
	if _curtains:
		_intro()
	Net.game_start.connect(_on_game_start)
	Net.net_error.connect(_on_net_error)
	if args.has("name"):
		Net.my_name = args.name
	if args.has("mood"):
		Settings.v["mood"] = String(args.mood)
	if not args.is_empty():
		Settings.no_save = true
	if args.has("perf"):
		Settings.v["perf"] = int(args.perf)
	if args.has("preset"):
		Settings.apply_preset(String(args.preset), false)
	# --set=key:value,key:value overrides single settings (render A/B tests)
	if args.has("set"):
		for kv in String(args["set"]).split(","):
			var pair := kv.split(":")
			if pair.size() == 2:
				var cur = Settings.v.get(pair[0])
				if cur is bool:
					Settings.v[pair[0]] = pair[1] == "true"
				elif cur is float:
					Settings.v[pair[0]] = float(pair[1])
				elif cur is String:
					Settings.v[pair[0]] = pair[1]
				else:
					Settings.v[pair[0]] = int(pair[1])
		Settings.apply_global()
	if args.has("novsync"):
		Settings.v["vsync"] = false
		Settings.apply_global()
	if args.has("timescale"):
		Engine.time_scale = float(args.timescale)
		Engine.max_physics_steps_per_frame = 16
	if args.has("quit-after"):
		_quit_at = float(args["quit-after"])
	if args.has("stats"):
		_stats_every = float(args.stats)
	var port := int(args.get("port", Net.DEFAULT_PORT))
	if args.has("login"):
		await _test_login()
	# --test-port=N: a test drives the game over a local socket (0: any free port)
	if args.has("test-port"):
		# (exported builds leave it out: export_presets.cfg)
		var tps: Script = load("res://scripts/test/test_port.gd") if ResourceLoader.exists("res://scripts/test/test_port.gd") else null
		if tps == null:
			print("TESTPORT isn't in this build: run the game from source")
			TestRun.fail()
			TestRun.quit(get_tree())
			return
		var tp: Node = tps.new()
		tp.set("main", self)
		add_child(tp)
	# --bot-api=PORT: programs command sides of the battle over a local socket
	# (BotApi; 0: any free port), the battle running at its own pace
	if args.has("bot-api"):
		var api: Node = GameScripts.load_script("res://scripts/game/bots/bot_api.gd").new()
		api.name = "BotApi"
		api.set("main", self)
		add_child(api)
	# --play-orders=FILE: a benchmark battle played again from its settings and orders (OrderFeed)
	if args.has("play-orders"):
		_add_order_feed()
	if OS.has_feature("web"):
		var replay_url = JavaScriptBridge.eval("new URLSearchParams(location.search).get('replay') || ''")
		if replay_url is String and not replay_url.is_empty():
			args["replay"] = replay_url
	if args.has("orders-test"):
		# (a test: plays a single-player battle as a person would, for its orders to be replayed)
		var orders_test: Node = GameScripts.load_script("res://scripts/test/orders_test.gd").new()
		orders_test.set("main", self)
		add_child(orders_test)
	if args.has("replay-test"):
		var replay_test: Node = GameScripts.load_script("res://scripts/test/replay_test.gd").new()
		replay_test.main = self
		add_child(replay_test)
	elif args.has("replay"):
		open_replay(String(args.replay))
	elif not _replay_head.is_empty():
		_start_replayed(_replay_head)
	elif args.has("watch"):
		# --watch=FILE: watch a battle again from its orders (.flr), as the menu's Replays does
		var why := watch_orders(String(args.watch))
		if not why.is_empty():
			push_error(why)
	elif args.has("local-server"):
		var options := {"ai_fill": not args.has("scenario"), "fixed_seed": int(args.get("seed", 3)), "stress_units": int(args.get("units", 500)), "stress_mode": String(args.get("stress-mode", "combat")), "stress_scenery": int(args.get("scenery", 200))}
		options["map_size"] = int(args.get("map-size", 1024))
		options["benchmark_output"] = String(args.get("perf-json", ""))
		options["stress_generated"] = args.has("stress-generated")
		options["stress_vehicles"] = int(args.get("vehicles", 0))
		if args.has("record-replay"):
			options["record_replay"] = ProjectSettings.globalize_path(String(args["record-replay"]))
		if args.has("stress-commanders"):
			options["ai_fill"] = true
		if args.has("perf-at"):
			options["perf_at"] = float(args["perf-at"])
			options["perf_details"] = args.has("perf-details")
			options["perf_duration"] = float(args.get("perf-duration", 10))
		if args.has("scenario"):
			options["scenario"] = String(args.scenario)
			options["scenario_player"] = args.has("play")
		if args.has("mission"):
			options["mission"] = String(args.mission)
			options["mission_autoplay"] = args.has("autoplay") or not args.has("play")
			options.merge(_holdout_args(args), true)
		if args.has("prewarm"):
			# --prewarm=S: the battle started S seconds after the menu, as a
			# player would, its simulation started in the meantime (and, as
			# the menu has it, its battlefield laid out)
			# (--prewarm=ready: as soon as that's laid out, however long this
			# computer takes, or after two minutes)
			LocalServer.hint(options)
			LocalServer.want_standby()
			if String(args.prewarm) == "ready":
				var until := Time.get_ticks_msec() + 120000
				while not LocalServer.standby_laid_out() and Time.get_ticks_msec() < until:
					await get_tree().create_timer(0.2).timeout
			else:
				await get_tree().create_timer(float(args.prewarm)).timeout
		if args.has("rematch"):
			# --rematch=S: S seconds into the battle the player leaves it and
			# starts the same one again, as from the menu (its simulation is
			# the first battle's, kept: LocalServer.release)
			_rematch = options
			LocalServer.want_standby()
		var err := LocalServer.launch(options, int(args.get("team", -1)))
		if err != OK:
			push_error("Local server launch failed: %d" % err)
			get_tree().quit(1)
	elif args.has("scenario") or args.has("aivai") or (args.has("mission") and not args.has("host")):
		start_local(args)
	elif args.has("host"):
		if args.has("list") or args.has("relay"):
			# (--relay: the battle's simulation in a process of its own, as
			# the menu hosts it)
			await Online.host(port, int(args.get("team", 0)), false, Callable(), args.has("relay"))
		else:
			Net.host_game(port, int(args.get("team", 0)))
		var cfg := {"ai_allies": args.has("ai-allies"), "verbose": args.has("verbose"), "debug_trucks": args.has("debug-trucks"),
			"drop_in": not args.has("no-drop-in"), "bot_sides": bot_sides(args)}
		if args.has("mission"):
			cfg["mission"] = String(args.mission)
			cfg["mission_autoplay"] = args.has("autoplay")
		if args.has("battle-name"):
			cfg["name"] = String(args["battle-name"])
		if args.has("coop"):
			cfg["mode"] = "coop"
			cfg["coop_side"] = maxi(0, int(args.get("team", 0)))
		if args.has("max-players"):
			cfg["max_players"] = int(args["max-players"])
		if args.has("password"):
			Net.set_password(String(args.password))
			cfg["locked"] = true
		cfg["map_size"] = int(args.get("map-size", 1024))
		Net.configure(cfg)
		if args.has("list"):
			Online.list_game()
		if not args.has("players"):
			Net.start_game()
		else:
			menu._show_lobby()
			Net.lobby_updated.connect(_maybe_autostart)
	elif args.has("rejoin"):
		menu._rejoin()
	elif args.has("join") or args.has("find-match"):
		if args.has("team"):
			Net.join_team = int(args.team)
		if args.has("join"):
			menu._join_direct(String(args.join), port, String(args.get("password", "")))
		else:
			menu._find_match()
		if args.has("ready") or args.has("say"):
			Net.lobby_updated.connect(_lobby_test_actions)


## Scenarios that show something only one time of day shows (unless --mood says otherwise).
## The fire scenario shows how fire spreads, not how men fight in the dark: at
## night (its seed's own draw) the fight, and with it the spread, goes otherwise.
const SCENARIO_MOODS := {"flares": "night", "fire": "dusk", "burn": "dusk"}


## A game on this machine alone, as tests run one: a --scenario, an AI-vs-AI
## battle (--aivai) or a mission (--mission; on its own it plays itself, --play
## to command it). `a` holds the switches without their dashes; the test port
## passes its own. No network: it hosts offline, so it takes no port (--listen
## opens --port as before, for a client to join). --seed fixes the map and the
## fight, for a scenario as for the rest.
func start_local(a: Dictionary) -> void:
	var team := -1
	if a.has("play"):
		team = int(MissionList.find(String(a.mission)).get("side", 0)) if a.has("mission") else 0
	if a.has("listen"):
		Net.host_game(int(a.get("port", Net.DEFAULT_PORT)), team)
	else:
		Net.host_offline(team)
	if a.has("seed"):
		Net.set_setting("fixed_seed", int(a.seed))
	Net.configure({"map_size": int(a.get("map-size", 1024)), "stress_units": int(a.get("units", 500)),
		"stress_vehicles": int(a.get("vehicles", 0)), "stress_generated": a.has("stress-generated"),
		"stress_mode": String(a.get("stress-mode", "combat")), "stress_scenery": int(a.get("scenery", 200)),
		"gdscript_perception": a.has("gdscript-perception")})
	Net.set_setting("verbose", a.has("verbose"))
	Net.set_setting("debug_trucks", a.has("debug-trucks"))
	# --ai-allies: with --play, an AI commander fights beside you on your side
	Net.set_setting("ai_allies", a.has("ai-allies"))
	# --ai-difficulty=veteran (every AI commander), or per side: 0:recruit,1:regular
	# (set every time: a test port loads one game after another in one process)
	var per := ["", ""]
	Net.set_setting("ai_difficulty", "regular")
	if a.has("ai-difficulty"):
		for part in String(a["ai-difficulty"]).split(","):
			var kv := part.split(":")
			if kv.size() == 2 and kv[0].is_valid_int() and int(kv[0]) in [0, 1]:
				per[int(kv[0])] = kv[1].strip_edges()
			else:
				Net.set_setting("ai_difficulty", part.strip_edges())
	Net.set_setting("ai_difficulty_teams", per)
	Net.set_setting("bot_sides", bot_sides(a))
	# --mood=night (a test port's load takes it too): the battle's time of day,
	# else a scenario's own (one shown best in it), else the player's setting
	# (set every time, as the rest: one load after another in one process)
	Net.set_setting("mood", String(a.get("mood", SCENARIO_MOODS.get(String(a.get("scenario", "")), Settings.get_v("mood")))))
	if a.has("scenario"):
		# --play: command the Coalition side yourself instead of watching
		Net.set_setting("scenario", String(a.scenario))
		Net.set_setting("scenario_player", a.has("play"))
		Net.set_setting("ai_fill", a.has("stress-commanders"))
		Net.set_setting("debug", true)
		Net.set_setting("debug_cover", a.has("debug-cover"))
		Net.set_setting("static", a.has("static"))
	elif a.has("mission"):
		# --play: command the force yourself (--autoplay: the autopilot still gives orders)
		Net.set_setting("mission", String(a.mission))
		Net.set_setting("mission_autoplay", a.has("autoplay") or not a.has("play"))
		var hold := _holdout_args(a)
		for k: String in hold:
			Net.set_setting(k, hold[k])
	Net.start_game()


## --bot-sides=0,1: the sides programs command through the bot API (BotApi),
## which then have no AI commander.
static func bot_sides(a: Dictionary) -> Array:
	var out := []
	for part in String(a.get("bot-sides", "")).split(",", false):
		if part.strip_edges() in ["0", "1"]:
			out.append(int(part))
	return out


## --holdout-level=N (0 Recruit .. 4 Nightmare) and --holdout-perks=a,b: a
## Holdout run's level and perks (HoldoutPerks), as the menu would start it
## with them (set every time, as the rest: one load after another in one process).
func _holdout_args(a: Dictionary) -> Dictionary:
	var perks: Array = []
	for p: String in String(a.get("holdout-perks", "")).split(",", false):
		perks.append(p.strip_edges())
	return {"holdout_level": int(a.get("holdout-level", 1)), "holdout_perks": perks}


## --login=EMAIL:PASSWORD (with --signup=CALLSIGN to create the account first).
func _test_login() -> void:
	var cred := String(args.login).split(":", true, 1)
	var r: Dictionary
	# the first frames can hold the main thread for seconds (the menu's backdrop
	# building) and a request times out under them: try again a moment later
	for attempt in 3:
		if args.has("signup"):
			r = await Online.sign_up(cred[0], cred[1] if cred.size() > 1 else "", String(args.signup))
			if not r.ok and int(r.code) != 0:
				# the account is there already (a second run): sign in to it
				r = await Online.sign_in(cred[0], cred[1] if cred.size() > 1 else "")
		else:
			r = await Online.sign_in(cred[0], cred[1] if cred.size() > 1 else "")
		if r.ok or int(r.code) != 0:
			break
		await get_tree().create_timer(2.0).timeout
	print("LOGIN ok=%s callsign=%s %s" % [str(r.ok), Online.callsign, String(r.error)])


func _dump_structs() -> void:
	for st in world.structures:
		if not st.skind in ["floor", "tree"]:
			print("STRUCT %s t%d pos=%s yaw=%.2f size=%s built=%s wrecked=%s" % [st.skind, st.team, str(st.position.snapped(Vector3.ONE * 0.1)), st.yaw, str(st.size), str(st.built), str(st.wrecked)])


## --ready / --say: once we're in the lobby, press Ready and say something.
func _lobby_test_actions() -> void:
	if has_meta("lobby_acted") or Net.in_game or not Net.players.has(multiplayer.get_unique_id()):
		return
	set_meta("lobby_acted", true)
	await get_tree().create_timer(0.6).timeout
	if args.has("say"):
		Net.send_lobby_chat(String(args.say))
	if args.has("ready"):
		Net.press_ready(true)


func _maybe_autostart() -> void:
	if not Net.in_game and Net.players.size() >= int(args.get("players", 2)) and not has_meta("pressed_start"):
		if args.has("press-start"):
			set_meta("pressed_start", true)  # (once: pressed again, Start doesn't wait)
		await get_tree().create_timer(1.0).timeout
		if not Net.in_game:
			# --press-start: as the lobby's Start does (a countdown for anyone not ready)
			if args.has("press-start"):
				Net.request_start()
			else:
				Net.start_game()


func _curtain(mode: String) -> Curtain:
	for c in _curtain_layer.get_children():
		c.queue_free()
	var cur := Curtain.new()
	cur.mode = mode
	_curtain_layer.add_child(cur)
	return cur


## The title carries on from the boot splash (the same picture), wakes the
## map and hands it to the menu, which lies on the same map: only the title
## gives way to the menu.
func _intro() -> void:
	var cur := _curtain("intro")
	# --intro-at=SECONDS (with --curtain): hold the title at that moment (screenshots;
	# 0 is the boot splash, which is rendered this way)
	if args.has("intro-at"):
		cur.hold_at = float(args["intro-at"])
		TopoBackdrop.hold(cur.hold_at)
	while is_instance_valid(cur) and not cur.title_done():
		await get_tree().process_frame
	if is_instance_valid(cur):
		if menu:
			menu.arrive()
		cur.finish(1.8)


func _mission_text(s: Dictionary) -> Array:
	var pl: Dictionary = s.get("players", {})
	var me: int = multiplayer.get_unique_id()
	var team := int(pl[me].team) if pl.has(me) else -1
	var what := ""
	var side := ""
	if String(s.get("mission", "")) != "":
		var md := MissionList.find(String(s.mission))
		side = Defs.TEAM_NAMES[int(md.side)]
		return [String(md.title), [["SIDE", side], ["FORCE", String(md.force)], ["AREA", String(md.area)], ["CONDITIONS", "Assessing"]], String(md.op), String(md.brief)]
	if String(s.get("scenario", "")) != "":
		what = "Scenario: %s" % String(s.scenario).capitalize()
	elif team < 0:
		what = "Observe: two AI commanders fight for the town"
	else:
		var humans := 0
		for id in pl:
			if int(pl[id].team) >= 0:
				humans += 1
		what = ("Command the %s against the AI" % Defs.TEAM_NAMES[team]) if humans <= 1 else ("%d commanders, %s" % [humans, "co-op" if s.get("ai_fill", true) else "head to head"])
	side = Defs.TEAM_NAMES[team] if team >= 0 else "Observer"
	var rows := [["SIDE", side], ["AREA", "Mountain valleys, rivers and towns, %d x %d m" % [int(s.get("map_size", 1024)), int(s.get("map_size", 1024))]]]
	if String(s.get("scenario", "")) == "" and not (s.get("ai_teams", []) as Array).is_empty():
		var lv := []
		for t in s.get("ai_teams", []):
			var n := String(Defs.AI_LEVELS[Defs.ai_level_of(s, int(t))].name)
			if not n in lv:
				lv.append(n)
		rows.append(["AI", " / ".join(lv)])
	rows.append(["CONDITIONS", "Assessing"])
	return [what, rows]


func _on_game_start(s: Dictionary) -> void:
	var cur: Curtain = null
	if _curtains:
		cur = _curtain("loading")
		var mt := _mission_text(s)
		cur.brief(int(s.get("seed", 1)), String(mt[0]), mt[1], String(mt[2]) if mt.size() > 2 else "", String(mt[3]) if mt.size() > 3 else "")
		cur.set_stage("Preparing the battlefield", 0.02)
		await get_tree().process_frame
		await get_tree().process_frame
		# Starting immediately after launch must not block the curtain on script compilation.
		while ResourceLoader.load_threaded_get_status(GameScripts.WORLD) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not is_instance_valid(cur):
				return
			await get_tree().process_frame
		if not is_instance_valid(cur):
			return
		# The battle's biome noise, on a worker while the loading screen draws
		# (most of a second of the frame that sets the world up otherwise)
		var terrain_script := GameScripts.load_script(GameScripts.TERRAIN)
		while terrain_script.call("biome_later", s):
			await get_tree().process_frame
			if not is_instance_valid(cur):
				while terrain_script.call("biome_later", s):
					OS.delay_msec(5)  # (nothing left running on a worker)
				return
		cur.set_stage("Surveying the ground", 0.14)
	if menu:
		menu.visible = false
	Settings.set_ui_menu(false)
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
	# (a standby simulation) the battlefield it laid out ahead, if this is the
	# battle it was laid out for
	var given := false
	if is_instance_valid(_ahead):
		if bool(_ahead.get("waiting")) and LocalServer.fits(_ahead.get("settings"), s):
			world = _ahead
			given = true
		else:
			_ahead.name = "OldWorld"
			_ahead.queue_free()
		_ahead = null
	if not given:
		world = GameScripts.load_script(GameScripts.WORLD).new()
		world.name = "World"
		world.settings = s
		add_child(world)
	if cur:
		world.build_stage.connect(func(text: String, frac: float) -> void:
			if is_instance_valid(cur):
				cur.set_stage(text, frac))
	if OS.has_feature("web"):
		world.visible = false
	# (with a window, a frame of the loading screen between its stages: World._breathe)
	if given:
		world.give_battle(s)
		if world.building:
			await world.built
	else:
		await world.build()
	if not is_instance_valid(world):
		GameScripts.view_built()
		return
	_view_built_when_loaded(world)
	if OS.has_feature("web"):
		_reveal_next_frame(world)
	world.game_ended.connect(_on_game_ended)
	# a headless client says which after-action report it was sent (multiplayer tests)
	if not world.srv and DisplayServer.get_name() == "headless":
		world.report_updated.connect(func() -> void:
			var r: Dictionary = world.report
			var sd: Array = r.get("sides", [{}, {}])
			print("CLIENT report t=%.0f full=%s commanders=%d units=%d samples=%d enemy_known=%s" % [float(r.get("t", 0.0)), str(r.get("full", false)),
				(r.get("players", []) as Array).size(), (r.get("units", []) as Array).size(), (r.get("tl", []) as Array).size(),
				str(not (sd[1 - maxi(0, world.local_team)] as Dictionary).is_empty())]))
	# a battle the player fights in (not one they watch, nor a test setup, nor
	# a test run unless it asks with --record-battles, like the service record)
	# counts towards their rank, from when it's under way (_process)
	_battle_pending = world.local_team >= 0 and not s.has("scenario") and Online.record_battles
	if cur and is_instance_valid(cur):
		_warm_up(cur)
	if args.has("focus") and world.cam:
		var f := String(args.focus).split(",")
		world.cam.focus(Vector3(float(f[0]), 0, float(f[1])))
		world.focused = true
		if world.director:
			world.director.active = false
	if args.has("pitch") and world.cam:
		world.cam.pitch_deg = float(args["pitch"])
	if args.has("cam-yaw") and world.cam:
		world.cam.yaw = float(args["cam-yaw"])
	if args.has("zoom") and world.cam:
		world.cam.target_dist = float(args.zoom)
		world.cam.dist = float(args.zoom)
	# --coop-demo[=N]: N made-up co-commanders on your side, at work beside you;
	# --bot-presence: this (test) client's presence is made up and really sent
	if args.has("coop-demo"):
		world.coop.start_demo(int(args["coop-demo"]))
	if args.has("bot-presence"):
		world.coop.start_bot()
	# --keys-test: the key bindings end to end (matching, rebinding, the Controls page)
	if args.has("keys-test") and world.cam:
		var kts := _test_script("res://scripts/test/keys_test.gd")
		if kts:
			var kt: Node = kts.new()
			kt.set("world", world)
			world.add_child(kt)
	# --cam-test: drive the camera through its controls and check each one
	if args.has("cam-test") and world.cam:
		var cts := _test_script("res://scripts/test/cam_test.gd")
		if cts:
			var ct: Node = cts.new()
			ct.set("world", world)
			world.add_child(ct)


## A script only tests use, loaded when its switch is given (not preloaded, so
## it doesn't compile at every launch). Exported builds leave them out
## (export_presets.cfg): there it says so and fails the run.
func _test_script(path: String) -> Script:
	if ResourceLoader.exists(path):
		return load(path)
	print("%s isn't in this build: run the game from source" % path.get_file())
	TestRun.fail()
	return null


## (tests) How many men and vehicles we command.
func _mine() -> int:
	var n := 0
	for s in world.soldiers:
		if s.owner_peer == world.local_peer and s.life != s.Life.DEAD:
			n += 1
	for v in world.vehicles:
		if v.owner_peer == world.local_peer and not v.gone:
			n += 1
	return n


var _fx_next := 2.0
var _trace_t := 0.0
var _tf_t := 0.0
var _trace_f: FileAccess = null
var _fx_i := 0
var _sd_next := 2.0
var _sd_i := 0


## Visual test: rounds fired at each kind of surface in a row across the
## camera's focus - earth, stone, sandbags, wood, leaves, steel, a man - from
## a little way off (no damage). --shot-demo=hmg fires that gun only;
## --shot-demo-every=1.5 fires a volley at all of them at once that often;
## --shot-demo-cannon also fires a tank gun now and then; --shot-demo-range=M
## fires from M metres back (tracers' streaks at night).
func _shot_demo() -> void:
	if world.time < _sd_next or world.cam == null:
		return
	var guns := ["rifle", "mg", "hmg", "smg"]
	var snd: String = String(args["shot-demo"]) if String(args["shot-demo"]) != "1" else guns[(_sd_i / 21) % guns.size()]
	var every := float(args.get("shot-demo-every", 0.09 if snd in ["mg", "hmg", "minigun", "ac"] else 0.13))
	_sd_next = world.time + every
	var fx = world.fx
	var kinds := [fx.HIT_DIRT, fx.HIT_STONE, fx.HIT_SAND, fx.HIT_WOOD, fx.HIT_LEAVES, fx.HIT_METAL, fx.HIT_FLESH]
	var c: Vector3 = world.cam.focus_pos
	var pick: Array = range(kinds.size()) if every > 0.5 else [_sd_i % kinds.size(), (_sd_i + 3) % kinds.size()]
	for i: int in pick:
		var x := (i - 3) * 2.2
		var to := c + Vector3(x + randf_range(-0.3, 0.3), 0.0 if i == 0 else randf_range(0.6, 1.2), -3.0 + randf_range(-0.3, 0.3))
		var from := c + Vector3(x * 0.4 + (4.0 if i % 2 == 0 else -4.0), 1.3, float(args.get("shot-demo-range", 6.0)))
		fx.play([fx.SHOT, from, to, kinds[i], snd, -1])
	_sd_i += 1
	if args.has("shot-demo-cannon") and (every > 0.5 or _sd_i % 40 == 0):
		if _sd_i % 2 == 0:
			fx.play([fx.CANNON, c + Vector3(7, 2.3, 4), c + Vector3(-8, 0.5, -30)])
		else:
			fx.play([fx.LAUNCH, c + Vector3(6, 1.5, 3), Vector3(-0.3, 0.05, -1).normalized()])


var _td_next := 2.0
var _td_i := 0


## Visual test: real grenades, rockets and shells thrown across the camera's
## focus, one every --throw-every seconds (2.5): --throw-demo=frag, smoke,
## rocket, recoilless, atgm, mortar, arty, grad, or several with commas, in turn.
func _throw_demo() -> void:
	if world.time < _td_next or world.cam == null or not world.srv:
		return
	_td_next = world.time + float(args.get("throw-every", 2.5))
	var kinds := String(args["throw-demo"]).split(",")
	if kinds[0] == "1":
		kinds = PackedStringArray(["frag"])
	var kind := kinds[_td_i % kinds.size()]
	_td_i += 1
	var c: Vector3 = world.cam.focus_pos
	c.y = world.ground_y(c)
	var to: Vector3 = c + Vector3(world.rng.randf_range(-3.0, -1.0), 0.0, world.rng.randf_range(-3.0, -2.0))
	match kind:
		"frag", "smoke":
			var from: Vector3 = c + Vector3(-10.0, 1.7, -4.0)
			from.y = world.ground_y(from) + 1.7
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "vel": world.combat.ballistic_vel(from, to), "thrower": -1, "fuse": float(args.get("throw-fuse", 3.4)) if kind == "frag" else 1.0})
		"rocket", "recoilless", "atgm":
			var from: Vector3 = c + Vector3(-34.0, 1.5, 6.0)
			from.y = world.ground_y(from) + 1.5
			var dir: Vector3 = (to + Vector3(0, 0.4, 0) - from).normalized()
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "vel": dir * (90.0 if kind == "recoilless" else (20.0 if kind == "atgm" else 60.0)), "thrower": 0, "target": to})
			world.fx_event([world.fx.LAUNCH, from, dir])
		_:
			var from: Vector3 = c + Vector3(-70.0, 0.5, 20.0)
			world.spawn("projectile", {"ptype": kind, "team": 1, "pos": from, "origin": from, "target": to, "T": float(args.get("throw-t", 3.0)), "thrower": 0})


## Visual test: fires explosions of every size near the camera focus (no damage).
func _fx_demo() -> void:
	if world.time < _fx_next:
		return
	var sizes := [1.0, 1.4, 0.4, 2.0, 1.2]
	var sz: float = float(args["fx-demo"]) if String(args["fx-demo"]) != "1" else sizes[_fx_i % sizes.size()]
	var c: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
	var off := Vector3(-6 + (_fx_i % 3) * 6.0, 0.0, -3 + (_fx_i % 2) * 5.0)
	if args.has("fx-off"):
		# (every burst on one spot: --fx-off=X,Z from the camera's focus)
		var fo := String(args["fx-off"]).split(",")
		off = Vector3(float(fo[0]), 0.0, float(fo[1]) if fo.size() > 1 else 0.0)
	var at: Vector3 = c + off
	at.y = world.ground_y(at) + float(args.get("fx-up", 0.1))
	world.fx.play([world.fx.EXPLODE, at, sz, String(args.get("fx-kind", "he"))])
	_fx_i += 1
	_fx_next = world.time + float(args.get("fx-every", 2.5))


func _on_game_ended(w: int) -> void:
	if world == null:
		return
	if not world.srv:
		Net.forget_rejoin()  # nothing to go back to
	var reporting: bool = world.local_team >= 0 and Online.battle_open()
	if world.local_team >= 0:
		Online.battle_end("win" if w == world.local_team else "loss", world.time)
	if world.srv and (args.has("stats") or args.has("quit-on-win")):
		print("WINNER %s at t=%.0f" % [Defs.TEAM_NAMES[w], world.time])
		print("FINAL ", world.debug_stats())
		print("REPORT ", world.battle.summary())
	if args.has("quit-on-win"):
		if reporting:
			# what the battle was worth to the account (tests of the rank)
			var rep: Dictionary = await Online.battle_reported
			print("BATTLE %s rank=%d xp=%d icon=%s" % [JSON.stringify(rep), Online.rank, Online.xp, Online.icon])
		TestRun.quit(get_tree())


var _def_step := 0
var _pit_id := 0


## Test helper: lay a trench line by "dragging", build a mortar pit, then call a fire mission.
func _bot_defense() -> void:
	var fob: Node3D = null
	for st in world.structures:
		if st.skind == "fob" and st.team == world.local_team:
			fob = st
	if fob == null:
		return
	var fwd := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
	if _def_step == 0 and world.time > 3.0:
		_def_step = 1
		var items := []
		var a := fob.position + fwd * 22.0 + Vector3(-12, 0, 0)
		for i in 4:
			items.append([a + Vector3(6.0 * (i + 0.5), 0, 0), 0.0])
		world.send_cmd({"t": "build_many", "kind": "trench", "items": items, "squads": []})
		print("BOT: trench line of 4 ordered")
	elif _def_step == 1 and world.time > 5.0:
		_def_step = 2
		for i in 12:
			var p := fob.position - fwd * 14.0 + Vector3(-10.0 + i * 2.0, 0, 0)
			if world.placement_error(world.local_team, "mortar_pit", p, 0.0) == "":
				world.send_cmd({"t": "build", "kind": "mortar_pit", "pos": p, "yaw": 0.0, "squads": []})
				print("BOT: mortar pit ordered at ", p)
				break
	elif _def_step == 2:
		for st in world.structures:
			if st.skind == "mortar_pit" and st.team == world.local_team and st.built and st.gunner != null:
				_pit_id = st.eid
				_def_step = 3
				print("BOT: mortar pit built and crewed at t=%.0f" % world.time)
				world.send_cmd({"t": "fire_mission", "building": _pit_id, "pos": fob.position + fwd * 120.0, "kind": "he"})
				print("BOT: fire mission called")


var _bot_step := 0


## Test helper: issue a few real commands as the local player.
func _bot_cmds() -> void:
	var mine := {}
	var eng := []
	for s in world.soldiers:
		if s.owner_peer == world.local_peer and s.sid != 0:
			mine[s.sid] = true
			if Defs.UNITS[s.utype].get("engineer", false) and not s.sid in eng:
				eng.append(s.sid)
	if _bot_step == 0 and world.time > 4.0 and not mine.is_empty():
		_bot_step = 1
		var riflemen := []
		for sid in mine:
			if not sid in eng:
				riflemen.append(sid)
		world.send_cmd({"t": "move", "squads": riflemen, "pos": Vector3(0, 0, 40), "face": Vector3.FORWARD})
		print("BOT: move sent for ", riflemen)
	elif _bot_step == 1 and world.time > 6.0:
		_bot_step = 2
		var fob: Node3D = null
		for st in world.structures:
			if st.skind == "fob" and st.team == world.local_team:
				fob = st
		if fob:
			for i in 12:
				var p := fob.position + Vector3(-12.0 + i * 2.0, 0, -14.0 - (i % 3) * 3.0)
				if world.placement_error(world.local_team, "sandbags", p, 0.0) == "":
					world.send_cmd({"t": "build", "kind": "sandbags", "pos": p, "yaw": 0.0, "squads": eng})
					print("BOT: build sandbags at ", p)
					break
	elif _bot_step == 2 and world.time > 8.0:
		_bot_step = 3
		world.send_cmd({"t": "chat", "text": "hello from %s" % Net.my_name})
	elif _bot_step == 3 and world.time > 10.0:
		_bot_step = 4
		var fwd := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
		var ids := mine.keys()
		world.send_cmd({"t": "defend", "squads": ids, "pos": Vector3(0, 0, 30) * (-fwd.z), "face": fwd})
		print("BOT: defend sent")
	elif _bot_step == 4 and world.time > 16.0:
		_bot_step = 5
		var fwd2 := Vector3.FORWARD if world.local_team == 0 else Vector3.BACK
		world.send_cmd({"t": "assault", "squads": mine.keys(), "pos": fwd2 * 20.0, "face": fwd2})
		print("BOT: assault sent")
	elif _bot_step == 5 and world.time > 24.0:
		_bot_step = 6
		for s in world.soldiers:
			if s.owner_peer == world.local_peer and s.life == s.Life.ALIVE:
				world.send_cmd({"t": "unit", "soldier": s.eid, "o": "move", "pos": s.position + Vector3(6, 0, 0), "face": Vector3.ZERO})
				world.send_cmd({"t": "unit", "soldier": s.eid, "o": "throw", "pos": s.position + Vector3(10, 0, -15), "kind": "smoke"})
				print("BOT: unit orders sent to ", s.sname)
				break
	elif _bot_step == 6 and world.time > 30.0:
		_bot_step = 7
		for sid in mine:
			var sq = world.squads.get(sid) if world.srv else null
			if sq:
				print("BOT: squad %d order=%s" % [sid, sq.order])
		world.send_cmd({"t": "retreat", "squads": mine.keys()})
		print("BOT: retreat sent")


## A browser compiles each shader the first time it's drawn, all within that
## frame: the battlefield stays out of sight until the frame after it's built,
## so building it and compiling for it come as separate waits, neither long
## enough for the browser to call the page unresponsive.
func _reveal_next_frame(w: Node3D) -> void:
	w.visible = false
	await get_tree().process_frame
	if is_instance_valid(w):
		w.visible = true


const WARM_UP_FRAMES := 24
## (the frames are what compile the shaders; the time is for a computer that
## draws them faster than the pipelines made in the background are ready)
const WARM_UP_MS := 600
const MINIMAP_WAIT_MS := 5000  # the longest the loading screen waits for the minimap's first bake


## What the menu read ahead for the battle's view is let go once the view
## has loaded, not as soon as build() returns: a client builds most of its
## view after that (World._load_tick), the first soldier drawn in full
## included (World._view_warm_up), and let go of so soon his character, rifle
## and clips were read from disk again, most of a second of one frame of the
## loading screen.
func _view_built_when_loaded(w: Node) -> void:
	while is_instance_valid(w) and not bool(w.get("loaded")):
		await get_tree().process_frame
	GameScripts.view_built()


## After the build: hold the loading screen while the first frames render
## (and compile their shaders) behind it, then fade into the battlefield. A
## client's battle is still on its way from the host then: the screen stays up
## until all of it is here and built (World.loaded), saying how far it has got.
func _warm_up(cur: Curtain) -> void:
	var w := world
	while is_instance_valid(w) and not w.loaded:
		if not is_instance_valid(cur):
			return
		await get_tree().process_frame
	if not is_instance_valid(w) or w != world or not is_instance_valid(cur):
		return
	if world.atmo:
		cur.add_line("CONDITIONS", String(Curtain.MOOD_TEXT.get(world.atmo.mood, world.atmo.mood.capitalize())))
	cur.set_stage("Deploying forces", 0.72)
	var f0 := Engine.get_frames_drawn()
	var t0 := Time.get_ticks_msec()
	# (the minimap asked first, so its bake starts with the warm-up's first frame)
	while world and ((not _minimap_warm(world) and Time.get_ticks_msec() - t0 < MINIMAP_WAIT_MS)
			or world.client_loading() or bool(world.get("view_warming")) or Engine.get_frames_drawn() < f0 + WARM_UP_FRAMES or Time.get_ticks_msec() - t0 < WARM_UP_MS):
		if not is_instance_valid(cur):
			return
		var k := clampf(float(Engine.get_frames_drawn() - f0) / WARM_UP_FRAMES, 0.0, 1.0)
		cur.set_stage("Final checks" if k > 0.6 else "Deploying forces", 0.72 + 0.28 * k)
		await get_tree().process_frame
	if is_instance_valid(cur):
		cur.set_stage("Ready", 1.0)
		cur.finish(2.2)


## The minimap's first bake, behind the loading screen (HudMinimap.warm), not
## over the battle's first frames. (Named loosely: the menu's scripts mustn't
## name the game's classes.)
func _minimap_warm(w: Node) -> bool:
	var hud: Object = w.get("hud")
	var map: Object = hud.get("minimap") if hud != null else null
	return map == null or bool(map.call("warm"))


## (a battle's simulation, kept for the next battle: LocalServer.release) The
## battle it fought goes, and its lobby with it, as when a host leaves one.
func _stand_by_again() -> void:
	if is_instance_valid(_ahead):
		_ahead.name = "OldWorld"
		_ahead.queue_free()
	_ahead = null
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
		world = null
	Net.leave()


var _ahead: Node = null  # (a standby simulation) the world laid out ahead of its battle


## (a standby simulation) Lays a battlefield out before its battle is
## started: the world waits, built but for its forces (World.ahead), for
## _on_game_start to give it the battle. One laid out for other settings goes
## (and with no settings, none is laid out in its place).
func _lay_out_ahead(s: Dictionary) -> void:
	if is_instance_valid(_ahead):
		_ahead.name = "OldWorld"
		_ahead.queue_free()
	_ahead = null
	if s.is_empty():
		return
	_ahead = GameScripts.load_script(GameScripts.WORLD).new()
	_ahead.name = "World"
	_ahead.set("settings", s)
	_ahead.set("ahead", true)
	add_child(_ahead)
	_ahead.call("build")


func _on_net_error(msg: String) -> void:
	# a test client whose host ends the battle first (its own --quit-after,
	# counted from the start, runs out before the client's, counted from when
	# the world reached it) reports what it had and quits, rather than waiting
	# at the menu for a world that won't come back
	if _quit_at > 0.0 and world and not world.srv and world.has_meta("world_at"):
		_quit_at = -1.0
		_client_summary(" host_left=1")
		TestRun.quit(get_tree())
		return
	return_to_menu(msg)


## The CLIENT line a test client prints when it quits (docs/DEVELOPMENT.md, "Host / client").
func _client_summary(extra: String) -> void:
	var counts := {}
	var enemy := 0
	for e in world.entities.values():
		counts[e.ekind()] = int(counts.get(e.ekind(), 0)) + 1
		if e.team >= 0 and e.team != world.local_team:
			enemy += 1
	counts["ENEMY_KNOWN"] = enemy
	print("CLIENT entities=%d %s time=%.1f team_info=%s waited=%.1f team=%d mine=%d%s" % [world.entities.size(), str(counts), world.time, str(world.team_info[0].get("supply", -1)), float(world.get_meta("world_at", -1.0)), world.local_team, _mine(), extra])


func return_to_menu(msg: String) -> void:
	if is_instance_valid(replay_viewer):
		replay_viewer.queue_free()
		replay_viewer = null
	stop_replay_sim()

	if args.has("perf-json"):
		push_error("Benchmark interrupted: " + msg)
		get_tree().quit(1)
	# (its simulation, loaded and running, is kept for the next battle)
	LocalServer.release(world != null and bool(world.get("loaded")))
	if args.is_empty() or args.has("prewarm"):
		LocalServer.want_standby()  # (the next battle's)
	if _curtains:
		_intro()
	if not args.has("timescale"):
		Engine.time_scale = 1.0
	if world and Online.battle_open():
		Online.battle_end("left", world.time)
	if world:
		if world.recording:
			world.recording.finish()
		world.name = "OldWorld"
		world.queue_free()
		world = null
	Net.leave()
	Settings.set_ui_menu(true)
	if menu:
		menu.show_menu(msg)


var _ms_i := -1
var _ms_t := 0.0


## --model-sheet=key1,key2,... (or a family: nato, csat, indep, civ, heli,
## plane, boat, all) --sheet-dir=DIR [--side=0|1] [--sheet-yaw=radians]
## [--sheet-cat=infantry] (another Field Manual category's pages: men by unit key):
## puts each model on the Field Manual's turntable in turn and saves the
## preview as DIR/KEY.png, then quits. For checking models as they're built.
func _model_sheet_tick() -> void:
	var spec := String(args["model-sheet"])
	var keys: Array[String] = []
	# (a family's models are listed in its builder, scripts/game/vehicles/vm_<family>.gd;
	# the fixed-wing ones span several builders, which VehicleModels gathers)
	if spec in ["nato", "csat", "usarmy", "russia", "indep", "civ", "heli", "boat"]:
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/vm_%s.gd" % spec).KEYS)
	elif spec == "plane":
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/vehicle_models.gd").plane_keys())
	elif spec == "all":
		keys.assign(GameScripts.load_script("res://scripts/game/vehicles/vehicle_models.gd").family_keys())
	else:
		for k in spec.split(","):
			keys.append(k)
	var now := Time.get_ticks_msec() / 1000.0
	if _ms_i >= 0 and now < _ms_t:
		return
	if _ms_i >= 0 and _ms_i < keys.size():
		var img := get_viewport().get_texture().get_image()
		var w := img.get_width()
		var h := img.get_height()
		var r := Rect2i(int(w * 0.3425), int(h * 0.102), int(w * 0.6235), int(h * 0.467))
		img.get_region(r).save_png(String(args.get("sheet-dir", "user://")).path_join(keys[_ms_i] + ".png"))
	_ms_i += 1
	if _ms_i >= keys.size():
		TestRun.quit(get_tree())
		return
	menu.open_manual(String(args.get("sheet-cat", "model")), keys[_ms_i], int(args.get("side", 0)))
	if args.has("sheet-yaw"):
		menu.manual._yaw = float(args["sheet-yaw"])
		menu.manual._idle_t = 99.0
	# (from now: the first page waits for the manual to be built)
	_ms_t = Time.get_ticks_msec() / 1000.0 + 1.4


func _exit_tree() -> void:
	stop_replay_sim()
	# quitting while the game's classes still compile behind the title (the
	# Quit button, a closed window, a menu screenshot): wait for them, rather
	# than leave the compile cut off half-way through
	GameScripts.finish_compile()


func _process(_dt: float) -> void:
	if args.has("startup-trace") and Time.get_ticks_msec() < 9000:
		print("FRAME t=%d ms frames=%d dt=%.0f ms" % [Time.get_ticks_msec(), Engine.get_frames_drawn(), _dt * 1000.0])
	if world == null:
		if _warm_view:
			GameScripts.warm_view(WARM_VIEW_US)
		# --manual=category[,entry[,side]]: open the field manual on a page
		if args.has("manual") and menu and not has_meta("manual_open") and Time.get_ticks_msec() > 800:
			set_meta("manual_open", true)
			var mp := String(args["manual"]).split(",")
			menu.open_manual(mp[0], mp[1] if mp.size() > 1 else "", int(mp[2]) if mp.size() > 2 else -1)
		if args.has("model-sheet") and menu and Engine.get_frames_drawn() > 20:
			_model_sheet_tick()
		if args.has("menu-op") and menu and not has_meta("op_open") and Engine.get_frames_drawn() > 5:
			set_meta("op_open", true)
			menu._open_op(int(args["menu-op"]))
		# --menu-update=X.Y.Z[,available|downloading|ready|failed]: the update
		# notice, as if GitHub had that release (screenshots)
		if args.has("menu-update") and not has_meta("update_shown") and Engine.get_frames_drawn() > 5:
			set_meta("update_shown", true)
			var mu := String(args["menu-update"]).split(",")
			var st: int = ["available", "downloading", "ready", "failed"].find(mu[1] if mu.size() > 1 else "available") + 1
			Updater.pretend(mu[0], st)
		# --menu-panel=browse|host|account|record|rename|settings|insignia|op|perks: the server browser,
		# the host setup, the sign-in panel, the service record (signed in; rename: the account
		# page with its callsign rename open), the settings, the insignia, Play vs AI's new operation
		if args.has("menu-panel") and menu and not has_meta("panel_open") and Engine.get_frames_drawn() > 5:
			set_meta("panel_open", true)
			match String(args["menu-panel"]):
				"account":
					menu._open_account()
				"record":
					menu._open_record()
				"rename":
					# (--rename-text=NAME: as if that had been typed into it)
					menu._open_insignia(true)
					if args.has("rename-text"):
						menu.acct_rename_edit.text = String(args["rename-text"])
						menu._rename_check()
				"settings":
					menu.open_settings()
					menu.settings_panel._show_tab(String(args.get("settings-tab", "interface")))
				"host":
					menu._open_host({"mode": String(args.get("host-mode", "coop"))})
				"insignia":
					menu._open_insignia()
				"op":
					menu._open_op(0)
				"perks":
					# (--perk-demo: a made-up profile in a file of its own, some
					# points earned and spent, for screenshots)
					if args.has("perk-demo"):
						HoldoutPerks.path = "user://holdout_demo.cfg"
						DirAccess.remove_absolute(HoldoutPerks.path)
						HoldoutPerks.bank(0, 140, 7, 2, false)
						for id: String in ["supply", "convoys", "wire", "extra", "four"]:
							HoldoutPerks.buy(0, id)
					menu._open_perks()
				_:
					menu._open_browser()
		# --browse-pick=TEXT: choose that battle in the server browser once it's listed
		if args.has("browse-pick") and menu and menu.browser and menu.browser.visible and not has_meta("browse_picked"):
			if menu.browser.pick(String(args["browse-pick"])):
				set_meta("browse_picked", true)
		# --open-battle (with --menu-panel=record): open the newest battle's after-action report
		if args.has("open-battle") and menu and menu.rec_list and menu.rec_list.get_child_count() > 0 and not has_meta("battle_open"):
			set_meta("battle_open", true)
			(menu.rec_list.get_child(0) as Button).pressed.emit()
		# --menu-missions[=KEY]: open the Missions panel (on that mission)
		if args.has("menu-missions") and menu and not has_meta("ms_open") and Engine.get_frames_drawn() > 5:
			set_meta("ms_open", true)
			if String(args["menu-missions"]) != "1":
				menu._ms_key = String(args["menu-missions"])
			menu._open_missions()
		# (the first frame can take seconds to arrive: count frames drawn, not time)
		if args.has("menu-shot") and Engine.get_frames_drawn() > 30 and Time.get_ticks_msec() > float(args.get("shot-at", 2.5)) * 1000.0 and not _shot_done:
			_shot_done = true
			get_viewport().get_texture().get_image().save_png(String(args["menu-shot"]))
			TestRun.quit(get_tree())
		return
	if world.building:
		return  # (a browser draws the loading screen between its stages: World.build)
	# the map is built and the battle under way: start the clock on it (not
	# before: building the map holds up everything, a request included)
	if _battle_pending and world.time > 1.0 and world.loaded:
		_battle_pending = false
		Online.battle_begin()
	if not world.srv and not world.has_meta("world_at") and not world.client_loading() and not world.entities.is_empty():
		world.set_meta("world_at", world.time)
	var view_time: float = world.time if world.srv else world.time - float(world.get_meta("world_at", CLIENT_WAIT))
	# --trace=path.csv: every half second, where each man is and what he's doing
	# (for plotting squad movement and posture over a fight)
	if args.has("trace") and world.srv and world.time >= _trace_t:
		_trace_t = world.time + 0.5
		if _trace_f == null:
			_trace_f = FileAccess.open(String(args["trace"]), FileAccess.WRITE)
			_trace_f.store_line("t,eid,team,sid,x,z,yaw,life,posture,act,task,goal,cover,supp,phase,role")
			var sf := FileAccess.open(String(args["trace"]) + ".structs", FileAccess.WRITE)
			for st in world.structures:
				if not st.gone:
					sf.store_line("%s,%.2f,%.2f,%.2f,%.2f,%.2f" % [st.skind, st.position.x, st.position.z, st.yaw, st.size.x, st.size.z])
			sf.close()
		for s in world.soldiers:
			if s.gone:
				continue
			var ph := ""
			var role := ""
			if s.squad and s.squad.plan:
				var inf: Array = s.squad.plan.info()
				ph = str(inf[0])
				role = "asl"
				for el in s.squad.plan.support:
					if el.sq == s.squad:
						role = "sup"
			_trace_f.store_line("%.1f,%d,%d,%d,%.2f,%.2f,%.2f,%d,%d,%d,%s,%s,%d,%d,%s,%s" % [world.time, s.eid, s.team, s.squad.sid if s.squad else -1, s.position.x, s.position.z, s.rotation.y, s.life, s.posture, s.act, s.task, s.goal_kind, (s.cover_type if s.at_cover else -1), int(s.suppression), ph, role])
		_trace_f.flush()
	if _stats_every > 0.0 and world.srv and world.time >= _stats_t:
		_stats_t = world.time + _stats_every
		print(world.debug_stats())
	# --sampler-audit: every scene shader drawn by then keeps to Compatibility's
	# texture units (ShaderBudget), or the run fails
	if args.has("sampler-audit") and not has_meta("sampler_audit") and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)):
		set_meta("sampler_audit", true)
		GameScripts.load_script("res://scripts/game/rendering/shader_budget.gd").print_audit(get_tree().root)
	# --lod-audit: what every script's models draw, and how much has a level of detail
	if args.has("lod-audit") and not has_meta("lod_audit") and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)):
		set_meta("lod_audit", true)
		GameScripts.load_script("res://scripts/game/rendering/model_lod.gd").print_audit(get_tree().root)
	if args.has("screenshot") and not _shot_done and not world.client_loading() and view_time >= float(args.get("shot-at", 8.0)) + _shot_i * float(args.get("shot-every", 0.5)):
		var path := String(args.screenshot)
		var count := int(args.get("shots", 1))
		if count > 1:
			path = path.get_basename() + "_%d.png" % _shot_i
		var img := get_viewport().get_texture().get_image()
		img.save_png(path)
		print("screenshot saved ", path)
		if args.has("dump-structs"):
			_dump_structs()
		_shot_i += 1
		# --stats-tab=all: the next shot is of the next tab
		if String(args.get("stats-tab", "")) == "all" and world.hud:
			var tabs: Array = GameScripts.load_script(GameScripts.STATS_PANEL).TABS
			var key: String = tabs[_shot_i % tabs.size()][0]
			for sp in [world.hud.stats_panel, world.hud.aar_panel]:
				if sp != null and is_instance_valid(sp) and sp.is_visible_in_tree():
					sp.show_tab(key)
		if _shot_i >= count:
			_shot_done = true
			if not args.has("quit-after"):
				TestRun.quit(get_tree())
	if args.has("perf-at"):
		# Both processes warm up by wall time after loading, even if simulation
		# is too slow to keep up; otherwise the client exits before the report.
		if _perf_ready_ms < 0 and not world.client_loading() and not world._local_loading:
			_perf_ready_ms = Time.get_ticks_msec()
		if _perf_t0 > 0:
			var frame_now := Time.get_ticks_usec()
			if _perf_frame_us > 0:
				_perf_frame_samples.append((frame_now - _perf_frame_us) / 1000.0)
				if world.has_view and Engine.get_process_frames() % PerfProbe.RENDER_TIME_EVERY == 0:
					var viewport := get_viewport().get_viewport_rid()
					_perf_render_cpu.append(RenderingServer.viewport_get_measured_render_time_cpu(viewport) + RenderingServer.get_frame_setup_time_cpu())
					_perf_render_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(viewport))
					_perf_process.append(Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0)
					_perf_physics.append(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0)
			_perf_frame_us = frame_now
		if _perf_started and OS.has_environment("FL_DEBUG_HIDE"):
			_debug_hide(OS.get_environment("FL_DEBUG_HIDE").split(","))
		var pt := float(args["perf-at"])
		if _perf_ready_ms >= 0 and Time.get_ticks_msec() - _perf_ready_ms >= pt * 1000.0 and not _perf_started:
			_perf_started = true
			Engine.time_scale = 1.0
			_perf_t0 = Time.get_ticks_msec()
			_perf_frames = Engine.get_frames_drawn()
			_perf_frame_us = Time.get_ticks_usec()
			_perf_frame_samples.clear()
			_perf_render_cpu.clear()
			_perf_render_gpu.clear()
			_perf_process.clear()
			_perf_physics.clear()
			if world.has_view:
				RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
				if _anatomy == null:
					_anatomy = preload("res://scripts/ui/frame_anatomy.gd").new()
					_anatomy.world = world
					add_child(_anatomy)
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
			if world.nav:
				world.nav.profile_paths = true
		elif _perf_t0 > 0 and Time.get_ticks_msec() - _perf_t0 > maxf(1.0, float(args.get("perf-duration", 10))) * 1000.0:
			var fps := float(Engine.get_frames_drawn() - _perf_frames) / ((Time.get_ticks_msec() - _perf_t0) / 1000.0)
			# report once: with the clock cleared, a failure below can't repeat
			# all of this every frame until something kills the run
			_perf_t0 = 0
			var alive := 0
			for s in world.soldiers:
				if s.life != s.Life.DEAD:
					alive += 1
			print("PERF fps=%.1f server_tick_ms=%.2f entities=%d soldiers_alive=%d total_soldiers=%d vehicles=%d" % [fps, world.tick_ms, world.entities.size(), alive, world.soldiers.size(), world.vehicles.size()])
			print("PERF systems_ms=", JSON.stringify(world.prof))
			print("PERF nested_total_ms=", JSON.stringify(world.measured_details))
			var report := {"rendered": DisplayServer.get_name() != "headless", "fps": fps,
				"worker_threads": ProjectSettings.get_setting("threading/worker_pool/max_threads"),
				"render_thread_mode": ProjectSettings.get_setting("rendering/driver/threads/thread_model"),
				"detailed_timing": world.measure_details, "frames": _sample_report(_perf_frame_samples),
				"frame_changes": _frame_change_report(_perf_frame_samples), "ticks": _sample_report(world.measured_ticks),
				"render_cpu": _sample_report(_perf_render_cpu), "render_gpu": _sample_report(_perf_render_gpu), "process_cpu": _sample_report(_perf_process), "physics_cpu": _sample_report(_perf_physics),
				"anatomy_ms": _anatomy.report() if _anatomy != null else {},
				"worst_frames": _anatomy.worst if _anatomy != null else [],
				"static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC),
				"nodes": Performance.get_monitor(Performance.OBJECT_NODE_COUNT), "map_m": int(world.settings.get("map_size", 1024)),
				"loading_ms": world.loading_ms.duplicate(),
				"path_queue_peak": world.nav.path_queue_peak if world.nav else 0,
				"path_cache_hits": world.nav.path_cache_hits if world.nav else 0,
				"path_wait_max_ms": world.nav.path_wait_max_ms if world.nav else 0,
				"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				"render_objects": Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				"render_primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
				"render_passes": _render_passes(),
				"scenery_triangles": _scenery_triangles() if OS.has_environment("FL_DEBUG_SCENERY") else {},
				"soldiers_alive": alive, "systems_total_ms": world.measured_systems.duplicate(), "worst_tick": world.measured_worst_tick.duplicate(true),
				"nested_total_ms": world.measured_details.duplicate(), "nested_max_ms": world.measured_detail_max.duplicate(), "views_total_ms": world.measured_views.duplicate(),
				"events_since_start": world.stats.duplicate()}
			print("BENCHMARK ", JSON.stringify(report))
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
				for key in world.measured_systems:
					means[key] = float(world.measured_systems[key]) / samples.size()
				print("PERF ticks=%d p50_ms=%.2f p95_ms=%.2f max_ms=%.2f means_ms=%s" % [samples.size(), samples[samples.size() / 2], samples[mini(samples.size() - 1, ceili(samples.size() * 0.95) - 1)], samples.back(), JSON.stringify(means)])
			if world.nav:
				print("PERF paths=%d total_path_ms=%.2f max_path_ms=%.2f grid_searches=%d" % [world.nav.path_calls, world.nav.path_usec / 1000.0, world.nav.path_max_usec / 1000.0, world.nav.path_fallbacks])
			if OS.has_environment("FL_DEBUG_NODES"):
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
				for so in world.soldiers:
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
				for so in world.soldiers:
					if so.life == so.Life.DEAD and so.model and not so.model._baked:
						var k := "act=%s rag=%s done=%s vis=%s still=%d" % [so.Act.keys()[so.act], str(so.model.ragdoll != null), str(so.model.ragdoll_done), str(so.visible), so.model._still]
						why[k] = int(why.get(k, 0)) + 1
				print("UNBAKED ", why)
				print("BY OWNER ", owners)
			# a headless run draws nothing, so there's no picture to keep (asking
			# for one only gets an error), just the numbers above
			var img: Image = get_viewport().get_texture().get_image() if DisplayServer.get_name() != "headless" else null
			if img:
				img.save_png(String(args.get("perf-shot", "user://perf.png")))
			world.measure_ticks = false
			world.measure_details = false
			if world.nav:
				world.nav.profile_paths = false
			# (a hosted battle's simulation, measured, carries on: its players
			# are still in it and measuring their own frames)
			if not LocalServer.child and not LocalServer.relay and not args.has("quit-after"):
				TestRun.quit(get_tree())
	if args.has("fx-demo"):
		_fx_demo()
	if args.has("throw-demo"):
		_throw_demo()
	if args.has("shot-demo"):
		_shot_demo()
	if args.has("open-settings") and world.hud and world.time > 1.0 and not has_meta("opened"):
		set_meta("opened", true)
		world.hud.open_settings()
	if args.has("smoke-demo") and world.srv and world.time > 1.0 and not has_meta("smoked"):
		set_meta("smoked", true)
		var c: Vector3 = world.cam.focus_pos if world.cam else Vector3.ZERO
		world.spawn("projectile", {"ptype": "smoke", "team": 0, "pos": c + Vector3(4, 0.2, 0), "vel": Vector3.ZERO, "thrower": 0, "fuse": 0.0})
	if args.has("model-test") and world.cam and not has_meta("modeled"):
		set_meta("modeled", true)
		var x := -12.0
		for mk in String(args["model-test"]).split(","):
			var vm = GameScripts.load_script("res://scripts/game/vehicles/vehicle_models.gd").build(mk, 0, 7)
			world.add_child(vm.root)
			vm.root.position = world.cam.focus_pos + Vector3(x, float(args.get("model-y", 1.5)), 0)
			x += 24.0
	if args.has("demo-support") and world.srv and world.cam and world.time > float(args.get("demo-at", 2.0)) and not has_meta("demoed"):
		set_meta("demoed", true)
		var ddir := Defs.flat(world.cam.cam.global_transform.basis.x).normalized()
		world.rules.demo_support(String(args["demo-support"]), world.cam.focus_pos, ddir)
	# --research=KEY,KEY,...: those steps of the doctrine tree already done for
	# the side the player is on (Coalition for observers), and --research-q=KEY
	# under way at its first Research Post (pictures of the tree and the cards)
	if args.has("research") and world.srv and world.time > 0.5 and not has_meta("researched"):
		set_meta("researched", true)
		var rt := maxi(world.local_team, 0)
		for rk in String(args.research).split(","):
			if rk != "" and Defs.UPGRADES.has(rk):
				world.rules.apply_upgrade(rt, rk)
		if args.has("research-q"):
			for st in world.structures:
				if st.skind == "research" and st.team == rt and st.built:
					for rk in String(args["research-q"]).split(","):
						st.queue_research(world.local_peer, rk)
					break
	if args.has("bot-cmds"):
		_bot_cmds()
	if args.has("bot-defense"):
		_bot_defense()
	# --hover=squad|vehicle|enemy: the cursor rests on the nearest of the
	# player's own men (or vehicles, or the enemy's men in sight) to the middle
	# of the view (the hover cards), or with --hover-near=X,Z to that spot on
	# the ground (the selection and hover marks)
	if args.has("hover") and world.input and world.cam and world.time > 1.0:
		var hv := String(args.hover)
		var vsz2 := get_viewport().get_visible_rect().size
		var near := Vector3.INF
		if args.has("hover-near"):
			var hn := String(args["hover-near"]).split(",")
			near = Vector3(float(hn[0]), 0, float(hn[1]))
		var best_d := INF
		var best_p := Vector2(-1, -1)
		for e in (world.vehicles if hv == "vehicle" else world.soldiers):
			if (e.team == world.local_team) == (hv == "enemy") or not e.visible or e.gone:
				continue
			if hv != "vehicle" and (e.sid == 0 or e.life != 0):
				continue
			var hp3: Vector3 = e.position + Vector3(0, 0.9 if hv != "vehicle" else 1.2, 0)
			if world.cam.cam.is_position_behind(hp3):
				continue
			var sp: Vector2 = world.cam.cam.unproject_position(hp3)
			var d := sp.distance_to(vsz2 * Vector2(0.5, 0.45)) if near == Vector3.INF else Vector2(e.position.x - near.x, e.position.z - near.z).length()
			if d < best_d:
				best_d = d
				best_p = sp
		world.input.debug_mouse = best_p
	if args.has("cursor") and world.input:
		var cv := String(args.cursor).split(",")
		var vsz := get_viewport().get_visible_rect().size
		world.input.debug_mouse = Vector2(float(cv[0]) * vsz.x, float(cv[1]) * vsz.y)
		if args.has("order-mode"):
			world.input.order_mode = String(args["order-mode"])
		# --ping-wheel: hold the ping wheel open, the cursor on one of its spokes
		if args.has("ping-wheel") and not world.input.pinging:
			world.input.pinging = true
			world.input.ping_at = world.input.debug_mouse + Vector2(-48, 46)
			world.input._ping_ms = 0
		# --drag-from=x,z: an order held down at that spot and dragged out to
		# the cursor (its facing): the arrow, the ghosts, the cover they'd take
		if args.has("drag-from") and world.input.has_units():
			var df := String(args["drag-from"]).split(",")
			var dg := Vector3(float(df[0]), 0, float(df[1]))
			dg.y = world.ground_y(dg)
			world.input.rmb = true
			world.input.rmb_gp = dg
			world.input.rmb_start = world.cam.cam.unproject_position(dg)
		# --place=trench [--place-from=x,z]: preview building (a line) at the cursor
		if args.has("place") and world.input.place_kind == "" and not world.input.sel_squads.is_empty():
			world.input.start_place(String(args.place))
			if args.has("place-from"):
				var pf := String(args["place-from"]).split(",")
				world.input.place_a = GameScripts.load_script("res://scripts/game/structures/trench_net.gd").snap_pos(Vector3(float(pf[0]), 0, float(pf[1])))
				world.input.place_drag = true
	# --blast-at=x,z,size,time: a real explosion there (physics / ragdoll tests);
	# x,z of "f,dx" means dx metres beside the camera's focus, "v:kind,dx" beside
	# the first vehicle of that kind (sinking a boat on a headless host)
	if args.has("blast-at") and world.srv and not has_meta("blasted"):
		var ba := String(args["blast-at"]).split(",")
		if world.time >= float(ba[3]):
			set_meta("blasted", true)
			var bsz := float(ba[2])
			var bp := Vector3(float(ba[0]), 0.3, float(ba[1]))
			if ba[0] == "f" and world.cam:
				bp = world.cam.focus_pos + Vector3(float(ba[1]), 0.3, 0)
			elif ba[0].begins_with("v:"):
				for v in world.vehicles:
					if v.vkind == ba[0].substr(2):
						bp = Vector3(v.position.x + float(ba[1]), 0.3, v.position.z)
						break
			world.combat.explode(bp, {"dmg": 160.0 * bsz, "radius": 4.0 + bsz * 3.0, "fling": 8.0 + bsz * 4.0, "at": 300.0, "top": true, "src": null, "team": -1, "size": bsz})
	# --destroy-near=x,z,kind,time: the structure of that kind nearest x,z
	# destroyed at that time, the way enough damage destroys it (a single wall
	# knocked down, for the light probes' before-and-after)
	if args.has("destroy-near") and world.srv and not has_meta("destroyed_near"):
		var dn := String(args["destroy-near"]).split(",")
		if world.time >= float(dn[3]):
			set_meta("destroyed_near", true)
			var at := Vector3(float(dn[0]), 0, float(dn[1]))
			var best = null  # (untyped: the launch doesn't compile game classes)
			var best_d := INF
			for st in world.structures_near(at, 30.0):
				var d: float = Vector2(st.position.x - at.x, st.position.z - at.z).length()
				if not st.gone and st.skind == dn[2] and d < best_d:
					best = st
					best_d = d
			if best:
				best.take_damage(best.hp + 1.0)
	# --focus-town[=dx,dz]: the camera on the middle of town (offset in metres)
	if args.has("focus-town") and world.cam and world.time > 1.0 and not world.has_meta("town_focused") and world.town_rect.size.x > 0.0:
		var off := Vector3.ZERO
		if String(args["focus-town"]).contains(","):
			var ft := String(args["focus-town"]).split(",")
			off = Vector3(float(ft[0]), 0, float(ft[1]))
		var tc: Vector2 = world.town_rect.get_center()
		world.cam.focus(Vector3(tc.x, 0, tc.y) + off)
		world.focused = true
		if world.director:
			world.director.active = false
		world.set_meta("town_focused", true)
	# --focus-struct=kind[,n]: the camera on the nth structure of a kind (--select-struct: selected too)
	if args.has("focus-struct") and world.cam and world.time > 1.0 and not world.has_meta("struct_focused"):
		var fs := String(args["focus-struct"]).split(",")
		var want2 := int(fs[1]) if fs.size() > 1 else 0
		for st in world.structures:
			if st.skind == fs[0]:
				if want2 == 0:
					world.cam.focus(st.position)
					world.focused = true
					if world.director:
						world.director.active = false
					if args.has("select-struct") and world.input:
						world.input.sel_structure = st.eid
					break
				want2 -= 1
		world.set_meta("struct_focused", true)
	# --focus-vehicle=kind[,n]: choose a vehicle within a convoy or flotilla.
	if args.has("focus-vehicle") and world.cam and world.time > float(args.get("focus-vehicle-at", 1.0)) and not world.has_meta("veh_focused"):
		var pick := String(args["focus-vehicle"]).split(",")
		var remaining := maxi(0, int(pick[1])) if pick.size() > 1 else 0
		for v in world.vehicles:
			if v.vkind == pick[0]:
				if remaining > 0:
					remaining -= 1
					continue
				world.cam.focus(v.position)
				world.focused = true
				if world.director:
					world.director.active = false
				if args.has("vehicle-view") and world.input:
					var view := StringName(args["vehicle-view"])
					if v.camera_mounts().has(view):
						world.input.clear_selection()
						world.input.sel_vehicles.append(v.eid)
						world.cam.edge_pan = false
						world.cam.cycle_mount(view)
					else:
						push_error("Unknown camera mount for %s: %s" % [v.vkind, view])
				world.set_meta("veh_focused", true)
				break
	# --pilot=kind[,n]: the player takes that vehicle's controls (--pilot-at=S,
	# default 1.5). --pilot-view=Outside|Seat|Sight|Hatch picks the view, and
	# --pilot-hold=throttle:1,steer:0.3,aim:1.2,pitch:0.1,fire,hover holds the
	# controls so (aim: the sight's bearing off the hull's, radians to the left).
	# --pilot-card puts the controls card up (the help key's).
	if args.has("pilot") and world.pilot and world.time > float(args.get("pilot-at", 1.5)) and not world.has_meta("pilot_asked"):
		var seat := String(args["pilot"]).split(",")
		var skip := maxi(0, int(seat[1])) if seat.size() > 1 else 0
		for v in world.vehicles:
			if v.vkind == seat[0] and v.team == world.local_team:
				if skip > 0:
					skip -= 1
					continue
				world.pilot.request(v)
				world.set_meta("pilot_asked", true)
				break
	if world.has_meta("pilot_asked") and not world.has_meta("pilot_set") and world.pilot.vehicle != null and world.pilot.view != null:
		world.set_meta("pilot_set", true)
		if args.has("pilot-view"):
			world.pilot.view.next_view(StringName(args["pilot-view"]))
		var held := {}
		for part in String(args.get("pilot-hold", "")).split(",", false):
			var kv := part.split(":")
			held[kv[0]] = float(kv[1]) if kv.size() > 1 else 1.0
		world.pilot.view.test_hold = held
		world.pilot.view.card = args.has("pilot-card")
	# --drop=X,Z: the player's commander comes down by parachute over that spot
	# (--drop-after=S, default 1.5: --drop-at is a client leaving the battle).
	# --pilot-hold holds his hands as it holds a
	# vehicle's controls (throttle, strafe, lift: 1 sprints, -0.5 crouches, -1
	# goes prone; aim: the bearing he looks along, radians to the left of up the
	# map; pitch; fire; ads: the rifle up to his eye; jump; missile: reload;
	# smoke: a grenade), --pilot-view=Shoulder|Eyes picks the view and
	# --pilot-card puts the controls card up.
	if args.has("drop") and world.pilot and world.time > float(args.get("drop-after", 1.5)) and not world.has_meta("drop_asked"):
		world.set_meta("drop_asked", true)
		var spot := String(args["drop"]).split(",")
		world.send_cmd({"t": "drop", "pos": Vector3(float(spot[0]), 0.0, float(spot[1]) if spot.size() > 1 else 0.0)})
	if world.has_meta("drop_asked") and not world.has_meta("drop_set") and world.pilot.cview != null and world.pilot.cview.s != null:
		world.set_meta("drop_set", true)
		if args.has("pilot-view"):
			world.pilot.cview.next_view(StringName(args["pilot-view"]))
		var hands := {}
		for part in String(args.get("pilot-hold", "")).split(",", false):
			var kv := part.split(":")
			hands[kv[0]] = float(kv[1]) if kv.size() > 1 else 1.0
		world.pilot.cview.test_hold = hands
		world.pilot.cview.card = args.has("pilot-card")
	# --pilot-mark=S: at that time the player marks what he's looking at, as
	# the mark key does (on foot or at a vehicle's controls)
	if args.has("pilot-mark") and world.pilot and not world.has_meta("pilot_marked") and world.time > float(args["pilot-mark"]):
		if world.pilot.cview != null and world.pilot.cview.s != null:
			world.set_meta("pilot_marked", true)
			world.pilot.cview.mark()
		elif world.pilot.view != null and world.pilot.view.v != null:
			world.set_meta("pilot_marked", true)
			world.pilot.view.mark()
	# --drop-board=S: at that time he climbs into the vehicle beside him, as
	# the key does; --drop-leave=S: the player hands back what he has then (the
	# vehicle, or with none his commander, for the map)
	if args.has("drop-board") and world.has_meta("drop_set") and not world.has_meta("drop_boarded") and world.time > float(args["drop-board"]) and world.pilot.cview.s != null:
		var beside = world.pilot.cview.boardable()
		if beside != null:
			world.set_meta("drop_boarded", true)
			world.pilot.request(beside)
	# --drop-climb=S: at that time he climbs the tower at his feet (or comes
	# down the one he's up), as the key does
	if args.has("drop-climb") and world.has_meta("drop_set") and not world.has_meta("drop_climbed") and world.time > float(args["drop-climb"]) and world.pilot.cview.s != null:
		var tower: Node3D = world.pilot.cview.climbable()
		if tower != null:
			world.set_meta("drop_climbed", true)
			world.send_cmd({"t": "climb", "target": 0 if world.pilot.cview.up_on(tower) else tower.eid})
	if args.has("drop-leave") and world.has_meta("drop_set") and not world.has_meta("drop_left") and world.time > float(args["drop-leave"]):
		world.set_meta("drop_left", true)
		world.pilot.release()
	# --focus-decor=kind[,n]: the camera on the nth piece of street furniture of a kind
	if args.has("focus-decor") and world.cam and world.time > 1.0 and not world.has_meta("decor_focused") and not world.decor.is_empty():
		var fd := String(args["focus-decor"]).split(",")
		var want := int(fd[1]) if fd.size() > 1 else 0
		for e in world.decor:
			if String(e[0]) == fd[0]:
				if want == 0:
					world.cam.focus(e[1])
					world.focused = true
					if world.director:
						world.director.active = false
					break
				want -= 1
		world.set_meta("decor_focused", true)
	# --manual=category[,entry[,side]] in a battle: the field manual open on that page
	if args.has("manual") and world.hud and world.time > 1.0 and not has_meta("manual_open_battle"):
		set_meta("manual_open_battle", true)
		var mq := String(args["manual"]).split(",")
		world.hud.open_manual(mq[0], mq[1] if mq.size() > 1 else "", int(mq[2]) if mq.size() > 2 else -1)
	# --test-fire: every armed man (and every gunner on a gun) fires straight
	# ahead a few times a second through the real firing path (muzzle tests);
	# --test-fire=ground puts the rounds into the ground 25 m out (impacts);
	# --test-fire-every=0.3 fires that often instead
	if args.has("test-fire") and world.srv and world.time > 2.0 and world.time >= _tf_t:
		_tf_t = world.time + float(args.get("test-fire-every", 0.09))
		var tf_drop := 2.4 if String(args["test-fire"]) == "ground" else 0.0
		for s in world.soldiers:
			if s.life != s.Life.ALIVE or s.cur_weapon().is_empty():
				continue
			s.mag = maxi(s.mag, 5)
			s._shoot(s.eye_pos() + Defs.dir_of(s.rotation.y) * 40.0 + Vector3(0, -tf_drop, 0), null, false, false)
		for v in world.vehicles:
			var vmg: String = v.vdef.get("mg", "")
			if v.gone or vmg == "":
				continue
			var vd := Defs.dir_of(v.rotation.y + v.turret_yaw)
			world.combat.fire_bullet(v, v.turret_pos() + vd * 1.5, v.turret_pos() + vd * 40.0, null, Defs.WEAPONS[vmg], 1.0)
	# --pan=vx,vz: drift the camera (metres per second) - shimmer tests
	if args.has("pan") and world.cam and world.time > 1.5:
		var pv := String(args["pan"]).split(",")
		world.cam.focus(world.cam.focus_pos + Vector3(float(pv[0]), 0, float(pv[1])) * get_process_delta_time())
	# --follow=team[,n]: keep the camera on that side's nth infantry squad (tactics review)
	if args.has("follow") and world.cam and world.time > 0.5:
		var fw := String(args["follow"]).split(",")
		var want3 := int(fw[1]) if fw.size() > 1 else 0
		var sids: Array = world.squads.keys()
		sids.sort()
		for sid in sids:
			var sq = world.squads[sid]
			if sq.team != int(fw[0]) or sq.members.is_empty():
				continue
			if want3 > 0:
				want3 -= 1
				continue
			var c := Vector3.ZERO
			var n := 0
			for m in sq.members:
				if is_instance_valid(m) and m.life == m.Life.ALIVE:
					c += m.position
					n += 1
			if n > 0:
				world.cam.focus(world.cam.focus_pos.lerp(c / n, 0.08) if world.time > 1.0 else c / n)
				world.focused = true
				if world.director:
					world.director.active = false
			break
	# --focus-fob=team: keep the camera on that side's first FOB (base screenshots)
	if args.has("focus-fob") and world.cam and world.time > 1.0 and not world.has_meta("fob_focused"):
		for st in world.structures:
			if st.skind == "fob" and st.team == int(args["focus-fob"]):
				world.cam.focus(st.position + Vector3(0, 0, -8.0 if st.team == 0 else 8.0))
				world.focused = true
				if world.director:
					world.director.active = false
				world.set_meta("fob_focused", true)
				break
	# --select-first: just the first of your squads (squad card tests); --tactical: the map view
	# (--select-first=veh: your first vehicle, veh1 the second; --standing=roe:2,stance:1 then gives
	# what's selected those standing orders: command card shots)
	if args.has("select-first") and world.input and world.time > 1.0 and world.input.sel_squads.is_empty() and world.input.sel_vehicles.is_empty():
		if String(args["select-first"]).begins_with("veh"):
			var skip := int(String(args["select-first"]).trim_prefix("veh"))  # (veh1: the second)
			for v in world.vehicles:
				if v.owner_peer == world.local_peer and not v.gone:
					skip -= 1
					if skip < 0:
						world.input.sel_vehicles.append(v.eid)
						break
		else:
			for s in world.soldiers:
				if s.owner_peer == world.local_peer and s.sid != 0:
					world.input.sel_squads.append(s.sid)
					break
		if args.has("standing") and world.input.has_units():
			for kv in String(args["standing"]).split(","):
				world.input.set_standing(kv.get_slice(":", 0), int(kv.get_slice(":", 1)))
	if args.has("nohud") and world.hud and world.hud.root.visible:
		world.hud.root.visible = false
	# --gpu-bench[=out.json]: what each graphics setting costs the graphics card,
	# measured on the battle held still --gpu-bench-at seconds in (scripts/test/gpu_bench.gd)
	if args.has("gpu-bench") and not has_meta("gpu_bench") and not world.client_loading() and view_time >= float(args.get("gpu-bench-at", 8.0)):
		set_meta("gpu_bench", true)
		var gb: Node = (load("res://scripts/test/gpu_bench.gd") as Script).new()
		gb.set("world", world)
		gb.set("out", "" if String(args["gpu-bench"]) == "1" else String(args["gpu-bench"]))
		gb.set("frames", maxi(2, int(args.get("gpu-bench-frames", 20))))
		gb.set("cycles", maxi(1, int(args.get("gpu-bench-cycles", 10))))
		if args.has("gpu-bench-only"):
			gb.set("only", String(args["gpu-bench-only"]).split(",", false))
		add_child(gb)
	# --photo-at=S: photo mode opens S seconds into the battle, its values set from
	# --photo=key:value,... (fov:30,mood:dusk,blur:0.6,pos:x:y:z,yaw:deg,pitch:deg). The battle
	# is held from then on, so the rest counts real seconds: after --photo-wait (3)
	# --photo-shot=PATH saves the screen as it is (the panel and all) and --photo-capture
	# takes a picture; --photo-quit ends the run once they're done.
	if args.has("photo-at") and world.get("photo") and not has_meta("photo_on") and not world.client_loading() and view_time >= float(args["photo-at"]):
		set_meta("photo_on", Time.get_ticks_msec())
		if world.photo.enter():
			for kv in String(args.get("photo", "")).split(",", false):
				var pv := kv.split(":", true, 1)
				if pv.size() == 2 and pv[0] == "pos":
					var xyz := pv[1].split(":")
					world.photo.pos = Vector3(float(xyz[0]), float(xyz[1]), float(xyz[2]))
				elif pv.size() == 2 and pv[0] in ["yaw", "pitch"]:
					world.photo.set(pv[0], deg_to_rad(float(pv[1])))
				elif pv.size() == 2 and pv[0] == "aim":
					# aim:D:H - D metres back from where the view was looking, H over the ground, looking at it
					var dh := pv[1].split(":")
					var at: Vector3 = world.cam.focus_pos
					at.y = world.ground_y(at) + 1.5
					var from: Vector3 = at + Vector3(sin(world.cam.yaw), 0.0, cos(world.cam.yaw)) * float(dh[0])
					from.y = world.ground_y(from) + float(dh[1])
					var look: Vector3 = (at - from).normalized()
					world.photo.pos = from
					world.photo.yaw = atan2(-look.x, -look.z)
					world.photo.pitch = asin(look.y)
					world.photo.set_value("focus", from.distance_to(at))
				elif pv.size() == 2:
					world.photo.set_value(pv[0], pv[1])
			world.photo.captured.connect(func(path: String, where: String) -> void:
				print("PHOTO saved %s %s (%s)" % [path, str(world.photo.last_size), where])
				set_meta("photo_saved", true))
			print("PHOTO open t=%.2f held=%s pos:%.1f:%.1f:%.1f,yaw:%.1f,pitch:%.1f" % [world.time, world.photo.held, world.photo.pos.x, world.photo.pos.y,
				world.photo.pos.z, rad_to_deg(world.photo.yaw), rad_to_deg(world.photo.pitch)])
		else:
			print("PHOTO couldn't open photo mode")
	# --photo-nopanel: the screen without photo mode's panel (a clean frame, as F2 gives)
	if has_meta("photo_on") and args.has("photo-nopanel") and world.photo.panel and world.photo.panel.visible:
		world.photo.panel.visible = false
	if has_meta("photo_on") and not has_meta("photo_done") and Time.get_ticks_msec() - int(get_meta("photo_on")) >= float(args.get("photo-wait", 3.0)) * 1000.0:
		set_meta("photo_done", true)
		print("PHOTO t=%.2f time_scale=%.2f" % [world.time, Engine.time_scale])
		if args.has("photo-shot"):
			get_viewport().get_texture().get_image().save_png(String(args["photo-shot"]))
			print("PHOTO screen saved ", args["photo-shot"])
		if args.has("photo-capture"):
			world.photo.capture()
		else:
			set_meta("photo_saved", true)
	if args.has("photo-quit") and has_meta("photo_saved"):
		TestRun.quit(get_tree())
	if args.has("tactical") and world.hud and not world.hud.tactical and not has_meta("tac"):
		set_meta("tac", true)
		world.hud.toggle_tactical()
	# --coop-watch[=N]: watch the Nth --coop-demo commander's view live
	if args.has("coop-watch") and world.cam and world.time > 1.0 and not has_meta("coop_watched"):
		var wid := 9001 + int(args["coop-watch"])
		if world.coop.peers.has(wid):
			set_meta("coop_watched", true)
			world.cam.toggle_shadow(wid)
	# --hud-panel=settings|help|menu|log|over: open one of the battle's panels (layout
	# checks; "over" is the end of the battle, won by your side)
	if args.has("hud-panel") and world.hud and world.time > 1.0 and not has_meta("hud_panel"):
		set_meta("hud_panel", true)
		match String(args["hud-panel"]):
			"over":
				world.hud.show_game_over(maxi(world.local_team, 0))
			"doctrine":
				world.hud.toggle_doctrine()
			"menu":
				world.hud.toggle_menu()
			"log":
				world.hud.log_panel.show()
			"help":
				world.hud.open_help()
			"settings":
				world.hud.open_settings()._show_tab(String(args.get("settings-tab", "interface")))
	if args.has("select-all") and world.input and world.time > float(args.get("shot-at", 8.0)) - 1.5 and world.input.sel_squads.is_empty():
		for s in world.soldiers:
			if s.owner_peer == world.local_peer and s.sid != 0 and not s.sid in world.input.sel_squads:
				world.input.sel_squads.append(s.sid)
		for v in world.vehicles:
			if v.owner_peer == world.local_peer and not v.eid in world.input.sel_vehicles:
				world.input.sel_vehicles.append(v.eid)
	# --god=KIND:KEY (squad:fighter_cell): god mode open, that unit picked, one
	# put down and the cursor moved on, a second in (for a picture of the editor)
	if args.has("god") and world.get("god") != null and world.time > 1.0 and not world.client_loading() and not _god_opened:
		_god_opened = true
		var g: Node = world.god
		var pick := String(args["god"]).split(":")
		if String(g.enter()) == "" and pick.size() == 2:
			g.set_team(1 if g.catalog(1, pick[0]).has(pick[1]) else 0)
			g.set_cat(pick[0])
			g.pick(pick[1])
			# (and one put down left of the centre, as a click there would; a
			# wall or a trench dragged out from there instead)
			g.turn(PI * 0.25)
			if g.lays_lines():
				# (once the camera has settled, so the line starts on the screen)
				get_tree().create_timer(3.0).timeout.connect(func() -> void: g.begin_line(get_viewport().get_visible_rect().size * Vector2(0.3, 0.55)))
			else:
				g.place_at(get_viewport().get_visible_rect().size * Vector2(0.3, 0.55))
			# (and the cursor right of the centre: the next one's ghost and card there)
			Input.warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.5, 0.5))
			g.test_mouse = get_viewport().get_visible_rect().size * Vector2(0.5, 0.5)
	# --select-near=X,Z;X,Z...: the player's squad or vehicle nearest each spot
	# (one of each kind within 6 m of it), once, a second in
	if args.has("select-near") and world.input and world.time > 1.0 and not _selected_near:
		_selected_near = true
		for spot in String(args["select-near"]).split(";"):
			var sc := String(spot).split(",")
			var at := Vector2(float(sc[0]), float(sc[1]))
			for s in world.soldiers:
				if s.owner_peer == world.local_peer and s.sid != 0 and Vector2(s.position.x, s.position.z).distance_to(at) < 6.0 and not s.sid in world.input.sel_squads:
					world.input.sel_squads.append(s.sid)
					break
			for v in world.vehicles:
				if v.owner_peer == world.local_peer and Vector2(v.position.x, v.position.z).distance_to(at) < 6.0 and not v.eid in world.input.sel_vehicles:
					world.input.sel_vehicles.append(v.eid)
					break
	# --delegate=KIND,X,Z[,FX,FZ] or KIND,here (at --delegate-at=SECONDS, 2 by default): hand
	# all your squads and vehicles to the XO with that intent, the way the
	# Delegate page does (command-by-intent shots); --card-page=intent opens
	# that page of the orders
	if args.has("delegate") and world.time >= float(args.get("delegate-at", 2.0)) and not has_meta("delegated"):
		set_meta("delegated", true)
		var dp := String(args["delegate"]).split(",")
		var dsq := []
		var dvs := []
		var here := Vector3.ZERO
		for s in world.soldiers:
			if s.owner_peer == world.local_peer and s.sid != 0 and not s.sid in dsq:
				dsq.append(s.sid)
				here = s.position
		for v in world.vehicles:
			if v.owner_peer == world.local_peer and not v.is_auto():
				dvs.append(v.eid)
		var dface := Vector3(float(dp[3]), 0, float(dp[4])) if dp.size() > 4 else Vector3.ZERO
		var dpos := here if dp.size() < 3 else Vector3(float(dp[1]), 0, float(dp[2]))
		print("DELEGATE %s %d squads %d vehicles at %s" % [dp[0], dsq.size(), dvs.size(), dpos])
		world.send_cmd({"t": "delegate", "intent": dp[0], "squads": dsq, "vehicles": dvs, "pos": dpos, "face": dface})
	if args.has("card-page") and world.hud and world.time > float(args.get("shot-at", 8.0)) - 1.0 and not has_meta("card_page"):
		set_meta("card_page", true)
		world.hud._card_page = String(args["card-page"])
	# --report-at=SECONDS: ask the host for the battle statistics then (a client's view of them)
	if args.has("report-at") and not has_meta("report_asked") and world.time >= float(args["report-at"]):
		set_meta("report_asked", true)
		world.request_report()
	# --end-at=SECONDS: call the battle there (for the side ahead on what it has
	# destroyed), back at normal speed; --stats-tab=summary|commanders|units|timeline opens the
	# battle statistics a second before the screenshot (after-action report tests)
	if args.has("end-at") and world.srv and world.winner < 0 and world.time >= float(args["end-at"]):
		var sd: Array = world.battle.sides
		world.declare_winner(0 if float(sd[0].val_killed) >= float(sd[1].val_killed) else 1)
		Engine.time_scale = 1.0  # the end screens run in real time: shoot them at a real pace
	if args.has("stats-tab") and world.hud and world.winner < 0 and not has_meta("stats_open") and world.time > float(args.get("shot-at", 8.0)) - 1.0:
		set_meta("stats_open", true)
		world.hud.open_stats(String(args["stats-tab"]))
	if args.has("stats-tab") and world.hud and world.winner >= 0 and not has_meta("aar_tab") and world.hud.aar_panel != null:
		set_meta("aar_tab", true)
		world.hud.aar_panel.show_tab(String(args["stats-tab"]))
	# a client's --quit-after counts from when the host's world reached it and
	# was built: the host only answers once it has laid out the map (and, with a
	# window, drawn its first frame - a minute or more off-screen), and a client
	# counting from its own empty world can give up before it has been sent anything
	if not world.srv and not world.has_meta("world_at") and world.loaded:
		world.set_meta("world_at", world.time)
	var run_t: float = world.time
	if not world.srv:
		run_t = world.time - float(world.get_meta("world_at", CLIENT_WAIT))
	if not _rematch.is_empty() and not world.srv and world.has_meta("world_at") and run_t >= float(args["rematch"]):
		var options := _rematch
		_rematch = {}
		print("REMATCH at t=%.1f" % world.time)
		return_to_menu("")
		var err := LocalServer.launch(options, int(args.get("team", -1)))
		if err != OK:
			push_error("Local server launch failed: %d" % err)
			get_tree().quit(1)
		return
	if args.has("drop-at") and not world.srv and world.has_meta("world_at") and not has_meta("dropped") and run_t >= float(args["drop-at"]):
		set_meta("dropped", true)
		print("DROP at t=%.1f mine=%d" % [world.time, _mine()])
		return_to_menu("")
		get_tree().create_timer(float(args.get("rejoin-after", 5.0)), true, false, true).timeout.connect(menu._rejoin)
		return
	if _quit_at > 0.0 and run_t >= _quit_at and (world.srv or world.has_meta("world_at") or not LocalServer.connected):
		_quit_at = -1.0
		if args.has("dump-structs"):
			_dump_structs()
		if world.srv:
			print("FINAL ", world.debug_stats())
			print("REPORT ", world.battle.summary())
		else:
			_client_summary("")
		if not world.coop.peers.is_empty() or int(world.coop.stats.get("sent", 0)) > 0:
			print("COOP ", world.coop.summary())
		TestRun.quit(get_tree())


var replay_viewer: Node


func _add_order_feed() -> void:
	var feed: Node = GameScripts.load_script("res://scripts/game/core/order_feed.gd").new()
	feed.set("main", self)
	add_child(feed)


## A battle's orders file's first line (--play-orders), when it holds the
## battle's start settings: the battle is started from those (_start_replayed).
var _replay_head := {}
## The process re-simulating the battle being watched (watch_orders).
var replay_sim_pid := -1
const RELEASES_URL := "https://github.com/Dynasty9/Frontline/releases/tag/v"
const WATCHED_DIR := "user://replays/watched"
## Re-simulated battles kept, so watching one again starts at once.
const WATCHED_KEPT := 6


## The battle a .flr file was played with, started here as its host started it:
## the same settings (seed, map, sides, who played), offline. OrderFeed then
## gives every input as it came.
func _start_replayed(head: Dictionary) -> void:
	var s: Variant = bytes_to_var(Marshalls.base64_to_raw(String(head.settings)))
	if not s is Dictionary:
		push_error("not a battle's orders: " + String(args["play-orders"]))
		return
	Net.host_offline(-1)
	Net._start(s)


## Watches a battle again from its orders (the menu's Replays, given a .flr
## file, or a benchmark battle's orders.jsonl), StarCraft's way: a headless copy
## of the game plays the battle again from them as fast as the computer goes,
## recording it as it goes, and the replay viewer watches that recording while
## it's being made. What's been played can be seeked at once (the recording's
## checkpoints are its keyframes); the recording is kept, so a battle watched
## again opens at once. Returns "" or why it can't be watched here.
func watch_orders(file: String) -> String:
	var f := FileAccess.open(file, FileAccess.READ)
	var head: Variant = JSON.parse_string(f.get_line()) if f else null
	if not head is Dictionary or not ((head as Dictionary).get("args") is Dictionary or (head as Dictionary).get("settings") is String):
		return "That file isn't a Frontline replay."
	var why := replay_mismatch(head)
	if not why.is_empty():
		return why
	f.close()
	var folder := WATCHED_DIR.path_join(FileAccess.get_md5(file))
	DirAccess.make_dir_recursive_absolute(WATCHED_DIR)
	var index: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("index.json"))) if FileAccess.file_exists(folder.path_join("index.json")) else null
	if index is Dictionary and String((index as Dictionary).get("status", "")) == "complete":
		open_replay(folder)
		return ""
	_forget_watched(folder)
	DirAccess.make_dir_recursive_absolute(folder)
	var argv := PackedStringArray(["--headless", "--fixed-fps", "30", "--log-file", ProjectSettings.globalize_path(folder.path_join("sim.log"))])
	if not OS.has_feature("template"):
		argv.append_array(["--path", ProjectSettings.globalize_path("res://")])
	argv.append_array(["--", "--play-orders=" + ProjectSettings.globalize_path(file), "--record-replay=" + ProjectSettings.globalize_path(folder)])
	replay_sim_pid = OS.create_process(OS.get_executable_path(), argv, false)
	if replay_sim_pid <= 0:
		return "Couldn't start the replay's simulation."
	open_replay(ProjectSettings.globalize_path(folder), _battle_length(file))
	return ""


## Why a replay can't be played exactly by this copy of the game ("" when it can):
## a battle is replayed by simulating it again, so it takes the version it was
## played with (with the native extension, as it was or wasn't present).
func replay_mismatch(head: Dictionary) -> String:
	var theirs := String(head.get("version", ""))
	if theirs != Updater.version:
		return "This replay was recorded with Frontline %s, and this is %s. A replay plays back only in the version it was recorded with: get %s from %s%s" % [theirs, Updater.version, theirs, RELEASES_URL, theirs]
	var commit := String(ProjectSettings.get_setting("application/config/commit", ""))
	if not String(head.get("commit", "")).is_empty() and not commit.is_empty() and String(head.commit) != commit:
		return "This replay was recorded with a different build of Frontline %s." % theirs
	if head.has("native") and bool(head.native) != ClassDB.class_exists("PerceptionSearch"):
		return "This replay was recorded on a computer whose Frontline had its native simulation library, and this one %s. It can't be played back exactly here." % ("doesn't" if bool(head.native) else "does")
	return ""


## How long the battle in an orders file went on (its last line says, when it ended).
static func _battle_length(file: String) -> float:
	var lines := FileAccess.get_file_as_string(file).strip_edges().split("\n")
	var last: Variant = JSON.parse_string(lines[-1]) if lines.size() > 1 else null
	if last is Array and (last as Array).size() == 4 and last[3] is Dictionary and String(last[2]) == "@end":
		return float(last[3].get("time", 0.0))
	return 0.0


func stop_replay_sim() -> void:
	if replay_sim_pid > 0 and OS.is_process_running(replay_sim_pid):
		OS.kill(replay_sim_pid)
	replay_sim_pid = -1


## Keeps the last few re-simulated battles; a half-made one (`folder`, about to
## be made again) goes too.
func _forget_watched(folder: String) -> void:
	var kept: Array = []
	for dir: String in DirAccess.get_directories_at(WATCHED_DIR):
		var path := WATCHED_DIR.path_join(dir)
		if path == folder:
			_remove_folder(path)
		else:
			kept.append([FileAccess.get_modified_time(path.path_join("index.json")), path])
	kept.sort()
	while kept.size() >= WATCHED_KEPT:
		_remove_folder(String(kept.pop_front()[1]))


static func _remove_folder(path: String) -> void:
	for file: String in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## `total` >= 0: a battle being simulated from its orders as it's watched
## (watch_orders), that went on `total` seconds.
func open_replay(source: String, total := -1.0) -> Node:
	LocalServer.stop()
	if is_instance_valid(replay_viewer):
		replay_viewer.queue_free()
	Net.leave()
	_curtains = false
	for curtain in _curtain_layer.get_children():
		curtain.queue_free()
	if menu:
		menu.visible = false
	var player: Node = GameScripts.load_script("res://scripts/game/core/replay_player.gd").new()
	replay_viewer = player
	player.main = self
	player.source = source
	if total >= 0.0:
		player.set("resim", true)
		player.set("total", total)
	if OS.has_feature("web"):
		Settings.apply_preset("low", false)
	add_child(player)
	return player
