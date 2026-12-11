extends Node
## --local-server --team=0 --curtain --deploy-test=/tmp/run
## Wall-clock frame gaps include engine and renderer waits omitted by simulation time.

var phase := "load"
var last := Time.get_ticks_msec()
var start := last
var gaps: Array[int] = []
var stage := ""
var failed := false
var frames := Engine.get_frames_drawn()
var surfaces := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE))
var pipelines := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))


func _ready() -> void:
	get_window().always_on_top = true
	get_window().grab_focus()


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	gaps.append(now - last)
	if now - last > 120:
		print("GAP ", phase, " ", stage, " at ", now - start, " ms: ", now - last, " pipes ", Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	last = now
	var main := get_parent()
	for cur: Node in main._curtain_layer.get_children():
		if phase == "load" and main.args.has("cancel-test") and cur._cancel and main.world and main.world._load_step >= 1:
			_phase("cancel")
			var escape := InputEventKey.new()
			escape.keycode = KEY_ESCAPE
			escape.pressed = true
			get_viewport().push_input(escape)
		if stage != cur._stage:
			stage = cur._stage
			print("STAGE ", now - start, " ", stage)
	if phase == "load" and main.world and main.world.loaded and main._curtain_layer.get_child_count() == 0:
		_play(main.world)
	if phase == "cancel" and not main.world and main.menu.visible and LocalServer.pid <= 0 and get_tree().multiplayer_poll:
		_phase("done")
		get_tree().quit(1 if failed else 0)
	if now - start > 180000:
		get_tree().quit(1)


func _phase(next: String) -> void:
	var drawn := Engine.get_frames_drawn() - frames
	if drawn == 0 and phase != "cancel":
		push_error("No frames drawn during " + phase)
		failed = true
	frames = Engine.get_frames_drawn()
	var total := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW))
	var misses := total - pipelines
	pipelines = total
	var prepared := int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SURFACE)) - surfaces
	surfaces += prepared
	if get_parent().args.has("no-draw-compiles") and misses > 0:
		failed = true
	gaps.sort()
	if not gaps.is_empty():
		print("PLAY ", phase, " ms=", Time.get_ticks_msec() - start, " p95=", gaps[int(gaps.size() * 0.95)], " max=", gaps.back(), " drawn=", drawn, " draw_compiles=", misses, " surface_compiles=", prepared)
	var budget := 0
	if phase == "load":
		budget = int(get_parent().args.get("load-stall-limit-ms", 0))
	elif phase in ["move", "preview", "place"]:
		budget = int(get_parent().args.get("stall-limit-ms", 0))
	if budget > 0 and not gaps.is_empty() and gaps.back() > budget:
		failed = true
	gaps.clear()
	phase = next
	start = Time.get_ticks_msec()


func _play(w: Node) -> void:
	_phase("idle")
	print("PLAY seed=", w.settings.seed, " scale=", Settings.ui_factor(), " size=", get_window().size)
	print("PLAY renderer=", RenderingServer.get_current_rendering_method(), " driver=", RenderingServer.get_current_rendering_driver_name(),
		" msaa=", get_window().msaa_3d, " fog=", w.atmo.env.volumetric_fog_enabled, " ssr=", w.atmo.env.ssr_enabled, " ssil=", w.atmo.env.ssil_enabled)
	var opening: Array = w.roads[0].duplicate(true)
	print("PLAY opening road points=", opening[0].size() if not opening.is_empty() else 0)
	if opening.is_empty() or opening[0].size() < 2 or not w._road_meshes[0]:
		failed = true
	var bravo: Node3D
	var charlie: Node3D
	for s: Node3D in w.soldiers:
		if s.team == 0 and s.sid == 1:
			bravo = s
		if s.team == 0 and s.sid == 2:
			charlie = s
	assert(bravo and charlie)
	var path := String(get_parent().args["deploy-test"])
	get_viewport().get_texture().get_image().save_png(path + "-start.png")
	await get_tree().create_timer(2).timeout
	_phase("move")
	w.input.sel_squads = [bravo.sid]
	var origin := bravo.position
	var target := origin + Vector3(14, 0, 13)
	target.y = w.ground_y(target)
	var click := InputEventMouseButton.new()
	click.position = w.cam.cam.unproject_position(target)
	click.button_index = MOUSE_BUTTON_RIGHT
	w.input._begin_order(click, false)
	w.input._end_order(click.position)
	print("PLAY order sent ms=", Time.get_ticks_msec() - start)
	while bravo.position.distance_to(origin) < 0.3:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	print("PLAY moved ms=", Time.get_ticks_msec() - start)
	await get_tree().create_timer(3).timeout
	_phase("preview")
	w.input.sel_squads = [charlie.sid]
	for action: String in ["Base", "Barracks"]:
		w.hud._update_card()
		for button: Node in w.hud.card.get_children():
			if button.get_meta("order", "") == action and not button.disabled:
				button.pressed.emit()
				break
	if w.input.place_kind != "barracks":
		push_error("Barracks unavailable on the engineer command card")
		get_tree().quit(1)
		return
	await get_tree().create_timer(2).timeout
	for i: int in 200:
		var pos := charlie.position + Vector3(cos(i), 0, sin(i)) * (9 + i * 0.15)
		if w.placement_error(0, "barracks", pos, w.input.place_yaw) == "":
			w.input.ghost.position = pos
			w.input.ghost_err = ""
			break
	_phase("place")
	w.input._confirm_place(false)
	while true:
		for st: Node in w.structures:
			if st.team == 0 and st.skind == "barracks":
				print("PLAY placement received ms=", Time.get_ticks_msec() - start)
				while not st.model or not st.model.is_visible_in_tree():
					await get_tree().process_frame
				await RenderingServer.frame_post_draw
				print("PLAY construction drawn ms=", Time.get_ticks_msec() - start)
				await get_tree().create_timer(7).timeout
				print("PLAY progress=", st.progress, " road stable=", w.roads[0] == opening)
				failed = failed or st.progress <= 0 or w.roads[0] != opening
				_phase("done")
				get_viewport().get_texture().get_image().save_png(path + "-end.png")
				print("PLAY ", "FAIL" if failed else "PASS")
				get_tree().quit(1 if failed else 0)
				return
		await get_tree().process_frame
